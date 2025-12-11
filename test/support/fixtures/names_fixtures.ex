defmodule ItTakesAVillage.NamesFixtures do
  @moduledoc """
  Test fixtures for the Names context.
  """

  alias ItTakesAVillage.Names

  @doc """
  Generate a name with unique attributes.
  """
  def name_fixture(attrs \\ %{}) do
    {:ok, name} =
      attrs
      |> Enum.into(%{
        name: "Name#{System.unique_integer([:positive])}",
        gender: :neutral
      })
      |> Names.create_name()

    name
  end
end
