defmodule ItTakesAVillage.Names do
  @moduledoc """
  The Names context for managing baby names.
  """

  import Ecto.Query, warn: false
  alias ItTakesAVillage.Repo
  alias ItTakesAVillage.Names.Name

  @doc """
  Returns the list of names.
  """
  def list_names do
    Repo.all(Name)
  end

  @doc """
  Returns names filtered by gender.
  """
  def list_names_by_gender(gender) when gender in [:male, :female, :neutral] do
    Name
    |> where([n], n.gender == ^gender)
    |> Repo.all()
  end

  @doc """
  Gets a single name.

  Raises `Ecto.NoResultsError` if the Name does not exist.
  """
  def get_name!(id), do: Repo.get!(Name, id)

  @doc """
  Creates a name.
  """
  def create_name(attrs \\ %{}) do
    %Name{}
    |> Name.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Finds an existing name or creates a new one.

  Returns `{:ok, name}` on success or `{:error, changeset}` if validation fails.
  Handles the unique constraint on (name, gender) gracefully by fetching the
  existing record when it already exists.
  """
  def find_or_create_name(attrs) do
    changeset = Name.changeset(%Name{}, attrs)

    if changeset.valid? do
      # Insert first, fetch on conflict. Avoids TOCTOU race where a
      # concurrent request inserts between a get_by check and our insert.
      case Repo.insert(changeset) do
        {:ok, name} ->
          {:ok, name}

        {:error, %Ecto.Changeset{errors: [{:name, _} | _]}} ->
          name =
            Repo.get_by!(Name,
              name: Ecto.Changeset.get_field(changeset, :name),
              gender: Ecto.Changeset.get_field(changeset, :gender)
            )

          {:ok, name}

        {:error, changeset} ->
          {:error, changeset}
      end
    else
      {:error, %{changeset | action: :insert}}
    end
  end

  @doc """
  Returns the count of all names.
  """
  def count_names do
    Repo.aggregate(Name, :count)
  end

  @doc """
  Returns the count of names matching the given genders.
  """
  def count_names_by_genders(genders) when is_list(genders) do
    Name
    |> where([n], n.gender in ^genders)
    |> Repo.aggregate(:count)
  end

  @doc """
  Searches names by pattern, optionally filtering by allowed genders and
  excluding specific name IDs. Returns up to `limit` results.
  """
  def search_names(query, opts \\ []) do
    allowed_genders = Keyword.get(opts, :allowed_genders)
    exclude_ids = Keyword.get(opts, :exclude_ids, [])
    limit = Keyword.get(opts, :limit, 10)
    pattern = "%" <> query <> "%"

    q =
      Name
      |> where([n], ilike(n.name, ^pattern))
      |> where([n], n.id not in ^exclude_ids)
      |> limit(^limit)
      |> order_by([n], asc: n.name)

    q =
      if allowed_genders do
        where(q, [n], n.gender in ^allowed_genders)
      else
        q
      end

    Repo.all(q)
  end
end
