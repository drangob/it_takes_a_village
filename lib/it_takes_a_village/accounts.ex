defmodule ItTakesAVillage.Accounts do
  @moduledoc """
  The Accounts context for managing users.
  """

  import Ecto.Query, warn: false
  alias ItTakesAVillage.Repo
  alias ItTakesAVillage.Accounts.User

  @doc """
  Gets a single user by Clerk ID.

  Returns nil if the user does not exist.

  ## Examples

      iex> get_user_by_clerk_id("user_123")
      %User{}

      iex> get_user_by_clerk_id("nonexistent")
      nil

  """
  def get_user_by_clerk_id(clerk_id) when is_binary(clerk_id) do
    Repo.get_by(User, clerk_id: clerk_id)
  end

  @doc """
  Gets a single user.

  Raises `Ecto.NoResultsError` if the User does not exist.

  ## Examples

      iex> get_user!(123)
      %User{}

      iex> get_user!(456)
      ** (Ecto.NoResultsError)

  """
  def get_user!(id), do: Repo.get!(User, id)

  @doc """
  Gets a single user by ID.

  Returns nil if the User does not exist.

  ## Examples

      iex> get_user("some-uuid")
      %User{}

      iex> get_user("nonexistent")
      nil

  """
  def get_user(id), do: Repo.get(User, id)

  @doc """
  Creates a user directly. Primarily used for testing.

  ## Examples

      iex> create_user(%{clerk_id: "user_123", email: "test@example.com"})
      {:ok, %User{}}

  """
  def create_user(attrs) when is_map(attrs) do
    %User{}
    |> User.changeset(attrs)
    |> Repo.insert()
  end

  @doc """
  Creates or updates a user from Clerk JWT claims.

  Fetches full user profile from Clerk's API and creates/updates the local user record.

  ## Examples

      iex> create_or_update_user_from_clerk(%{"sub" => "user_123"})
      {:ok, %User{}}

      iex> create_or_update_user_from_clerk(%{})
      {:error, %Ecto.Changeset{}}

  """
  def create_or_update_user_from_clerk(clerk_claims) do
    clerk_id = clerk_claims["sub"]

    with {:ok, clerk_user} <- ItTakesAVillage.Auth.ClerkAPI.get_user(clerk_id) do
      attrs = ItTakesAVillage.Auth.ClerkAPI.extract_user_attrs(clerk_user)
      upsert_user(clerk_id, attrs)
    end
  end

  defp upsert_user(clerk_id, attrs) do
    case get_user_by_clerk_id(clerk_id) do
      nil -> %User{}
      user -> user
    end
    |> User.changeset(attrs)
    |> Repo.insert_or_update()
  end
end
