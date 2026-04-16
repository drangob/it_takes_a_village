defmodule ItTakesAVillage.Families.FinetuningTest do
  use ItTakesAVillage.DataCase, async: true

  alias ItTakesAVillage.Families
  alias ItTakesAVillage.Families.Finetuning
  alias ItTakesAVillage.Families.Finetuning.{Elo, Pairing}

  import ItTakesAVillage.FamiliesFixtures
  import ItTakesAVillage.NamesFixtures

  describe "pool management" do
    test "add_to_pool and list_pool_names" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name = name_fixture()

      assert Finetuning.list_pool_names(family.id) == []

      {:ok, _} = Finetuning.add_to_pool(family.id, name.id, membership.id)

      pool = Finetuning.list_pool_names(family.id)
      assert length(pool) == 1
      assert hd(pool).name_id == name.id
    end

    test "remove_from_pool removes entry" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name = name_fixture()

      {:ok, _} = Finetuning.add_to_pool(family.id, name.id, membership.id)
      {:ok, _} = Finetuning.remove_from_pool(family.id, name.id)

      assert Finetuning.list_pool_names(family.id) == []
    end

    test "duplicate add returns error" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name = name_fixture()

      {:ok, _} = Finetuning.add_to_pool(family.id, name.id, membership.id)
      assert {:error, _} = Finetuning.add_to_pool(family.id, name.id, membership.id)
    end

    test "in_pool? returns correct status" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name = name_fixture()

      refute Finetuning.in_pool?(family.id, name.id)
      {:ok, _} = Finetuning.add_to_pool(family.id, name.id, membership.id)
      assert Finetuning.in_pool?(family.id, name.id)
    end
  end

  describe "comparisons and Elo" do
    test "record_comparison stores a comparison" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name_a = name_fixture()
      name_b = name_fixture()

      {:ok, _} =
        Finetuning.record_comparison(membership.id, family.id, %{
          name_a_id: name_a.id,
          name_b_id: name_b.id,
          winner_name_id: name_a.id,
          round: 1
        })

      comparisons = Finetuning.list_comparisons(membership.id)
      assert length(comparisons) == 1
    end

    test "compute_elo produces ratings from comparisons" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name_a = name_fixture()
      name_b = name_fixture()

      {:ok, _} =
        Finetuning.record_comparison(membership.id, family.id, %{
          name_a_id: name_a.id,
          name_b_id: name_b.id,
          winner_name_id: name_a.id,
          round: 1
        })

      ratings = Finetuning.compute_elo(membership.id, [name_a.id, name_b.id])

      assert ratings[name_a.id] > Elo.base_rating()
      assert ratings[name_b.id] < Elo.base_rating()
    end

    test "compute_stats includes win/loss/draw counts" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name_a = name_fixture()
      name_b = name_fixture()

      # A wins
      {:ok, _} =
        Finetuning.record_comparison(membership.id, family.id, %{
          name_a_id: name_a.id,
          name_b_id: name_b.id,
          winner_name_id: name_a.id,
          round: 1
        })

      # Draw
      {:ok, _} =
        Finetuning.record_comparison(membership.id, family.id, %{
          name_a_id: name_a.id,
          name_b_id: name_b.id,
          winner_name_id: nil,
          round: 1
        })

      stats = Finetuning.compute_stats(membership.id, [name_a.id, name_b.id])

      assert stats[name_a.id].wins == 1
      assert stats[name_a.id].losses == 0
      assert stats[name_a.id].draws == 1
      assert stats[name_b.id].wins == 0
      assert stats[name_b.id].losses == 1
      assert stats[name_b.id].draws == 1
    end

    test "current_round returns max round" do
      user = user_fixture()
      family = family_fixture(user)
      membership = Families.get_user_membership(user, family)
      name_a = name_fixture()
      name_b = name_fixture()

      assert Finetuning.current_round(membership.id) == 0

      {:ok, _} =
        Finetuning.record_comparison(membership.id, family.id, %{
          name_a_id: name_a.id,
          name_b_id: name_b.id,
          winner_name_id: name_a.id,
          round: 3
        })

      assert Finetuning.current_round(membership.id) == 3
    end
  end

  describe "Elo module" do
    test "beating a higher-rated name gains more points" do
      # Name A starts at 1500, name B starts at 1500
      # A beats B once, then we check the gap
      pool = ["a", "b"]

      comparisons_1 = [
        %{name_a_id: "a", name_b_id: "b", winner_name_id: "a"}
      ]

      ratings = Elo.compute(comparisons_1, pool)
      gap_1 = ratings["a"] - ratings["b"]

      # Now imagine A already had a big lead — a second win should gain less
      comparisons_2 = comparisons_1 ++ [%{name_a_id: "a", name_b_id: "b", winner_name_id: "a"}]
      ratings_2 = Elo.compute(comparisons_2, pool)
      gap_2 = ratings_2["a"] - ratings_2["b"]

      # The second win should add less to the gap than the first
      assert gap_2 - gap_1 < gap_1
    end

    test "draw moves ratings toward average" do
      pool = ["a", "b"]

      # Give A a lead first
      comparisons = [
        %{name_a_id: "a", name_b_id: "b", winner_name_id: "a"},
        %{name_a_id: "a", name_b_id: "b", winner_name_id: nil}
      ]

      ratings = Elo.compute(comparisons, pool)

      # After draw, ratings should be closer than after just the win
      win_only = Elo.compute([hd(comparisons)], pool)
      gap_after_draw = abs(ratings["a"] - ratings["b"])
      gap_after_win = abs(win_only["a"] - win_only["b"])

      assert gap_after_draw < gap_after_win
    end

    test "removing a name from the pool preserves other names' Elo" do
      # Replaying the full comparison history means that dropping a name from
      # the pool must not rewrite the surviving names' ratings.
      comparisons = [
        %{name_a_id: "a", name_b_id: "b", winner_name_id: "a", round: 1},
        %{name_a_id: "a", name_b_id: "c", winner_name_id: "a", round: 1},
        %{name_a_id: "b", name_b_id: "c", winner_name_id: "b", round: 2}
      ]

      full = Elo.compute(comparisons, ["a", "b", "c"])
      after_removal = Elo.compute(comparisons, ["a", "b"])

      assert_in_delta full["a"], after_removal["a"], 1.0e-9
      assert_in_delta full["b"], after_removal["b"], 1.0e-9
      refute Map.has_key?(after_removal, "c")
    end

    test "compute_stats preserves W/L counts when a name is removed from the pool" do
      comparisons = [
        %{name_a_id: "a", name_b_id: "b", winner_name_id: "a", round: 1},
        %{name_a_id: "a", name_b_id: "c", winner_name_id: "a", round: 1},
        %{name_a_id: "b", name_b_id: "c", winner_name_id: "b", round: 2}
      ]

      full = Elo.compute_stats(comparisons, ["a", "b", "c"])
      after_removal = Elo.compute_stats(comparisons, ["a", "b"])

      # b's record (1W, 1L from matches vs a and c) stays intact even after c is removed.
      assert full["b"].wins == after_removal["b"].wins
      assert full["b"].losses == after_removal["b"].losses
      assert_in_delta full["b"].elo, after_removal["b"].elo, 1.0e-9
      refute Map.has_key?(after_removal, "c")
    end
  end

  describe "Pairing module" do
    test "generates correct number of pairs" do
      pool = ["a", "b", "c", "d"]
      pairs = Pairing.generate(pool, nil)

      assert length(pairs) == 2
    end

    test "generates pairs for odd pool size" do
      pool = ["a", "b", "c"]
      pairs = Pairing.generate(pool, nil)

      # 3 names: 1 regular pair + 1 extra for the odd name
      assert length(pairs) == 2
    end

    test "every name appears at least once" do
      pool = ["a", "b", "c", "d"]
      pairs = Pairing.generate(pool, nil)

      all_names =
        pairs
        |> Enum.flat_map(fn {a, b} -> [a, b] end)
        |> MapSet.new()

      assert MapSet.equal?(all_names, MapSet.new(pool))
    end

    test "returns empty for fewer than 2 names" do
      assert Pairing.generate(["a"], nil) == []
      assert Pairing.generate([], nil) == []
    end
  end
end
