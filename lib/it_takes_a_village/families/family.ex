defmodule ItTakesAVillage.Families.Family do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "families" do
    field :name, :string
    field :baby_gender, Ecto.Enum, values: [:male, :female, :neutral]

    belongs_to :created_by, ItTakesAVillage.Accounts.User
    has_many :groups, ItTakesAVillage.Families.FamilyGroup
    has_many :memberships, ItTakesAVillage.Families.FamilyMembership

    timestamps()
  end

  @doc false
  def changeset(family, attrs) do
    family
    |> cast(attrs, [:name])
    |> validate_required([:name])
    |> validate_length(:name, min: 1, max: 100)
  end

  def baby_gender_changeset(family, attrs) do
    family
    |> cast(attrs, [:baby_gender])
    |> validate_inclusion(:baby_gender, [:male, :female, nil])
  end
end
