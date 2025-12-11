defmodule ItTakesAVillage.Repo.Migrations.CreateNames do
  use Ecto.Migration

  def change do
    execute "CREATE TYPE name_gender AS ENUM ('male', 'female', 'neutral')",
            "DROP TYPE name_gender"

    create table(:names, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :gender, :name_gender, null: false

      timestamps()
    end

    create unique_index(:names, [:name, :gender])
    create index(:names, [:gender])
  end
end
