defmodule ItTakesAVillage.Families.FamilyTest do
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

  describe "user_has_multiple_families?/1" do
    test "returns true when user belongs to multiple families" do
      user = user_fixture()
      _family1 = family_fixture(user)
      _family2 = family_fixture(user)

      assert Families.user_has_multiple_families?(user)
    end

    test "returns false when user has one family" do
      user = user_fixture()
      _family = family_fixture(user)

      refute Families.user_has_multiple_families?(user)
    end

    test "returns false when user has no families" do
      user = user_fixture()

      refute Families.user_has_multiple_families?(user)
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
end
