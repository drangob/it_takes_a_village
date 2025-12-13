defmodule ItTakesAVillageWeb.Family.JoinLive do
  use ItTakesAVillageWeb, :live_view

  alias ItTakesAVillage.Families

  @impl true
  def mount(%{"token" => token}, _session, socket) do
    case Families.get_group_by_invite_token(token) do
      nil ->
        {:ok,
         assign(socket,
           group: nil,
           family: nil,
           token: token,
           error: "This invite link is invalid or has expired.",
           already_member: false
         )}

      group ->
        user = socket.assigns[:current_user]
        already_member = user && Families.get_user_membership(user, group.family) != nil

        if already_member do
          # Already a member, redirect to rate
          {:ok,
           socket
           |> put_flash(:info, "You're already a member of this family!")
           |> push_navigate(to: ~p"/app/families/#{group.family.id}/rate")}
        else
          {:ok,
           assign(socket,
             group: group,
             family: group.family,
             token: token,
             error: nil,
             already_member: false
           )}
        end
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-[80vh] flex items-center justify-center">
      <div class="max-w-md w-full">
        <%= if @error do %>
          <div class="card bg-error/10 border border-error/30 shadow-xl">
            <div class="card-body items-center text-center">
              <.icon name="hero-exclamation-circle" class="size-16 text-error" />
              <h1 class="card-title text-2xl mt-4">Invalid Invite</h1>
              <p class="text-base-content/70">{@error}</p>
              <div class="card-actions mt-4">
                <.link navigate={~p"/app/family"} class="btn btn-primary">
                  Go to Family Picker
                </.link>
              </div>
            </div>
          </div>
        <% else %>
          <div class="card bg-base-200 shadow-xl">
            <div class="card-body items-center text-center">
              <.icon name="hero-user-group" class="size-16 text-primary" />
              <h1 class="card-title text-2xl mt-4">Join {@family.name}</h1>
              <p class="text-base-content/70">
                You've been invited to join the <strong>{@group.name}</strong> group.
              </p>

              <%= if @group.score_threshold > 0 do %>
                <div class="alert mt-4">
                  <.icon name="hero-information-circle" class="size-5" />
                  <span>
                    You'll see names that parents have rated above <strong>{@group.score_threshold}%</strong>.
                  </span>
                </div>
              <% end %>

              <div class="card-actions mt-6 w-full">
                <button phx-click="join" class="btn btn-primary w-full">
                  Join Family
                </button>
              </div>
            </div>
          </div>
        <% end %>
      </div>
    </div>
    """
  end

  @impl true
  def handle_event("join", _params, socket) do
    user = socket.assigns.current_user
    token = socket.assigns.token

    case Families.join_by_invite_token(user, token) do
      {:ok, _membership} ->
        family = socket.assigns.family

        {:noreply,
         socket
         |> put_flash(:info, "Welcome to #{family.name}!")
         |> push_navigate(to: ~p"/app/families/#{family.id}/rate")}

      {:error, :invalid_token} ->
        {:noreply, put_flash(socket, :error, "This invite link is no longer valid")}

      {:error, :already_member} ->
        family = socket.assigns.family

        {:noreply,
         socket
         |> put_flash(:info, "You're already a member of this group!")
         |> push_navigate(to: ~p"/app/families/#{family.id}/rate")}
    end
  end
end
