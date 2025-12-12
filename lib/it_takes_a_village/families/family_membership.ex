defmodule ItTakesAVillage.Families.FamilyMembership do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "family_memberships" do
    belongs_to :user, ItTakesAVillage.Accounts.User
    belongs_to :family_group, ItTakesAVillage.Families.FamilyGroup

    timestamps()
  end

  @doc false
  def changeset(membership, attrs) do
    membership
    |> cast(attrs, [])
    |> unique_constraint([:user_id, :family_group_id])
  end
end
