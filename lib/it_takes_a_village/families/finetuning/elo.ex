defmodule ItTakesAVillage.Families.Finetuning.Elo do
  @moduledoc """
  Computes Elo ratings from a sequence of head-to-head comparisons.

  Elo ratings start at 1500 for each name. After each comparison, the winner
  gains points and the loser loses points. The magnitude depends on the expected
  outcome — beating a higher-rated name gains more than beating a lower-rated one.

  Draws move both ratings toward the average of the two.

  Ratings are computed by replaying the full comparison history (not stored).
  This keeps the data model simple and allows experimenting with K-factors.
  """

  @base_rating 1500.0
  @k_factor 32.0

  @doc """
  Returns the base Elo rating for new names.
  """
  def base_rating, do: @base_rating

  @doc """
  Computes Elo ratings from a list of comparisons.

  Each comparison is a map with `:name_a_id`, `:name_b_id`, and `:winner_name_id`
  (nil for draws). Comparisons should be ordered chronologically.

  Returns a map of `%{name_id => elo_rating}`.
  """
  def compute(comparisons, pool_name_ids) when is_list(comparisons) and is_list(pool_name_ids) do
    pool_set = MapSet.new(pool_name_ids)

    initial_ratings = Map.new(pool_name_ids, fn id -> {id, @base_rating} end)

    comparisons
    |> Enum.filter(fn c -> c.name_a_id in pool_set and c.name_b_id in pool_set end)
    |> Enum.reduce(initial_ratings, fn comparison, ratings ->
      update_ratings(ratings, comparison)
    end)
  end

  defp update_ratings(ratings, %{name_a_id: a_id, name_b_id: b_id, winner_name_id: winner_id}) do
    rating_a = Map.get(ratings, a_id, @base_rating)
    rating_b = Map.get(ratings, b_id, @base_rating)

    expected_a = expected_score(rating_a, rating_b)

    actual_a =
      cond do
        winner_id == a_id -> 1.0
        winner_id == b_id -> 0.0
        true -> 0.5
      end

    new_rating_a = rating_a + @k_factor * (actual_a - expected_a)
    new_rating_b = rating_b + @k_factor * (1.0 - actual_a - (1.0 - expected_a))

    ratings
    |> Map.put(a_id, new_rating_a)
    |> Map.put(b_id, new_rating_b)
  end

  defp expected_score(rating_a, rating_b) do
    1.0 / (1.0 + :math.pow(10.0, (rating_b - rating_a) / 400.0))
  end

  @doc """
  Computes per-name stats from comparisons and Elo ratings.

  Returns a map of `%{name_id => stats}` where stats include:
  - `:elo` - current Elo rating
  - `:wins` - number of wins
  - `:losses` - number of losses
  - `:draws` - number of draws
  - `:comparisons` - total comparisons
  - `:win_rate` - wins / comparisons (0.0 if no comparisons)
  """
  def compute_stats(comparisons, pool_name_ids) when is_list(comparisons) do
    pool_set = MapSet.new(pool_name_ids)
    elo_ratings = compute(comparisons, pool_name_ids)

    base_stats =
      Map.new(pool_name_ids, fn id ->
        {id, %{elo: Map.get(elo_ratings, id, @base_rating), wins: 0, losses: 0, draws: 0}}
      end)

    stats =
      comparisons
      |> Enum.filter(fn c -> c.name_a_id in pool_set and c.name_b_id in pool_set end)
      |> Enum.reduce(base_stats, fn c, acc ->
        cond do
          is_nil(c.winner_name_id) ->
            acc
            |> update_in([c.name_a_id, :draws], &((&1 || 0) + 1))
            |> update_in([c.name_b_id, :draws], &((&1 || 0) + 1))

          true ->
            loser_id = if c.winner_name_id == c.name_a_id, do: c.name_b_id, else: c.name_a_id

            acc
            |> update_in([c.winner_name_id, :wins], &((&1 || 0) + 1))
            |> update_in([loser_id, :losses], &((&1 || 0) + 1))
        end
      end)

    # Compute per-round Elo snapshots for stability/trend
    round_elos = compute_round_snapshots(comparisons, pool_name_ids)

    Map.new(stats, fn {id, s} ->
      total = s.wins + s.losses + s.draws
      win_rate = if total > 0, do: s.wins / total, else: 0.0
      elos_by_round = Map.get(round_elos, id, [])

      {id,
       Map.merge(s, %{
         comparisons: total,
         win_rate: win_rate,
         confidence: confidence_level(total),
         stability: stability_label(elos_by_round),
         trend: trend_label(elos_by_round)
       })}
    end)
  end

  @doc """
  Computes Elo snapshots at the end of each round.
  Returns `%{name_id => [{round, elo}]}`.
  """
  def compute_round_snapshots(comparisons, pool_name_ids) do
    pool_set = MapSet.new(pool_name_ids)

    relevant =
      Enum.filter(comparisons, fn c -> c.name_a_id in pool_set and c.name_b_id in pool_set end)

    rounds =
      relevant
      |> Enum.map(& &1.round)
      |> Enum.uniq()
      |> Enum.sort()

    {snapshots, _} =
      Enum.reduce(rounds, {%{}, Map.new(pool_name_ids, &{&1, @base_rating})}, fn round,
                                                                                   {acc, ratings} ->
        round_comparisons = Enum.filter(relevant, &(&1.round == round))

        new_ratings =
          Enum.reduce(round_comparisons, ratings, fn c, r -> update_ratings(r, c) end)

        new_acc =
          Enum.reduce(pool_name_ids, acc, fn id, a ->
            entry = {round, Map.get(new_ratings, id, @base_rating)}
            Map.update(a, id, [entry], &(&1 ++ [entry]))
          end)

        {new_acc, new_ratings}
      end)

    snapshots
  end

  defp confidence_level(comparisons) when comparisons < 3, do: :low
  defp confidence_level(comparisons) when comparisons < 7, do: :medium
  defp confidence_level(_), do: :high

  defp stability_label(elos_by_round) when length(elos_by_round) < 3, do: :shifting

  defp stability_label(elos_by_round) do
    last_3 = Enum.take(elos_by_round, -3) |> Enum.map(&elem(&1, 1))
    max_elo = Enum.max(last_3)
    min_elo = Enum.min(last_3)
    range = max_elo - min_elo

    cond do
      range < 30.0 -> :settled
      range < 80.0 -> :shifting
      true -> :volatile
    end
  end

  defp trend_label(elos_by_round) when length(elos_by_round) < 2, do: :steady

  defp trend_label(elos_by_round) do
    last_2 = Enum.take(elos_by_round, -2) |> Enum.map(&elem(&1, 1))
    [prev, current] = last_2
    diff = current - prev

    cond do
      diff > 15.0 -> :rising
      diff < -15.0 -> :falling
      true -> :steady
    end
  end
end
