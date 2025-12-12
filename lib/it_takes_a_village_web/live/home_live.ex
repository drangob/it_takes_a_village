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
    <div class="max-w-2xl mx-auto">
      <div class="text-center mb-8">
        <h1 class="text-3xl font-bold mb-2">Rate Names</h1>
        <p class="text-base-content/70">Choose a family to start rating names</p>
      </div>

      <div class="grid gap-4">
        <.link
          :for={family <- @families}
          navigate={~p"/app/families/#{family.id}/rate"}
          class="card bg-base-200 shadow-lg hover:shadow-xl hover:bg-base-300 transition-all cursor-pointer"
        >
          <div class="card-body flex-row items-center justify-between">
            <div>
              <h2 class="card-title">{family.name}</h2>
            </div>
            <div class="flex items-center gap-2 text-secondary">
              <.icon name="hero-chevron-right" class="size-5" />
            </div>
          </div>
        </.link>
      </div>
    </div>
    """
  end
end
