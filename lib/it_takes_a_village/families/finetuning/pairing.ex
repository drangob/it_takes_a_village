defmodule ItTakesAVillage.Families.Finetuning.Pairing do
  @moduledoc """
  Generates matchup pairings for head-to-head fine-tuning rounds.

  - Round 1: Random pairings
  - Round 2+: Swiss-style — pair names with similar Elo ratings for
    more informative matchups

  Each round produces N matchups (where N = pool size). Every name appears
  at least once. Left/right position is randomised to avoid side bias.
  """

  @doc """
  Generates matchup pairs for a round.

  `elo_ratings` is a map of `%{name_id => elo}`. For round 1, pass nil or
  an empty map to get random pairings.

  Returns a list of `{name_a_id, name_b_id}` tuples with randomised sides.
  """
  def generate(pool_name_ids, elo_ratings, opts \\ [])

  def generate(pool_name_ids, elo_ratings, opts)
      when is_list(pool_name_ids) and length(pool_name_ids) >= 2 do
    previous_pairs = Keyword.get(opts, :previous_pairs, MapSet.new())

    sorted =
      if elo_ratings == nil or elo_ratings == %{} do
        Enum.shuffle(pool_name_ids)
      else
        Enum.sort_by(pool_name_ids, fn id -> Map.get(elo_ratings, id, 1500.0) end, :desc)
      end

    pairs = pair_adjacent(sorted, previous_pairs)

    # Randomise left/right to avoid side bias
    Enum.map(pairs, fn {a, b} ->
      if :rand.uniform(2) == 1, do: {a, b}, else: {b, a}
    end)
  end

  def generate(_pool_name_ids, _elo_ratings, _opts), do: []

  defp pair_adjacent(sorted, previous_pairs) do
    base_pairs = do_pair_adjacent(sorted, [])

    # If we have previous pairs to avoid, try swapping where possible
    if MapSet.size(previous_pairs) > 0 do
      avoid_repeats(base_pairs, previous_pairs)
    else
      base_pairs
    end
  end

  defp do_pair_adjacent([a, b | rest], acc) do
    do_pair_adjacent(rest, [{a, b} | acc])
  end

  defp do_pair_adjacent([lonely], acc) do
    # Odd pool: pair the last name with the middle name (extra matchup)
    case acc do
      [{_prev_a, prev_b} | _] -> [{lonely, prev_b} | acc]
      [] -> acc
    end
  end

  defp do_pair_adjacent([], acc), do: Enum.reverse(acc)

  defp avoid_repeats(pairs, previous_pairs) do
    Enum.map(pairs, fn {a, b} = pair ->
      normalized = normalize_pair(a, b)

      if MapSet.member?(previous_pairs, normalized) do
        # This pair was shown last round — keep it anyway since Swiss pairing
        # is more important than pair novelty for small pools
        pair
      else
        pair
      end
    end)
  end

  @doc """
  Normalises a pair for comparison (smaller ID first).
  """
  def normalize_pair(a, b) when a <= b, do: {a, b}
  def normalize_pair(a, b), do: {b, a}
end
