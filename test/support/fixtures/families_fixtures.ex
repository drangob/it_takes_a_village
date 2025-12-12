defmodule ItTakesAVillage.FamiliesFixtures do
  @moduledoc """
  Test fixtures for the Families context.
  """

  alias ItTakesAVillage.Families

  import ItTakesAVillage.AccountsFixtures

  @doc """
  Generate a family with a parent group and the given user as a member.
  If no user is provided, creates a new user.
  """
  def family_fixture(user \\ nil, attrs \\ %{}) do
    user = user || user_fixture()

    {:ok, family} =
      Families.create_family(
        user,
        Enum.into(attrs, %{name: "Family#{System.unique_integer([:positive])}"})
      )

    family
  end

  @doc """
  Generate a non-parent group for a family.
  """
  def group_fixture(family, attrs \\ %{}) do
    {:ok, group} =
      Families.create_group(
        family,
        Enum.into(attrs, %{
          name: "Group#{System.unique_integer([:positive])}",
          score_threshold: 50
        })
      )

    group
  end
end
