defmodule ItTakesAVillageWeb.Family.FinetuneLive do
  use ItTakesAVillageWeb, :live_view

  alias ItTakesAVillage.Families
  alias ItTakesAVillage.Families.Finetuning

  @impl true
  def mount(%{"id" => family_id}, _session, socket) do
    user = socket.assigns.current_user

    membership =
      with {:ok, _} <- Ecto.UUID.cast(family_id) do
        Families.get_user_membership_by_family_id(user, family_id)
      else
        _ -> nil
      end

    {:ok, setup(socket, membership)}
  end

  defp setup(socket, nil) do
    socket
    |> put_flash(:error, "You are not a member of this family")
    |> push_navigate(to: ~p"/app/family/rate")
  end

  defp setup(socket, membership) do
    family =
      membership.family_group.family
      |> then(&Families.get_family_with_groups!(&1.id))

    if connected?(socket), do: Finetuning.subscribe(family.id)

    allowed_genders = Families.allowed_genders(family)
    pool_names = Finetuning.list_pool_names(family.id, allowed_genders: allowed_genders)
    pool_name_ids = Enum.map(pool_names, & &1.name_id)

    parent_group = Enum.find(family.groups, & &1.is_parent_group)
    has_multiple_parents? = parent_group != nil and length(parent_group.memberships) > 1

    socket
    |> assign(:family, family)
    |> assign(:membership, membership)
    |> assign(:is_parent?, membership.family_group.is_parent_group)
    |> assign(:has_multiple_parents?, has_multiple_parents?)
    |> assign(:allowed_genders, allowed_genders)
    |> assign(:pool_names, pool_names)
    |> assign(:pool_name_ids, pool_name_ids)
    |> assign(:page_title, "Fine-tuning")
    |> assign(:view_mode, :rate)
    |> assign(:session, nil)
    |> assign(:search_results, nil)
    |> assign(:search_query, "")
    |> assign(:confirm_remove_name, nil)
    |> assign(:help_topic, nil)
    |> maybe_assign_back_button()
    |> load_stats()
    |> maybe_auto_start_round()
  end

  defp maybe_auto_start_round(%{assigns: %{pool_name_ids: ids}} = socket)
       when length(ids) >= 2 do
    start_round(socket)
  end

  defp maybe_auto_start_round(socket), do: socket

  defp maybe_assign_back_button(%{assigns: %{has_multiple_families?: true}} = socket) do
    assign(socket, back_button: {"family picker", ~p"/app/family/rate"})
  end

  defp maybe_assign_back_button(socket), do: socket

  defp load_stats(socket) do
    %{membership: membership, pool_name_ids: pool_name_ids} = socket.assigns

    stats =
      if pool_name_ids != [] do
        Finetuning.compute_stats(membership.id, pool_name_ids)
      else
        %{}
      end

    socket
    |> assign(:stats, stats)
    |> assign(:parent_stats, nil)
  end

  defp load_parent_stats(%{assigns: %{parent_stats: nil}} = socket) do
    %{family: family, pool_name_ids: pool_name_ids} = socket.assigns

    parent_stats =
      if pool_name_ids != [] do
        Finetuning.compute_parent_stats(family.id, pool_name_ids)
      else
        []
      end

    assign(socket, :parent_stats, parent_stats)
  end

  defp load_parent_stats(socket), do: socket

  @impl true
  def render(assigns) do
    ~H"""
    <.page max_width={:four_xl}>
      <div class="space-y-6">
        <.page_header title="Fine-tuning" subtitle={"Head-to-head comparisons for #{@family.name}"}>
          <:actions>
            <%= if @pool_names != [] do %>
              <div class="flex gap-1">
                <.button
                  type="button"
                  phx-click="set_view_mode"
                  phx-value-mode="rate"
                  variant={if @view_mode == :rate, do: "secondary", else: "ghost"}
                  size="sm"
                >
                  Compare
                </.button>
                <.button
                  type="button"
                  phx-click="set_view_mode"
                  phx-value-mode="results"
                  variant={if @view_mode == :results, do: "secondary", else: "ghost"}
                  size="sm"
                >
                  My Rankings
                </.button>
                <.button
                  :if={@has_multiple_parents?}
                  type="button"
                  phx-click="set_view_mode"
                  phx-value-mode="together"
                  variant={if @view_mode == :together, do: "secondary", else: "ghost"}
                  size="sm"
                >
                  Our Rankings
                </.button>
                <.button
                  :if={@is_parent?}
                  type="button"
                  phx-click="set_view_mode"
                  phx-value-mode="pool"
                  variant={if @view_mode == :pool, do: "secondary", else: "ghost"}
                  size="sm"
                >
                  <.icon name="hero-cog-6-tooth" class="size-4" />
                </.button>
              </div>
            <% end %>
          </:actions>
        </.page_header>

        <%= cond do %>
          <% @pool_names == [] -> %>
            <.empty_pool_state family={@family} />
          <% @view_mode == :results -> %>
            <.results_view
              pool_names={@pool_names}
              stats={@stats}
              family_id={@family.id}
              is_parent?={@is_parent?}
            />
          <% @view_mode == :together -> %>
            <.together_view
              pool_names={@pool_names}
              parent_stats={@parent_stats}
            />
          <% @view_mode == :pool -> %>
            <.pool_management_view
              pool_names={@pool_names}
              family={@family}
              is_parent?={@is_parent?}
              search_results={@search_results}
              search_query={@search_query}
            />
          <% @session != nil -> %>
            <.matchup_view session={@session} />
          <% length(@pool_names) < 2 -> %>
            <.empty_pool_state family={@family} />
          <% true -> %>
            <%!-- Fallback: pool has names but no session (shouldn't normally happen due to auto-start) --%>
            <div class="text-center py-12">
              <.button type="button" phx-click="start_round" variant="secondary" size="lg">
                <.icon name="hero-play" class="size-6" /> Start Round
              </.button>
            </div>
        <% end %>
      </div>
    </.page>

    <.confirm_modal
      :if={@confirm_remove_name}
      title="Remove from pool"
      message={"Remove \"#{@confirm_remove_name.name}\" from fine-tuning? It will be hidden from rankings but its history is saved if you re-add it."}
      on_confirm="confirm_remove"
      on_cancel="cancel_remove"
      confirm_variant="error"
      confirm_text="Remove"
    />

    <.help_modal :if={@help_topic} topic={@help_topic} />
    """
  end

  # --- Help modal ---

  attr :topic, :atom, required: true

  defp help_modal(assigns) do
    ~H"""
    <.modal id="finetune-help" title={help_title(@topic)} on_cancel="hide_help">
      <div class="space-y-4 text-sm text-base-content/80">
        <%= case @topic do %>
          <% :rankings -> %>
            <p>
              Your rankings come from every head-to-head comparison you've made in this pool.
              Each comparison feeds an <strong>Elo rating</strong> (the same maths used for chess):
              winning against a strong name gains you more points than winning against a weak one.
            </p>
            <dl class="space-y-3">
              <div>
                <dt class="font-semibold text-base-content">#Rank</dt>
                <dd>Position by Elo, highest first.</dd>
              </div>
              <div>
                <dt class="font-semibold text-base-content">W - L - D</dt>
                <dd>Wins, losses and draws across every comparison.</dd>
              </div>
              <div>
                <dt class="font-semibold text-base-content">Confidence</dt>
                <dd>
                  How much evidence backs the rank.
                  <span class="whitespace-nowrap">Under 3 comparisons = Need more data,</span>
                  3-6 = Building, 7+ = High.
                </dd>
              </div>
              <div>
                <dt class="font-semibold text-base-content">Settled / Shifting / Volatile</dt>
                <dd>
                  How much the Elo has moved across your last three rounds.
                  Settled means it's converged; Volatile means it's still swinging.
                </dd>
              </div>
              <div>
                <dt class="font-semibold text-base-content">Rising / Falling</dt>
                <dd>Direction of Elo change from the previous round (±15+ points).</dd>
              </div>
            </dl>
          <% :together -> %>
            <p>
              The Together list merges both parents' rankings. For each name we look at where it
              sits in <em>your</em> list and where it sits in your partner's list, then combine.
            </p>
            <dl class="space-y-3">
              <div>
                <dt class="font-semibold text-base-content">Combined score (the sort order)</dt>
                <dd>
                  Each parent's Elo is rescaled to 0-1 against their own min and max.
                  We then take the <strong>geometric mean</strong> of the two — a name only
                  rises to the top if <em>both</em> parents rank it well. A lukewarm score from
                  either parent drags the combined score down hard.
                </dd>
              </div>
              <div>
                <dt class="font-semibold text-base-content">Agreement</dt>
                <dd>
                  How close the two of you place this name. Calculated from each parent's rank
                  position, not Elo magnitude, so it's not distorted by different head-to-head
                  histories. Formula: 1 - |rank difference| / (pool size - 1).
                  Labels follow Landis & Koch inter-rater conventions:
                  <span class="whitespace-nowrap">≥ 0.80 Very High,</span>
                  ≥ 0.60 High, ≥ 0.40 Medium, below that Low.
                </dd>
              </div>
              <div>
                <dt class="font-semibold text-base-content">Individual preferences</dt>
                <dd>
                  Open the Agreement badge to see each parent's rank for the name.
                  An em-dash means that parent hasn't compared this name yet.
                </dd>
              </div>
            </dl>
        <% end %>
      </div>
      <:actions>
        <.button type="button" phx-click="hide_help" variant="primary">Got it</.button>
      </:actions>
    </.modal>
    """
  end

  defp help_title(:rankings), do: "How your rankings work"
  defp help_title(:together), do: "How Together works"

  # --- Empty pool state ---

  attr :family, :any, required: true

  defp empty_pool_state(assigns) do
    ~H"""
    <.card body_class="items-center text-center py-12">
      <.icon name="hero-scale" class="size-16 text-base-content/30" />
      <h2 class="mt-4 text-2xl font-bold">Start Fine-Tuning</h2>
      <p class="mt-2 text-base-content/70 max-w-md">
        Add your favourite names to compare them head-to-head and discover your true ranking.
      </p>
      <div class="mt-6">
        <.link
          navigate={~p"/app/families/#{@family.id}/shortlist"}
          class="btn btn-secondary"
        >
          <.icon name="hero-star" class="size-5" /> Browse shortlist
        </.link>
      </div>
    </.card>
    """
  end

  # --- Pool management ---

  attr :pool_names, :list, required: true
  attr :family, :any, required: true
  attr :is_parent?, :boolean, required: true
  attr :search_results, :list, default: nil
  attr :search_query, :string, default: ""

  defp pool_management_view(assigns) do
    ~H"""
    <.card>
      <div class="flex items-center justify-between mb-4">
        <h2 class="card-title">
          Pool ({length(@pool_names)} names)
        </h2>
        <.button
          type="button"
          phx-click="set_view_mode"
          phx-value-mode="rate"
          variant="ghost"
          size="sm"
        >
          <.icon name="hero-arrow-left" class="size-4" /> Back
        </.button>
      </div>

      <div class="space-y-2">
        <div
          :for={entry <- @pool_names}
          class="flex items-center justify-between p-3 rounded-lg bg-base-300/50"
        >
          <div>
            <span class="font-medium">{entry.name.name}</span>
            <span class="badge badge-outline badge-sm ml-2">{gender_label(entry.name.gender)}</span>
          </div>
          <.button
            :if={@is_parent?}
            type="button"
            phx-click="remove_from_pool"
            phx-value-name-id={entry.name_id}
            variant="ghost"
            size="sm"
            class="text-error"
          >
            <.icon name="hero-x-mark" class="size-4" />
          </.button>
        </div>
      </div>

      <div :if={@is_parent?} class="mt-6 pt-4 border-t border-base-300">
        <.form for={%{}} id="pool-search-form" phx-change="search_names">
          <.input
            name="q"
            value={@search_query}
            type="search"
            placeholder="Search names to add..."
            phx-debounce="250"
            class="input input-bordered w-full"
          />
        </.form>

        <div :if={@search_results != nil and @search_results != []} class="mt-2 space-y-1">
          <button
            :for={name <- @search_results}
            type="button"
            phx-click="add_to_pool"
            phx-value-name-id={name.id}
            class="w-full text-left p-2 rounded-lg hover:bg-base-200 transition-colors flex items-center justify-between"
          >
            <div>
              <span>{name.name}</span>
              <span class="badge badge-outline badge-sm ml-2">{gender_label(name.gender)}</span>
            </div>
            <.icon name="hero-plus" class="size-4 text-secondary" />
          </button>
        </div>

        <p
          :if={@search_results != nil and @search_results == [] and @search_query != ""}
          class="mt-2 text-sm text-base-content/60"
        >
          No names found matching "{@search_query}".
        </p>
      </div>
    </.card>
    """
  end

  # --- Active matchup ---

  attr :session, :map, required: true

  defp matchup_view(assigns) do
    {name_a, name_b} = Enum.at(assigns.session.pairs, assigns.session.current_index)
    assigns = assign(assigns, name_a: name_a, name_b: name_b)

    ~H"""
    <div class="text-center mb-4">
      <span class="text-sm text-base-content/60">
        Round {@session.round} · Matchup {@session.current_index + 1} of {length(@session.pairs)}
      </span>
    </div>

    <div
      id="matchup-cards"
      class="grid grid-cols-1 md:grid-cols-[1fr_auto_1fr] gap-4 md:gap-6 items-center"
    >
      <.matchup_card name={@name_a.name} gender={@name_a.gender} name_id={@name_a.id} />
      <div class="text-center text-xl md:text-2xl font-bold text-base-content/30">vs</div>
      <.matchup_card name={@name_b.name} gender={@name_b.gender} name_id={@name_b.id} />
    </div>

    <div class="text-center mt-6">
      <.button type="button" phx-click="draw" variant="ghost" size="sm">
        Too close to call
      </.button>
    </div>
    """
  end

  attr :name, :string, required: true
  attr :gender, :atom, required: true
  attr :name_id, :string, required: true

  defp matchup_card(assigns) do
    ~H"""
    <button
      type="button"
      phx-click="pick_winner"
      phx-value-winner-id={@name_id}
      class={[
        "w-full p-8 rounded-2xl border-2 border-base-300",
        "bg-base-200 shadow-lg cursor-pointer",
        "hover:border-secondary hover:shadow-xl hover:scale-[1.02]",
        "active:scale-[0.98]",
        "transition-all duration-150"
      ]}
    >
      <div class="badge badge-outline mb-3">{gender_label(@gender)}</div>
      <h2 class="text-4xl font-bold tracking-tight">{@name}</h2>
    </button>
    """
  end

  # --- Results view ---

  @default_stat %{
    elo: 1500.0,
    wins: 0,
    losses: 0,
    draws: 0,
    comparisons: 0,
    win_rate: 0.0,
    confidence: :low,
    stability: :shifting,
    trend: :steady
  }

  attr :pool_names, :list, required: true
  attr :stats, :map, required: true
  attr :family_id, :string, required: true
  attr :is_parent?, :boolean, required: true

  defp results_view(assigns) do
    ranked =
      assigns.pool_names
      |> Enum.map(fn entry ->
        stat = Map.get(assigns.stats, entry.name_id, @default_stat)
        Map.merge(stat, %{name: entry.name, name_id: entry.name_id})
      end)
      |> Enum.sort_by(& &1.elo, :desc)
      |> Enum.with_index(1)

    assigns = assign(assigns, :ranked, ranked)

    ~H"""
    <.card>
      <div class="flex items-center justify-between mb-4">
        <div class="flex items-center gap-2">
          <h2 class="card-title">Rankings</h2>
          <button
            type="button"
            phx-click="show_help"
            phx-value-topic="rankings"
            class="btn btn-xs btn-ghost btn-circle"
            aria-label="How rankings work"
          >
            <.icon name="hero-question-mark-circle" class="size-4" />
          </button>
        </div>
        <div class="text-xs opacity-60">{length(@pool_names)} name(s)</div>
      </div>

      <div :if={@ranked == []} class="text-center py-8 text-base-content/60">
        No comparisons yet. Start a round to build rankings.
      </div>

      <div class="space-y-3">
        <div
          :for={{entry, rank} <- @ranked}
          class="p-4 rounded-lg bg-base-300/50"
        >
          <div class="flex items-center gap-3 min-w-0">
            <div class="badge badge-neutral font-mono tabular-nums">
              {"#" <> to_string(rank)}
            </div>
            <div class="min-w-0">
              <div class="flex items-center gap-2 flex-wrap">
                <span class="font-semibold">{entry.name.name}</span>
                <span class="badge badge-outline badge-sm">
                  {gender_label(entry.name.gender)}
                </span>
              </div>
            </div>
          </div>

          <div class="mt-2 flex flex-col gap-2 text-sm ml-10 sm:flex-row sm:flex-wrap sm:items-center">
            <span class="font-mono tabular-nums">
              <span class="text-success">{entry.wins}W</span>
              <span class="text-base-content/40"> - </span>
              <span class="text-error">{entry.losses}L</span>
              <%= if entry.draws > 0 do %>
                <span class="text-base-content/40"> - </span>
                <span class="text-base-content/60">{entry.draws}D</span>
              <% end %>
            </span>

            <div class="flex flex-wrap items-center gap-2">
              <span class={[
                "badge badge-sm",
                confidence_class(entry.confidence)
              ]}>
                {confidence_label(entry.confidence)}
              </span>

              <span class={[
                "badge badge-sm",
                stability_class(entry.stability)
              ]}>
                {stability_label(entry.stability)}
              </span>

              <span :if={entry.trend != :steady} class="text-xs whitespace-nowrap">
                {trend_icon(entry.trend)} {trend_label(entry.trend)}
              </span>
            </div>
          </div>
        </div>
      </div>
    </.card>

    <div class="text-center mt-4">
      <.button type="button" phx-click="set_view_mode" phx-value-mode="rate" variant="ghost">
        <.icon name="hero-arrow-left" class="size-4" /> Back to rating
      </.button>
    </div>
    """
  end

  defp confidence_class(:high), do: "badge-success"
  defp confidence_class(:medium), do: "badge-warning"
  defp confidence_class(:low), do: "badge-ghost"
  defp confidence_class(_), do: "badge-ghost"

  defp confidence_label(:high), do: "High confidence"
  defp confidence_label(:medium), do: "Building confidence"
  defp confidence_label(:low), do: "Need more data"
  defp confidence_label(_), do: "Need more data"

  defp stability_class(:settled), do: "badge-success"
  defp stability_class(:shifting), do: "badge-warning"
  defp stability_class(:volatile), do: "badge-error"
  defp stability_class(_), do: "badge-ghost"

  defp stability_label(:settled), do: "Settled"
  defp stability_label(:shifting), do: "Shifting"
  defp stability_label(:volatile), do: "Volatile"
  defp stability_label(_), do: "New"

  defp trend_icon(:rising), do: "\u2191"
  defp trend_icon(:falling), do: "\u2193"
  defp trend_icon(_), do: ""

  defp trend_label(:rising), do: "Rising"
  defp trend_label(:falling), do: "Falling"
  defp trend_label(_), do: ""

  # --- Combined parent view ---

  attr :pool_names, :list, required: true
  attr :parent_stats, :list, required: true

  defp together_view(assigns) do
    # Per-parent min-max bounds. Keeping raw min-max preserves Elo magnitude
    # — a runaway top name stays at 1.0 and a shared dud stays at 0.0 —
    # which is what the combined score (geometric mean) needs to surface
    # names both parents clearly like.
    parent_bounds =
      Map.new(assigns.parent_stats, fn ps ->
        elos = Enum.map(ps.stats, fn {_id, stat} -> stat.elo end)

        {elo_min, elo_max} =
          if elos == [], do: {1500.0, 1500.0}, else: {Enum.min(elos), Enum.max(elos)}

        {ps.membership_id, {elo_min, max(elo_max - elo_min, 1.0)}}
      end)

    # Per-parent rank of each name among the names that parent has actually
    # compared. Names with zero comparisons are excluded and fall through as
    # `nil` — there's no honest rank for a name the parent has never judged.
    parent_ranks =
      Map.new(assigns.parent_stats, fn ps ->
        ranked =
          ps.stats
          |> Enum.filter(fn {_id, stat} -> stat.comparisons > 0 end)
          |> Enum.sort_by(fn {_id, stat} -> stat.elo end, :desc)
          |> Enum.with_index(1)
          |> Map.new(fn {{name_id, _stat}, rank} -> {name_id, rank} end)

        {ps.membership_id, ranked}
      end)

    rank_denom = max(length(assigns.pool_names) - 1, 1)

    combined =
      assigns.pool_names
      |> Enum.map(fn entry ->
        parent_elos =
          assigns.parent_stats
          |> Enum.map(fn ps ->
            stat = Map.get(ps.stats, entry.name_id, @default_stat)
            {parent_low, parent_range} = Map.get(parent_bounds, ps.membership_id, {1500.0, 1.0})

            normalized = (stat.elo - parent_low) / parent_range
            rank = get_in(parent_ranks, [ps.membership_id, entry.name_id])

            %{
              user: ps.user,
              elo: stat.elo,
              normalized: normalized,
              rank: rank,
              win_rate: stat.win_rate,
              comparisons: stat.comparisons
            }
          end)

        # Geometric mean of normalized Elo scores.
        # Requires both parents to rank a name well — a low score from
        # either parent drags the combined score down hard.
        combined_score = geometric_mean(Enum.map(parent_elos, & &1.normalized))

        # Rank-based agreement: scale-invariant (parents' Elo ranges differ)
        # and immune to Elo runaway drift. `nil` when either parent hasn't
        # compared this name yet.
        agreement =
          case Enum.map(parent_elos, & &1.rank) do
            [a, b] when is_integer(a) and is_integer(b) ->
              1.0 - abs(a - b) / rank_denom

            _ ->
              nil
          end

        %{
          name: entry.name,
          name_id: entry.name_id,
          parent_elos: parent_elos,
          combined_score: combined_score,
          agreement: agreement
        }
      end)
      |> Enum.sort_by(& &1.combined_score, :desc)
      |> Enum.with_index(1)

    assigns = assign(assigns, :combined, combined)

    ~H"""
    <.card>
      <div class="flex items-center gap-2 mb-4">
        <h2 class="card-title">Together</h2>
        <button
          type="button"
          phx-click="show_help"
          phx-value-topic="together"
          class="btn btn-xs btn-ghost btn-circle"
          aria-label="How agreement and combined score work"
        >
          <.icon name="hero-question-mark-circle" class="size-4" />
        </button>
      </div>

      <div class="space-y-3">
        <div
          :for={{entry, rank} <- @combined}
          class="p-4 rounded-lg bg-base-300/50"
        >
          <div class="flex flex-col gap-2 sm:flex-row sm:items-center sm:justify-between sm:flex-wrap">
            <div class="flex items-center gap-3">
              <div class="badge badge-neutral font-mono tabular-nums">
                {"#" <> to_string(rank)}
              </div>
              <div>
                <span class="font-semibold">{entry.name.name}</span>
                <span class="badge badge-outline badge-sm ml-2">
                  {gender_label(entry.name.gender)}
                </span>
              </div>
            </div>

            <div class="dropdown dropdown-end" x-data="{ open: false }">
              <button
                type="button"
                x-on:click="open = !open"
                class={[
                  "badge gap-1 cursor-pointer hover:brightness-110 transition whitespace-nowrap",
                  agreement_class(entry.agreement)
                ]}
              >
                Agreement: {agreement_label(entry.agreement)}
                <.icon name="hero-chevron-down" class="size-3" />
              </button>
              <div
                x-show="open"
                x-on:click.outside="open = false"
                x-transition
                x-cloak
                class="dropdown-content z-20 mt-2 p-4 shadow-lg bg-base-100 rounded-2xl border border-base-300 w-56"
              >
                <div class="text-xs font-medium text-base-content/60 mb-2">
                  Individual preferences
                </div>
                <div class="space-y-2">
                  <div
                    :for={pe <- entry.parent_elos}
                    class="flex items-center justify-between"
                  >
                    <span class="text-sm truncate">
                      {pe.user.name || pe.user.email |> String.split("@") |> hd()}
                    </span>
                    <span class={[
                      "font-mono tabular-nums badge badge-sm",
                      if(pe.rank, do: "badge-secondary", else: "badge-ghost")
                    ]}>
                      {rank_label(pe.rank)}
                    </span>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </div>
    </.card>

    <div class="text-center mt-4">
      <.button type="button" phx-click="set_view_mode" phx-value-mode="rate" variant="ghost">
        <.icon name="hero-arrow-left" class="size-4" /> Back to rating
      </.button>
    </div>
    """
  end

  # Agreement bucket thresholds follow the Landis & Koch (1977) convention
  # commonly used for inter-rater reliability interpretation:
  #   ≥ 0.80 "almost perfect", ≥ 0.60 "substantial",
  #   ≥ 0.40 "moderate",       < 0.40 "fair or worse".
  defp agreement_class(nil), do: "badge-ghost"
  defp agreement_class(agreement) when agreement >= 0.80, do: "badge-success"
  defp agreement_class(agreement) when agreement >= 0.60, do: "badge-info"
  defp agreement_class(agreement) when agreement >= 0.40, do: "badge-warning"
  defp agreement_class(_), do: "badge-error"

  defp agreement_label(nil), do: "Not enough data"
  defp agreement_label(agreement) when agreement >= 0.80, do: "Very High"
  defp agreement_label(agreement) when agreement >= 0.60, do: "High"
  defp agreement_label(agreement) when agreement >= 0.40, do: "Medium"
  defp agreement_label(_), do: "Low"

  defp rank_label(nil), do: "—"
  defp rank_label(rank) when is_integer(rank), do: "#" <> Integer.to_string(rank)

  defp start_round(socket) do
    %{membership: membership, pool_name_ids: pool_name_ids} = socket.assigns

    round = Finetuning.current_round(membership.id) + 1
    elo_ratings = Finetuning.compute_elo(membership.id, pool_name_ids)
    previous_pairs = Finetuning.previous_round_pairs(membership.id)

    pairs =
      Finetuning.generate_round_pairs(pool_name_ids, elo_ratings, previous_pairs: previous_pairs)

    name_map =
      socket.assigns.pool_names
      |> Enum.map(fn entry -> {entry.name_id, entry.name} end)
      |> Map.new()

    pairs_with_names =
      Enum.map(pairs, fn {a_id, b_id} ->
        {Map.fetch!(name_map, a_id), Map.fetch!(name_map, b_id)}
      end)

    session = %{
      round: round,
      pairs: pairs_with_names,
      current_index: 0,
      raw_pairs: pairs
    }

    assign(socket, :session, session)
  end

  defp geometric_mean([]), do: 0.0
  defp geometric_mean([single]), do: single

  defp geometric_mean(values) do
    # Clamp to small positive floor to avoid log(0)
    clamped = Enum.map(values, &max(&1, 0.001))
    n = length(clamped)
    log_sum = Enum.reduce(clamped, 0.0, fn v, acc -> acc + :math.log(v) end)
    :math.exp(log_sum / n)
  end

  # --- Events ---

  @impl true
  def handle_event("set_view_mode", %{"mode" => mode}, socket) do
    mode = String.to_existing_atom(mode)

    socket =
      socket
      |> assign(:view_mode, mode)
      |> then(fn s ->
        cond do
          mode == :together ->
            load_parent_stats(s)

          mode == :rate and s.assigns.session == nil ->
            maybe_auto_start_round(s)

          true ->
            s
        end
      end)

    {:noreply, socket}
  end

  def handle_event("start_round", _params, socket) do
    {:noreply, start_round(socket)}
  end

  def handle_event("pick_winner", %{"winner-id" => winner_id}, socket) do
    record_and_advance(socket, winner_id)
  end

  def handle_event("draw", _params, socket) do
    record_and_advance(socket, nil)
  end

  def handle_event("search_names", %{"q" => query}, socket) do
    query = String.trim(query)

    if query == "" do
      {:noreply, assign(socket, search_results: nil, search_query: "")}
    else
      results =
        ItTakesAVillage.Names.search_names(query,
          allowed_genders: socket.assigns.allowed_genders,
          exclude_ids: socket.assigns.pool_name_ids,
          limit: 10
        )

      {:noreply, assign(socket, search_results: results, search_query: query)}
    end
  end

  def handle_event("add_to_pool", %{"name-id" => name_id}, socket) do
    %{family: family, membership: membership} = socket.assigns

    case Finetuning.add_to_pool(family.id, name_id, membership.id) do
      {:ok, _} ->
        {:noreply, reload_pool(socket, keep_search: true)}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Already in pool or could not add.")}
    end
  end

  def handle_event("remove_from_pool", %{"name-id" => name_id}, socket) do
    family_id = socket.assigns.family.id

    if Finetuning.name_has_comparisons?(family_id, name_id) do
      entry = Enum.find(socket.assigns.pool_names, &(&1.name_id == name_id))
      name_label = if entry, do: entry.name.name, else: "this name"
      {:noreply, assign(socket, :confirm_remove_name, %{id: name_id, name: name_label})}
    else
      do_remove_from_pool(socket, name_id)
    end
  end

  def handle_event("confirm_remove", _params, socket) do
    case socket.assigns.confirm_remove_name do
      %{id: name_id} ->
        socket = assign(socket, :confirm_remove_name, nil)
        do_remove_from_pool(socket, name_id)

      _ ->
        {:noreply, socket}
    end
  end

  def handle_event("cancel_remove", _params, socket) do
    {:noreply, assign(socket, :confirm_remove_name, nil)}
  end

  def handle_event("show_help", %{"topic" => "rankings"}, socket) do
    {:noreply, assign(socket, :help_topic, :rankings)}
  end

  def handle_event("show_help", %{"topic" => "together"}, socket) do
    {:noreply, assign(socket, :help_topic, :together)}
  end

  def handle_event("hide_help", _params, socket) do
    {:noreply, assign(socket, :help_topic, nil)}
  end

  defp do_remove_from_pool(socket, name_id) do
    case Finetuning.remove_from_pool(socket.assigns.family.id, name_id) do
      {:ok, _} ->
        {:noreply, reload_pool(socket, keep_search: true)}

      {:error, _} ->
        {:noreply, put_flash(socket, :error, "Could not remove.")}
    end
  end

  # --- PubSub handlers ---

  @impl true
  def handle_info({:finetune_pool_changed, _name_id, _action}, socket) do
    {:noreply, reload_pool(socket, keep_search: true)}
  end

  def handle_info(:finetune_comparison_recorded, socket) do
    {:noreply, load_stats(socket)}
  end

  # --- Helpers ---

  defp record_and_advance(socket, winner_id) do
    %{session: session, membership: membership, family: family} = socket.assigns
    {raw_a, raw_b} = Enum.at(session.raw_pairs, session.current_index)

    Finetuning.record_comparison(membership.id, family.id, %{
      name_a_id: raw_a,
      name_b_id: raw_b,
      winner_name_id: winner_id,
      round: session.round
    })

    next_index = session.current_index + 1

    if next_index >= length(session.pairs) do
      # Round complete — start next round automatically
      {:noreply,
       socket
       |> assign(:session, nil)
       |> load_stats()
       |> start_round()
       |> put_flash(:info, "Round #{session.round} complete!")}
    else
      {:noreply, assign(socket, :session, %{session | current_index: next_index})}
    end
  end

  defp reload_pool(socket, opts) do
    %{family: family, allowed_genders: allowed_genders} = socket.assigns
    pool_names = Finetuning.list_pool_names(family.id, allowed_genders: allowed_genders)
    pool_name_ids = Enum.map(pool_names, & &1.name_id)

    socket =
      socket
      |> assign(:pool_names, pool_names)
      |> assign(:pool_name_ids, pool_name_ids)
      |> load_stats()

    if Keyword.get(opts, :keep_search, false) do
      query = socket.assigns.search_query

      if query != "" do
        results =
          ItTakesAVillage.Names.search_names(query,
            allowed_genders: allowed_genders,
            exclude_ids: pool_name_ids,
            limit: 10
          )

        assign(socket, :search_results, results)
      else
        socket
      end
    else
      socket
      |> assign(:search_results, nil)
      |> assign(:search_query, "")
    end
  end
end
