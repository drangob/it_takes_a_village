defmodule ItTakesAVillage.Repo.Migrations.CreateFinetuneTables do
  use Ecto.Migration

  def change do
    create table(:family_finetune_names, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :family_id, references(:families, type: :binary_id, on_delete: :delete_all), null: false
      add :name_id, references(:names, type: :binary_id, on_delete: :delete_all), null: false

      add :added_by_id, references(:family_memberships, type: :binary_id, on_delete: :nilify_all)

      timestamps()
    end

    create unique_index(:family_finetune_names, [:family_id, :name_id])
    create index(:family_finetune_names, [:family_id])

    create table(:family_finetune_comparisons, primary_key: false) do
      add :id, :binary_id, primary_key: true

      add :family_membership_id,
          references(:family_memberships, type: :binary_id, on_delete: :delete_all),
          null: false

      add :name_a_id, references(:names, type: :binary_id, on_delete: :delete_all), null: false
      add :name_b_id, references(:names, type: :binary_id, on_delete: :delete_all), null: false
      add :winner_name_id, references(:names, type: :binary_id, on_delete: :delete_all)

      add :round, :integer, null: false

      timestamps()
    end

    create index(:family_finetune_comparisons, [:family_membership_id])
    create index(:family_finetune_comparisons, [:family_membership_id, :round])
  end
end
