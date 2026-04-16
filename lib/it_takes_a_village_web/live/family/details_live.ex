defmodule ItTakesAVillageWeb.Family.DetailsLive do
  use ItTakesAVillageWeb, :live_view

  alias ItTakesAVillage.Families

  attr :id, :string, required: true
  attr :title, :string, required: true
  attr :form, :any, required: true
  attr :on_submit, :string, required: true
  attr :on_cancel, :string, required: true
  attr :show_delete, :boolean, default: false
  attr :purge_count, :integer, default: nil

  defp group_modal(assigns) do
    ~H"""
    <.modal
      id={@id}
      title={@title}
      on_cancel={@on_cancel}
      actions_class={@show_delete && "justify-between"}
    >
      <.form
        for={@form}
        id={@id}
        phx-submit={@on_submit}
        phx-change={@show_delete && "validate_group"}
        class="space-y-4"
      >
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
        <%= if @show_delete do %>
          <div class="pt-2">
            <.input
              field={@form[:purge_below_threshold]}
              type="checkbox"
              label="Remove existing ratings below threshold"
            />
            <p
              :if={
                @purge_count != nil &&
                  Phoenix.HTML.Form.input_value(@form, :purge_below_threshold) == "true"
              }
              class="text-sm mt-1 ml-6"
            >
              <%= if @purge_count > 0 do %>
                <span class="text-warning font-medium">
                  {ngettext("1 rating", "%{count} ratings", @purge_count)} will be removed.
                </span>
              <% else %>
                <span class="text-base-content/60">No ratings will be affected.</span>
              <% end %>
            </p>
          </div>
        <% end %>
      </.form>

      <:actions>
        <%= if @show_delete do %>
          <.button
            type="button"
            phx-click="show_confirm"
            phx-value-action="delete_group"
            variant="error_outline"
          >
            Delete Group
          </.button>
        <% end %>
        <div class="flex gap-2">
          <.button type="button" phx-click={@on_cancel} variant="ghost">
            Cancel
          </.button>
          <.button type="submit" form={@id} variant="primary">
            {if @show_delete, do: "Save", else: "Create"}
          </.button>
        </div>
      </:actions>
    </.modal>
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
       |> push_navigate(to: ~p"/app/family")}
    else
      is_parent = membership.family_group.is_parent_group
      group_form = to_form(%{"name" => "", "score_threshold" => "50"}, as: :group)
      has_multiple_families = socket.assigns.has_multiple_families?
      back_button = if has_multiple_families, do: {"families", ~p"/app/family"}, else: nil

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
         purge_count: nil,
         has_multiple_families: has_multiple_families,
         back_button: back_button,
         confirm_modal: nil,
         confirm_context: %{}
       )}
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.page max_width={:six_xl}>
      <div class="mb-8">
        <.page_header title={@family.name} />
      </div>

      <.card>
        <div class="flex items-center justify-between mb-4">
          <h2 class="card-title">Groups</h2>
          <%= if @is_parent do %>
            <.button phx-click="show_group_modal" variant="primary" size="sm">
              <.icon name="hero-plus" class="size-4" /> Add Group
            </.button>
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
                    <.button
                      icon_only
                      phx-click="edit_group"
                      phx-value-id={group.id}
                      variant="ghost"
                      size="sm"
                      title="Edit group"
                    >
                      <.icon name="hero-pencil" class="size-4" />
                    </.button>
                  <% end %>
                  <.button
                    icon_only
                    phx-click="copy_invite_link"
                    phx-value-token={group.invite_token}
                    variant="ghost"
                    size="sm"
                    title="Copy invite link"
                  >
                    <.icon name="hero-link" class="size-5" />
                  </.button>
                </div>
              <% end %>
            </div>

            <%= if @is_parent and length(group.memberships) > 0 do %>
              <div class="mt-3 pt-3 border-t border-base-content/10">
                <div class="flex flex-wrap gap-2">
                  <%= for m <- group.memberships do %>
                    <%= if m.user_id != @current_user.id do %>
                      <.dropdown id={"member-#{m.id}-menu"} position={:bottom_end}>
                        <:trigger>
                          <div class="badge badge-neutral gap-1 cursor-pointer hover:bg-neutral-focus pr-1">
                            {m.user.name || m.user.email}
                            <.icon name="hero-chevron-down" class="size-3" />
                          </div>
                        </:trigger>
                        <:menu_content>
                          <li class="menu-title">Move to group</li>
                          <%= for g <- @family.groups, g.id != group.id do %>
                            <li>
                              <button
                                phx-click="move_member"
                                phx-value-membership-id={m.id}
                                phx-value-group-id={g.id}
                              >
                                {g.name}
                                <%= if g.is_parent_group do %>
                                  <span class="badge badge-primary badge-xs">Primary</span>
                                <% end %>
                              </button>
                            </li>
                          <% end %>
                          <li class="border-t border-base-300 mt-2 pt-2">
                            <button
                              phx-click="show_confirm"
                              phx-value-action="kick_member"
                              phx-value-id={m.id}
                              phx-value-name={m.user.name || m.user.email}
                              phx-value-group={group.name}
                              class="text-error"
                            >
                              <.icon name="hero-x-mark" class="size-4" /> Remove from family
                            </button>
                          </li>
                        </:menu_content>
                      </.dropdown>
                    <% else %>
                      <div class="badge badge-neutral gap-1">
                        {m.user.name || m.user.email}
                      </div>
                    <% end %>
                  <% end %>
                </div>
              </div>
            <% end %>
          </div>
        </div>
      </.card>

      <.gender_lock_card
        :if={@is_parent}
        baby_gender={@family.baby_gender}
      />

      <.card variant={:danger} class="mt-8">
        <h2 class="card-title text-error">Danger Zone</h2>
        <div class="space-y-4">
          <div class="flex items-center justify-between">
            <div>
              <p>Leave this family</p>
              <p class="text-base-content/60 text-sm">
                You will no longer have access to this family's names and ratings.
              </p>
            </div>
            <.button
              phx-click="show_confirm"
              phx-value-action="leave_family"
              variant="error_outline"
            >
              Leave Family
            </.button>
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
                <.button
                  phx-click="show_confirm"
                  phx-value-action="delete_family"
                  variant="error"
                >
                  Delete Family
                </.button>
              </div>
            </div>
          <% end %>
        </div>
      </.card>
    </.page>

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
      purge_count={@purge_count}
    />

    <.confirm_modal
      :if={@confirm_modal}
      title={confirm_title(@confirm_modal)}
      message={confirm_message(@confirm_modal, @confirm_context)}
      on_confirm="confirm_action"
      on_cancel="hide_confirm"
      confirm_variant="error"
      confirm_text={confirm_button_text(@confirm_modal)}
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

  def handle_event("show_confirm", %{"action" => action} = params, socket) do
    context = Map.delete(params, "action")
    {:noreply, assign(socket, confirm_modal: action, confirm_context: context)}
  end

  def handle_event("hide_confirm", _params, socket) do
    {:noreply, assign(socket, confirm_modal: nil, confirm_context: %{})}
  end

  def handle_event("confirm_action", _params, socket) do
    %{confirm_modal: action, confirm_context: ctx} = socket.assigns
    socket = execute_confirmed_action(socket, action, ctx)
    {:noreply, assign(socket, confirm_modal: nil, confirm_context: %{})}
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
       socket
       |> assign(editing_group: group, edit_group_form: form, show_edit_group_modal: true)
       |> assign_purge_count(group.score_threshold)}
    else
      {:noreply, put_flash(socket, :error, "Unauthorized")}
    end
  end

  def handle_event("hide_edit_group_modal", _params, socket) do
    {:noreply, assign(socket, show_edit_group_modal: false, editing_group: nil, purge_count: nil)}
  end

  def handle_event("validate_group", %{"group" => group_params}, socket) do
    threshold = parse_threshold(group_params["score_threshold"])
    form = to_form(group_params, as: :group)

    {:noreply,
     socket
     |> assign(edit_group_form: form)
     |> assign_purge_count(threshold)}
  end

  def handle_event("update_group", %{"group" => group_params}, socket) do
    if socket.assigns.is_parent and socket.assigns.editing_group do
      purge? = group_params["purge_below_threshold"] == "true"
      attrs = Map.delete(group_params, "purge_below_threshold")

      case Families.update_group(socket.assigns.editing_group, attrs,
             purge_below_threshold: purge?
           ) do
        {:ok, _group, purged_count} ->
          socket =
            socket
            |> refetch_family()
            |> assign(show_edit_group_modal: false, editing_group: nil)
            |> put_flash(:info, "Group updated successfully!")

          socket =
            if purged_count && purged_count > 0 do
              put_flash(socket, :info, "Removed #{purged_count} rating(s) below threshold.")
            else
              socket
            end

          {:noreply, socket}

        {:error, %Ecto.Changeset{} = changeset} ->
          {:noreply, assign(socket, edit_group_form: to_form(changeset, as: :group))}
      end
    else
      {:noreply, put_flash(socket, :error, "Unauthorized")}
    end
  end

  def handle_event(
        "move_member",
        %{"membership-id" => membership_id, "group-id" => group_id},
        socket
      ) do
    with target <- Families.get_membership(membership_id),
         true <- not is_nil(target),
         true <- target.family_id == socket.assigns.family.id do
      case Families.move_member(socket.assigns.membership, target, group_id) do
        {:ok, _} ->
          {:noreply,
           socket
           |> refetch_family()
           |> put_flash(:info, "Member moved successfully!")}

        {:error, :not_a_parent} ->
          {:noreply, put_flash(socket, :error, "Only parents can move members")}

        {:error, :last_parent} ->
          {:noreply,
           put_flash(socket, :error, "Cannot move the last parent out of the parent group")}

        {:error, _} ->
          {:noreply, put_flash(socket, :error, "Failed to move member")}
      end
    else
      _ -> {:noreply, put_flash(socket, :error, "Unauthorized")}
    end
  end

  def handle_event("set_baby_gender", %{"gender" => "clear"}, socket) do
    case Families.update_baby_gender(socket.assigns.family, nil) do
      {:ok, family} ->
        {:noreply,
         socket
         |> assign(:family, %{socket.assigns.family | baby_gender: family.baby_gender})
         |> put_flash(:info, "Gender filter cleared. All names are now visible.")}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Failed to clear gender")}
    end
  end

  def handle_event("copy_invite_link", %{"token" => token}, socket) do
    url = url(~p"/join/#{token}")

    {:noreply,
     socket
     |> push_event("copy_to_clipboard", %{text: url})
     |> put_flash(:info, "Copied to clipboard!")}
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

  defp execute_confirmed_action(socket, "set_gender", %{"gender" => gender_str}) do
    gender = String.to_existing_atom(gender_str)

    case Families.update_baby_gender(socket.assigns.family, gender) do
      {:ok, family} ->
        socket
        |> assign(:family, %{socket.assigns.family | baby_gender: family.baby_gender})
        |> put_flash(:info, "Baby's gender set to #{gender_display(gender)}!")

      {:error, _} ->
        put_flash(socket, :error, "Failed to update baby's gender")
    end
  end

  defp execute_confirmed_action(socket, "delete_group", _ctx) do
    if socket.assigns.is_parent and socket.assigns.editing_group do
      case Families.delete_group(socket.assigns.editing_group) do
        {:ok, _} ->
          socket
          |> refetch_family()
          |> assign(show_edit_group_modal: false, editing_group: nil)
          |> put_flash(:info, "Group deleted successfully!")

        {:error, :cannot_delete_parent_group} ->
          put_flash(socket, :error, "Cannot delete the parent group")
      end
    else
      put_flash(socket, :error, "Unauthorized")
    end
  end

  defp execute_confirmed_action(socket, "kick_member", %{"id" => membership_id}) do
    with membership when not is_nil(membership) <- Families.get_membership(membership_id),
         true <- can_kick_member?(socket, membership) do
      case Families.remove_member(membership) do
        {:ok, _} ->
          socket
          |> refetch_family()
          |> put_flash(:info, "Member removed successfully!")

        {:error, _} ->
          put_flash(socket, :error, "Failed to remove member")
      end
    else
      _ -> put_flash(socket, :error, "Unauthorized")
    end
  end

  defp execute_confirmed_action(socket, "leave_family", _ctx) do
    user = socket.assigns.current_user
    family = socket.assigns.family

    case Families.leave_family(user, family) do
      :ok ->
        socket
        |> put_flash(:info, "You have left the family")
        |> push_navigate(to: ~p"/app/family")

      {:error, :last_member} ->
        put_flash(socket, :error, "You are the only member. Delete the family instead.")

      {:error, :last_parent} ->
        put_flash(
          socket,
          :error,
          "You are the last parent. Add another parent or delete the family."
        )
    end
  end

  defp execute_confirmed_action(socket, "delete_family", _ctx) do
    user = socket.assigns.current_user
    family = socket.assigns.family

    case Families.delete_family(user, family) do
      {:ok, _} ->
        socket
        |> put_flash(:info, "Family deleted successfully")
        |> push_navigate(to: ~p"/app/family")

      {:error, :not_a_parent} ->
        put_flash(socket, :error, "Only parents can delete the family")

      {:error, :has_other_members} ->
        put_flash(socket, :error, "Cannot delete family with other members")
    end
  end

  attr :baby_gender, :atom, default: nil

  defp gender_lock_card(assigns) do
    ~H"""
    <.card class="mt-8">
      <h2 class="card-title">Baby's Gender</h2>
      <p class="text-base-content/60 text-sm mt-1 mb-4">
        <%= if @baby_gender do %>
          Only showing <strong>{gender_display(@baby_gender)}</strong> and neutral names.
        <% else %>
          Set the gender to hide irrelevant names from the rating pool and shortlist.
        <% end %>
      </p>

      <div class="flex gap-2">
        <button
          :for={{label, value} <- [{"Boy", "male"}, {"Girl", "female"}, {"Not set", "clear"}]}
          type="button"
          phx-click={
            if(value == "clear",
              do: "set_baby_gender",
              else: "show_confirm"
            )
          }
          phx-value-action={if(value != "clear", do: "set_gender")}
          phx-value-gender={value}
          class={[
            "btn btn-sm flex-1",
            cond do
              value == "male" and @baby_gender == :male -> "btn-primary"
              value == "female" and @baby_gender == :female -> "btn-primary"
              value == "clear" and is_nil(@baby_gender) -> "btn-ghost btn-active"
              true -> "btn-ghost border-base-content/20"
            end
          ]}
        >
          {label}
        </button>
      </div>
    </.card>
    """
  end

  defp gender_display(:male), do: "boy"
  defp gender_display(:female), do: "girl"
  defp gender_display(_), do: "all"

  defp confirm_title("set_gender"), do: "Set Baby's Gender"
  defp confirm_title("delete_group"), do: "Delete Group"
  defp confirm_title("kick_member"), do: "Remove Member"
  defp confirm_title("leave_family"), do: "Leave Family"
  defp confirm_title("delete_family"), do: "Delete Family"

  defp confirm_message("set_gender", %{"gender" => "male"}),
    do:
      "Set baby's gender to Boy? Girl-only names will be hidden from the rating pool and shortlist. Existing ratings are preserved and will reappear if you change this later."

  defp confirm_message("set_gender", %{"gender" => "female"}),
    do:
      "Set baby's gender to Girl? Boy-only names will be hidden from the rating pool and shortlist. Existing ratings are preserved and will reappear if you change this later."

  defp confirm_message("delete_group", _ctx),
    do: "Delete this group? All members will be removed."

  defp confirm_message("kick_member", %{"name" => name, "group" => group}),
    do: "Remove #{name} from #{group}?"

  defp confirm_message("leave_family", _ctx),
    do: "Are you sure you want to leave this family?"

  defp confirm_message("delete_family", _ctx),
    do: "Are you sure you want to delete this family? This cannot be undone."

  defp confirm_button_text("set_gender"), do: "Set Gender"
  defp confirm_button_text("delete_group"), do: "Delete"
  defp confirm_button_text("kick_member"), do: "Remove"
  defp confirm_button_text("leave_family"), do: "Leave"
  defp confirm_button_text("delete_family"), do: "Delete"

  defp assign_purge_count(socket, threshold) do
    count =
      if socket.assigns.editing_group do
        Families.count_ratings_below_threshold(socket.assigns.editing_group, threshold)
      else
        nil
      end

    assign(socket, :purge_count, count)
  end

  defp parse_threshold(value) when is_binary(value) do
    case Integer.parse(value) do
      {int, _} -> int
      :error -> 0
    end
  end

  defp parse_threshold(value) when is_integer(value), do: value
  defp parse_threshold(_), do: 0
end
