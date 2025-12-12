defmodule ItTakesAVillageWeb.Family.ShortlistLive do
  use ItTakesAVillageWeb, :live_view

  alias ItTakesAVillage.Families

  @impl true
  def mount(%{"id" => family_id}, _session, socket) do
    user = socket.assigns.current_user

    membership =
      with {:ok, _} <- Ecto.UUID.cast(family_id) do
        Families.get_user_membership_by_family_id(user, family_id)
      else
        _ -> nil
      end

    {:ok, setup_page(socket, membership)}
  end

  defp setup_page(socket, nil) do
    socket
    |> put_flash(:error, "You are not a member of this family")
    |> push_navigate(to: ~p"/app/family/shortlist")
  end

  defp setup_page(socket, membership) do
    family = membership.family_group.family

    socket
    |> assign(:family, family)
    |> assign(:membership, membership)
    |> assign(:page_title, "Approved names shortlist")
    |> maybe_assign_back_button()
  end

  defp maybe_assign_back_button(%{assigns: %{has_multiple_families?: true}} = socket) do
    assign(socket, back_button: {"family picker", ~p"/app/family/shortlist"})
  end

  defp maybe_assign_back_button(socket), do: socket

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-3xl mx-auto space-y-6">
      <div class="flex items-start justify-between gap-4">
        <div class="min-w-0">
          <h1 class="text-3xl font-bold tracking-tight">Approved names shortlist</h1>
          <p class="mt-2 text-base-content/70">
            Coming soon.
          </p>
        </div>
      </div>

      <div class="card bg-base-200 border border-base-300">
        <div class="card-body">
          <p class="text-sm text-base-content/70">
            This page will show stats and an approved shortlist. We’ll tailor it per user later.
          </p>
        </div>
      </div>
    </div>
    """
  end
end
