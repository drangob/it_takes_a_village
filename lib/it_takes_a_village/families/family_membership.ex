defmodule ItTakesAVillage.Families.FamilyMembership do
  use Ecto.Schema
  import Ecto.Changeset
  import Ecto.Query

  alias ItTakesAVillage.Families.FamilyGroup

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "family_memberships" do
    belongs_to :user, ItTakesAVillage.Accounts.User
    belongs_to :family_group, FamilyGroup
    belongs_to :family, ItTakesAVillage.Families.Family

    has_many :ratings, ItTakesAVillage.Families.FamilyNameRating

    timestamps()
  end

  @doc false
  def changeset(membership, attrs) do
    membership
    |> cast(attrs, [])
    |> unique_constraint([:user_id, :family_group_id])
    |> unique_constraint([:user_id, :family_id])
  end

  @doc """
  Returns a subquery selecting membership IDs for parent group members in a family.
  """
  def parent_ids_query(family_id) when is_binary(family_id) do
    __MODULE__
    |> join(:inner, [m], g in FamilyGroup, on: m.family_group_id == g.id)
    |> where([m, g], m.family_id == ^family_id and g.is_parent_group == true)
    |> select([m, _g], m.id)
  end
end
