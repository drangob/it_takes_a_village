defmodule ItTakesAVillage.Repo.Migrations.CreateUsers do
  use Ecto.Migration

  def change do
    create table(:users, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :clerk_id, :string, null: false
      add :email, :string, null: false
      add :name, :string
      add :avatar_url, :string

      timestamps()
    end

    create unique_index(:users, [:clerk_id])
    create index(:users, [:email])
  end
end
