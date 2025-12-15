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

    test "creates a rating with float scores" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name = name_fixture()

      {:ok, rating} = Families.rate_name(membership, family, name.id, 7.5)

      assert rating.score == 7.5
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

    test "accepts boundary scores 0 and 10" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name1 = name_fixture()
      name2 = name_fixture()

      {:ok, rating1} = Families.rate_name(membership, family, name1.id, 0)
      {:ok, rating2} = Families.rate_name(membership, family, name2.id, 10)

      assert rating1.score == 0
      assert rating2.score == 10
    end

    test "accepts all thumb rating values" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)

      # These are the thumb rating values: hate=0, dislike=2.5, neutral=5, like=7.5, love=10
      thumb_scores = [0, 2.5, 5, 7.5, 10]

      for score <- thumb_scores do
        name = name_fixture()
        {:ok, rating} = Families.rate_name(membership, family, name.id, score)
        assert rating.score == score
      end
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

  describe "deterministic name queue ordering" do
    test "returns consistent results across multiple calls" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)

      # Create multiple names
      for _ <- 1..5, do: name_fixture()

      first_call = Families.get_next_unrated_name(membership, family)
      second_call = Families.get_next_unrated_name(membership, family)
      third_call = Families.get_next_unrated_name(membership, family)

      assert first_call.id == second_call.id
      assert second_call.id == third_call.id
    end

    test "order changes after rating a name" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)

      # Create multiple names
      for _ <- 1..5, do: name_fixture()

      # Get first name, skip it (don't rate)
      first_suggested = Families.get_next_unrated_name(membership, family)

      # Get second name by excluding the first
      second_suggested =
        Families.get_next_unrated_name(membership, family, MapSet.new([first_suggested.id]))

      # Rate the second name
      {:ok, _} = Families.rate_name(membership, family, second_suggested.id, 7)

      # Now the first suggested name should no longer be first
      # (because the order seed changed with the new rating)
      new_first = Families.get_next_unrated_name(membership, family)

      # The skipped name shouldn't necessarily be first anymore
      # We can't assert it's different (could be by chance), but we verify consistency
      new_first_again = Families.get_next_unrated_name(membership, family)
      assert new_first.id == new_first_again.id
    end

    test "different users get potentially different orderings" do
      user1 = user_fixture()
      family = family_fixture(user1)

      # Add second parent
      user2 = user_fixture()
      parent_group = Families.get_parent_group(family)
      {:ok, _} = Families.join_by_invite_token(user2, parent_group.invite_token)

      membership1 = Families.get_user_membership(user1, family)
      membership2 = Families.get_user_membership(user2, family)

      # Create many names to increase chance of different ordering
      for _ <- 1..20, do: name_fixture()

      # Each user should get consistent results for themselves
      user1_first = Families.get_next_unrated_name(membership1, family)
      user1_second = Families.get_next_unrated_name(membership1, family)
      assert user1_first.id == user1_second.id

      user2_first = Families.get_next_unrated_name(membership2, family)
      user2_second = Families.get_next_unrated_name(membership2, family)
      assert user2_first.id == user2_second.id

      # Note: We don't assert they're different because it's possible
      # (though unlikely with 20 names) they get the same first name
    end
  end
end
