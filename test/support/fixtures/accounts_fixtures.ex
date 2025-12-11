defmodule ItTakesAVillage.AccountsFixtures do
  @moduledoc """
  Test fixtures for the Accounts context.
  """

  alias ItTakesAVillage.Accounts

  @doc """
  Generate a user with unique attributes.
  """
  def user_fixture(attrs \\ %{}) do
    {:ok, user} =
      attrs
      |> Enum.into(%{
        clerk_id: "user_#{System.unique_integer([:positive])}",
        email: "test#{System.unique_integer([:positive])}@example.com",
        name: "Test User"
      })
      |> Accounts.create_user()

    user
  end
end
