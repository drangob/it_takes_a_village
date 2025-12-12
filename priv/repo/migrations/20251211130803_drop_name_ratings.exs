defmodule ItTakesAVillage.Repo.Migrations.DropNameRatings do
  use Ecto.Migration

  def up do
    drop table(:name_ratings)
  end

  def down do
    create table(:name_ratings, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :score, :integer, null: false
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false
      add :name_id, references(:names, type: :binary_id, on_delete: :delete_all), null: false

      timestamps()
    end

    create unique_index(:name_ratings, [:user_id, :name_id])
    create index(:name_ratings, [:user_id])
    create index(:name_ratings, [:name_id])
  end
end
