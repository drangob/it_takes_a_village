defmodule ItTakesAVillage.Ratings do
  @moduledoc """
  The Ratings context for managing name ratings.
  """

  import Ecto.Query, warn: false
  alias ItTakesAVillage.Repo
  alias ItTakesAVillage.Ratings.NameRating
  alias ItTakesAVillage.Names.Name

  @doc """
  Creates or updates a rating for a name by a user.
  """
  def rate_name(user, name_id, score) do
    case get_rating(user.id, name_id) do
      nil ->
        %NameRating{user_id: user.id}
        |> NameRating.changeset(%{name_id: name_id, score: score})
        |> Repo.insert()

      rating ->
        rating
        |> NameRating.changeset(%{score: score})
        |> Repo.update()
    end
  end

  @doc """
  Gets a rating by user and name.
  """
  def get_rating(user_id, name_id) do
    Repo.get_by(NameRating, user_id: user_id, name_id: name_id)
  end

  @doc """
  Gets the next unrated name for a user.
  Returns nil if all names have been rated.
  """
  def get_next_unrated_name(user_id) do
    rated_name_ids =
      NameRating
      |> where([r], r.user_id == ^user_id)
      |> select([r], r.name_id)

    Name
    |> where([n], n.id not in subquery(rated_name_ids))
    |> order_by(fragment("RANDOM()"))
    |> limit(1)
    |> Repo.one()
  end

  @doc """
  Returns the count of names rated by a user.
  """
  def count_rated_names(user_id) do
    NameRating
    |> where([r], r.user_id == ^user_id)
    |> Repo.aggregate(:count)
  end

  @doc """
  Returns all ratings for a user, ordered by score descending.
  """
  def list_user_ratings(user_id) do
    NameRating
    |> where([r], r.user_id == ^user_id)
    |> order_by([r], desc: r.score)
    |> preload(:name)
    |> Repo.all()
  end
end
