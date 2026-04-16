defmodule ItTakesAVillage.Repo.Migrations.AddBabyGenderToFamilies do
  use Ecto.Migration

  def change do
    alter table(:families) do
      add :baby_gender, :name_gender
    end
  end
end
