defmodule ItTakesAVillage.Families.FamilyNameRating do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  @min_score 0
  @max_score 10

  def min_score, do: @min_score
  def max_score, do: @max_score

  schema "family_name_ratings" do
    field :score, :integer

    belongs_to :user, ItTakesAVillage.Accounts.User
    belongs_to :name, ItTakesAVillage.Names.Name
    belongs_to :family, ItTakesAVillage.Families.Family

    timestamps()
  end

  @doc """
  Changeset for creating a new rating. Requires name_id and score.
  """
  def create_changeset(rating, attrs) do
    rating
    |> cast(attrs, [:score, :name_id])
    |> validate_required([:score, :name_id])
    |> validate_number(:score,
      greater_than_or_equal_to: @min_score,
      less_than_or_equal_to: @max_score
    )
    |> unique_constraint([:user_id, :name_id, :family_id])
  end

  @doc """
  Changeset for updating an existing rating. Only score can be changed.
  """
  def update_changeset(rating, attrs) do
    rating
    |> cast(attrs, [:score])
    |> validate_required([:score])
    |> validate_number(:score,
      greater_than_or_equal_to: @min_score,
      less_than_or_equal_to: @max_score
    )
  end
end
