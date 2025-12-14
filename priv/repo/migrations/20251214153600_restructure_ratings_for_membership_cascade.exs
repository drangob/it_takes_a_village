defmodule ItTakesAVillage.Repo.Migrations.RestructureRatingsForMembershipCascade do
  use Ecto.Migration

  def up do
    # Step 1: Add family_id to family_memberships (denormalized for unique constraint)
    alter table(:family_memberships) do
      add :family_id, references(:families, type: :binary_id, on_delete: :delete_all)
    end

    # Populate family_id from the family_group relationship
    execute """
    UPDATE family_memberships
    SET family_id = family_groups.family_id
    FROM family_groups
    WHERE family_memberships.family_group_id = family_groups.id
    """

    # Make it non-null now that it's populated
    alter table(:family_memberships) do
      modify :family_id, :binary_id, null: false
    end

    # Add unique constraint: one membership per user per family
    create unique_index(:family_memberships, [:user_id, :family_id])

    # Step 2: Add family_membership_id to family_name_ratings
    alter table(:family_name_ratings) do
      add :family_membership_id,
          references(:family_memberships, type: :binary_id, on_delete: :delete_all)
    end

    # Populate family_membership_id from existing user_id + family_id
    execute """
    UPDATE family_name_ratings
    SET family_membership_id = family_memberships.id
    FROM family_memberships
    WHERE family_name_ratings.user_id = family_memberships.user_id
      AND family_name_ratings.family_id = family_memberships.family_id
    """

    # Delete any orphaned ratings (where membership no longer exists)
    execute """
    DELETE FROM family_name_ratings
    WHERE family_membership_id IS NULL
    """

    # Make family_membership_id non-null
    alter table(:family_name_ratings) do
      modify :family_membership_id, :binary_id, null: false
    end

    # Step 3: Drop old columns and constraints from ratings
    drop index(:family_name_ratings, [:user_id])
    drop index(:family_name_ratings, [:family_id])
    drop unique_index(:family_name_ratings, [:user_id, :name_id, :family_id])

    alter table(:family_name_ratings) do
      remove :user_id
      remove :family_id
    end

    # Add new unique constraint and index
    create unique_index(:family_name_ratings, [:family_membership_id, :name_id])
    create index(:family_name_ratings, [:family_membership_id])
  end

  def down do
    # Restore user_id and family_id to ratings
    alter table(:family_name_ratings) do
      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all)
      add :family_id, references(:families, type: :binary_id, on_delete: :delete_all)
    end

    # Populate from membership
    execute """
    UPDATE family_name_ratings
    SET user_id = family_memberships.user_id,
        family_id = family_memberships.family_id
    FROM family_memberships
    WHERE family_name_ratings.family_membership_id = family_memberships.id
    """

    # Make non-null
    alter table(:family_name_ratings) do
      modify :user_id, :binary_id, null: false
      modify :family_id, :binary_id, null: false
    end

    # Restore old indexes
    drop unique_index(:family_name_ratings, [:family_membership_id, :name_id])
    drop index(:family_name_ratings, [:family_membership_id])

    alter table(:family_name_ratings) do
      remove :family_membership_id
    end

    create index(:family_name_ratings, [:user_id])
    create index(:family_name_ratings, [:family_id])
    create unique_index(:family_name_ratings, [:user_id, :name_id, :family_id])

    # Remove family_id from memberships
    drop unique_index(:family_memberships, [:user_id, :family_id])

    alter table(:family_memberships) do
      remove :family_id
    end
  end
end
