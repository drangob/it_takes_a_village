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

      {:ok, updated} = Families.update_group(group, %{name: "Updated", score_threshold: 75})

      assert updated.name == "Updated"
      assert updated.score_threshold == 75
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
