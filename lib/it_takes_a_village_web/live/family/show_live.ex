defmodule ItTakesAVillageWeb.Family.ShowLive do
  use ItTakesAVillageWeb, :live_view

  alias ItTakesAVillage.Families

  attr :id, :string, required: true
  attr :title, :string, required: true
  attr :form, :any, required: true
  attr :on_submit, :string, required: true
  attr :on_cancel, :string, required: true
  attr :show_delete, :boolean, default: false

  defp group_modal(assigns) do
    ~H"""
    <div class="modal modal-open">
      <div class="modal-box">
        <h3 class="font-bold text-lg mb-4">{@title}</h3>
        <.form for={@form} id={@id} phx-submit={@on_submit} class="space-y-4">
          <.input
            field={@form[:name]}
            label="Group Name"
            placeholder="e.g. Grandparents, Friends"
            class="input input-bordered w-full"
          />
          <div>
            <.input
              field={@form[:score_threshold]}
              type="number"
              label="Score Threshold (%)"
              min="0"
              max="100"
              class="input input-bordered w-full"
            />
            <p class="text-base-content/60 text-sm mt-1">
              Members will only see names with parent ratings above this percentage.
            </p>
          </div>

          <div class={["modal-action", @show_delete && "justify-between"]}>
            <button
              :if={@show_delete}
              type="button"
              phx-click="delete_group"
              data-confirm="Delete this group? All members will be removed."
              class="btn btn-error btn-outline"
            >
              Delete Group
            </button>
            <div class="flex gap-2">
              <button type="button" phx-click={@on_cancel} class="btn btn-ghost">Cancel</button>
              <button type="submit" class="btn btn-primary">
                {if @show_delete, do: "Save", else: "Create"}
              </button>
            </div>
          </div>
        </.form>
      </div>
      <div class="modal-backdrop" phx-click={@on_cancel}></div>
    </div>
    """
  end

  @impl true
  def mount(%{"id" => family_id}, _session, socket) do
    family = Families.get_family_with_groups!(family_id)
    user = socket.assigns.current_user
    membership = Families.get_user_membership(user, family)

    if is_nil(membership) do
      {:ok,
       socket
       |> put_flash(:error, "You are not a member of this family")
       |> push_navigate(to: ~p"/app/families")}
    else
      is_parent = membership.family_group.is_parent_group
      group_form = to_form(%{"name" => "", "score_threshold" => "50"}, as: :group)
      families = Families.list_user_families(user)

      {:ok,
       assign(socket,
         family: family,
         membership: membership,
         is_parent: is_parent,
         group_form: group_form,
         edit_group_form: nil,
         show_group_modal: false,
         show_edit_group_modal: false,
         editing_group: nil,
         has_multiple_families: length(families) > 1
       )}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="max-w-6xl mx-auto">
      <div class="mb-8">
        <%= if @has_multiple_families do %>
          <.link
            navigate={~p"/app/families"}
            class="text-base-content/60 hover:text-base-content text-sm mb-2 flex items-center gap-1"
          >
            <.icon name="hero-arrow-left" class="size-4" /> Back to families
          </.link>
        <% end %>
        <h1 class="text-3xl font-bold">{@family.name}</h1>
      </div>

      <div class="card bg-base-200 shadow-xl">
        <div class="card-body">
          <div class="flex items-center justify-between mb-4">
            <h2 class="card-title">Groups</h2>
            <%= if @is_parent do %>
              <button phx-click="show_group_modal" class="btn btn-sm btn-primary">
                <.icon name="hero-plus" class="size-4" /> Add Group
              </button>
            <% end %>
          </div>

          <div class="space-y-3">
            <div
              :for={group <- @family.groups}
              class={[
                "p-4 rounded-box border",
                if(group.is_parent_group,
                  do: "bg-primary/10 border-primary/30",
                  else: "bg-base-300 border-base-content/10"
                )
              ]}
            >
              <div class="flex items-center justify-between">
                <div>
                  <h3 class="font-semibold flex items-center gap-2">
                    {group.name}
                    <%= if group.is_parent_group do %>
                      <span class="badge badge-primary badge-sm">Primary</span>
                    <% end %>
                  </h3>
                  <p class="text-base-content/60 text-sm mt-1">
                    {length(group.memberships)} member(s)
                    <%= if @is_parent and not group.is_parent_group do %>
                      · {group.score_threshold}% threshold
                    <% end %>
                  </p>
                </div>
                <%= if @is_parent do %>
                  <div class="flex items-center gap-1">
                    <%= unless group.is_parent_group do %>
                      <button
                        phx-click="edit_group"
                        phx-value-id={group.id}
                        class="btn btn-ghost btn-sm btn-circle"
                        title="Edit group"
                      >
                        <.icon name="hero-pencil" class="size-4" />
                      </button>
                    <% end %>
                    <button
                      phx-click="copy_invite_link"
                      phx-value-token={group.invite_token}
                      class="btn btn-ghost btn-sm btn-circle"
                      title="Copy invite link"
                    >
                      <.icon name="hero-link" class="size-5" />
                    </button>
                  </div>
                <% end %>
              </div>

              <%= if @is_parent and length(group.memberships) > 0 do %>
                <div class="mt-3 pt-3 border-t border-base-content/10">
                  <div class="flex flex-wrap gap-2">
                    <span :for={m <- group.memberships} class="badge badge-neutral gap-1 pr-1">
                      {m.user.name || m.user.email}
                      <%= if m.user_id != @current_user.id do %>
                        <button
                          phx-click="kick_member"
                          phx-value-id={m.id}
                          data-confirm={"Remove #{m.user.name || m.user.email} from #{group.name}?"}
                          class="btn btn-ghost btn-xs btn-circle"
                          title="Remove member"
                        >
                          <.icon name="hero-x-mark" class="size-3" />
                        </button>
                      <% end %>
                    </span>
                  </div>
                </div>
              <% end %>
            </div>
          </div>
        </div>
      </div>

      <div class="card bg-error/10 border border-error/30 mt-8">
        <div class="card-body">
          <h2 class="card-title text-error">Danger Zone</h2>
          <div class="space-y-4">
            <div class="flex items-center justify-between">
              <div>
                <p>Leave this family</p>
                <p class="text-base-content/60 text-sm">
                  You will no longer have access to this family's names and ratings.
                </p>
              </div>
              <button
                phx-click="leave_family"
                data-confirm="Are you sure you want to leave this family?"
                class="btn btn-outline btn-error"
              >
                Leave Family
              </button>
            </div>

            <%= if @is_parent do %>
              <div class="border-t border-error/30 pt-4">
                <div class="flex items-center justify-between">
                  <div>
                    <p>Delete this family</p>
                    <p class="text-base-content/60 text-sm">
                      You can only delete if you're the sole remaining member.
                    </p>
                  </div>
                  <button
                    phx-click="delete_family"
                    data-confirm="Are you sure you want to delete this family? This cannot be undone."
                    class="btn btn-error"
                  >
                    Delete Family
                  </button>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </div>
    </div>

    <.group_modal
      :if={@show_group_modal}
      id="create-group-modal"
      title="Add New Group"
      form={@group_form}
      on_submit="create_group"
      on_cancel="hide_group_modal"
    />

    <.group_modal
      :if={@show_edit_group_modal and @edit_group_form}
      id="edit-group-modal"
      title="Edit Group"
      form={@edit_group_form}
      on_submit="update_group"
      on_cancel="hide_edit_group_modal"
      show_delete={true}
    />
    """
  end

  @impl true
  def handle_event("show_group_modal", _params, socket) do
    {:noreply, assign(socket, show_group_modal: true)}
  end

  def handle_event("hide_group_modal", _params, socket) do
    {:noreply, assign(socket, show_group_modal: false)}
  end

  def handle_event("create_group", %{"group" => group_params}, socket) do
    if socket.assigns.is_parent do
      case Families.create_group(socket.assigns.family, group_params) do
        {:ok, _group} ->
          {:noreply,
           socket
           |> refetch_family()
           |> assign(show_group_modal: false)
           |> put_flash(:info, "Group created successfully!")}

        {:error, %Ecto.Changeset{} = changeset} ->
          {:noreply, assign(socket, group_form: to_form(changeset, as: :group))}
      end
    else
      {:noreply, put_flash(socket, :error, "Only parents can create groups")}
    end
  end

  def handle_event("edit_group", %{"id" => group_id}, socket) do
    group = Families.get_group!(group_id)

    if can_manage_group?(socket, group) do
      form =
        to_form(
          %{"name" => group.name, "score_threshold" => to_string(group.score_threshold)},
          as: :group
        )

      {:noreply,
       assign(socket, editing_group: group, edit_group_form: form, show_edit_group_modal: true)}
    else
      {:noreply, put_flash(socket, :error, "Unauthorized")}
    end
  end

  def handle_event("hide_edit_group_modal", _params, socket) do
    {:noreply, assign(socket, show_edit_group_modal: false, editing_group: nil)}
  end

  def handle_event("update_group", %{"group" => group_params}, socket) do
    if socket.assigns.is_parent and socket.assigns.editing_group do
      case Families.update_group(socket.assigns.editing_group, group_params) do
        {:ok, _group} ->
          {:noreply,
           socket
           |> refetch_family()
           |> assign(show_edit_group_modal: false, editing_group: nil)
           |> put_flash(:info, "Group updated successfully!")}

        {:error, %Ecto.Changeset{} = changeset} ->
          {:noreply, assign(socket, edit_group_form: to_form(changeset, as: :group))}
      end
    else
      {:noreply, put_flash(socket, :error, "Unauthorized")}
    end
  end

  def handle_event("delete_group", _params, socket) do
    if socket.assigns.is_parent and socket.assigns.editing_group do
      case Families.delete_group(socket.assigns.editing_group) do
        {:ok, _} ->
          {:noreply,
           socket
           |> refetch_family()
           |> assign(show_edit_group_modal: false, editing_group: nil)
           |> put_flash(:info, "Group deleted successfully!")}

        {:error, :cannot_delete_parent_group} ->
          {:noreply, put_flash(socket, :error, "Cannot delete the parent group")}
      end
    else
      {:noreply, put_flash(socket, :error, "Unauthorized")}
    end
  end

  def handle_event("kick_member", %{"id" => membership_id}, socket) do
    with membership when not is_nil(membership) <- Families.get_membership(membership_id),
         true <- can_kick_member?(socket, membership) do
      case Families.remove_member(membership) do
        {:ok, _} ->
          {:noreply,
           socket
           |> refetch_family()
           |> put_flash(:info, "Member removed successfully!")}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, "Failed to remove member")}
      end
    else
      _ -> {:noreply, put_flash(socket, :error, "Unauthorized")}
    end
  end

  def handle_event("copy_invite_link", %{"token" => token}, socket) do
    url = url(~p"/join/#{token}")

    {:noreply,
     socket
     |> push_event("copy_to_clipboard", %{text: url})
     |> put_flash(:info, "Copied to clipboard!")}
  end

  def handle_event("leave_family", _params, socket) do
    user = socket.assigns.current_user
    family = socket.assigns.family

    case Families.leave_family(user, family) do
      :ok ->
        {:noreply,
         socket
         |> put_flash(:info, "You have left the family")
         |> push_navigate(to: ~p"/app/families")}

      {:error, :last_member} ->
        {:noreply,
         put_flash(
           socket,
           :error,
           "You are the only member. Delete the family instead."
         )}

      {:error, :last_parent} ->
        {:noreply,
         put_flash(
           socket,
           :error,
           "You are the last parent. Add another parent or delete the family."
         )}
    end
  end

  def handle_event("delete_family", _params, socket) do
    user = socket.assigns.current_user
    family = socket.assigns.family

    case Families.delete_family(user, family) do
      {:ok, _} ->
        {:noreply,
         socket
         |> put_flash(:info, "Family deleted successfully")
         |> push_navigate(to: ~p"/app/families")}

      {:error, :not_a_parent} ->
        {:noreply, put_flash(socket, :error, "Only parents can delete the family")}

      {:error, :has_other_members} ->
        {:noreply, put_flash(socket, :error, "Cannot delete family with other members")}
    end
  end

  defp refetch_family(socket) do
    assign(socket, :family, Families.get_family_with_groups!(socket.assigns.family.id))
  end

  defp can_manage_group?(socket, group) do
    socket.assigns.is_parent and group.family_id == socket.assigns.family.id
  end

  defp can_kick_member?(socket, membership) do
    socket.assigns.is_parent and
      membership.family_group.family.id == socket.assigns.family.id and
      membership.user_id != socket.assigns.current_user.id
  end
end
