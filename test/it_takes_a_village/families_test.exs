defmodule ItTakesAVillage.FamiliesTest do
  use ItTakesAVillage.DataCase, async: true

  alias ItTakesAVillage.Families

  import ItTakesAVillage.FamiliesFixtures

  describe "create_family/2" do
    test "creates a family with parent group and membership" do
      user = user_fixture()
      {:ok, family} = Families.create_family(user, %{name: "Test Family"})

      assert family.name == "Test Family"
      assert family.created_by_id == user.id

      # Should have a parent group
      groups = family.groups
      assert length(groups) == 1
      [parent_group] = groups
      assert parent_group.is_parent_group == true
      assert parent_group.name == "Parents"

      # User should be a member
      assert Families.user_has_family?(user)
    end

    test "returns error with invalid attrs" do
      user = user_fixture()
      {:error, changeset} = Families.create_family(user, %{name: ""})

      assert %{name: ["can't be blank"]} = errors_on(changeset)
    end
  end

  describe "list_user_families/1" do
    test "returns families the user is a member of" do
      user = user_fixture()
      family = family_fixture(user)

      families = Families.list_user_families(user)
      assert length(families) == 1
      assert hd(families).id == family.id
    end

    test "returns empty list for user with no families" do
      user = user_fixture()
      assert Families.list_user_families(user) == []
    end
  end

  describe "user_has_family?/1" do
    test "returns true when user has a family" do
      user = user_fixture()
      _family = family_fixture(user)

      assert Families.user_has_family?(user)
    end

    test "returns false when user has no family" do
      user = user_fixture()
      refute Families.user_has_family?(user)
    end
  end

  describe "join_by_invite_token/2" do
    test "adds user to group with valid token" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family)
      new_user = user_fixture()

      {:ok, membership} = Families.join_by_invite_token(new_user, group.invite_token)

      assert membership.user_id == new_user.id
      assert membership.family_group_id == group.id
    end

    test "returns error for invalid token" do
      user = user_fixture()
      assert {:error, :invalid_token} = Families.join_by_invite_token(user, "invalid_token")
    end

    test "returns error when already a member" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family)
      new_user = user_fixture()

      {:ok, _} = Families.join_by_invite_token(new_user, group.invite_token)

      assert {:error, :already_member} =
               Families.join_by_invite_token(new_user, group.invite_token)
    end
  end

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

  describe "get_next_unrated_name/2" do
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

  describe "leave_family/2" do
    test "removes user from family" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family)
      new_user = user_fixture()

      {:ok, _} = Families.join_by_invite_token(new_user, group.invite_token)
      assert :ok = Families.leave_family(new_user, family)
      refute Families.get_user_membership(new_user, family)
    end

    test "returns error when user is last parent" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family)
      new_user = user_fixture()

      # Add another member so owner isn't last member overall
      {:ok, _} = Families.join_by_invite_token(new_user, group.invite_token)

      assert {:error, :last_parent} = Families.leave_family(owner, family)
    end

    test "returns error when user is last member" do
      owner = user_fixture()
      family = family_fixture(owner)

      assert {:error, :last_member} = Families.leave_family(owner, family)
    end

    test "cascades deletion of user's ratings" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family)
      new_user = user_fixture()

      {:ok, _} = Families.join_by_invite_token(new_user, group.invite_token)
      membership = Families.get_user_membership(new_user, family)
      name = name_fixture()

      {:ok, _rating} = Families.rate_name(membership, family, name.id, 8)
      assert Families.count_rated_names(membership) == 1

      :ok = Families.leave_family(new_user, family)

      # Ratings should be deleted via membership cascade
      assert Families.get_rating_by_membership(membership.id, name.id) == nil
    end
  end

  describe "delete_family/2" do
    test "deletes family when user is sole parent member" do
      owner = user_fixture()
      family = family_fixture(owner)

      assert {:ok, _} = Families.delete_family(owner, family)
      assert Families.list_user_families(owner) == []
    end

    test "returns error when other members exist" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family)
      new_user = user_fixture()

      {:ok, _} = Families.join_by_invite_token(new_user, group.invite_token)

      assert {:error, :has_other_members} = Families.delete_family(owner, family)
    end

    test "cascades deletion of all ratings in family" do
      owner = user_fixture()
      family = family_fixture(owner)
      membership = Families.get_user_membership(owner, family)
      name = name_fixture()

      {:ok, _rating} = Families.rate_name(membership, family, name.id, 7)
      assert Families.count_rated_names(membership) == 1

      {:ok, _} = Families.delete_family(owner, family)

      # Ratings should be deleted via family cascade
      assert Families.get_rating_by_membership(membership.id, name.id) == nil
    end
  end

  describe "remove_member/1" do
    test "cascades deletion of member's ratings" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family)
      new_user = user_fixture()

      {:ok, membership} = Families.join_by_invite_token(new_user, group.invite_token)
      name = name_fixture()

      {:ok, _rating} = Families.rate_name(membership, family, name.id, 9)
      assert Families.count_rated_names(membership) == 1

      {:ok, _} = Families.remove_member(membership)

      # Ratings should be deleted via membership cascade
      assert Families.get_rating_by_membership(membership.id, name.id) == nil
    end
  end
end
