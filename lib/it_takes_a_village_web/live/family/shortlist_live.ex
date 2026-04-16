defmodule ItTakesAVillageWeb.Family.ShortlistLive do
  use ItTakesAVillageWeb, :live_view

  alias ItTakesAVillage.Families
  alias ItTakesAVillage.Families.Finetuning
  alias ItTakesAVillageWeb.Utils

  @default_threshold_pct 70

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
    family =
      membership.family_group.family
      |> then(&Families.get_family_with_groups!(&1.id))

    # Subscribe to family updates for real-time shortlist updates
    if connected?(socket) do
      Families.subscribe_to_family(family)
      Finetuning.subscribe(family.id)
    end

    selected_group_ids = MapSet.new(Enum.map(family.groups, & &1.id))

    socket
    |> assign(:family, family)
    |> assign(:membership, membership)
    |> assign(:page_title, "Shortlist")
    |> assign(:threshold_pct, @default_threshold_pct)
    |> assign(:gender_param, "")
    |> assign(:gender, nil)
    |> assign(:q, "")
    |> assign(:sort_param, "avg_desc")
    |> assign(:sort, :avg_desc)
    |> assign(:selected_group_ids, selected_group_ids)
    |> assign(:include_incomplete_parent_ratings?, false)
    |> assign(:filters_open?, false)
    |> assign(:selected_name, nil)
    |> assign(:name_ratings, nil)
    |> assign(:is_parent?, membership.family_group.is_parent_group)
    |> assign(:finetune_pool_ids, Finetuning.pool_name_id_set(family.id))
    |> assign(:confirm_remove_finetune, nil)
    |> maybe_assign_back_button()
    |> assign_filters_form()
    |> load_shortlist()
  end

  defp maybe_assign_back_button(%{assigns: %{has_multiple_families?: true}} = socket) do
    assign(socket, back_button: {"family picker", ~p"/app/family/shortlist"})
  end

  defp maybe_assign_back_button(socket), do: socket

  @impl true
  def handle_event("filters", %{"filters" => params}, socket) do
    socket =
      socket
      |> apply_filters(params)
      |> assign_filters_form()
      |> load_shortlist()

    {:noreply, socket}
  end

  def handle_event("select_all_groups", _params, socket) do
    selected_group_ids = MapSet.new(Enum.map(socket.assigns.family.groups, & &1.id))

    {:noreply,
     socket
     |> assign(:selected_group_ids, selected_group_ids)
     |> assign_filters_form()
     |> load_shortlist()}
  end

  def handle_event("clear_groups", _params, socket) do
    {:noreply,
     socket
     |> assign(:selected_group_ids, MapSet.new())
     |> assign_filters_form()
     |> load_shortlist()}
  end

  def handle_event("toggle_filters", _params, socket) do
    {:noreply, assign(socket, :filters_open?, not socket.assigns.filters_open?)}
  end

  def handle_event("select_filter", %{"key" => key, "value" => value}, socket) do
    params = %{key => value}

    socket =
      socket
      |> apply_filters(params)
      |> assign_filters_form()
      |> load_shortlist()

    {:noreply, socket}
  end

  def handle_event("show_name_details", %{"name-id" => name_id, "name" => name}, socket) do
    group_ids = MapSet.to_list(socket.assigns.selected_group_ids)

    # Start async task to load ratings
    {:noreply,
     socket
     |> assign(:selected_name, %{id: name_id, name: name})
     |> assign(:name_ratings, nil)
     |> start_async(:load_name_ratings, fn ->
       Families.get_name_ratings_by_groups(name_id, group_ids)
     end)}
  end

  def handle_event("toggle_finetune", %{"name-id" => name_id}, socket) do
    %{family: family, membership: membership, finetune_pool_ids: pool_ids} = socket.assigns

    if MapSet.member?(pool_ids, name_id) do
      if Finetuning.name_has_comparisons?(family.id, name_id) do
        {:noreply, assign(socket, :confirm_remove_finetune, name_id)}
      else
        Finetuning.remove_from_pool(family.id, name_id)
        {:noreply, assign(socket, :finetune_pool_ids, MapSet.delete(pool_ids, name_id))}
      end
    else
      Finetuning.add_to_pool(family.id, name_id, membership.id)
      {:noreply, assign(socket, :finetune_pool_ids, MapSet.put(pool_ids, name_id))}
    end
  end

  def handle_event("confirm_remove_finetune", _params, socket) do
    name_id = socket.assigns.confirm_remove_finetune
    pool_ids = socket.assigns.finetune_pool_ids

    Finetuning.remove_from_pool(socket.assigns.family.id, name_id)

    {:noreply,
     socket
     |> assign(:finetune_pool_ids, MapSet.delete(pool_ids, name_id))
     |> assign(:confirm_remove_finetune, nil)}
  end

  def handle_event("cancel_remove_finetune", _params, socket) do
    {:noreply, assign(socket, :confirm_remove_finetune, nil)}
  end

  def handle_event("close_name_modal", _params, socket) do
    {:noreply, assign(socket, selected_name: nil, name_ratings: nil)}
  end

  # Handle async task result
  @impl true
  def handle_async(:load_name_ratings, {:ok, ratings}, socket) do
    {:noreply, assign(socket, :name_ratings, ratings)}
  end

  def handle_async(:load_name_ratings, {:exit, _reason}, socket) do
    {:noreply, assign(socket, :name_ratings, [])}
  end

  # Handle PubSub broadcast when any member rates a name
  @impl true
  def handle_info({:rating_updated, _name_id}, socket) do
    {:noreply, load_shortlist(socket)}
  end

  # Handle PubSub broadcast when fine-tuning pool changes
  def handle_info({:finetune_pool_changed, name_id, action}, socket) do
    pool_ids = socket.assigns.finetune_pool_ids

    new_pool_ids =
      case action do
        :added -> MapSet.put(pool_ids, name_id)
        :removed -> MapSet.delete(pool_ids, name_id)
      end

    in_pool = action == :added

    {:noreply,
     socket
     |> assign(:finetune_pool_ids, new_pool_ids)
     |> push_event("toggle-finetune-star", %{name_id: name_id, in_pool: in_pool})}
  end

  def handle_info(:finetune_comparison_recorded, socket) do
    # Shortlist doesn't need to react to comparison changes
    {:noreply, socket}
  end

  @impl true
  def terminate(_reason, socket) do
    if socket.assigns[:family] do
      Phoenix.PubSub.unsubscribe(ItTakesAVillage.PubSub, "family:#{socket.assigns.family.id}")
    end
  end

  defp apply_filters(socket, params) do
    threshold_pct =
      params
      |> Map.get("threshold_pct", socket.assigns.threshold_pct)
      |> to_int(socket.assigns.threshold_pct)

    q = params |> Map.get("q", socket.assigns.q) |> to_string()

    gender_param =
      params
      |> Map.get("gender", socket.assigns.gender_param)
      |> to_string()
      |> normalize_gender_param()

    sort_param = params |> Map.get("sort", socket.assigns.sort_param) |> to_string()

    include_incomplete? =
      case Map.fetch(params, "include_incomplete") do
        {:ok, val} -> val == "true"
        :error -> socket.assigns.include_incomplete_parent_ratings?
      end

    socket
    |> assign(:threshold_pct, threshold_pct)
    |> assign(:q, q)
    |> assign(:gender_param, gender_param)
    |> assign(:gender, parse_gender(gender_param))
    |> assign(:sort_param, sort_param)
    |> assign(:sort, parse_sort(sort_param))
    |> assign(:selected_group_ids, parse_selected_group_ids(socket, params))
    |> assign(:include_incomplete_parent_ratings?, include_incomplete?)
  end

  defp parse_selected_group_ids(socket, params) do
    case {Map.get(params, "group_ids_present"), Map.fetch(params, "group_ids")} do
      {"1", :error} ->
        MapSet.new()

      {_, {:ok, ids}} when is_list(ids) ->
        MapSet.new(Enum.map(ids, &to_string/1))

      {_, {:ok, id}} ->
        MapSet.new([to_string(id)])

      _ ->
        socket.assigns.selected_group_ids
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.page max_width={:six_xl}>
      <div id="shortlist-page" class="space-y-8">
        <.page_header
          title="Shortlist"
          subtitle={"Approved names for #{@family.name}, based on selected groups."}
        >
          <:actions>
            <div class="flex items-center gap-3">
              <.link
                navigate={~p"/app/families/#{@family.id}/finetune"}
                class="btn btn-ghost btn-sm"
              >
                <.icon name="hero-scale" class="size-4" /> Fine-tune
              </.link>
              <div class="text-xs opacity-60">{@rows_count} name(s)</div>
            </div>
          </:actions>
        </.page_header>

        <.filters_panel
          form={@filters_form}
          family={@family}
          selected_group_ids={@selected_group_ids}
          threshold_pct={@threshold_pct}
          include_incomplete_parent_ratings?={@include_incomplete_parent_ratings?}
          filters_open?={@filters_open?}
        />

        <.shortlist_panel
          rows={@streams.shortlist}
          rows_count={@rows_count}
          sort={@sort}
          is_parent?={@is_parent?}
          finetune_pool_ids={@finetune_pool_ids}
        />
      </div>
    </.page>

    <.name_ratings_modal
      :if={@selected_name}
      name={@selected_name.name}
      ratings={@name_ratings}
    />

    <.confirm_modal
      :if={@confirm_remove_finetune}
      title="Remove from fine-tuning"
      message="Remove this name from fine-tuning? It will be hidden from rankings but its history is saved if you re-add it."
      on_confirm="confirm_remove_finetune"
      on_cancel="cancel_remove_finetune"
      confirm_variant="error"
      confirm_text="Remove"
    />
    """
  end

  attr :form, :any, required: true
  attr :family, :any, required: true
  attr :selected_group_ids, :any, required: true
  attr :threshold_pct, :integer, required: true
  attr :include_incomplete_parent_ratings?, :boolean, required: true
  attr :filters_open?, :boolean, required: true

  defp filters_panel(assigns) do
    ~H"""
    <.card class="border border-base-300">
      <div class="md:hidden">
        <button
          id="shortlist-filters-toggle"
          type="button"
          phx-click="toggle_filters"
          aria-controls="shortlist-filters-panel"
          aria-expanded={to_string(@filters_open?)}
          class={[
            "w-full cursor-pointer select-none",
            "flex items-center justify-between gap-3",
            "rounded-xl px-3 py-3 border border-base-300 bg-base-200/50",
            "hover:bg-base-200 transition-colors"
          ]}
        >
          <span class="flex items-center gap-2 font-medium">
            <.icon name="hero-funnel" class="size-4 opacity-70" /> Filters
          </span>
          <.icon
            name="hero-chevron-down"
            class={
              "size-4 opacity-70 transition-transform" <>
                if(@filters_open?, do: " rotate-180", else: "")
            }
          />
        </button>
      </div>

      <div
        id="shortlist-filters-panel"
        class={[
          "pt-4 md:pt-0",
          not @filters_open? && "hidden md:block"
        ]}
      >
        <.form
          for={@form}
          id="shortlist-filters"
          phx-change="filters"
          class="grid grid-cols-1 md:grid-cols-12 gap-4 items-end"
        >
          <div class="md:col-span-5" x-data>
            <div class="flex items-center gap-2">
              <label for="shortlist-threshold" class="text-sm font-medium">
                Approval threshold:
              </label>
              <div class="text-sm opacity-60 tabular-nums">
                <span x-ref="display">{@threshold_pct}</span>%
              </div>
            </div>
            <input
              id="shortlist-threshold"
              type="range"
              min="0"
              max="100"
              value={@threshold_pct}
              @input="$refs.display.textContent = $event.target.value"
              name={@form[:threshold_pct].name}
              phx-debounce="250"
              class="range range-secondary mt-2 w-full"
            />
            <div class="flex justify-between text-[11px] opacity-60 mt-1">
              <span>0%</span>
              <span>100%</span>
            </div>
          </div>

          <div class="md:col-span-3 min-w-0">
            <.multi_select_dropdown
              id="shortlist-groups-filter"
              label="Groups"
              options={@family.groups}
              selected={@selected_group_ids}
              option_label={& &1.name}
              option_value={& &1.id}
              field_name="filters[group_ids][]"
              marker_field="filters[group_ids_present]"
              on_select_all="select_all_groups"
              on_clear="clear_groups"
            />
          </div>

          <div class="md:col-span-2">
            <.select_dropdown
              id="shortlist-gender-filter"
              label="Gender"
              value={@form[:gender].value}
              options={gender_options()}
              on_change="select_filter"
              value_key="gender"
              auto_close
            />
          </div>

          <div class="md:col-span-2">
            <.select_dropdown
              id="shortlist-sort-filter"
              label="Sort"
              value={@form[:sort].value}
              options={sort_options()}
              on_change="select_filter"
              value_key="sort"
              auto_close
            />
          </div>

          <div class="md:col-span-8">
            <.input
              field={@form[:q]}
              type="search"
              label="Search"
              placeholder="e.g. Ava"
              phx-debounce="250"
              class="input input-bordered w-full"
            />
          </div>

          <div class="md:col-span-4 min-w-0">
            <div class="fieldset mb-2">
              <span class="label mb-1 hidden md:block md:invisible">&#8203;</span>
              <label class="h-12 flex items-center gap-2 cursor-pointer select-none">
                <input
                  type="checkbox"
                  name="filters[include_incomplete]"
                  value="true"
                  checked={@include_incomplete_parent_ratings?}
                  class="checkbox checkbox-sm"
                />
                <span class="text-sm">Include names not rated by all parents</span>
              </label>
            </div>
          </div>
        </.form>
      </div>
    </.card>
    """
  end

  attr :rows, :any, required: true
  attr :rows_count, :integer, required: true
  attr :sort, :atom, required: true
  attr :is_parent?, :boolean, required: true
  attr :finetune_pool_ids, :any, required: true

  defp shortlist_panel(assigns) do
    ~H"""
    <.card class="border border-base-300" body_class="p-4">
      <.empty_state
        :if={@rows_count == 0}
        icon="hero-list-bullet"
        title="No names meet this threshold"
        subtitle="Try lowering the threshold or clearing filters."
      />
      <div id="shortlist" phx-update="stream" class="divide-y divide-base-300">
        <div :for={{dom_id, row} <- @rows} id={dom_id}>
          <.shortlist_row
            row={row}
            sort={@sort}
            is_parent?={@is_parent?}
            in_finetune_pool?={MapSet.member?(@finetune_pool_ids, row.name.id)}
          />
        </div>
      </div>
    </.card>
    """
  end

  attr :row, :any, required: true
  attr :sort, :atom, required: true
  attr :is_parent?, :boolean, required: true
  attr :in_finetune_pool?, :boolean, required: true

  defp shortlist_row(assigns) do
    ~H"""
    <div class="flex items-center gap-2 my-2">
      <button
        type="button"
        phx-click="show_name_details"
        phx-value-name-id={@row.name.id}
        phx-value-name={@row.name.name}
        class="flex-1 min-w-0 text-left cursor-pointer hover:bg-base-300/60 active:bg-base-300 transition-colors rounded-lg p-4"
      >
        <div class="flex flex-col md:flex-row md:items-center md:justify-between gap-4">
          <div class="min-w-0">
            <div class="flex items-center gap-2">
              <div :if={@sort == :avg_desc} class="badge badge-neutral font-mono tabular-nums">
                {"#" <> to_string(@row.rank)}
              </div>
              <div class="text-lg font-semibold truncate">{@row.name.name}</div>
              <span class="badge badge-outline">{gender_label(@row.name.gender)}</span>
            </div>

            <div class="mt-1 flex flex-wrap items-center gap-2 text-sm">
              <span class="badge badge-secondary font-mono tabular-nums">
                {Utils.format_score(@row.avg_score)}/10
              </span>
              <span class="text-base-content/60">
                {@row.ratings_count} rating(s)
              </span>
              <span :if={not is_nil(@row.viewer_score)} class="text-base-content/60">
                · You:
                <span class="font-mono tabular-nums">
                  {Utils.format_score(@row.viewer_score)}/10
                </span>
              </span>
            </div>
          </div>

          <div class="flex-none w-full md:w-56">
            <progress
              class="progress progress-secondary w-full"
              value={@row.avg_score}
              max="10"
            />
            <div class="mt-2 text-xs opacity-60 flex items-center justify-between">
              <span>0</span>
              <span>10</span>
            </div>
          </div>
        </div>
      </button>

      <div
        :if={@is_parent?}
        id={"finetune-star-#{@row.name.id}"}
        phx-update="ignore"
        x-data={"{ inPool: #{@in_finetune_pool?} }"}
      >
        <button
          type="button"
          phx-click="toggle_finetune"
          phx-value-name-id={@row.name.id}
          x-on:click="inPool = !inPool"
          class="btn btn-circle btn-sm btn-ghost flex-none"
          x-bind:class="inPool ? 'text-warning' : 'text-base-content/30'"
          x-bind:title="inPool ? 'Remove from fine-tuning' : 'Add to fine-tuning'"
        >
          <span x-show="inPool"><.icon name="hero-star-solid" class="size-5" /></span>
          <span x-show="!inPool" x-cloak><.icon name="hero-star" class="size-5" /></span>
        </button>
      </div>
    </div>
    """
  end

  attr :name, :string, required: true
  attr :ratings, :list, default: nil

  defp name_ratings_modal(assigns) do
    ~H"""
    <.modal id="name-ratings-modal" title={@name} on_cancel="close_name_modal">
      <%= if is_nil(@ratings) do %>
        <div class="flex justify-center py-8">
          <span class="loading loading-spinner loading-md"></span>
        </div>
      <% else %>
        <div :if={@ratings == []} class="text-center py-4 text-base-content/60">
          No ratings from the selected groups.
        </div>
        <div :if={@ratings != []} class="space-y-3">
          <div
            :for={rating <- @ratings}
            class="flex items-center gap-3 p-2 rounded-lg hover:bg-base-200/50"
          >
            <div class="avatar">
              <div class="size-10 rounded-full bg-base-300">
                <%= if rating.avatar_url do %>
                  <img src={rating.avatar_url} alt="" />
                <% else %>
                  <div class="flex items-center justify-center h-full text-base-content/50">
                    <.icon name="hero-user" class="size-5" />
                  </div>
                <% end %>
              </div>
            </div>
            <div class="flex-1 min-w-0">
              <div class="font-medium truncate">
                {rating.user_name || rating.user_email}
              </div>
              <div class="text-xs text-base-content/60">
                {rating.group_name}
              </div>
            </div>
            <div class="badge badge-secondary font-mono tabular-nums">
              {Utils.format_score(rating.score)}/10
            </div>
          </div>
        </div>
      <% end %>
      <:actions>
        <.button type="button" phx-click="close_name_modal" variant="ghost">
          Close
        </.button>
      </:actions>
    </.modal>
    """
  end

  defp load_shortlist(socket) do
    selected_group_ids = socket.assigns.selected_group_ids
    membership = socket.assigns.membership

    # For subgroups with a threshold, filter to names visible in the rating screen
    parent_threshold_pct =
      if membership.family_group.is_parent_group do
        nil
      else
        membership.family_group.score_threshold
      end

    rows =
      if MapSet.size(selected_group_ids) == 0 do
        []
      else
        Families.list_shortlist_names(membership, socket.assigns.family,
          threshold_pct: socket.assigns.threshold_pct,
          parent_threshold_pct: parent_threshold_pct,
          group_ids: MapSet.to_list(selected_group_ids),
          gender: socket.assigns.gender,
          q: socket.assigns.q,
          sort: socket.assigns.sort,
          include_incomplete_parent_ratings?: socket.assigns.include_incomplete_parent_ratings?
        )
      end

    socket
    |> assign(:rows_count, length(rows))
    |> stream(:shortlist, rows, reset: true)
  end

  defp assign_filters_form(socket) do
    form =
      to_form(
        %{
          "threshold_pct" => to_string(socket.assigns.threshold_pct),
          "gender" => socket.assigns.gender_param,
          "q" => socket.assigns.q,
          "sort" => socket.assigns.sort_param,
          "group_ids" => MapSet.to_list(socket.assigns.selected_group_ids),
          "include_incomplete" => to_string(socket.assigns.include_incomplete_parent_ratings?)
        },
        as: :filters
      )

    assign(socket, :filters_form, form)
  end

  defp gender_options do
    [
      {"All", ""},
      {"Boys", "male"},
      {"Girls", "female"}
    ]
  end

  defp sort_options do
    [
      {"Avg", "avg_desc"},
      {"Your score", "viewer_score_desc"},
      {"Name (A–Z)", "name_asc"}
    ]
  end

  # Boys includes Neutral; Girls includes Neutral; Neutral is not a standalone filter.
  defp parse_gender("male"), do: [:male, :neutral]
  defp parse_gender("female"), do: [:female, :neutral]
  defp parse_gender("neutral"), do: nil
  defp parse_gender(_), do: nil

  defp normalize_gender_param("neutral"), do: ""
  defp normalize_gender_param(val), do: val

  defp parse_sort("name_asc"), do: :name_asc
  defp parse_sort("viewer_score_desc"), do: :viewer_score_desc
  defp parse_sort("avg_desc"), do: :avg_desc
  defp parse_sort(_), do: :avg_desc

  defp gender_label(:male), do: "Boy"
  defp gender_label(:female), do: "Girl"
  defp gender_label(:neutral), do: "Neutral"
  defp gender_label(_), do: "Unknown"

  defp to_int(nil, default), do: default

  defp to_int(val, default) when is_binary(val) do
    case Integer.parse(val) do
      {i, _} -> i
      :error -> default
    end
  end

  defp to_int(val, _default) when is_integer(val), do: val
  defp to_int(_val, default), do: default
end
