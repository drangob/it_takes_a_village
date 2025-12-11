defmodule ItTakesAVillageWeb.Plugs.ClerkAuth do
  @moduledoc """
  Plug to authenticate users via Clerk JWT and create/update local user records.
  """
  import Plug.Conn
  require Logger

  alias Phoenix.Controller

  alias ItTakesAVillage.Accounts

  def init(opts), do: opts

  def call(conn, _opts) do
    # Skip if already authenticated (e.g., in tests)
    if conn.assigns[:current_user] do
      conn
    else
      do_auth(conn)
    end
  end

  defp do_auth(conn) do
    case get_token(conn) do
      nil ->
        # Redirect to login with next parameter
        next_path = conn.request_path

        conn
        |> Controller.redirect(to: "/login?next=#{URI.encode_www_form(next_path)}")
        |> halt()

      token ->
        case ItTakesAVillage.Auth.Token.validate_token(token) do
          {:ok, claims} ->
            clerk_id = claims["sub"]

            # Try to get existing user first (avoid API calls)
            case Accounts.get_user_by_clerk_id(clerk_id) do
              %Accounts.User{} = user ->
                conn
                |> put_session("clerk_user_id", user.id)
                |> assign(:current_user, user)
                |> assign(:clerk_claims, claims)

              nil ->
                case Accounts.create_or_update_user_from_clerk(claims) do
                  {:ok, user} ->
                    Logger.info("New user signed in: #{user.email}")

                    conn
                    |> put_session("clerk_user_id", user.id)
                    |> assign(:current_user, user)
                    |> assign(:clerk_claims, claims)

                  {:error, reason} ->
                    # Handle Clerk API errors gracefully, by redirecting to the login page
                    Logger.error("Failed to create user from Clerk: #{inspect(reason)}")

                    conn
                    |> Controller.put_flash(
                      :error,
                      "Authentication failed. Please try signing in again."
                    )
                    |> Controller.redirect(to: "/login")
                    |> halt()
                end
            end

          {:error, reason} ->
            # Include request path and truncated token for better debugging
            token_preview = String.slice(token, 0, 20) <> "..."

            Logger.warning(
              "Clerk JWT validation failed for #{conn.request_path}: #{inspect(reason)} (token: #{token_preview})"
            )

            # Redirect to login with next parameter
            next_path = conn.request_path

            conn
            |> Controller.redirect(to: "/login?next=#{URI.encode_www_form(next_path)}")
            |> halt()
        end
    end
  end

  defp get_token(conn) do
    # 1. Check Authorization header
    case get_req_header(conn, "authorization") do
      ["Bearer " <> token] when token != "" ->
        token

      _ ->
        # 2. Check __clerk_handshake parameter (used during redirect after sign-in)
        case conn.params["__clerk_handshake"] do
          handshake when is_binary(handshake) and handshake != "" ->
            extract_token_from_handshake(handshake)

          _ ->
            # 3. Check __session cookie (Clerk's default cookie name)
            case Map.get(conn.cookies, "__session") do
              nil -> nil
              "" -> nil
              token -> token
            end
        end
    end
  end

  defp extract_token_from_handshake(handshake) do
    # The handshake JWT contains the session token in its payload
    # Decode it to extract the __session cookie value
    case Joken.peek_claims(handshake) do
      {:ok, %{"handshake" => cookies}} when is_list(cookies) ->
        # Find the __session cookie in the handshake
        cookies
        |> Enum.find_value(fn cookie_str ->
          if String.starts_with?(cookie_str, "__session=") do
            cookie_str
            |> String.replace_prefix("__session=", "")
            |> String.split(";")
            |> List.first()
          end
        end)

      _ ->
        nil
    end
  end
end
