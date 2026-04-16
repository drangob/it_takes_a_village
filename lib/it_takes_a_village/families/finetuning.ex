defmodule ItTakesAVillage.Families.Finetuning do
  @moduledoc """
  Context for fine-tuning pool management and head-to-head comparisons.
  """

  import Ecto.Query, warn: false
  alias ItTakesAVillage.Repo
  alias ItTakesAVillage.Families.{FinetuneName, FinetuneComparison}
  alias ItTakesAVillage.Families.Finetuning.{Elo, Pairing}
  alias ItTakesAVillage.Names.Name

  # --- Pool management ---

  @doc """
  Lists all names in a family's fine-tuning pool, with preloaded name.
  Optionally filters by allowed genders.
  """
  def list_pool_names(family_id, opts \\ []) do
    allowed_genders = Keyword.get(opts, :allowed_genders)

    query =
      FinetuneName
      |> where([fn_], fn_.family_id == ^family_id)
      |> join(:inner, [fn_], n in Name, on: fn_.name_id == n.id)
      |> preload([fn_, n], name: n)
      |> order_by([fn_, n], asc: n.name)

    query =
      if allowed_genders do
        where(query, [fn_, n], n.gender in ^allowed_genders)
      else
        query
      end

    Repo.all(query)
  end

  @doc """
  Returns just the name IDs in a family's fine-tuning pool.
  Optionally filters by allowed genders.
  """
  def list_pool_name_ids(family_id, opts \\ []) do
    allowed_genders = Keyword.get(opts, :allowed_genders)

    query =
      FinetuneName
      |> where([fn_], fn_.family_id == ^family_id)
      |> join(:inner, [fn_], n in Name, on: fn_.name_id == n.id)
      |> select([fn_, n], fn_.name_id)

    query =
      if allowed_genders do
        where(query, [fn_, n], n.gender in ^allowed_genders)
      else
        query
      end

    Repo.all(query)
  end

  @doc """
  Adds a name to the fine-tuning pool.
  """
  def add_to_pool(family_id, name_id, membership_id) do
    result =
      %FinetuneName{family_id: family_id, added_by_id: membership_id}
      |> FinetuneName.changeset(%{name_id: name_id})
      |> Repo.insert()

    if match?({:ok, _}, result), do: broadcast_pool_change(family_id, name_id, :added)
    result
  end

  @doc """
  Removes a name from the fine-tuning pool.
  Does not delete comparison history.
  """
  def remove_from_pool(family_id, name_id) do
    result =
      case Repo.get_by(FinetuneName, family_id: family_id, name_id: name_id) do
        nil -> {:error, :not_found}
        entry -> Repo.delete(entry)
      end

    if match?({:ok, _}, result), do: broadcast_pool_change(family_id, name_id, :removed)
    result
  end

  @doc """
  Checks if a name is in the fine-tuning pool.
  """
  def in_pool?(family_id, name_id) do
    FinetuneName
    |> where([fn_], fn_.family_id == ^family_id and fn_.name_id == ^name_id)
    |> Repo.exists?()
  end

  @doc """
  Returns the set of name IDs in the fine-tuning pool for a family.
  """
  def pool_name_id_set(family_id) do
    FinetuneName
    |> where([fn_], fn_.family_id == ^family_id)
    |> select([fn_], fn_.name_id)
    |> Repo.all()
    |> MapSet.new()
  end

  @doc """
  Checks if a name has any comparisons in a family (across all members).
  """
  def name_has_comparisons?(family_id, name_id) do
    membership_ids =
      ItTakesAVillage.Families.FamilyMembership
      |> Ecto.Query.join(:inner, [m], g in ItTakesAVillage.Families.FamilyGroup,
        on: m.family_group_id == g.id
      )
      |> Ecto.Query.where([m, g], g.family_id == ^family_id)
      |> Ecto.Query.select([m], m.id)

    FinetuneComparison
    |> where([c], c.family_membership_id in subquery(membership_ids))
    |> where([c], c.name_a_id == ^name_id or c.name_b_id == ^name_id)
    |> Repo.exists?()
  end

  # --- Comparisons ---

  @doc """
  Records a head-to-head comparison result.
  """
  def record_comparison(membership_id, family_id, attrs) do
    result =
      %FinetuneComparison{family_membership_id: membership_id}
      |> FinetuneComparison.changeset(attrs)
      |> Repo.insert()

    if match?({:ok, _}, result), do: broadcast_comparison(family_id)
    result
  end

  @doc """
  Lists all comparisons for a membership, ordered chronologically.
  """
  def list_comparisons(membership_id) do
    FinetuneComparison
    |> where([c], c.family_membership_id == ^membership_id)
    |> order_by([c], asc: c.inserted_at, asc: c.id)
    |> Repo.all()
  end

  @doc """
  Returns the current round number for a membership.
  This is the max round in the comparison history, or 0 if none.
  """
  def current_round(membership_id) do
    FinetuneComparison
    |> where([c], c.family_membership_id == ^membership_id)
    |> select([c], max(c.round))
    |> Repo.one() || 0
  end

  # --- Elo & Pairing ---

  @doc """
  Computes Elo ratings for a membership's comparisons within the current pool.
  """
  def compute_elo(membership_id, pool_name_ids) do
    comparisons = list_comparisons(membership_id)
    Elo.compute(comparisons, pool_name_ids)
  end

  @doc """
  Computes full stats (Elo, win rate, record) for a membership.
  """
  def compute_stats(membership_id, pool_name_ids) do
    comparisons = list_comparisons(membership_id)
    Elo.compute_stats(comparisons, pool_name_ids)
  end

  @doc """
  Generates matchup pairs for a new round.
  """
  def generate_round_pairs(pool_name_ids, elo_ratings, opts \\ []) do
    Pairing.generate(pool_name_ids, elo_ratings, opts)
  end

  @doc """
  Computes stats for all parent members in a family, for the combined view.
  Returns a list of `%{user: user, membership_id: id, stats: stats_map}`.
  """
  def compute_parent_stats(family_id, pool_name_ids) do
    parent_memberships =
      ItTakesAVillage.Families.FamilyMembership
      |> Ecto.Query.join(:inner, [m], g in ItTakesAVillage.Families.FamilyGroup,
        on: m.family_group_id == g.id
      )
      |> Ecto.Query.where([m, g], g.family_id == ^family_id and g.is_parent_group == true)
      |> Ecto.Query.preload(:user)
      |> Repo.all()

    Enum.map(parent_memberships, fn m ->
      stats = compute_stats(m.id, pool_name_ids)
      %{user: m.user, membership_id: m.id, stats: stats}
    end)
  end

  @doc """
  Returns the set of pairs from the previous round (for repeat avoidance).
  """
  def previous_round_pairs(membership_id) do
    round = current_round(membership_id)

    if round > 0 do
      FinetuneComparison
      |> where([c], c.family_membership_id == ^membership_id and c.round == ^round)
      |> select([c], {c.name_a_id, c.name_b_id})
      |> Repo.all()
      |> Enum.map(fn {a, b} -> Pairing.normalize_pair(a, b) end)
      |> MapSet.new()
    else
      MapSet.new()
    end
  end

  # --- PubSub ---

  defp finetune_topic(family_id), do: "finetune:#{family_id}"

  def subscribe(family_id) do
    Phoenix.PubSub.subscribe(ItTakesAVillage.PubSub, finetune_topic(family_id))
  end

  defp broadcast_pool_change(family_id, name_id, action) do
    Phoenix.PubSub.broadcast(
      ItTakesAVillage.PubSub,
      finetune_topic(family_id),
      {:finetune_pool_changed, name_id, action}
    )
  end

  defp broadcast_comparison(family_id) do
    Phoenix.PubSub.broadcast(
      ItTakesAVillage.PubSub,
      finetune_topic(family_id),
      :finetune_comparison_recorded
    )
  end
end
