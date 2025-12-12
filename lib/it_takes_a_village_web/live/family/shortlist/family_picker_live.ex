defmodule ItTakesAVillageWeb.Family.Shortlist.FamilyPickerLive do
  use ItTakesAVillageWeb, :live_view

  alias ItTakesAVillage.Families

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user
    families = Families.list_user_families(user)

    socket
    |> assign(:families, families)
    |> maybe_redirect(families)
  end

  defp maybe_redirect(socket, families) when length(families) == 1 do
    family = Enum.at(families, 0)
    {:ok, push_navigate(socket, to: ~p"/app/families/#{family.id}/shortlist")}
  end

  defp maybe_redirect(socket, families) when length(families) > 1 do
    {:ok, socket}
  end

  defp maybe_redirect(socket, _families) do
    socket
    |> put_flash(:error, "You must be a member of at least one family to view this page")
    |> push_navigate(to: ~p"/app")
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-3xl mx-auto space-y-6">
      <h1 class="text-3xl font-bold tracking-tight">Family Picker</h1>
      <div class="grid gap-4">
        <.card_link
          :for={family <- @families}
          navigate={~p"/app/families/#{family.id}/shortlist"}
        >
          <h2 class="card-title">{family.name}</h2>
        </.card_link>
      </div>
    </div>
    """
  end
end
