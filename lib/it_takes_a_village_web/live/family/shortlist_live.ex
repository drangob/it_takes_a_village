defmodule ItTakesAVillageWeb.Family.ShortlistLive do
  use ItTakesAVillageWeb, :live_view

  alias ItTakesAVillage.Families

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
    end

    {min_threshold_pct, threshold_pct} = default_thresholds(membership)
    selected_group_ids = MapSet.new(Enum.map(family.groups, & &1.id))

    socket
    |> assign(:family, family)
    |> assign(:membership, membership)
    |> assign(:page_title, "Shortlist")
    |> assign(:min_threshold_pct, min_threshold_pct)
    |> assign(:threshold_pct, threshold_pct)
    |> assign(:gender_param, "")
    |> assign(:gender, nil)
    |> assign(:q, "")
    |> assign(:sort_param, "avg_desc")
    |> assign(:sort, :avg_desc)
    |> assign(:selected_group_ids, selected_group_ids)
    |> assign(:include_incomplete_parent_ratings?, false)
    |> assign(:filters_open?, false)
    |> maybe_assign_back_button()
    |> assign_filters_form()
    |> load_shortlist()
  end

  defp default_thresholds(membership) do
    if membership.family_group.is_parent_group do
      {0, @default_threshold_pct}
    else
      min_threshold_pct =
        membership.family_group.score_threshold
        |> to_int(0)
        |> max(0)
        |> min(100)

      {min_threshold_pct, min_threshold_pct}
    end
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

  # Handle PubSub broadcast when any member rates a name
  @impl true
  def handle_info({:rating_updated, _name_id}, socket) do
    {:noreply, load_shortlist(socket)}
  end

  @impl true
  def terminate(_reason, socket) do
    if socket.assigns[:family] do
      Phoenix.PubSub.unsubscribe(ItTakesAVillage.PubSub, "family:#{socket.assigns.family.id}")
    end
  end

  defp apply_filters(socket, params) do
    min_threshold_pct = socket.assigns.min_threshold_pct

    threshold_pct =
      params
      |> Map.get("threshold_pct", socket.assigns.threshold_pct)
      |> to_int(socket.assigns.threshold_pct)
      |> max(min_threshold_pct)
      |> min(100)

    q = params |> Map.get("q", "") |> to_string()

    gender_param =
      params
      |> Map.get("gender", "")
      |> to_string()
      |> normalize_gender_param()

    sort_param = params |> Map.get("sort", "avg_desc") |> to_string()

    socket
    |> assign(:threshold_pct, threshold_pct)
    |> assign(:q, q)
    |> assign(:gender_param, gender_param)
    |> assign(:gender, parse_gender(gender_param))
    |> assign(:sort_param, sort_param)
    |> assign(:sort, parse_sort(sort_param))
    |> assign(:selected_group_ids, parse_selected_group_ids(socket, params))
    |> assign(
      :include_incomplete_parent_ratings?,
      Map.get(params, "include_incomplete") == "true"
    )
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
            <div class="text-xs opacity-60">{@rows_count} name(s)</div>
          </:actions>
        </.page_header>

        <.filters_panel
          form={@filters_form}
          family={@family}
          selected_group_ids={@selected_group_ids}
          threshold_pct={@threshold_pct}
          min_threshold_pct={@min_threshold_pct}
          include_incomplete_parent_ratings?={@include_incomplete_parent_ratings?}
          filters_open?={@filters_open?}
        />

        <.shortlist_panel
          rows={@streams.shortlist}
          rows_count={@rows_count}
          sort={@sort}
        />
      </div>
    </.page>
    """
  end

  attr :form, :any, required: true
  attr :family, :any, required: true
  attr :selected_group_ids, :any, required: true
  attr :threshold_pct, :integer, required: true
  attr :min_threshold_pct, :integer, required: true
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
          <div class="md:col-span-5">
            <div class="flex items-center gap-2">
              <label for="shortlist-threshold" class="text-sm font-medium">
                Approval threshold:
              </label>
              <div class="text-sm opacity-60 tabular-nums">{@threshold_pct}%</div>
            </div>
            <input
              id="shortlist-threshold"
              type="range"
              min={@min_threshold_pct}
              max="100"
              value={@threshold_pct}
              name={@form[:threshold_pct].name}
              phx-debounce="250"
              class="range range-secondary mt-2 w-full"
            />
            <div class="flex justify-between text-[11px] opacity-60 mt-1">
              <span>{@min_threshold_pct}%</span>
              <span>100%</span>
            </div>
          </div>

          <div class="md:col-span-3 min-w-0">
            <div class="fieldset mb-2">
              <span class="label mb-1">Groups</span>
              <div class="dropdown dropdown-bottom w-full min-w-0">
                <div
                  tabindex="0"
                  role="button"
                  class={[
                    "w-full min-w-0 input input-bordered flex items-center justify-between cursor-pointer",
                    "focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-secondary/40"
                  ]}
                >
                  <span class="truncate text-sm flex-1 min-w-0">
                    <%= if Enum.empty?(@selected_group_ids) do %>
                      No groups selected
                    <% else %>
                      {@family.groups
                      |> Enum.filter(&MapSet.member?(@selected_group_ids, &1.id))
                      |> Enum.map(& &1.name)
                      |> Enum.join(", ")}
                    <% end %>
                  </span>
                  <.icon name="hero-chevron-down" class="size-4 opacity-70 shrink-0" />
                </div>

                <div
                  tabindex="0"
                  class={[
                    "dropdown-content z-20 mt-2 p-3 w-full max-w-full",
                    "shadow-lg bg-base-100 rounded-2xl border border-base-300"
                  ]}
                >
                  <%!-- Marker so we can detect "none selected" when checkboxes are all unchecked --%>
                  <input type="hidden" name="filters[group_ids_present]" value="1" />

                  <div class="max-h-64 overflow-auto space-y-2 pr-1">
                    <label
                      :for={g <- @family.groups}
                      class="flex items-center gap-3 cursor-pointer select-none"
                    >
                      <input
                        type="checkbox"
                        name="filters[group_ids][]"
                        value={g.id}
                        checked={MapSet.member?(@selected_group_ids, g.id)}
                        class="checkbox checkbox-sm"
                      />
                      <span class="flex-1 truncate text-sm">{g.name}</span>
                    </label>
                  </div>

                  <div class="mt-3 pt-3 border-t border-base-300 flex items-center justify-between">
                    <.button type="button" phx-click="select_all_groups" variant="ghost" size="sm">
                      All
                    </.button>
                    <.button type="button" phx-click="clear_groups" variant="ghost" size="sm">
                      None
                    </.button>
                  </div>
                </div>
              </div>
            </div>
          </div>

          <div class="md:col-span-2">
            <.input
              field={@form[:gender]}
              type="select"
              label="Gender"
              options={gender_options()}
              class="select select-bordered w-full"
            />
          </div>

          <div class="md:col-span-2">
            <.input
              field={@form[:sort]}
              type="select"
              label="Sort"
              options={sort_options()}
              class="select select-bordered w-full"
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

  defp shortlist_panel(assigns) do
    ~H"""
    <.card class="border border-base-300">
      <.empty_state
        :if={@rows_count == 0}
        icon="hero-list-bullet"
        title="No names meet this threshold"
        subtitle="Try lowering the threshold or clearing filters."
      />
      <div id="shortlist" phx-update="stream" class="divide-y divide-base-300">
        <div :for={{dom_id, row} <- @rows} id={dom_id}>
          <.shortlist_row row={row} sort={@sort} />
        </div>
      </div>
    </.card>
    """
  end

  attr :row, :any, required: true
  attr :sort, :atom, required: true

  defp shortlist_row(assigns) do
    ~H"""
    <div class="flex flex-col md:flex-row md:items-center md:justify-between gap-4 py-4">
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
            {format_score(@row.avg_score)}/10
          </span>
          <span class="text-base-content/60">
            {@row.ratings_count} rating(s)
          </span>
          <span :if={not is_nil(@row.viewer_score)} class="text-base-content/60">
            · You: <span class="font-mono tabular-nums">{@row.viewer_score}/10</span>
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
    """
  end

  defp load_shortlist(socket) do
    selected_group_ids = socket.assigns.selected_group_ids

    rows =
      if MapSet.size(selected_group_ids) == 0 do
        []
      else
        Families.list_shortlist_names(socket.assigns.membership, socket.assigns.family,
          threshold_pct: socket.assigns.threshold_pct,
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

  defp format_score(score) when is_float(score), do: :erlang.float_to_binary(score, decimals: 1)
  defp format_score(score) when is_integer(score), do: score |> to_string()
  defp format_score(_), do: "—"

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
