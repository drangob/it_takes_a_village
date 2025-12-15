defmodule ItTakesAVillageWeb.Family.RatingHistoryLive do
  use ItTakesAVillageWeb, :live_view

  alias ItTakesAVillage.Families
  alias ItTakesAVillageWeb.Utils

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
    family = membership.family_group.family

    ratings = Families.list_membership_ratings(membership)

    socket
    |> assign(family: family, membership: membership, ratings_count: length(ratings))
    |> assign(back_button: {"rate names", ~p"/app/families/#{family.id}/rate"})
    |> stream(:ratings, ratings)
  end

  @impl true
  def render(assigns) do
    ~H"""
    <.page max_width={:four_xl}>
      <div id="rating-history-page" class="space-y-8">
        <.page_header
          title="Your ratings"
          subtitle={"Review and delete ratings you've made for #{@family.name}."}
        />

        <.card class="border border-base-300">
          <div class="flex items-center justify-between gap-4">
            <h2 class="card-title text-base">Previous ratings</h2>
            <div class="text-xs opacity-60">{@ratings_count} total</div>
          </div>

          <div id="ratings" phx-update="stream" class="mt-4">
            <div id="ratings-empty" class="hidden only:block">
              <.empty_state
                icon="hero-heart"
                title="No ratings yet"
                subtitle="Once you start rating names, they’ll show up here."
              >
                <:actions>
                  <.button navigate={~p"/app/families/#{@family.id}/rate"} variant="primary" size="sm">
                    Start rating
                  </.button>
                </:actions>
              </.empty_state>
            </div>

            <div
              :for={{dom_id, rating} <- @streams.ratings}
              id={dom_id}
              class="flex items-center justify-between gap-4 py-3 border-b border-base-300/80 last:border-b-0"
            >
              <div class="min-w-0">
                <div class="font-medium truncate">{rating.name.name}</div>
                <div class="text-xs opacity-60">
                  Rated {Calendar.strftime(rating.inserted_at, "%d %b %Y %H:%M")}
                </div>
              </div>

              <div class="flex items-center gap-3">
                <div class="badge badge-secondary font-mono">
                  {Utils.format_score(rating.score)}/10
                </div>
                <.button
                  id={"delete-rating-#{rating.id}"}
                  type="button"
                  variant="ghost"
                  class="text-error"
                  phx-click="delete_rating"
                  phx-value-id={rating.id}
                  data-confirm="Delete this rating?"
                >
                  <.icon name="hero-trash" class="size-4" /> Delete
                </.button>
              </div>
            </div>
          </div>
        </.card>
      </div>
    </.page>
    """
  end

  @impl true
  def handle_event("delete_rating", %{"id" => rating_id}, socket) do
    %{membership: membership, ratings_count: ratings_count} = socket.assigns

    case Families.delete_membership_rating(membership, rating_id) do
      {:ok, rating} ->
        {:noreply,
         socket
         |> assign(:ratings_count, max(ratings_count - 1, 0))
         |> stream_delete(:ratings, rating)
         |> put_flash(:info, "Rating deleted")}

      {:error, :not_found} ->
        {:noreply, put_flash(socket, :error, "Rating not found")}

      {:error, _reason} ->
        {:noreply, put_flash(socket, :error, "Could not delete rating")}
    end
  end
end
