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
  Returns the count of all names.
  """
  def count_names do
    Repo.aggregate(Name, :count)
  end
end
