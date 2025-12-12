defmodule ItTakesAVillage.Families.ShortlistQuery do
  @moduledoc """
  Builds the Ecto query used by the **family shortlist** screen.

  The shortlist is “names that are approved by a group”, where approval is:

  - take ratings for a chosen set of users (either selected groups, or the parent group)
  - aggregate per name (avg / count / min / max)
  - keep only names whose average score is above a threshold
  - optionally filter by name search (`q`) and gender
  - optionally sort by avg, viewer score, or name

  This module exists to keep `ItTakesAVillage.Families` readable: the context calls
  `build/3` then runs `Repo.all/1`.
  """

  import Ecto.Query, warn: false

  alias ItTakesAVillage.Families.{FamilyGroup, FamilyMembership, FamilyNameRating}
  alias ItTakesAVillage.Names.Name

  @type shortlist_opts :: [
          threshold_pct: integer(),
          q: String.t() | nil,
          gender: atom() | [atom()] | nil,
          sort: atom(),
          group_ids: [String.t()] | nil
        ]

  @doc """
  Returns an `Ecto.Query` for shortlist rows.

  `family_id` and `viewer_user_id` are required because we:

  - aggregate across users in groups (or parents)
  - left-join the viewer's rating so we can show "your score" and sort by it
  """
  @spec build(String.t(), String.t(), shortlist_opts()) :: Ecto.Query.t()
  def build(family_id, viewer_user_id, opts \\ [])
      when is_binary(family_id) and is_binary(viewer_user_id) do
    %{
      threshold_pct: threshold_pct,
      q: q,
      gender: gender,
      sort: sort,
      group_ids: group_ids
    } = normalize_opts(opts)

    min_score = threshold_pct_to_min_score(threshold_pct)
    selected_user_ids = selected_user_ids_subquery(family_id, group_ids)
    agg = agg_subquery(family_id, selected_user_ids, min_score)

    Name
    |> base_query(agg, family_id, viewer_user_id)
    |> maybe_filter_by_query(q)
    |> maybe_filter_by_gender(gender)
    |> order_by(^order_by_for(sort))
  end

  # --- Normalisation ---------------------------------------------------------

  defp normalize_opts(opts) when is_list(opts) do
    threshold_pct =
      opts
      |> Keyword.get(:threshold_pct, 0)
      |> to_int(0)
      |> max(0)
      |> min(100)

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

    %{
      threshold_pct: threshold_pct,
      q: q,
      gender: gender,
      sort: sort,
      group_ids: group_ids
    }
  end

  defp threshold_pct_to_min_score(threshold_pct) when is_integer(threshold_pct) do
    # Scores are 0..max_score, threshold_pct is 0..100
    threshold_pct / FamilyNameRating.max_score()
  end

  # --- Step 1: which users contribute? --------------------------------------

  defp selected_user_ids_subquery(family_id, group_ids)
       when is_binary(family_id) and is_list(group_ids) do
    group_user_ids_subquery(family_id, group_ids)
  end

  defp selected_user_ids_subquery(family_id, _group_ids) when is_binary(family_id) do
    parent_user_ids_subquery(family_id)
  end

  defp parent_user_ids_subquery(family_id) when is_binary(family_id) do
    FamilyGroup
    |> where([g], g.family_id == ^family_id and g.is_parent_group == true)
    |> join(:inner, [g], m in FamilyMembership, on: m.family_group_id == g.id)
    |> select([_g, m], m.user_id)
  end

  defp group_user_ids_subquery(family_id, group_ids)
       when is_binary(family_id) and is_list(group_ids) do
    group_ids = Enum.filter(group_ids, &is_binary/1)

    FamilyMembership
    |> join(:inner, [m], g in FamilyGroup, on: m.family_group_id == g.id)
    |> where([_m, g], g.family_id == ^family_id and g.id in ^group_ids)
    |> select([m, _g], m.user_id)
  end

  # --- Step 2: aggregate ratings per name -----------------------------------

  defp agg_subquery(family_id, selected_user_ids, min_score) when is_binary(family_id) do
    FamilyNameRating
    |> where([r], r.family_id == ^family_id)
    |> where([r], r.user_id in subquery(selected_user_ids))
    |> group_by([r], r.name_id)
    |> having([r], avg(r.score) >= ^min_score)
    |> select([r], %{
      name_id: r.name_id,
      avg_score: type(avg(r.score), :float),
      ratings_count: count(r.id),
      min_score: min(r.score),
      max_score: max(r.score)
    })
  end

  # --- Step 3: join aggregate onto names (+ viewer rating) ------------------

  defp base_query(queryable, agg, family_id, viewer_user_id)
       when is_binary(family_id) and is_binary(viewer_user_id) do
    from n in queryable,
      join: a in subquery(agg),
      on: a.name_id == n.id,
      left_join: vr in FamilyNameRating,
      on: vr.family_id == ^family_id and vr.user_id == ^viewer_user_id and vr.name_id == n.id,
      select: %{
        id: n.id,
        name: n,
        rank:
          fragment(
            "row_number() OVER (ORDER BY ? DESC, ? DESC)",
            a.avg_score,
            a.ratings_count
          ),
        avg_score: a.avg_score,
        ratings_count: a.ratings_count,
        min_score: a.min_score,
        max_score: a.max_score,
        viewer_score: vr.score
      }
  end

  # --- Optional filters ------------------------------------------------------

  defp maybe_filter_by_query(query, nil), do: query

  defp maybe_filter_by_query(query, q) when is_binary(q) do
    q = "%" <> q <> "%"
    where(query, [n, _a, _vr], ilike(n.name, ^q))
  end

  defp maybe_filter_by_gender(query, nil), do: query
  defp maybe_filter_by_gender(query, []), do: query

  defp maybe_filter_by_gender(query, genders) when is_list(genders) do
    where(query, [n, _a, _vr], n.gender in ^genders)
  end

  defp maybe_filter_by_gender(query, gender) do
    where(query, [n, _a, _vr], n.gender == ^gender)
  end

  # --- Sorting ---------------------------------------------------------------

  defp order_by_for(:name_asc), do: [asc: dynamic([n, _a, _vr], n.name)]

  defp order_by_for(:viewer_score_desc),
    do: [desc_nulls_last: dynamic([_n, _a, vr], vr.score)]

  defp order_by_for(:avg_desc),
    do: [
      desc: dynamic([_n, a, _vr], a.avg_score),
      desc: dynamic([_n, a, _vr], a.ratings_count)
    ]

  defp order_by_for(_), do: order_by_for(:avg_desc)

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
