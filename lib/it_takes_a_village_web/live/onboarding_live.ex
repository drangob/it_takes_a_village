defmodule ItTakesAVillageWeb.OnboardingLive do
  use ItTakesAVillageWeb, :live_view

  alias ItTakesAVillage.Families

  @impl true
  def mount(_params, _session, socket) do
    form = to_form(%{"name" => ""}, as: :family)
    {:ok, assign(socket, form: form, show_create_form: false)}
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-[80vh] flex items-center justify-center">
      <div class="max-w-md w-full">
        <div class="text-center mb-8">
          <h1 class="text-4xl font-bold">Welcome!</h1>
          <p class="text-base-content/70 mt-2">Let's get you started with your family.</p>
        </div>

        <div class="card bg-base-200 shadow-xl">
          <div class="card-body">
            <%= if @show_create_form do %>
              <.form
                for={@form}
                id="create-family-form"
                phx-submit="create_family"
                class="space-y-6"
              >
                <.input
                  field={@form[:name]}
                  label="Family Name"
                  placeholder="e.g. The Smith Family"
                  class="input input-bordered w-full"
                />

                <div class="flex gap-3">
                  <button type="button" phx-click="toggle_form" class="btn btn-ghost flex-1">
                    Back
                  </button>
                  <button type="submit" class="btn btn-primary flex-1">
                    Create Family
                  </button>
                </div>
              </.form>
            <% else %>
              <div class="space-y-4">
                <button phx-click="toggle_form" class="btn btn-primary w-full">
                  <.icon name="hero-plus" class="size-5" /> Create a New Family
                </button>

                <div class="divider">or</div>

                <div class="text-center text-base-content/70">
                  <p class="mb-2">Have an invite link?</p>
                  <p class="text-sm">Ask a family member to share their invite link with you.</p>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  @impl true
  def handle_event("toggle_form", _params, socket) do
    {:noreply, assign(socket, show_create_form: !socket.assigns.show_create_form)}
  end

  def handle_event("create_family", %{"family" => family_params}, socket) do
    user = socket.assigns.current_user

    case Families.create_family(user, family_params) do
      {:ok, family} ->
        {:noreply,
         socket
         |> put_flash(:info, "Family created successfully!")
         |> push_navigate(to: ~p"/app/families/#{family.id}/rate")}

      {:error, %Ecto.Changeset{} = changeset} ->
        {:noreply, assign(socket, form: to_form(changeset, as: :family))}
    end
  end
end
