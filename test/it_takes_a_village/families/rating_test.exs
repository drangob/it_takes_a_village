defmodule ItTakesAVillage.Families.RatingTest do
  use ItTakesAVillage.DataCase, async: true

  alias ItTakesAVillage.Families

  import ItTakesAVillage.FamiliesFixtures

  describe "rate_name/4" do
    test "creates a new rating" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name = name_fixture()

      {:ok, rating} = Families.rate_name(membership, family, name.id, 8)

      assert rating.score == 8
      assert rating.family_membership_id == membership.id
      assert rating.name_id == name.id
    end

    test "updates an existing rating" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name = name_fixture()

      {:ok, _} = Families.rate_name(membership, family, name.id, 5)
      {:ok, rating} = Families.rate_name(membership, family, name.id, 9)

      assert rating.score == 9
      assert Families.count_rated_names(membership) == 1
    end
  end

  describe "list_membership_ratings/1" do
    test "returns ratings for membership with preloaded names" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name1 = name_fixture(%{name: "Alice"})
      name2 = name_fixture(%{name: "Bob"})

      {:ok, _} = Families.rate_name(membership, family, name1.id, 5)
      {:ok, _} = Families.rate_name(membership, family, name2.id, 8)

      ratings = Families.list_membership_ratings(membership)

      assert length(ratings) == 2
      names = Enum.map(ratings, & &1.name.name) |> Enum.sort()
      assert names == ["Alice", "Bob"]
    end

    test "returns empty list when no ratings" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)

      assert Families.list_membership_ratings(membership) == []
    end
  end

  describe "delete_membership_rating/2" do
    test "deletes rating belonging to membership" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name = name_fixture()

      {:ok, rating} = Families.rate_name(membership, family, name.id, 7)

      assert {:ok, _} = Families.delete_membership_rating(membership, rating.id)
      assert Families.get_rating_by_membership(membership.id, name.id) == nil
    end

    test "returns error when rating does not belong to membership" do
      user1 = user_fixture()
      user2 = user_fixture()
      family = family_fixture(user1)
      group = group_fixture(family)
      {:ok, _} = Families.join_by_invite_token(user2, group.invite_token)

      membership1 = Families.get_user_membership(user1, family)
      membership2 = Families.get_user_membership(user2, family)
      name = name_fixture()

      {:ok, rating} = Families.rate_name(membership1, family, name.id, 7)

      # User2 trying to delete User1's rating
      assert {:error, :not_found} = Families.delete_membership_rating(membership2, rating.id)
    end

    test "returns error for non-existent rating" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)

      assert {:error, :not_found} =
               Families.delete_membership_rating(membership, Ecto.UUID.generate())
    end
  end

  describe "get_next_unrated_name/2 for parents" do
    test "returns unrated name for parent" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name = name_fixture()

      next_name = Families.get_next_unrated_name(membership, family)
      assert next_name.id == name.id
    end

    test "returns nil when all names are rated" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name = name_fixture()

      {:ok, _} = Families.rate_name(membership, family, name.id, 7)

      assert is_nil(Families.get_next_unrated_name(membership, family))
    end
  end

  describe "get_next_unrated_name/3 for non-parent groups" do
    test "only returns names above parent threshold" do
      parent = user_fixture()
      family = family_fixture(parent)
      parent_membership = Families.get_user_membership(parent, family)

      # Create a group with 50% threshold
      group = group_fixture(family, %{score_threshold: 50})
      member = user_fixture()
      {:ok, _} = Families.join_by_invite_token(member, group.invite_token)
      member_membership = Families.get_user_membership(member, family)

      high_name = name_fixture(%{name: "HighScore"})
      low_name = name_fixture(%{name: "LowScore"})

      # Parent rates one high, one low
      {:ok, _} = Families.rate_name(parent_membership, family, high_name.id, 8)
      {:ok, _} = Families.rate_name(parent_membership, family, low_name.id, 2)

      # Non-parent member should only see the high-scoring name
      next = Families.get_next_unrated_name(member_membership, family)

      assert next.id == high_name.id
    end

    test "returns nil when no names meet threshold" do
      parent = user_fixture()
      family = family_fixture(parent)
      parent_membership = Families.get_user_membership(parent, family)

      # Create a group with 80% threshold
      group = group_fixture(family, %{score_threshold: 80})
      member = user_fixture()
      {:ok, _} = Families.join_by_invite_token(member, group.invite_token)
      member_membership = Families.get_user_membership(member, family)

      name = name_fixture()

      # Parent rates below threshold
      {:ok, _} = Families.rate_name(parent_membership, family, name.id, 5)

      assert Families.get_next_unrated_name(member_membership, family) == nil
    end

    test "returns nil when not all parents have rated the name" do
      parent1 = user_fixture()
      family = family_fixture(parent1)
      parent1_membership = Families.get_user_membership(parent1, family)

      # Add a second parent
      parent2 = user_fixture()
      parent_group = Families.get_parent_group(family)
      {:ok, _} = Families.join_by_invite_token(parent2, parent_group.invite_token)

      # Create a subgroup with 0% threshold (any score is fine)
      group = group_fixture(family, %{score_threshold: 0})
      member = user_fixture()
      {:ok, _} = Families.join_by_invite_token(member, group.invite_token)
      member_membership = Families.get_user_membership(member, family)

      name = name_fixture()

      # Only parent1 rates the name (parent2 hasn't rated yet)
      {:ok, _} = Families.rate_name(parent1_membership, family, name.id, 10)

      # Subgroup member should NOT see the name until all parents have rated
      assert Families.get_next_unrated_name(member_membership, family) == nil
    end

    test "returns name once all parents have rated" do
      parent1 = user_fixture()
      family = family_fixture(parent1)
      parent1_membership = Families.get_user_membership(parent1, family)

      # Add a second parent
      parent2 = user_fixture()
      parent_group = Families.get_parent_group(family)
      {:ok, _} = Families.join_by_invite_token(parent2, parent_group.invite_token)
      parent2_membership = Families.get_user_membership(parent2, family)

      # Create a subgroup with 50% threshold
      group = group_fixture(family, %{score_threshold: 50})
      member = user_fixture()
      {:ok, _} = Families.join_by_invite_token(member, group.invite_token)
      member_membership = Families.get_user_membership(member, family)

      name = name_fixture()

      # Parent1 rates the name high
      {:ok, _} = Families.rate_name(parent1_membership, family, name.id, 8)

      # Still not visible (only 1 of 2 parents rated)
      assert Families.get_next_unrated_name(member_membership, family) == nil

      # Parent2 also rates (above threshold)
      {:ok, _} = Families.rate_name(parent2_membership, family, name.id, 7)

      # Now subgroup member should see the name
      next = Families.get_next_unrated_name(member_membership, family)
      assert next.id == name.id
    end
  end
end
