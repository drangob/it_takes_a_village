defmodule ItTakesAVillage.Families.FinetuneName do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "family_finetune_names" do
    belongs_to :family, ItTakesAVillage.Families.Family
    belongs_to :name, ItTakesAVillage.Names.Name
    belongs_to :added_by, ItTakesAVillage.Families.FamilyMembership

    timestamps()
  end

  def changeset(finetune_name, attrs) do
    finetune_name
    |> cast(attrs, [:name_id])
    |> validate_required([:name_id])
    |> unique_constraint([:family_id, :name_id])
  end
end
