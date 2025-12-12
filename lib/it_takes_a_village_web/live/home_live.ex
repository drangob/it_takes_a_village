defmodule ItTakesAVillageWeb.HomeLive do
  use ItTakesAVillageWeb, :live_view

  alias ItTakesAVillage.Families

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user
    families = Families.list_user_families(user)

    case families do
      [family] ->
        {:ok, push_navigate(socket, to: ~p"/app/families/#{family.id}/rate")}

      _ ->
        {:ok, assign(socket, families: families)}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.page max_width={:two_xl} class="flex flex-col gap-8">
      <.page_header title="Rate Names" subtitle="Choose a family to start rating names" />

      <div class="grid gap-4">
        <.card_link
          :for={family <- @families}
          navigate={~p"/app/families/#{family.id}/rate"}
          title={family.name}
        >
        </.card_link>
      </div>
    </.page>
    """
  end
end
