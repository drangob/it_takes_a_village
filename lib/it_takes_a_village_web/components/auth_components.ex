defmodule ItTakesAVillageWeb.AuthComponents do
  @moduledoc """
  Provides authentication-related UI components.
  """
  use Phoenix.Component

  @doc """
  Renders authentication buttons based on server-side auth state.

  Shows Sign In/Sign Up buttons when not authenticated, or Welcome message
  with Sign Out button when authenticated.

  The auth state is determined server-side by the ClerkAuth plug, which assigns
  `@current_user` to the connection.

  ## Examples

      <.auth_buttons current_user={@current_user} />
      <.auth_buttons current_user={@current_user} class="flex justify-center mt-4" />

  ## Attributes

    * `current_user` - The authenticated user struct (from conn.assigns.current_user)
    * `class` - Optional CSS classes for the container div
  """
  attr :current_user, :map, default: nil
  attr :class, :string, default: "mb-8 flex justify-end"

  def auth_buttons(assigns) do
    ~H"""
    <div class={@class}>
      <%= if @current_user do %>
        <div class="flex items-center gap-4">
          <span class="text-sm">
            Welcome, <%= @current_user.name %>!
          </span>
          <button
            onclick="window.Clerk?.signOut().then(() => window.location.href = '/auth/signout')"
            class="btn btn-outline btn-sm"
          >
            Sign Out
          </button>
        </div>
      <% else %>
        <div class="flex gap-2">
          <a href="/login" class="btn btn-primary btn-sm">
            Sign In
          </a>
        </div>
      <% end %>
    </div>
    """
  end
end
