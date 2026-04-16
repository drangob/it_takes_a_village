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

    case Repo.insert(changeset, on_conflict: :nothing) do
      {:ok, %Name{id: nil}} ->
        # on_conflict: :nothing returns a struct with nil id when the row already existed
        name = Repo.get_by!(Name, name: Ecto.Changeset.get_field(changeset, :name), gender: Ecto.Changeset.get_field(changeset, :gender))
        {:ok, name}

      {:ok, name} ->
        {:ok, name}

      {:error, changeset} ->
        {:error, changeset}
    end
  end

  @doc """
  Returns the count of all names.
  """
  def count_names do
    Repo.aggregate(Name, :count)
  end
end
