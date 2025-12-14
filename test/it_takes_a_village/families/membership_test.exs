defmodule ItTakesAVillage.Families.MembershipTest do
  use ItTakesAVillage.DataCase, async: true

  alias ItTakesAVillage.Families

  import ItTakesAVillage.FamiliesFixtures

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

  describe "get_membership/1" do
    test "returns membership with preloaded associations" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)

      fetched = Families.get_membership(membership.id)

      assert fetched.id == membership.id
      assert fetched.family_group.family != nil
    end

    test "returns nil for non-existent membership" do
      assert Families.get_membership(Ecto.UUID.generate()) == nil
    end
  end

  describe "move_member/3" do
    test "parent can move member to another group" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family)
      new_user = user_fixture()

      {:ok, _} = Families.join_by_invite_token(new_user, group.invite_token)
      target_membership = Families.get_user_membership(new_user, family)
      actor_membership = Families.get_membership(Families.get_user_membership(owner, family).id)
      parent_group = Families.get_parent_group(family)

      {:ok, updated} = Families.move_member(actor_membership, target_membership, parent_group.id)

      assert updated.family_group_id == parent_group.id
    end

    test "non-parent cannot move members" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family)
      non_parent = user_fixture()
      target_user = user_fixture()

      {:ok, _} = Families.join_by_invite_token(non_parent, group.invite_token)
      {:ok, _} = Families.join_by_invite_token(target_user, group.invite_token)

      actor_membership =
        Families.get_membership(Families.get_user_membership(non_parent, family).id)

      target_membership = Families.get_user_membership(target_user, family)
      parent_group = Families.get_parent_group(family)

      assert {:error, :not_a_parent} =
               Families.move_member(actor_membership, target_membership, parent_group.id)
    end

    test "cannot move last parent out of parent group" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family)

      actor_membership = Families.get_membership(Families.get_user_membership(owner, family).id)

      assert {:error, :last_parent} =
               Families.move_member(actor_membership, actor_membership, group.id)
    end

    test "can move parent when other parents remain" do
      owner = user_fixture()
      family = family_fixture(owner)
      second_parent = user_fixture()
      non_parent_group = group_fixture(family)
      parent_group = Families.get_parent_group(family)

      # Add second parent to parent group
      {:ok, _} = Families.join_by_invite_token(second_parent, parent_group.invite_token)

      actor_membership = Families.get_membership(Families.get_user_membership(owner, family).id)

      {:ok, updated} =
        Families.move_member(actor_membership, actor_membership, non_parent_group.id)

      assert updated.family_group_id == non_parent_group.id
    end

    test "returns error for non-existent target group" do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family)
      new_user = user_fixture()

      {:ok, _} = Families.join_by_invite_token(new_user, group.invite_token)
      target_membership = Families.get_user_membership(new_user, family)
      actor_membership = Families.get_membership(Families.get_user_membership(owner, family).id)

      assert {:error, :group_not_found} =
               Families.move_member(actor_membership, target_membership, Ecto.UUID.generate())
    end
  end
end
