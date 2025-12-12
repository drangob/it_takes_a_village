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
    <.page max_width={:four_xl}>
      <div class="mb-8">
        <.page_header title="Your Families">
          <:actions>
            <.action_button phx-click="show_modal" variant={:primary}>
              <.icon name="hero-plus" class="size-5" /> New Family
            </.action_button>
          </:actions>
        </.page_header>
      </div>

      <%= if @families == [] do %>
        <.card body_class={["items-center", "text-center", "py-12"]}>
          <.empty_state
            icon="hero-users"
            title="No families yet"
            subtitle="Create your first family to get started."
          >
            <:actions>
              <.action_button phx-click="show_modal" variant={:primary}>Create Family</.action_button>
            </:actions>
          </.empty_state>
        </.card>
      <% else %>
        <div class="grid gap-4">
          <.card_link
            :for={family <- @families}
            navigate={~p"/app/families/#{family.id}"}
            body_class={["flex-row", "items-center", "justify-between"]}
          >
            <div>
              <h2 class="card-title">{family.name}</h2>
              <p class="text-base-content/70 text-sm">{length(family.groups)} group(s)</p>
            </div>
            <.icon name="hero-chevron-right" class="size-6 text-base-content/50" />
          </.card_link>
        </div>
      <% end %>
    </.page>

    <%= if @show_modal do %>
      <.modal id="create-family-modal" title="Create New Family" on_cancel="hide_modal">
        <.form for={@form} id="create-family-form" phx-submit="create_family" class="space-y-4">
          <.input
            field={@form[:name]}
            label="Family Name"
            placeholder="e.g. The Smith Family"
            class="input input-bordered w-full"
          />
        </.form>

        <:actions>
          <.action_button type="button" phx-click="hide_modal" variant={:ghost}>
            Cancel
          </.action_button>
          <.action_button type="submit" form="create-family-form" variant={:primary}>
            Create
          </.action_button>
        </:actions>
      </.modal>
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
