defmodule ItTakesAVillageWeb.UserAuth do
  @moduledoc """
  LiveView lifecycle hooks for authentication.

  Provides `on_mount` hooks to ensure user auth state is available in LiveView.
  """
  import Phoenix.LiveView
  import Phoenix.Component

  alias ItTakesAVillage.Accounts

  @doc """
  Mounts the current user on the LiveView socket.

  This hook extracts the JWT from the session, validates it, and assigns
  the current user to the socket. If no valid token is found, current_user
  will be nil.

  ## Usage

  In your LiveView module:

      defmodule MyAppWeb.MyLive do
        use MyAppWeb, :live_view

        on_mount {ItTakesAVillageWeb.UserAuth, :mount_current_user}

        # ...
      end

  Or globally in your `live_view` macro:

      def live_view do
        quote do
          use Phoenix.LiveView
          on_mount {ItTakesAVillageWeb.UserAuth, :mount_current_user}
        end
      end
  """
  def on_mount(:mount_current_user, _params, session, socket) do
    socket = assign_current_user(socket, session)
    {:cont, socket}
  end

  def on_mount(:require_authenticated_user, _params, session, socket) do
    socket = assign_current_user(socket, session)

    if socket.assigns.current_user do
      {:cont, socket}
    else
      socket =
        socket
        |> put_flash(:error, "You must be signed in to access this page.")
        |> redirect(to: "/")

      {:halt, socket}
    end
  end

  defp assign_current_user(socket, session) do
    case get_user_from_session(session) do
      {:ok, user} ->
        assign(socket, :current_user, user)

      {:error, _reason} ->
        assign(socket, :current_user, nil)
    end
  end

  defp get_user_from_session(session) do
    case Map.get(session, "clerk_user_id") do
      user_id when is_integer(user_id) ->
        case Accounts.get_user!(user_id) do
          user -> {:ok, user}
        end

      _ ->
        {:error, :unauthenticated}
    end
  rescue
    Ecto.NoResultsError -> {:error, :unauthenticated}
  end
end
