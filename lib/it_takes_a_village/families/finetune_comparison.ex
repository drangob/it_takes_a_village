defmodule ItTakesAVillage.Families.FinetuneComparison do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "family_finetune_comparisons" do
    belongs_to :family_membership, ItTakesAVillage.Families.FamilyMembership
    belongs_to :name_a, ItTakesAVillage.Names.Name
    belongs_to :name_b, ItTakesAVillage.Names.Name
    belongs_to :winner_name, ItTakesAVillage.Names.Name

    field :round, :integer

    timestamps()
  end

  def changeset(comparison, attrs) do
    comparison
    |> cast(attrs, [:name_a_id, :name_b_id, :winner_name_id, :round])
    |> validate_required([:name_a_id, :name_b_id, :round])
    |> validate_winner_is_participant()
  end

  defp validate_winner_is_participant(changeset) do
    winner = get_field(changeset, :winner_name_id)
    name_a = get_field(changeset, :name_a_id)
    name_b = get_field(changeset, :name_b_id)

    if winner != nil and winner != name_a and winner != name_b do
      add_error(changeset, :winner_name_id, "must be one of the compared names")
    else
      changeset
    end
  end
end
