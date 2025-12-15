defmodule ItTakesAVillage.Repo.Migrations.ChangeScoreToFloat do
  use Ecto.Migration

  def up do
    alter table(:family_name_ratings) do
      modify :score, :float, from: :integer
    end

    # Convert existing integer scores to proper decimal values
    # 0 -> 0, 3 -> 2.5, 5 -> 5, 8 -> 7.5, 10 -> 10
    execute("""
    UPDATE family_name_ratings
    SET score = CASE score
      WHEN 0 THEN 0
      WHEN 3 THEN 2.5
      WHEN 5 THEN 5
      WHEN 8 THEN 7.5
      WHEN 10 THEN 10
      ELSE score
    END
    """)

    # Add check constraint to ensure score is between 0 and 10
    create constraint(:family_name_ratings, :score_range, check: "score >= 0 AND score <= 10")
  end

  def down do
    drop constraint(:family_name_ratings, :score_range)

    # Convert decimal scores back to integers
    execute("""
    UPDATE family_name_ratings
    SET score = CASE score
      WHEN 0 THEN 0
      WHEN 2.5 THEN 3
      WHEN 5 THEN 5
      WHEN 7.5 THEN 8
      WHEN 10 THEN 10
      ELSE ROUND(score)
    END
    """)

    alter table(:family_name_ratings) do
      modify :score, :integer, from: :float
    end
  end
end
