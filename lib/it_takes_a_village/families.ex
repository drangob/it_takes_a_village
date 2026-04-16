defmodule ItTakesAVillage.Families do
  @moduledoc """
  The Families context for managing families, groups, memberships, and ratings.
  """

  import Ecto.Query, warn: false
  alias ItTakesAVillage.Repo
  alias ItTakesAVillage.Families.{Family, FamilyGroup, FamilyMembership, FamilyNameRating}
  alias ItTakesAVillage.Families.ShortlistQuery
  alias ItTakesAVillage.Names.Name

  @doc """
  Creates a family with a parent group and adds the creator as a member.
  """
  def create_family(user, attrs) do
    Repo.transaction(fn ->
      with {:ok, family} <- insert_family(user, attrs),
           {:ok, parent_group} <- create_parent_group(family),
           {:ok, _membership} <- add_member(parent_group, user) do
        family |> Repo.preload(:groups)
      else
        {:error, changeset} -> Repo.rollback(changeset)
      end
    end)
  end

  defp insert_family(user, attrs) do
    %Family{created_by_id: user.id}
    |> Family.changeset(attrs)
    |> Repo.insert()
  end

  defp create_parent_group(family) do
    %FamilyGroup{family_id: family.id, is_parent_group: true}
    |> FamilyGroup.changeset(%{name: "Parents", score_threshold: 0})
    |> Repo.insert()
  end

  @doc """
  Gets a family by ID with preloaded groups and memberships.
  """
  def get_family_with_groups!(id) do
    Family
    |> Repo.get!(id)
    |> Repo.preload(groups: [memberships: :user])
  end

  @doc """
  Lists all families the user is a member of.
  """
  def list_user_families(user) do
    Family
    |> join(:inner, [f], g in FamilyGroup, on: g.family_id == f.id)
    |> join(:inner, [f, g], m in FamilyMembership, on: m.family_group_id == g.id)
    |> where([f, g, m], m.user_id == ^user.id)
    |> distinct(true)
    |> preload(:groups)
    |> Repo.all()
  end

  @doc """
  Checks if the user has any family memberships.
  """
  def user_has_family?(user) do
    FamilyMembership
    |> where([m], m.user_id == ^user.id)
    |> Repo.exists?()
  end

  @doc """
  Returns true if the user belongs to more than one family.

  This is used for UI concerns like showing a "back to family picker" button without
  loading the full family list.
  """
  def user_has_multiple_families?(user) do
    FamilyMembership
    |> join(:inner, [m], g in FamilyGroup, on: m.family_group_id == g.id)
    |> where([m, g], m.user_id == ^user.id)
    |> select([m, g], g.family_id)
    |> distinct(true)
    |> limit(2)
    |> Repo.all()
    |> length() > 1
  end

  @doc """
  Deletes a family if the user is a parent and is the sole remaining member.
  """
  def delete_family(user, family) do
    with :ok <- verify_user_is_parent(user, family),
         :ok <- verify_sole_member(family) do
      Repo.delete(family)
    end
  end

  defp verify_user_is_parent(user, family) do
    parent_group = get_parent_group(family)

    is_parent =
      FamilyMembership
      |> where([m], m.family_group_id == ^parent_group.id and m.user_id == ^user.id)
      |> Repo.exists?()

    if is_parent, do: :ok, else: {:error, :not_a_parent}
  end

  defp verify_sole_member(family) do
    member_count =
      FamilyMembership
      |> join(:inner, [m], g in FamilyGroup, on: m.family_group_id == g.id)
      |> where([m, g], g.family_id == ^family.id)
      |> Repo.aggregate(:count)

    if member_count == 1, do: :ok, else: {:error, :has_other_members}
  end

  @doc """
  Updates the baby gender for a family.

  Pass nil to clear the gender lock.
  """
  def update_baby_gender(family, gender) when gender in [:male, :female, nil] do
    family
    |> Family.baby_gender_changeset(%{baby_gender: gender})
    |> Repo.update()
  end

  @doc """
  Returns the list of allowed name genders for a family based on its baby_gender setting.

  - nil (unknown) -> all genders
  - :male -> [:male, :neutral]
  - :female -> [:female, :neutral]
  """
  def allowed_genders(%Family{baby_gender: nil}), do: [:male, :female, :neutral]
  def allowed_genders(%Family{baby_gender: :male}), do: [:male, :neutral]
  def allowed_genders(%Family{baby_gender: :female}), do: [:female, :neutral]

  @doc """
  Creates a new group within a family.
  """
  def create_group(family, attrs) do
    %FamilyGroup{family_id: family.id}
    |> FamilyGroup.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Updates a group's settings.

  Options:
  - `:purge_below_threshold` - if true, deletes ratings from this group's members
    for names where the parents' average score is below the new threshold.
    Only applies to non-parent groups.

  Returns `{:ok, group, purged_count}` on success, where `purged_count` is nil
  if purge wasn't requested, or the number of deleted ratings if it was.
  """
  def update_group(group, attrs, opts \\ []) do
    with {:ok, updated_group} <-
           group
           |> FamilyGroup.changeset(attrs)
           |> Repo.update() do
      purged_count =
        if Keyword.get(opts, :purge_below_threshold, false) and
             not updated_group.is_parent_group do
          purge_group_ratings_below_threshold(updated_group)
        else
          nil
        end

      {:ok, updated_group, purged_count}
    end
  end

  @doc """
  Deletes all ratings from a group's members for names where
  the parents' average rating is below the group's threshold.

  Returns the number of deleted ratings.
  """
  def purge_group_ratings_below_threshold(%FamilyGroup{} = group) do
    {count, _} =
      group
      |> ratings_below_threshold_query(group.score_threshold)
      |> Repo.delete_all()

    count
  end

  @doc """
  Counts how many ratings from a group's members would be deleted
  if the threshold were set to the given value.

  Used to preview the impact of changing a group's threshold.
  """
  def count_ratings_below_threshold(%FamilyGroup{} = group, threshold_pct) do
    group
    |> ratings_below_threshold_query(threshold_pct)
    |> Repo.aggregate(:count)
  end

  defp ratings_below_threshold_query(%FamilyGroup{} = group, threshold_pct) do
    min_score = threshold_pct / FamilyNameRating.max_score()

    group_membership_ids =
      FamilyMembership
      |> where([m], m.family_group_id == ^group.id)
      |> select([m], m.id)

    parent_membership_ids = FamilyMembership.parent_ids_query(group.family_id)

    names_below_threshold =
      FamilyNameRating
      |> where([r], r.family_membership_id in subquery(parent_membership_ids))
      |> group_by([r], r.name_id)
      |> having([r], avg(r.score) < ^min_score)
      |> select([r], r.name_id)

    FamilyNameRating
    |> where([r], r.family_membership_id in subquery(group_membership_ids))
    |> where([r], r.name_id in subquery(names_below_threshold))
  end

  @doc """
  Gets the parent group for a family.
  """
  def get_parent_group(family) do
    FamilyGroup
    |> where([g], g.family_id == ^family.id and g.is_parent_group == true)
    |> Repo.one!()
  end

  @doc """
  Gets a group by its invite token.
  """
  def get_group_by_invite_token(token) do
    FamilyGroup
    |> where([g], g.invite_token == ^token)
    |> preload(:family)
    |> Repo.one()
  end

  @doc """
  Adds a user to a group.
  """
  def add_member(group, user) do
    %FamilyMembership{family_group_id: group.id, user_id: user.id, family_id: group.family_id}
    |> FamilyMembership.changeset(%{})
    |> Repo.insert()
  end

  @doc """
  Joins a family group by invite token.
  Returns {:error, :already_member} if already in the group.
  """
  def join_by_invite_token(user, token) do
    case get_group_by_invite_token(token) do
      nil ->
        {:error, :invalid_token}

      group ->
        if member_of_group?(user, group) do
          {:error, :already_member}
        else
          add_member(group, user)
        end
    end
  end

  @doc """
  Removes a user from all groups in a family.
  Returns error if user is the last parent or last member overall.
  """
  def leave_family(user, family) do
    parent_group = get_parent_group(family)
    is_parent = member_of_group?(user, parent_group)
    parent_count = count_group_members(parent_group)
    total_members = count_family_members(family)

    cond do
      total_members == 1 ->
        {:error, :last_member}

      is_parent and parent_count == 1 ->
        {:error, :last_parent}

      true ->
        group_ids =
          FamilyGroup
          |> where([g], g.family_id == ^family.id)
          |> select([g], g.id)

        FamilyMembership
        |> where([m], m.user_id == ^user.id and m.family_group_id in subquery(group_ids))
        |> Repo.delete_all()

        :ok
    end
  end

  @doc """
  Counts total members across all groups in a family.
  """
  def count_family_members(family) do
    FamilyMembership
    |> join(:inner, [m], g in FamilyGroup, on: m.family_group_id == g.id)
    |> where([m, g], g.family_id == ^family.id)
    |> Repo.aggregate(:count)
  end

  @doc """
  Removes a specific member from a group.
  """
  def remove_member(membership) do
    Repo.delete(membership)
  end

  @doc """
  Moves a member from one group to another within the same family.
  Only parents can perform this action.

  Returns:
  - {:ok, membership} on success
  - {:error, :not_a_parent} if the actor is not a parent
  - {:error, :different_family} if the target group is in a different family
  - {:error, :last_parent} if moving the last parent out of the parent group
  """
  def move_member(actor_membership, target_membership, new_group_id) do
    with :ok <- verify_actor_is_parent(actor_membership),
         {:ok, new_group} <- get_group_in_family(new_group_id, target_membership.family_id),
         :ok <- verify_not_last_parent(target_membership, new_group) do
      target_membership
      |> Ecto.Changeset.change(family_group_id: new_group.id)
      |> Repo.update()
    end
  end

  defp verify_actor_is_parent(actor_membership) do
    if actor_membership.family_group.is_parent_group do
      :ok
    else
      {:error, :not_a_parent}
    end
  end

  defp get_group_in_family(group_id, family_id) do
    case Repo.get(FamilyGroup, group_id) do
      nil ->
        {:error, :group_not_found}

      group ->
        if group.family_id == family_id do
          {:ok, group}
        else
          {:error, :different_family}
        end
    end
  end

  defp verify_not_last_parent(membership, new_group) do
    # Get current group to check if it's the parent group
    current_group = Repo.get!(FamilyGroup, membership.family_group_id)

    cond do
      # Not moving from parent group - always ok
      not current_group.is_parent_group ->
        :ok

      # Moving to parent group - always ok (no net change)
      new_group.is_parent_group ->
        :ok

      # Moving from parent group to non-parent - check if last parent
      count_group_members(%{id: current_group.id}) > 1 ->
        :ok

      true ->
        {:error, :last_parent}
    end
  end

  @doc """
  Gets a membership by ID. Returns nil if not found.
  """
  def get_membership(id) do
    case Repo.get(FamilyMembership, id) do
      nil -> nil
      membership -> Repo.preload(membership, family_group: :family)
    end
  end

  @doc """
  Gets a group by ID.
  """
  def get_group!(id) do
    FamilyGroup
    |> Repo.get!(id)
    |> Repo.preload(:family)
  end

  @doc """
  Checks if a user is a member of a specific group.
  """
  def member_of_group?(user, group) do
    FamilyMembership
    |> where([m], m.user_id == ^user.id and m.family_group_id == ^group.id)
    |> Repo.exists?()
  end

  @doc """
  Counts members in a group.
  """
  def count_group_members(group) do
    FamilyMembership
    |> where([m], m.family_group_id == ^group.id)
    |> Repo.aggregate(:count)
  end

  @doc """
  Deletes a group (non-parent groups only).
  """
  def delete_group(group) do
    if group.is_parent_group do
      {:error, :cannot_delete_parent_group}
    else
      Repo.delete(group)
    end
  end

  @doc """
  Gets the user's membership info for a family, including their group.
  """
  def get_user_membership(user, family) do
    get_user_membership_by_family_id(user, family.id)
  end

  @doc """
  Gets the user's membership info by family ID, including their group and family.
  Returns nil if the user is not a member. This is the preferred function when
  you only have a family_id, as it avoids fetching the family first.
  """
  def get_user_membership_by_family_id(user, family_id) do
    FamilyMembership
    |> join(:inner, [m], g in FamilyGroup, on: m.family_group_id == g.id)
    |> where([m, g], m.user_id == ^user.id and g.family_id == ^family_id)
    |> preload([m, g], family_group: {g, :family})
    |> Repo.one()
  end

  @doc """
  Creates or updates a rating for a name by a user within a family.
  Broadcasts to all family subscribers when any member rates a name.
  """
  def rate_name(%FamilyMembership{} = membership, family, name_id, score) do
    result =
      case get_rating_by_membership(membership.id, name_id) do
        nil ->
          %FamilyNameRating{family_membership_id: membership.id}
          |> FamilyNameRating.create_changeset(%{name_id: name_id, score: score})
          |> Repo.insert()

        rating ->
          rating
          |> FamilyNameRating.update_changeset(%{score: score})
          |> Repo.update()
      end

    if match?({:ok, _}, result) do
      broadcast_rating(family, name_id)
    end

    result
  end

  @doc """
  Subscribe to family rating updates.
  """
  def subscribe_to_family(family) do
    Phoenix.PubSub.subscribe(ItTakesAVillage.PubSub, "family:#{family.id}")
  end

  defp broadcast_rating(family, name_id) do
    broadcast_rating_by_family_id(family.id, name_id)
  end

  defp broadcast_rating_by_family_id(family_id, name_id) do
    Phoenix.PubSub.broadcast(
      ItTakesAVillage.PubSub,
      "family:#{family_id}",
      {:rating_updated, name_id}
    )
  end

  @doc """
  Gets a rating by membership and name.
  """
  def get_rating_by_membership(membership_id, name_id) do
    Repo.get_by(FamilyNameRating, family_membership_id: membership_id, name_id: name_id)
  end

  @doc """
  Gets all ratings for a name from members in the specified groups.

  Returns a list of maps with user info and their rating score.
  """
  def get_name_ratings_by_groups(name_id, group_ids) when is_list(group_ids) do
    FamilyNameRating
    |> join(:inner, [r], m in FamilyMembership, on: r.family_membership_id == m.id)
    |> join(:inner, [r, m], u in assoc(m, :user))
    |> join(:inner, [r, m, u], g in assoc(m, :family_group))
    |> where([r], r.name_id == ^name_id)
    |> where([r, m], m.family_group_id in ^group_ids)
    |> select([r, m, u, g], %{
      score: r.score,
      user_name: u.name,
      user_email: u.email,
      avatar_url: u.avatar_url,
      group_name: g.name
    })
    |> order_by([r, m, u, g], desc: g.is_parent_group, asc: u.name, asc: u.email)
    |> Repo.all()
  end

  @doc """
  Lists all ratings for the given membership (newest first).

  Preloads the associated name for display in templates.
  """
  def list_membership_ratings(%FamilyMembership{} = membership) do
    FamilyNameRating
    |> where([r], r.family_membership_id == ^membership.id)
    |> order_by([r], desc: r.inserted_at)
    |> preload(:name)
    |> Repo.all()
  end

  @doc """
  Deletes a rating if (and only if) it belongs to the given membership.
  Broadcasts to family subscribers on successful deletion.
  """
  def delete_membership_rating(%FamilyMembership{} = membership, rating_id)
      when is_binary(rating_id) do
    case Repo.get_by(FamilyNameRating, id: rating_id, family_membership_id: membership.id) do
      nil ->
        {:error, :not_found}

      rating ->
        result = Repo.delete(rating)

        if match?({:ok, _}, result) do
          broadcast_rating_by_family_id(membership.family_id, rating.name_id)
        end

        result
    end
  end

  @doc """
  Gets the next unrated name for a user within a family.
  Respects the threshold for non-parent groups.

  Requires a pre-loaded membership with family_group.
  Optional `excluded_ids` (MapSet) allows temporarily skipping specific names.
  """
  def get_next_unrated_name(membership, family, excluded_ids \\ MapSet.new())

  def get_next_unrated_name(%FamilyMembership{} = membership, family, excluded_ids) do
    genders = allowed_genders(family)

    if membership.family_group.is_parent_group do
      get_next_unrated_name_for_parent(membership, family.id, excluded_ids, genders)
    else
      get_next_unrated_name_for_group(
        membership,
        family,
        membership.family_group.score_threshold,
        excluded_ids,
        genders
      )
    end
  end

  def get_next_unrated_name(user, family, excluded_ids) do
    membership = get_user_membership(user, family)
    get_next_unrated_name(membership, family, excluded_ids)
  end

  defp get_next_unrated_name_for_parent(membership, family_id, excluded_ids, genders) do
    rated_name_ids =
      FamilyNameRating
      |> where([r], r.family_membership_id == ^membership.id)
      |> select([r], r.name_id)

    excluded_list = MapSet.to_list(excluded_ids)

    # Names rated by OTHER parents in the family (prioritise these)
    other_parent_membership_ids =
      FamilyMembership.parent_ids_query(family_id)
      |> where([m, _g], m.id != ^membership.id)

    other_parent_rated_name_ids =
      FamilyNameRating
      |> where([r], r.family_membership_id in subquery(other_parent_membership_ids))
      |> select([r], r.name_id)

    # Deterministic ordering based on membership + last rated name
    # This ensures skipped names don't stay at top after rating something else
    order_seed = get_name_queue_order_seed(membership)

    # First try: names rated by other parents but not by current user
    case Name
         |> where([n], n.gender in ^genders)
         |> where([n], n.id in subquery(other_parent_rated_name_ids))
         |> where([n], n.id not in subquery(rated_name_ids))
         |> where([n], n.id not in ^excluded_list)
         |> order_by([n], fragment("md5(?::text || ?)", n.id, ^order_seed))
         |> limit(1)
         |> Repo.one() do
      nil ->
        # Fallback: any unrated name
        Name
        |> where([n], n.gender in ^genders)
        |> where([n], n.id not in subquery(rated_name_ids))
        |> where([n], n.id not in ^excluded_list)
        |> order_by([n], fragment("md5(?::text || ?)", n.id, ^order_seed))
        |> limit(1)
        |> Repo.one()

      name ->
        name
    end
  end

  defp get_next_unrated_name_for_group(membership, family, threshold, excluded_ids, genders) do
    rated_name_ids =
      FamilyNameRating
      |> where([r], r.family_membership_id == ^membership.id)
      |> select([r], r.name_id)

    parent_membership_ids = FamilyMembership.parent_ids_query(family.id)

    # Count total parents in family
    total_parent_count =
      FamilyMembership
      |> where([m], m.id in subquery(parent_membership_ids))
      |> select([m], count(m.id))

    # Convert threshold percentage (0-100) to score (0-10)
    min_score = threshold / FamilyNameRating.max_score()

    # Names where avg >= threshold AND all parents have rated
    name_ids_above_threshold =
      FamilyNameRating
      |> where([r], r.family_membership_id in subquery(parent_membership_ids))
      |> group_by([r], r.name_id)
      |> having([r], avg(r.score) >= ^min_score)
      |> having([r], count(r.id) == subquery(total_parent_count))
      |> select([r], r.name_id)

    excluded_list = MapSet.to_list(excluded_ids)

    # Deterministic ordering based on membership + last rated name
    order_seed = get_name_queue_order_seed(membership)

    Name
    |> where([n], n.gender in ^genders)
    |> where([n], n.id in subquery(name_ids_above_threshold))
    |> where([n], n.id not in subquery(rated_name_ids))
    |> where([n], n.id not in ^excluded_list)
    |> order_by([n], fragment("md5(?::text || ?)", n.id, ^order_seed))
    |> limit(1)
    |> Repo.one()
  end

  # Returns a seed string for deterministic name queue ordering based on membership + last rated name
  defp get_name_queue_order_seed(membership) do
    last_rated_name_id =
      FamilyNameRating
      |> where([r], r.family_membership_id == ^membership.id)
      |> order_by([r], desc: r.updated_at)
      |> limit(1)
      |> select([r], r.name_id)
      |> Repo.one()

    "#{membership.id}:#{last_rated_name_id || "none"}"
  end

  @doc """
  Lists names in a family that meet the average score threshold across selected groups.

  By default (if no `:group_ids` are provided), this uses the parent group only.

  Returns rows containing:

  - `:id` (name_id)
  - `:name` (preloaded Name struct)
  - `:avg_score` (float 0-10)
  - `:ratings_count` (integer)
  - `:min_score` (integer)
  - `:max_score` (integer)
  - `:viewer_score` (integer | nil)
  """
  def list_shortlist_names(%FamilyMembership{} = membership, family, opts \\ []) do
    opts = Keyword.put_new(opts, :allowed_genders, allowed_genders(family))

    family.id
    |> ShortlistQuery.build(membership.id, opts)
    |> Repo.all()
  end

  @doc """
  Returns the count of names rated by a membership.
  """
  def count_rated_names(%FamilyMembership{} = membership) do
    FamilyNameRating
    |> where([r], r.family_membership_id == ^membership.id)
    |> Repo.aggregate(:count)
  end
end
