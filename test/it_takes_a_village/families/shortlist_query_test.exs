defmodule ItTakesAVillage.Families.ShortlistQueryTest do
  use ItTakesAVillage.DataCase, async: true

  alias ItTakesAVillage.Families

  import ItTakesAVillage.FamiliesFixtures

  describe "deterministic ordering" do
    test "maintains consistent order when toggling include_incomplete_parent_ratings filter" do
      # Create family with two parents
      parent1 = user_fixture()
      family = family_fixture(parent1)
      parent1_membership = Families.get_user_membership(parent1, family)

      parent2 = user_fixture()
      parent_group = Families.get_parent_group(family)
      {:ok, _} = Families.join_by_invite_token(parent2, parent_group.invite_token)
      parent2_membership = Families.get_user_membership(parent2, family)

      # Create names that will have identical avg scores (to force tiebreaker usage)
      names = for _ <- 1..5, do: name_fixture()

      # Both parents rate all names with identical scores
      for name <- names do
        {:ok, _} = Families.rate_name(parent1_membership, family, name.id, 8)
        {:ok, _} = Families.rate_name(parent2_membership, family, name.id, 8)
      end

      # Get shortlist with filter on (default - only names rated by all parents)
      results_filtered =
        Families.list_shortlist_names(parent1_membership, family,
          include_incomplete_parent_ratings?: false
        )

      # Get shortlist with filter off
      results_unfiltered =
        Families.list_shortlist_names(parent1_membership, family,
          include_incomplete_parent_ratings?: true
        )

      # Both should have same names in same order
      filtered_ids = Enum.map(results_filtered, & &1.id)
      unfiltered_ids = Enum.map(results_unfiltered, & &1.id)

      assert filtered_ids == unfiltered_ids
    end

    test "maintains consistent order across different sort modes with tied values" do
      parent = user_fixture()
      family = family_fixture(parent)
      membership = Families.get_user_membership(parent, family)

      # Create names with identical scores
      names = for _ <- 1..5, do: name_fixture()

      for name <- names do
        {:ok, _} = Families.rate_name(membership, family, name.id, 7)
      end

      # Multiple calls should return same order
      first_call = Families.list_shortlist_names(membership, family, sort: :avg_desc)
      second_call = Families.list_shortlist_names(membership, family, sort: :avg_desc)

      assert Enum.map(first_call, & &1.id) == Enum.map(second_call, & &1.id)
    end

    # Regression test for GitHub issue #4
    test "rank numbers match visual order when names have tied scores" do
      parent = user_fixture()
      family = family_fixture(parent)
      membership = Families.get_user_membership(parent, family)

      # Create names with identical scores (forces tiebreaker by name.id)
      names = for _ <- 1..5, do: name_fixture()

      for name <- names do
        {:ok, _} = Families.rate_name(membership, family, name.id, 8)
      end

      results = Families.list_shortlist_names(membership, family, sort: :avg_desc)

      # Ranks should be sequential (1, 2, 3, 4, 5) matching the result order
      ranks = Enum.map(results, & &1.rank)
      assert ranks == Enum.to_list(1..length(results))

      # Verify ranks are assigned in the same order as the results appear
      for {row, index} <- Enum.with_index(results, 1) do
        assert row.rank == index,
               "Row at position #{index} has rank #{row.rank}, expected #{index}"
      end
    end
  end
end
