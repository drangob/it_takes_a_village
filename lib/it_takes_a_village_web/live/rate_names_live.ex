defmodule ItTakesAVillageWeb.RateNamesLive do
  use ItTakesAVillageWeb, :live_view

  alias ItTakesAVillage.Names
  alias ItTakesAVillage.Ratings

  @default_score 5

  @impl true
  def mount(_params, _session, socket) do
    {:ok, assign_rating_state(socket, connected?(socket))}
  end

  defp assign_rating_state(socket, false) do
    assign(socket,
      loading: true,
      total_names: 0,
      rated_count: 0,
      current_name: nil,
      score: @default_score
    )
  end

  defp assign_rating_state(socket, true) do
    user = socket.assigns.current_user

    assign(socket,
      loading: false,
      total_names: Names.count_names(),
      rated_count: Ratings.count_rated_names(user.id),
      current_name: Ratings.get_next_unrated_name(user.id),
      score: @default_score
    )
  end

  @impl true
  def render(assigns) do
    ~H"""
    <div class="min-h-[80vh] flex flex-col items-center justify-center px-4">
      <%= if @loading do %>
        <span class="loading loading-spinner loading-lg text-secondary"></span>
      <% else %>
        <%= if @current_name do %>
          <.rating_card
            current_name={@current_name}
            score={@score}
            rated_count={@rated_count}
            total_names={@total_names}
          />
        <% else %>
          <.completion_card total_names={@total_names} />
        <% end %>
      <% end %>
    </div>
    """
  end

  defp rating_card(assigns) do
    ~H"""
    <%!-- Progress indicator --%>
    <div class="w-full max-w-sm mb-8">
      <div class="flex justify-between text-sm opacity-70 mb-2">
        <span>{@rated_count} rated</span>
        <span>{@total_names - @rated_count} remaining</span>
      </div>
      <progress class="progress progress-secondary w-full" value={@rated_count} max={@total_names} />
    </div>

    <%!-- Name card --%>
    <div class="card bg-base-200 shadow-xl w-full max-w-sm">
      <div class="card-body items-center text-center">
        <%!-- Gender badge --%>
        <div class="badge badge-outline mb-2">
          {gender_label(@current_name.gender)}
        </div>

        <%!-- Name display --%>
        <h1 class="text-5xl font-bold tracking-tight mb-8">
          {@current_name.name}
        </h1>

        <%!-- Score display --%>
        <div class="text-6xl font-bold text-secondary mb-4">
          {@score}
        </div>

        <%!-- Slider --%>
        <form phx-change="update_score" class="w-full px-4 mb-6">
          <input
            type="range"
            min="0"
            max="10"
            value={@score}
            class="range range-secondary range-lg"
            name="score"
          />
          <div class="flex justify-between text-xs opacity-50 mt-1">
            <span>0</span>
            <span>5</span>
            <span>10</span>
          </div>
        </form>

        <%!-- Actions --%>
        <div class="card-actions w-full">
          <button type="button" phx-click="submit_rating" class="btn btn-secondary btn-lg flex-1">
            <.icon name="hero-check" class="size-5" /> Rate & Next
          </button>
        </div>

        <button type="button" phx-click="skip" class="btn btn-ghost btn-sm mt-2">
          Skip for now
        </button>
      </div>
    </div>
    """
  end

  defp completion_card(assigns) do
    ~H"""
    <div class="card bg-base-200 shadow-xl w-full max-w-sm">
      <div class="card-body items-center text-center">
        <div class="text-6xl mb-4">🎉</div>
        <h2 class="card-title text-2xl">All done!</h2>
        <p class="opacity-70">
          You've rated all {@total_names} names.
        </p>
        <div class="card-actions mt-4">
          <.link navigate="/app" class="btn btn-secondary">
            Back to Dashboard
          </.link>
        </div>
      </div>
    </div>
    """
  end

  @impl true
  def handle_event("update_score", %{"score" => score}, socket) do
    {:noreply, assign(socket, :score, String.to_integer(score))}
  end

  @impl true
  def handle_event("submit_rating", _params, socket) do
    %{current_user: user, current_name: name, score: score, rated_count: rated_count} =
      socket.assigns

    case Ratings.rate_name(user, name.id, score) do
      {:ok, _rating} ->
        {:noreply,
         assign(socket,
           current_name: Ratings.get_next_unrated_name(user.id),
           rated_count: rated_count + 1,
           score: @default_score
         )}

      {:error, _changeset} ->
        {:noreply, put_flash(socket, :error, "Something went wrong. Please try again.")}
    end
  end

  @impl true
  def handle_event("skip", _params, socket) do
    user = socket.assigns.current_user

    {:noreply,
     assign(socket,
       current_name: Ratings.get_next_unrated_name(user.id),
       score: @default_score
     )}
  end

  defp gender_label(:male), do: "👦 Boy"
  defp gender_label(:female), do: "👧 Girl"
  defp gender_label(:neutral), do: "✨ Neutral"
  defp gender_label(_), do: "Unknown"
end
