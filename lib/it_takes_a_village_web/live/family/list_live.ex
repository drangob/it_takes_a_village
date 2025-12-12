defmodule ItTakesAVillageWeb.Family.ListLive do
  use ItTakesAVillageWeb, :live_view

  alias ItTakesAVillage.Families

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user
    families = Families.list_user_families(user)
    form = to_form(%{"name" => ""}, as: :family)

    {:ok, assign(socket, families: families, form: form, show_modal: false)}
  end

  @impl true
  def handle_params(_params, _uri, socket) do
    case socket.assigns.live_action do
      :new ->
        # Show the create modal
        {:noreply, assign(socket, show_modal: true)}

      :index ->
        # Redirect to single family if only one
        case socket.assigns.families do
          [family] ->
            {:noreply, push_navigate(socket, to: ~p"/app/families/#{family.id}")}

          _ ->
            {:noreply, socket}
        end
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-4xl mx-auto">
      <div class="flex items-center justify-between mb-8">
        <h1 class="text-3xl font-bold">Your Families</h1>
        <button phx-click="show_modal" class="btn btn-primary">
          <.icon name="hero-plus" class="size-5" /> New Family
        </button>
      </div>

      <%= if @families == [] do %>
        <div class="card bg-base-200 shadow-xl">
          <div class="card-body items-center text-center py-12">
            <.icon name="hero-users" class="size-16 text-base-content/30" />
            <h2 class="card-title mt-4">No families yet</h2>
            <p class="text-base-content/70">Create your first family to get started.</p>
            <div class="card-actions mt-4">
              <button phx-click="show_modal" class="btn btn-primary">Create Family</button>
            </div>
          </div>
        </div>
      <% else %>
        <div class="grid gap-4">
          <.link
            :for={family <- @families}
            navigate={~p"/app/families/#{family.id}"}
            class="card bg-base-200 shadow-lg hover:shadow-xl transition-shadow cursor-pointer"
          >
            <div class="card-body flex-row items-center justify-between">
              <div>
                <h2 class="card-title">{family.name}</h2>
                <p class="text-base-content/70 text-sm">{length(family.groups)} group(s)</p>
              </div>
              <.icon name="hero-chevron-right" class="size-6 text-base-content/50" />
            </div>
          </.link>
        </div>
      <% end %>
    </div>

    <%= if @show_modal do %>
      <div class="modal modal-open">
        <div class="modal-box">
          <h3 class="font-bold text-lg mb-4">Create New Family</h3>
          <.form for={@form} id="create-family-form" phx-submit="create_family" class="space-y-4">
            <.input
              field={@form[:name]}
              label="Family Name"
              placeholder="e.g. The Smith Family"
              class="input input-bordered w-full"
            />

            <div class="modal-action">
              <button type="button" phx-click="hide_modal" class="btn btn-ghost">Cancel</button>
              <button type="submit" class="btn btn-primary">Create</button>
            </div>
          </.form>
        </div>
        <div class="modal-backdrop" phx-click="hide_modal"></div>
      </div>
    <% end %>
    """
  end

  @impl true
  def handle_event("show_modal", _params, socket) do
    {:noreply, assign(socket, show_modal: true)}
  end

  def handle_event("hide_modal", _params, socket) do
    {:noreply, assign(socket, show_modal: false)}
  end

  def handle_event("create_family", %{"family" => family_params}, socket) do
    user = socket.assigns.current_user

    case Families.create_family(user, family_params) do
      {:ok, family} ->
        {:noreply,
         socket
         |> put_flash(:info, "Family created successfully!")
         |> push_navigate(to: ~p"/app/families/#{family.id}")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset, as: :family))}
    end
  end
end
