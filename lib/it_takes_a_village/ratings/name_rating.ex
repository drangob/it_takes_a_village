defmodule ItTakesAVillage.Ratings.NameRating do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "name_ratings" do
    field :score, :integer

    belongs_to :user, ItTakesAVillage.Accounts.User
    belongs_to :name, ItTakesAVillage.Names.Name

    timestamps()
  end

  @doc false
  def changeset(name_rating, attrs) do
    name_rating
    |> cast(attrs, [:score, :name_id])
    |> validate_required([:score, :name_id])
    |> validate_number(:score, greater_than_or_equal_to: 0, less_than_or_equal_to: 10)
    |> unique_constraint([:user_id, :name_id])
  end
end
