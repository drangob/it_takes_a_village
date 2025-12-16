defmodule ItTakesAVillage.Families.GroupTest do
  use ItTakesAVillage.DataCase, async: true

  alias ItTakesAVillage.Families

  import ItTakesAVillage.FamiliesFixtures

  describe "create_group/2" do
    test "creates a non-parent group with invite token" do
      user = user_fixture()
      family = family_fixture(user)

      {:ok, group} = Families.create_group(family, %{name: "Grandparents", score_threshold: 60})

      assert group.name == "Grandparents"
      assert group.score_threshold == 60
      assert group.is_parent_group == false
      assert group.invite_token != nil
    end

    test "returns error with invalid attrs" do
      user = user_fixture()
      family = family_fixture(user)

      {:error, changeset} = Families.create_group(family, %{name: ""})

      assert %{name: ["can't be blank"]} = errors_on(changeset)
    end

    test "validates score_threshold range" do
      user = user_fixture()
      family = family_fixture(user)

      {:error, changeset} = Families.create_group(family, %{name: "Test", score_threshold: 101})

      assert %{score_threshold: ["must be less than or equal to 100"]} = errors_on(changeset)
    end
  end

  describe "update_group/2" do
    test "updates group name and threshold" do
      user = user_fixture()
      family = family_fixture(user)
      group = group_fixture(family, %{name: "Original", score_threshold: 50})

      {:ok, updated, _purged} =
        Families.update_group(group, %{name: "Updated", score_threshold: 75})

      assert updated.name == "Updated"
      assert updated.score_threshold == 75
    end

    test "purges ratings below threshold when option is set" do
      # Setup: parent rates two names, one high (8) one low (3)
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family, %{score_threshold: 50})

      owner_membership = Families.get_user_membership(owner, family)
      name_high = name_fixture()
      name_low = name_fixture()

      {:ok, _} = Families.rate_name(owner_membership, family, name_high.id, 8)
      {:ok, _} = Families.rate_name(owner_membership, family, name_low.id, 3)

      # Non-parent joins and rates both names
      non_parent = user_fixture()
      {:ok, _} = Families.join_by_invite_token(non_parent, group.invite_token)
      np_membership = Families.get_user_membership(non_parent, family)

      {:ok, _} = Families.rate_name(np_membership, family, name_high.id, 7)
      {:ok, _} = Families.rate_name(np_membership, family, name_low.id, 6)

      assert Families.count_rated_names(np_membership) == 2

      # Update threshold to 50% and purge - name_low (score 3 = 30%) should be purged
      {:ok, _, purged_count} =
        Families.update_group(group, %{score_threshold: 50}, purge_below_threshold: true)

      assert purged_count == 1

      # Non-parent's rating for the low-scored name should be deleted
      assert Families.get_rating_by_membership(np_membership.id, name_low.id) == nil
      # But rating for high-scored name should remain
      assert Families.get_rating_by_membership(np_membership.id, name_high.id) != nil
    end

    test "does not purge ratings when option is false" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family, %{score_threshold: 30})

      owner_membership = Families.get_user_membership(owner, family)
      name = name_fixture()
      {:ok, _} = Families.rate_name(owner_membership, family, name.id, 2)

      non_parent = user_fixture()
      {:ok, _} = Families.join_by_invite_token(non_parent, group.invite_token)
      np_membership = Families.get_user_membership(non_parent, family)
      {:ok, _} = Families.rate_name(np_membership, family, name.id, 5)

      # Update threshold to 50% but don't purge
      {:ok, _, purged_count} =
        Families.update_group(group, %{score_threshold: 50}, purge_below_threshold: false)

      assert purged_count == nil

      # Rating should still exist
      assert Families.get_rating_by_membership(np_membership.id, name.id) != nil
    end
  end

  describe "purge_group_ratings_below_threshold/1" do
    test "deletes ratings for names below parent threshold" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family, %{score_threshold: 60})

      owner_membership = Families.get_user_membership(owner, family)
      name_above = name_fixture()
      name_below = name_fixture()

      # Parent rates: above threshold (7/10 = 70%) and below (4/10 = 40%)
      {:ok, _} = Families.rate_name(owner_membership, family, name_above.id, 7)
      {:ok, _} = Families.rate_name(owner_membership, family, name_below.id, 4)

      non_parent = user_fixture()
      {:ok, _} = Families.join_by_invite_token(non_parent, group.invite_token)
      np_membership = Families.get_user_membership(non_parent, family)

      {:ok, _} = Families.rate_name(np_membership, family, name_above.id, 8)
      {:ok, _} = Families.rate_name(np_membership, family, name_below.id, 9)

      count = Families.purge_group_ratings_below_threshold(group)

      assert count == 1
      assert Families.get_rating_by_membership(np_membership.id, name_below.id) == nil
      assert Families.get_rating_by_membership(np_membership.id, name_above.id) != nil
    end

    test "does not affect parent ratings" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family, %{score_threshold: 80})

      owner_membership = Families.get_user_membership(owner, family)
      name = name_fixture()
      {:ok, _} = Families.rate_name(owner_membership, family, name.id, 5)

      count = Families.purge_group_ratings_below_threshold(group)

      assert count == 0
      assert Families.get_rating_by_membership(owner_membership.id, name.id) != nil
    end
  end

  describe "count_ratings_below_threshold/2" do
    test "returns count of ratings that would be purged" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family, %{score_threshold: 50})

      owner_membership = Families.get_user_membership(owner, family)
      name_high = name_fixture()
      name_low = name_fixture()

      # Parent rates: high (8/10 = 80%) and low (3/10 = 30%)
      {:ok, _} = Families.rate_name(owner_membership, family, name_high.id, 8)
      {:ok, _} = Families.rate_name(owner_membership, family, name_low.id, 3)

      # Non-parent joins and rates both names
      non_parent = user_fixture()
      {:ok, _} = Families.join_by_invite_token(non_parent, group.invite_token)
      np_membership = Families.get_user_membership(non_parent, family)

      {:ok, _} = Families.rate_name(np_membership, family, name_high.id, 7)
      {:ok, _} = Families.rate_name(np_membership, family, name_low.id, 6)

      # At 50% threshold, name_low (30%) is below - 1 rating would be purged
      assert Families.count_ratings_below_threshold(group, 50) == 1

      # At 90% threshold, both names are below - 2 ratings would be purged
      assert Families.count_ratings_below_threshold(group, 90) == 2

      # At 20% threshold, no names are below - 0 ratings would be purged
      assert Families.count_ratings_below_threshold(group, 20) == 0

      # Verify no ratings were actually deleted
      assert Families.count_rated_names(np_membership) == 2
    end

    test "does not count parent ratings" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family, %{score_threshold: 50})

      owner_membership = Families.get_user_membership(owner, family)
      name = name_fixture()

      # Parent rates low (2/10 = 20%)
      {:ok, _} = Families.rate_name(owner_membership, family, name.id, 2)

      # Count should be 0 - parent ratings are never counted for purge
      assert Families.count_ratings_below_threshold(group, 50) == 0
    end
  end

  describe "get_name_ratings_by_groups/2" do
    test "returns ratings from members in specified groups" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family, %{score_threshold: 50})

      owner_membership = Families.get_user_membership(owner, family)
      parent_group = Families.get_parent_group(family)
      name = name_fixture()

      # Parent rates the name
      {:ok, _} = Families.rate_name(owner_membership, family, name.id, 8)

      # Non-parent joins and rates
      non_parent =
        user_fixture(%{name: "Test User", avatar_url: "https://example.com/avatar.jpg"})

      {:ok, _} = Families.join_by_invite_token(non_parent, group.invite_token)
      np_membership = Families.get_user_membership(non_parent, family)
      {:ok, _} = Families.rate_name(np_membership, family, name.id, 7)

      # Get ratings from both groups
      ratings = Families.get_name_ratings_by_groups(name.id, [parent_group.id, group.id])

      assert length(ratings) == 2

      # Check parent rating (should be first due to ordering)
      parent_rating = Enum.find(ratings, &(&1.user_email == owner.email))
      assert parent_rating.score == 8
      assert parent_rating.group_name == parent_group.name

      # Check non-parent rating
      np_rating = Enum.find(ratings, &(&1.user_email == non_parent.email))
      assert np_rating.score == 7
      assert np_rating.user_name == "Test User"
      assert np_rating.avatar_url == "https://example.com/avatar.jpg"
      assert np_rating.group_name == group.name
    end

    test "filters to only specified groups" do
      owner = user_fixture()
      family = family_fixture(owner)
      group1 = group_fixture(family, %{name: "Group 1"})
      group2 = group_fixture(family, %{name: "Group 2"})

      name = name_fixture()

      # User in group1 rates
      user1 = user_fixture()
      {:ok, _} = Families.join_by_invite_token(user1, group1.invite_token)
      m1 = Families.get_user_membership(user1, family)
      {:ok, _} = Families.rate_name(m1, family, name.id, 6)

      # User in group2 rates
      user2 = user_fixture()
      {:ok, _} = Families.join_by_invite_token(user2, group2.invite_token)
      m2 = Families.get_user_membership(user2, family)
      {:ok, _} = Families.rate_name(m2, family, name.id, 9)

      # Only get ratings from group1
      ratings = Families.get_name_ratings_by_groups(name.id, [group1.id])

      assert length(ratings) == 1
      assert hd(ratings).score == 6
      assert hd(ratings).group_name == "Group 1"
    end

    test "returns empty list when no ratings exist" do
      owner = user_fixture()
      family = family_fixture(owner)
      parent_group = Families.get_parent_group(family)
      name = name_fixture()

      ratings = Families.get_name_ratings_by_groups(name.id, [parent_group.id])

      assert ratings == []
    end
  end

  describe "delete_group/1" do
    test "deletes a non-parent group" do
      user = user_fixture()
      family = family_fixture(user)
      group = group_fixture(family)

      assert {:ok, _} = Families.delete_group(group)
    end

    test "returns error when deleting parent group" do
      user = user_fixture()
      family = family_fixture(user)
      parent_group = Families.get_parent_group(family)

      assert {:error, :cannot_delete_parent_group} = Families.delete_group(parent_group)
    end
  end
end
