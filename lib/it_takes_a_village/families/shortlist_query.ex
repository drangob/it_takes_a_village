defmodule ItTakesAVillage.Families.ShortlistQuery do
  @moduledoc """
  Builds the Ecto query used by the **family shortlist** screen.

  The shortlist is "names that are approved by a group", where approval is:

  - take ratings for a chosen set of memberships (either selected groups, or the parent group)
  - aggregate per name (avg / count)
  - keep only names whose average score is above a threshold
  - optionally filter by name search (`q`) and gender
  - optionally filter to only names rated by all parents (default behaviour)
  - optionally sort by avg, viewer score, or name

  This module exists to keep `ItTakesAVillage.Families` readable: the context calls
  `build/3` then runs `Repo.all/1`.
  """

  import Ecto.Query, warn: false

  alias ItTakesAVillage.Families.{FamilyGroup, FamilyMembership, FamilyNameRating}
  alias ItTakesAVillage.Names.Name

  @type shortlist_opts :: [
          threshold_pct: integer(),
          parent_threshold_pct: integer() | nil,
          q: String.t() | nil,
          gender: atom() | [atom()] | nil,
          allowed_genders: [atom()] | nil,
          sort: atom(),
          group_ids: [String.t()] | nil,
          include_incomplete_parent_ratings?: boolean()
        ]

  @doc """
  Returns an `Ecto.Query` for shortlist rows.

  `family_id` and `viewer_membership_id` are required because we:

  - aggregate across memberships in groups (or parents)
  - left-join the viewer's rating so we can show "your score" and sort by it
  """
  @spec build(String.t(), String.t(), shortlist_opts()) :: Ecto.Query.t()
  def build(family_id, viewer_membership_id, opts \\ [])
      when is_binary(family_id) and is_binary(viewer_membership_id) do
    %{
      threshold_pct: threshold_pct,
      parent_threshold_pct: parent_threshold_pct,
      q: q,
      gender: gender,
      allowed_genders: allowed_genders,
      sort: sort,
      group_ids: group_ids,
      include_incomplete_parent_ratings?: include_incomplete_parent_ratings?
    } = normalize_opts(opts)

    min_score = threshold_pct_to_min_score(threshold_pct)
    selected_membership_ids = selected_membership_ids_subquery(family_id, group_ids)
    rating_stats = rating_stats_subquery(selected_membership_ids, min_score)
    parent_rating_counts = parent_rating_counts_subquery(family_id)

    Name
    |> base_query(rating_stats, parent_rating_counts, viewer_membership_id)
    |> maybe_filter_by_parent_threshold(family_id, parent_threshold_pct)
    |> maybe_filter_by_query(q)
    |> maybe_filter_by_allowed_genders(allowed_genders)
    |> maybe_filter_by_gender(gender)
    |> filter_by_rating_completeness(include_incomplete_parent_ratings?, family_id)
    |> order_by(^sort_clause(sort))
  end

  # --- Normalisation ---------------------------------------------------------

  defp normalize_opts(opts) when is_list(opts) do
    threshold_pct =
      opts
      |> Keyword.get(:threshold_pct, 0)
      |> to_int(0)
      |> max(0)
      |> min(100)

    parent_threshold_pct =
      case Keyword.get(opts, :parent_threshold_pct) do
        nil -> nil
        val -> val |> to_int(0) |> max(0) |> min(100)
      end

    q =
      opts
      |> Keyword.get(:q, "")
      |> to_string()
      |> String.trim()
      |> case do
        "" -> nil
        val -> val
      end

    gender = Keyword.get(opts, :gender, nil)
    sort = Keyword.get(opts, :sort, :avg_desc)

    group_ids =
      case Keyword.get(opts, :group_ids, nil) do
        ids when is_list(ids) and ids != [] -> ids
        _ -> nil
      end

    include_incomplete_parent_ratings? =
      Keyword.get(opts, :include_incomplete_parent_ratings?, false) == true

    allowed_genders =
      case Keyword.get(opts, :allowed_genders, nil) do
        genders when is_list(genders) and genders != [] -> genders
        _ -> nil
      end

    %{
      threshold_pct: threshold_pct,
      parent_threshold_pct: parent_threshold_pct,
      q: q,
      gender: gender,
      allowed_genders: allowed_genders,
      sort: sort,
      group_ids: group_ids,
      include_incomplete_parent_ratings?: include_incomplete_parent_ratings?
    }
  end

  defp threshold_pct_to_min_score(threshold_pct) when is_integer(threshold_pct) do
    # Scores are 0..max_score, threshold_pct is 0..100
    threshold_pct / FamilyNameRating.max_score()
  end

  # --- Membership selection ---------------------------------------------------------

  defp selected_membership_ids_subquery(family_id, group_ids)
       when is_binary(family_id) and is_list(group_ids) do
    group_membership_ids_subquery(family_id, group_ids)
  end

  defp selected_membership_ids_subquery(family_id, _group_ids) when is_binary(family_id) do
    FamilyMembership.parent_ids_query(family_id)
  end

  defp group_membership_ids_subquery(family_id, group_ids)
       when is_binary(family_id) and is_list(group_ids) do
    group_ids = Enum.filter(group_ids, &is_binary/1)

    FamilyMembership
    |> join(:inner, [membership], group in FamilyGroup,
      on: membership.family_group_id == group.id
    )
    |> where([membership, group], membership.family_id == ^family_id and group.id in ^group_ids)
    |> select([membership, _group], membership.id)
  end

  # --- Subqueries --------------------------------------------------------------

  # Counts how many parents have rated each name (for completeness filter)
  defp parent_rating_counts_subquery(family_id) when is_binary(family_id) do
    parent_membership_ids = FamilyMembership.parent_ids_query(family_id)

    FamilyNameRating
    |> where([rating], rating.family_membership_id in subquery(parent_membership_ids))
    |> group_by([rating], rating.name_id)
    |> select([rating], %{name_id: rating.name_id, count: count(rating.id)})
  end

  # Total number of parents in the family (for completeness comparison)
  defp total_parent_count_subquery(family_id) when is_binary(family_id) do
    parent_membership_ids = FamilyMembership.parent_ids_query(family_id)

    FamilyMembership
    |> where([membership], membership.id in subquery(parent_membership_ids))
    |> select([membership], count(membership.id))
  end

  defp rating_stats_subquery(selected_membership_ids, min_score) do
    FamilyNameRating
    |> where([rating], rating.family_membership_id in subquery(selected_membership_ids))
    |> group_by([rating], rating.name_id)
    |> having([rating], avg(rating.score) >= ^min_score)
    |> select([rating], %{
      name_id: rating.name_id,
      avg_score: type(avg(rating.score), :float),
      ratings_count: count(rating.id)
    })
  end

  # --- Base query -------------------------------------------------------------

  defp base_query(names, rating_stats, parent_rating_counts, viewer_membership_id)
       when is_binary(viewer_membership_id) do
    from name in names,
      join: stats in subquery(rating_stats),
      on: stats.name_id == name.id,
      left_join: parent_counts in subquery(parent_rating_counts),
      on: parent_counts.name_id == name.id,
      left_join: viewer_rating in FamilyNameRating,
      on:
        viewer_rating.family_membership_id == ^viewer_membership_id and
          viewer_rating.name_id == name.id,
      select: %{
        id: name.id,
        name: name,
        # IMPORTANT: Keep ORDER BY in sync with sort_clause(:avg_desc) below
        rank:
          fragment(
            "row_number() OVER (ORDER BY ? DESC, ? DESC, ? ASC)",
            stats.avg_score,
            stats.ratings_count,
            name.id
          ),
        avg_score: stats.avg_score,
        ratings_count: stats.ratings_count,
        parent_ratings_count: coalesce(parent_counts.count, 0),
        viewer_score: viewer_rating.score
      }
  end

  # --- Optional filters ------------------------------------------------------

  # Filter to only names where parent ratings avg >= threshold (for subgroup members)
  defp maybe_filter_by_parent_threshold(query, _family_id, nil), do: query
  defp maybe_filter_by_parent_threshold(query, _family_id, 0), do: query

  defp maybe_filter_by_parent_threshold(query, family_id, parent_threshold_pct)
       when is_integer(parent_threshold_pct) and parent_threshold_pct > 0 do
    min_score = threshold_pct_to_min_score(parent_threshold_pct)
    parent_membership_ids = FamilyMembership.parent_ids_query(family_id)

    # Subquery: name_ids where avg parent rating >= threshold
    name_ids_above_threshold =
      FamilyNameRating
      |> where([rating], rating.family_membership_id in subquery(parent_membership_ids))
      |> group_by([rating], rating.name_id)
      |> having([rating], avg(rating.score) >= ^min_score)
      |> select([rating], rating.name_id)

    where(
      query,
      [name, _stats, _parent_counts, _viewer_rating],
      name.id in subquery(name_ids_above_threshold)
    )
  end

  # Gender lock filter (family-level) - applied before the user's manual gender filter
  defp maybe_filter_by_allowed_genders(query, nil), do: query

  defp maybe_filter_by_allowed_genders(query, genders) when is_list(genders) do
    where(query, [name, _stats, _parent_counts, _viewer_rating], name.gender in ^genders)
  end

  defp maybe_filter_by_query(query, nil), do: query

  defp maybe_filter_by_query(query, search_term) when is_binary(search_term) do
    pattern = "%" <> search_term <> "%"
    where(query, [name, _stats, _parent_counts, _viewer_rating], ilike(name.name, ^pattern))
  end

  defp maybe_filter_by_gender(query, genders) when is_list(genders) and genders != [] do
    where(query, [name, _stats, _parent_counts, _viewer_rating], name.gender in ^genders)
  end

  defp maybe_filter_by_gender(query, gender) when is_binary(gender) do
    where(query, [name, _stats, _parent_counts, _viewer_rating], name.gender == ^gender)
  end

  defp maybe_filter_by_gender(query, _), do: query

  # When include_incomplete_parent_ratings? is true, skip the filter (show all)
  defp filter_by_rating_completeness(query, _include? = true, _family_id), do: query

  # Default: show only names rated by all parents
  defp filter_by_rating_completeness(query, _include?, family_id) do
    where(
      query,
      [_name, _stats, parent_counts, _viewer_rating],
      parent_counts.count == subquery(total_parent_count_subquery(family_id))
    )
  end

  # --- Sorting ---------------------------------------------------------------

  defp sort_clause(:name_asc),
    do: [
      asc: dynamic([name, _stats, _parent_counts, _viewer_rating], name.name),
      asc: dynamic([name, _stats, _parent_counts, _viewer_rating], name.id)
    ]

  defp sort_clause(:viewer_score_desc),
    do: [
      desc_nulls_last:
        dynamic([_name, _stats, _parent_counts, viewer_rating], viewer_rating.score),
      asc: dynamic([name, _stats, _parent_counts, _viewer_rating], name.id)
    ]

  # IMPORTANT: Keep in sync with rank calculation in base_query/4 above
  defp sort_clause(:avg_desc),
    do: [
      desc: dynamic([_name, stats, _parent_counts, _viewer_rating], stats.avg_score),
      desc: dynamic([_name, stats, _parent_counts, _viewer_rating], stats.ratings_count),
      asc: dynamic([name, _stats, _parent_counts, _viewer_rating], name.id)
    ]

  defp sort_clause(_), do: sort_clause(:avg_desc)

  # --- Tiny helpers ----------------------------------------------------------

  defp to_int(nil, default), do: default
  defp to_int(val, _default) when is_integer(val), do: val

  defp to_int(val, default) when is_binary(val) do
    case Integer.parse(val) do
      {i, _} -> i
      :error -> default
    end
  end

  defp to_int(_val, default), do: default
end
