defmodule ItTakesAVillageWeb.LiveAuth do
  @moduledoc """
  LiveView lifecycle hooks for authentication and authorization.

  Provides `on_mount` hooks to ensure user auth state is available in LiveView.

  ## Usage

  Use in your router with live_session:

      live_session :authenticated_app,
        on_mount: {ItTakesAVillageWeb.LiveAuth, :require_authenticated_user} do
        live "/", Family.PickerLive, :rate
      end

  ## Available hooks

  - `:mount_current_user` - Assigns current_user (can be nil)
  - `:require_authenticated_user` - Requires authentication, redirects to login if not
  - Add more as needed (e.g., `:ensure_admin`, `:ensure_member`)
  """
  import Phoenix.LiveView
  import Phoenix.Component

  alias ItTakesAVillage.Accounts

  @doc """
  Handles different authentication requirements based on the hook name.

  - `:mount_current_user` - Assigns current_user (can be nil)
  - `:require_authenticated_user` - Requires authentication, redirects to login if not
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
      # Redirect to login with /app as the next destination.
      # Note: The ClerkAuth plug (which runs before LiveView mounts) typically handles
      # unauthenticated redirects with the actual request path in the ?next= parameter.
      # This LiveView hook serves as a safety net for edge cases and defaults to /app
      # since all authenticated LiveViews are under that scope anyway.
      socket = redirect(socket, to: "/login?next=/app")
      {:halt, socket}
    end
  end

  def on_mount(:require_authenticated_with_family, _params, session, socket) do
    socket = assign_current_user(socket, session)

    cond do
      is_nil(socket.assigns.current_user) ->
        {:halt, redirect(socket, to: "/login?next=/app")}

      not ItTakesAVillage.Families.user_has_family?(socket.assigns.current_user) ->
        {:halt, redirect(socket, to: "/app/onboarding")}

      true ->
        socket =
          assign_new(socket, :has_multiple_families?, fn ->
            ItTakesAVillage.Families.user_has_multiple_families?(socket.assigns.current_user)
          end)

        {:cont, socket}
    end
  end

  # Future auth hooks can be added here:
  # def on_mount(:ensure_admin, _params, _session, socket) do
  #   if socket.assigns.current_user.role == :admin do
  #     {:cont, socket}
  #   else
  #     {:halt, redirect(socket, to: "/app")}
  #   end
  # end

  defp assign_current_user(socket, session) do
    assign_new(socket, :current_user, fn ->
      case get_user_from_session(session) do
        {:ok, user} -> user
        {:error, _reason} -> nil
      end
    end)
  end

  defp get_user_from_session(session) do
    case Map.get(session, "clerk_user_id") do
      user_id when is_binary(user_id) ->
        case Accounts.get_user(user_id) do
          nil -> {:error, :unauthenticated}
          user -> {:ok, user}
        end

      _ ->
        {:error, :unauthenticated}
    end
  end
end
