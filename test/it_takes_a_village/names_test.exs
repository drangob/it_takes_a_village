defmodule ItTakesAVillage.NamesTest do
  use ItTakesAVillage.DataCase, async: true

  alias ItTakesAVillage.Names
  alias ItTakesAVillage.Names.Name

  describe "create_name/1" do
    test "creates a name with valid attributes" do
      attrs = %{name: "Oliver", gender: :male}
      assert {:ok, %Name{} = name} = Names.create_name(attrs)
      assert name.name == "Oliver"
      assert name.gender == :male
    end

    test "fails with invalid gender" do
      attrs = %{name: "Test", gender: :invalid}
      assert {:error, changeset} = Names.create_name(attrs)
      assert "is invalid" in errors_on(changeset).gender
    end

    test "fails without required fields" do
      assert {:error, changeset} = Names.create_name(%{})
      assert "can't be blank" in errors_on(changeset).name
      assert "can't be blank" in errors_on(changeset).gender
    end

    test "enforces unique name + gender constraint" do
      attrs = %{name: "Oliver", gender: :male}
      assert {:ok, _} = Names.create_name(attrs)
      assert {:error, changeset} = Names.create_name(attrs)
      assert "has already been taken" in errors_on(changeset).name
    end
  end

  describe "list_names/0" do
    test "returns all names" do
      {:ok, name1} = Names.create_name(%{name: "Oliver", gender: :male})
      {:ok, name2} = Names.create_name(%{name: "Olivia", gender: :female})

      names = Names.list_names()
      assert length(names) == 2
      assert name1 in names
      assert name2 in names
    end
  end

  describe "list_names_by_gender/1" do
    test "filters names by gender" do
      {:ok, male_name} = Names.create_name(%{name: "Oliver", gender: :male})
      {:ok, _female_name} = Names.create_name(%{name: "Olivia", gender: :female})

      names = Names.list_names_by_gender(:male)
      assert length(names) == 1
      assert male_name in names
    end
  end

  describe "count_names/0" do
    test "returns the count of names" do
      assert Names.count_names() == 0

      {:ok, _} = Names.create_name(%{name: "Oliver", gender: :male})
      {:ok, _} = Names.create_name(%{name: "Olivia", gender: :female})

      assert Names.count_names() == 2
    end
  end

  describe "find_or_create_name/1" do
    test "creates a new name" do
      assert {:ok, %Name{} = name} = Names.find_or_create_name(%{name: "Percy", gender: :male})
      assert name.name == "Percy"
      assert name.gender == :male
      assert name.id != nil
    end

    test "returns existing name when duplicate" do
      {:ok, original} = Names.create_name(%{name: "Percy", gender: :male})
      {:ok, found} = Names.find_or_create_name(%{name: "Percy", gender: :male})
      assert found.id == original.id
    end

    test "normalizes name casing" do
      {:ok, name} = Names.find_or_create_name(%{name: "pERCY", gender: :male})
      assert name.name == "Percy"
    end

    test "returns error for invalid attrs" do
      assert {:error, _changeset} = Names.find_or_create_name(%{name: "", gender: :male})
    end
  end

  describe "get_name!/1" do
    test "returns the name with the given id" do
      {:ok, name} = Names.create_name(%{name: "Oliver", gender: :male})
      assert Names.get_name!(name.id) == name
    end

    test "raises when name doesn't exist" do
      assert_raise Ecto.NoResultsError, fn ->
        Names.get_name!(Ecto.UUID.generate())
      end
    end
  end
end
