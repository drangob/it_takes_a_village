defmodule ItTakesAVillageWeb.Family.RateLive do
  use ItTakesAVillageWeb, :live_view

  alias ItTakesAVillage.Families
  alias ItTakesAVillage.Families.FamilyNameRating
  alias ItTakesAVillage.Names

  @default_score 5

  # Thumb rating score mappings (integers as per schema)
  @thumb_scores %{
    "hate" => 0,
    "dislike" => 3,
    "neutral" => 5,
    "like" => 8,
    "love" => 10
  }

  @impl true
  def mount(%{"id" => family_id}, _session, socket) do
    user = socket.assigns.current_user

    membership =
      with {:ok, _} <- Ecto.UUID.cast(family_id) do
        Families.get_user_membership_by_family_id(user, family_id)
      else
        _ -> nil
      end

    {:ok, setup_rating(socket, membership)}
  end

  defp setup_rating(socket, nil) do
    socket
    |> put_flash(:error, "You are not a member of this family")
    |> push_navigate(to: ~p"/app/family/rate")
  end

  defp setup_rating(socket, membership) do
    family = membership.family_group.family

    # Subscribe to family updates for non-parent groups
    if connected?(socket) and not membership.family_group.is_parent_group do
      Families.subscribe_to_family(family)
    end

    # Feature flag: set to true to use old slider UI, false for new thumb buttons
    use_slider_ui? = false

    socket
    |> assign(family: family, membership: membership, skipped_ids: MapSet.new())
    |> assign(:loading_name?, not connected?(socket))
    |> assign(:use_slider_ui?, use_slider_ui?)
    |> maybe_assign_back_button()
    |> maybe_assign_rating_state()
  end

  defp maybe_assign_rating_state(socket) do
    if connected?(socket) do
      socket
      |> assign(:loading_name?, false)
      |> assign_rating_state()
    else
      # LiveView mounts twice on first load (disconnected + connected). Avoid
      # firing random "next name" queries during the disconnected render, which
      # causes a name to flash then change immediately after connect.
      assign(socket, total_names: nil, rated_count: nil, current_name: nil, score: @default_score)
    end
  end

  defp maybe_assign_back_button(%{assigns: %{has_multiple_families?: true}} = socket) do
    assign(socket, back_button: {"family picker", ~p"/app/family/rate"})
  end

  defp maybe_assign_back_button(socket), do: socket

  defp assign_rating_state(socket) do
    %{family: family, membership: membership, skipped_ids: skipped_ids} = socket.assigns

    assign(socket,
      total_names: Names.count_names(),
      rated_count: Families.count_rated_names(membership.user_id, family),
      current_name: Families.get_next_unrated_name(membership, family, skipped_ids),
      score: @default_score
    )
  end

  @impl true
  def terminate(_reason, socket) do
    if socket.assigns[:family] do
      Phoenix.PubSub.unsubscribe(ItTakesAVillage.PubSub, "family:#{socket.assigns.family.id}")
    end
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-[80vh] flex flex-col items-center justify-center px-4">
      <%= if @loading_name? do %>
        <.card class={["w-full", "max-w-sm"]} body_class={["items-center", "text-center"]}>
          <div class="mb-4 opacity-70">Loading next name…</div>
          <div class="flex items-center gap-3">
            <span class="loading loading-spinner loading-sm" />
            <span class="text-sm opacity-60">Just a moment</span>
          </div>
        </.card>
      <% else %>
        <%= if @current_name do %>
          <%= if @use_slider_ui? do %>
            <.slider_rating_card
              current_name={@current_name}
              score={@score}
              family_id={@family.id}
            />
          <% else %>
            <.thumb_rating_card
              current_name={@current_name}
              family_id={@family.id}
            />
          <% end %>
        <% else %>
          <.completion_card total_names={@total_names} family={@family} membership={@membership} />
        <% end %>
      <% end %>
    </div>
    """
  end

  defp thumb_rating_card(assigns) do
    ~H"""
    <.card class={["w-full", "max-w-sm"]} body_class={["items-center", "text-center"]}>
      <div class="w-full flex justify-end">
        <.button
          navigate={~p"/app/families/#{@family_id}/rate/history"}
          variant="ghost"
          size="sm"
          class="opacity-80 hover:opacity-100"
        >
          <.icon name="hero-clock" class="size-4" /> Your ratings
        </.button>
      </div>

      <%!-- Gender badge --%>
      <div class="badge badge-outline mb-2">
        {gender_label(@current_name.gender)}
      </div>

      <%!-- Name display --%>
      <h1 class="text-5xl font-bold tracking-tight mb-8">
        {@current_name.name}
      </h1>

      <%!-- Thumb rating buttons --%>
      <div class="flex gap-2 w-full justify-center mb-6">
        <button
          type="button"
          phx-click="thumb_rate"
          phx-value-rating="hate"
          class="btn btn-circle btn-lg btn-error btn-outline hover:btn-error"
          title="Hate it (0/10)"
        >
          <.icon name="hero-hand-thumb-down" class="size-6" />
          <.icon name="hero-hand-thumb-down" class="size-4 -ml-3 -mt-2" />
        </button>
        <button
          type="button"
          phx-click="thumb_rate"
          phx-value-rating="dislike"
          class="btn btn-circle btn-lg btn-warning btn-outline hover:btn-warning"
          title="Dislike (3/10)"
        >
          <.icon name="hero-hand-thumb-down" class="size-6" />
        </button>
        <button
          type="button"
          phx-click="thumb_rate"
          phx-value-rating="neutral"
          class="btn btn-circle btn-lg btn-ghost border-base-content/20 hover:bg-base-200"
          title="Neutral (5/10)"
        >
          <.icon name="hero-minus" class="size-6" />
        </button>
        <button
          type="button"
          phx-click="thumb_rate"
          phx-value-rating="like"
          class="btn btn-circle btn-lg btn-info btn-outline hover:btn-info"
          title="Like (8/10)"
        >
          <.icon name="hero-hand-thumb-up" class="size-6" />
        </button>
        <button
          type="button"
          phx-click="thumb_rate"
          phx-value-rating="love"
          class="btn btn-circle btn-lg btn-success btn-outline hover:btn-success"
          title="Love it! (10/10)"
        >
          <.icon name="hero-hand-thumb-up" class="size-6" />
          <.icon name="hero-hand-thumb-up" class="size-4 -ml-3 -mt-2" />
        </button>
      </div>

      <.button
        type="button"
        phx-click="skip_name"
        variant="ghost"
        size="sm"
      >
        Skip for now
      </.button>
    </.card>
    """
  end

  defp slider_rating_card(assigns) do
    ~H"""
    <.card
      class={["w-full", "max-w-sm"]}
      body_class={["items-center", "text-center"]}
      x-data={"{ score: #{@score} }"}
    >
      <div class="w-full flex justify-end">
        <.button
          navigate={~p"/app/families/#{@family_id}/rate/history"}
          variant="ghost"
          size="sm"
          class="opacity-80 hover:opacity-100"
        >
          <.icon name="hero-clock" class="size-4" /> Your ratings
        </.button>
      </div>

      <%!-- Gender badge --%>
      <div class="badge badge-outline mb-2">
        {gender_label(@current_name.gender)}
      </div>

      <%!-- Name display --%>
      <h1 class="text-5xl font-bold tracking-tight mb-8">
        {@current_name.name}
      </h1>

      <%!-- Score display --%>
      <div class="text-6xl font-bold text-secondary mb-4" x-text="score"></div>

      <%!-- Slider --%>
      <div class="w-full px-4 mb-6">
        <input
          type="range"
          min="0"
          max="10"
          x-model="score"
          class="range range-secondary range-lg"
          name="score"
        />
        <div class="flex justify-between text-xs opacity-50 mt-1">
          <span>0</span>
          <span>5</span>
          <span>10</span>
        </div>
      </div>

      <%!-- Actions --%>
      <form phx-submit="submit_rating" class="card-actions w-full">
        <input type="hidden" name="score" x-bind:value="score" />
        <.button type="submit" variant="secondary" size="lg" class="flex-1">
          <.icon name="hero-check" class="size-5" /> Rate & Next
        </.button>
      </form>

      <.button
        type="button"
        phx-click="skip_name"
        variant="ghost"
        size="sm"
        class="mt-2"
      >
        Skip for now
      </.button>
    </.card>
    """
  end

  defp completion_card(assigns) do
    ~H"""
    <.card class={["w-full", "max-w-sm"]} body_class={["items-center", "text-center"]}>
      <div class="text-6xl mb-4">🎉</div>
      <h2 class="card-title text-2xl">All done!</h2>
      <p class="opacity-70">
        <%= if @membership.family_group.is_parent_group do %>
          You've rated all {@total_names} names.
        <% else %>
          You've rated all names that meet the threshold for your group.
          <span class="block mt-2 text-sm">
            New names will appear automatically when parents approve them.
          </span>
        <% end %>
      </p>
      <div class="card-actions mt-4">
        <.link navigate={~p"/app/families/#{@family.id}"} class="btn btn-secondary">
          View Family
        </.link>
        <.link navigate={~p"/app/families/#{@family.id}/rate/history"} class="btn btn-ghost">
          <.icon name="hero-clock" class="size-4" /> Your ratings
        </.link>
      </div>
    </.card>
    """
  end

  @impl true
  def handle_event("submit_rating", _params, %{assigns: %{current_name: nil}} = socket) do
    {:noreply, put_flash(socket, :error, "No name to rate")}
  end

  def handle_event("submit_rating", %{"score" => score_str}, socket) do
    score =
      score_str
      |> String.to_integer()
      |> max(FamilyNameRating.min_score())
      |> min(FamilyNameRating.max_score())

    %{
      family: family,
      membership: membership,
      current_name: name,
      rated_count: rated_count,
      skipped_ids: skipped_ids
    } = socket.assigns

    case Families.rate_name(membership, family, name.id, score) do
      {:ok, _rating} ->
        # Remove from skipped if it was there, since it's now rated
        skipped_ids = MapSet.delete(skipped_ids, name.id)

        {:noreply,
         assign(socket,
           current_name: Families.get_next_unrated_name(membership, family, skipped_ids),
           rated_count: rated_count + 1,
           score: @default_score,
           skipped_ids: skipped_ids
         )}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Something went wrong. Please try again.")}
    end
  end

  def handle_event("thumb_rate", _params, %{assigns: %{current_name: nil}} = socket) do
    {:noreply, put_flash(socket, :error, "No name to rate")}
  end

  def handle_event("thumb_rate", %{"rating" => rating_key}, socket) do
    score = Map.get(@thumb_scores, rating_key, 5)

    %{
      family: family,
      membership: membership,
      current_name: name,
      rated_count: rated_count,
      skipped_ids: skipped_ids
    } = socket.assigns

    case Families.rate_name(membership, family, name.id, score) do
      {:ok, _rating} ->
        skipped_ids = MapSet.delete(skipped_ids, name.id)

        {:noreply,
         assign(socket,
           current_name: Families.get_next_unrated_name(membership, family, skipped_ids),
           rated_count: rated_count + 1,
           score: @default_score,
           skipped_ids: skipped_ids
         )}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Something went wrong. Please try again.")}
    end
  end

  @impl true
  def handle_event("skip_name", _params, %{assigns: %{current_name: nil}} = socket) do
    {:noreply, socket}
  end

  def handle_event("skip_name", _params, socket) do
    %{family: family, membership: membership, current_name: name, skipped_ids: skipped_ids} =
      socket.assigns

    skipped_ids = MapSet.put(skipped_ids, name.id)
    next_name = Families.get_next_unrated_name(membership, family, skipped_ids)

    # If no more names available, clear skipped to allow cycling back
    {next_name, skipped_ids} =
      if is_nil(next_name) and MapSet.size(skipped_ids) > 0 do
        {Families.get_next_unrated_name(membership, family, MapSet.new()), MapSet.new()}
      else
        {next_name, skipped_ids}
      end

    {:noreply,
     assign(socket,
       current_name: next_name,
       score: @default_score,
       skipped_ids: skipped_ids
     )}
  end

  # Handle PubSub broadcast when a parent rates a name
  @impl true
  def handle_info({:parent_rated, _name_id}, socket) do
    %{
      family: family,
      membership: membership,
      current_name: current_name,
      skipped_ids: skipped_ids
    } =
      socket.assigns

    # Check if there's a new name available for this user
    # This is relevant for non-parent groups when a name crosses their threshold
    new_name = Families.get_next_unrated_name(membership, family, skipped_ids)

    # Only update if we didn't have a name before but now we do
    if is_nil(current_name) and not is_nil(new_name) do
      {:noreply,
       socket
       |> assign(current_name: new_name)
       |> put_flash(:info, "A new name is available to rate!")}
    else
      {:noreply, socket}
    end
  end

  defp gender_label(:male), do: "👦 Boy"
  defp gender_label(:female), do: "👧 Girl"
  defp gender_label(:neutral), do: "✨ Neutral"
  defp gender_label(_), do: "Unknown"
end
