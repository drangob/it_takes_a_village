defmodule ItTakesAVillageWeb.AuthController do
  use ItTakesAVillageWeb, :controller

  @doc """
  Shows the login page with Clerk's sign-in component.
  Accepts a 'next' query parameter for post-login redirect.
  """
  def login(conn, params) do
    # If already signed in, redirect to next or default path
    if conn.assigns[:current_user] do
      redirect_path = validate_redirect_path(Map.get(params, "next", "/app"))
      redirect(conn, to: redirect_path)
    else
      render(conn, :login)
    end
  end

  @doc """
  Shows the sign-up page with Clerk's sign-up component.
  Accepts a 'next' query parameter for post-signup redirect.
  """
  def signup(conn, params) do
    if conn.assigns[:current_user] do
      redirect_path = validate_redirect_path(Map.get(params, "next", "/app"))
      redirect(conn, to: redirect_path)
    else
      render(conn, :signup)
    end
  end

  # Validates that the redirect path is safe (prevents open redirect vulnerabilities)
  defp validate_redirect_path(path) when is_binary(path) do
    cond do
      # Must start with /
      not String.starts_with?(path, "/") ->
        "/app"

      # Must not be a protocol-relative URL (//evil.com)
      String.starts_with?(path, "//") ->
        "/app"

      # Must not contain :// (https://evil.com)
      String.contains?(path, "://") ->
        "/app"

      # Valid relative path
      true ->
        path
    end
  end

  defp validate_redirect_path(_), do: "/app"

  @doc """
  Renders a page that triggers Clerk's client-side signout,
  then redirects to complete the backend signout.
  """
  def signout(conn, _params) do
    render(conn, :signout)
  end

  @doc """
  Handles the redirect after Clerk authentication completes.
  Validates the 'next' parameter and passes a safe redirect path to the template.
  """
  def auth_complete(conn, params) do
    # Validate the next parameter server-side (never trust client-side validation)
    safe_redirect_path = validate_redirect_path(Map.get(params, "next", "/app"))
    render(conn, :auth_complete, redirect_path: safe_redirect_path)
  end

  @doc """
  Completes the signout by clearing the backend session and Clerk cookie.
  This is called after Clerk's client-side signOut() completes.
  """
  def signout_complete(conn, _params) do
    conn
    |> configure_session(drop: true)
    |> delete_resp_cookie("__session", path: "/")
    |> put_flash(:info, "You have been signed out.")
    |> redirect(to: ~p"/")
  end
end
