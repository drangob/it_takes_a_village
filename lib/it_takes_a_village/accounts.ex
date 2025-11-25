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

    # Fetch full user data from Clerk API
    case ItTakesAVillage.Auth.ClerkAPI.get_user(clerk_id) do
      {:ok, clerk_user} ->
        # Extract user attributes from Clerk API response
        attrs = ItTakesAVillage.Auth.ClerkAPI.extract_user_attrs(clerk_user)

        case get_user_by_clerk_id(clerk_id) do
          nil ->
            # Create new user
            %User{}
            |> User.changeset(attrs)
            |> Repo.insert()

          user ->
            # Update existing user with latest data
            user
            |> User.changeset(attrs)
            |> Repo.update()
        end

      {:error, reason} ->
        {:error, reason}
    end
  end
end
