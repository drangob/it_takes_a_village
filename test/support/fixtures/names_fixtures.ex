defmodule ItTakesAVillage.NamesFixtures do
  @moduledoc """
  Test fixtures for the Names context.
  """

  alias ItTakesAVillage.Names

  @doc """
  Generate a name with unique attributes.
  """
  @letters ~c"abcdefghijklmnopqrstuvwxyz"

  def name_fixture(attrs \\ %{}) do
    {:ok, name} =
      attrs
      |> Enum.into(%{
        name: random_name(),
        gender: :neutral
      })
      |> Names.create_name()

    name
  end

  defp random_name do
    suffix =
      1..8
      |> Enum.map(fn _ -> Enum.random(@letters) end)
      |> List.to_string()

    "Test" <> suffix
  end
end
