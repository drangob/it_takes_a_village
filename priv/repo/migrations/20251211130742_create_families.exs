defmodule ItTakesAVillage.Repo.Migrations.CreateFamilies do
  use Ecto.Migration

  def change do
    create table(:families, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :created_by_id, references(:users, type: :binary_id, on_delete: :nilify_all)

      timestamps()
    end

    create index(:families, [:created_by_id])

    create table(:family_groups, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :score_threshold, :integer, null: false, default: 0
      add :is_parent_group, :boolean, null: false, default: false
      add :invite_token, :string, null: false
      add :family_id, references(:families, type: :binary_id, on_delete: :delete_all), null: false

      timestamps()
    end

    create index(:family_groups, [:family_id])
    create unique_index(:family_groups, [:invite_token])

    create table(:family_memberships, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false

      add :family_group_id, references(:family_groups, type: :binary_id, on_delete: :delete_all),
        null: false

      timestamps()
    end

    create index(:family_memberships, [:user_id])
    create index(:family_memberships, [:family_group_id])
    create unique_index(:family_memberships, [:user_id, :family_group_id])

    create table(:family_name_ratings, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :score, :integer, null: false
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :name_id, references(:names, type: :binary_id, on_delete: :delete_all), null: false
      add :family_id, references(:families, type: :binary_id, on_delete: :delete_all), null: false

      timestamps()
    end

    create index(:family_name_ratings, [:user_id])
    create index(:family_name_ratings, [:name_id])
    create index(:family_name_ratings, [:family_id])
    create unique_index(:family_name_ratings, [:user_id, :name_id, :family_id])
  end
end
