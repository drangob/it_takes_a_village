defmodule ItTakesAVillage.RatingsTest do
  use ItTakesAVillage.DataCase, async: true

  alias ItTakesAVillage.Ratings

  describe "rate_name/3" do
    setup do
      %{user: user_fixture()}
    end

    test "creates a new rating", %{user: user} do
      name = name_fixture(%{name: "Oliver", gender: :male})
      assert {:ok, rating} = Ratings.rate_name(user, name.id, 8)
      assert rating.score == 8
      assert rating.user_id == user.id
      assert rating.name_id == name.id
    end

    test "updates an existing rating", %{user: user} do
      name = name_fixture(%{name: "Oliver", gender: :male})
      {:ok, _} = Ratings.rate_name(user, name.id, 5)
      {:ok, updated} = Ratings.rate_name(user, name.id, 9)

      assert updated.score == 9
      assert Ratings.count_rated_names(user.id) == 1
    end

    test "validates score is between 0 and 10", %{user: user} do
      name = name_fixture(%{name: "Oliver", gender: :male})
      assert {:error, changeset} = Ratings.rate_name(user, name.id, -1)
      assert "must be greater than or equal to 0" in errors_on(changeset).score

      assert {:error, changeset} = Ratings.rate_name(user, name.id, 11)
      assert "must be less than or equal to 10" in errors_on(changeset).score
    end
  end

  describe "get_rating/2" do
    setup do
      %{user: user_fixture()}
    end

    test "returns the rating for user and name", %{user: user} do
      name = name_fixture(%{name: "Oliver", gender: :male})
      {:ok, rating} = Ratings.rate_name(user, name.id, 7)
      assert Ratings.get_rating(user.id, name.id) == rating
    end

    test "returns nil when no rating exists", %{user: user} do
      name = name_fixture(%{name: "Oliver", gender: :male})
      assert Ratings.get_rating(user.id, name.id) == nil
    end
  end

  describe "get_next_unrated_name/1" do
    setup do
      %{user: user_fixture()}
    end

    test "returns an unrated name", %{user: user} do
      name = name_fixture(%{name: "Oliver", gender: :male})

      unrated = Ratings.get_next_unrated_name(user.id)
      assert unrated.id == name.id
    end

    test "returns nil when all names are rated", %{user: user} do
      name = name_fixture(%{name: "Oliver", gender: :male})
      {:ok, _} = Ratings.rate_name(user, name.id, 5)

      assert Ratings.get_next_unrated_name(user.id) == nil
    end

    test "excludes already rated names", %{user: user} do
      name1 = name_fixture(%{name: "Oliver", gender: :male})
      name2 = name_fixture(%{name: "Olivia", gender: :female})

      {:ok, _} = Ratings.rate_name(user, name1.id, 5)

      unrated = Ratings.get_next_unrated_name(user.id)
      assert unrated.id == name2.id
    end
  end

  describe "count_rated_names/1" do
    setup do
      %{user: user_fixture()}
    end

    test "returns the count of rated names", %{user: user} do
      name1 = name_fixture(%{name: "Oliver", gender: :male})
      name2 = name_fixture(%{name: "Olivia", gender: :female})

      assert Ratings.count_rated_names(user.id) == 0

      {:ok, _} = Ratings.rate_name(user, name1.id, 5)
      assert Ratings.count_rated_names(user.id) == 1

      {:ok, _} = Ratings.rate_name(user, name2.id, 7)
      assert Ratings.count_rated_names(user.id) == 2
    end
  end

  describe "list_user_ratings/1" do
    setup do
      %{user: user_fixture()}
    end

    test "returns ratings ordered by score descending", %{user: user} do
      name1 = name_fixture(%{name: "Oliver", gender: :male})
      name2 = name_fixture(%{name: "Olivia", gender: :female})
      name3 = name_fixture(%{name: "Quinn", gender: :neutral})

      {:ok, _} = Ratings.rate_name(user, name1.id, 5)
      {:ok, _} = Ratings.rate_name(user, name2.id, 9)
      {:ok, _} = Ratings.rate_name(user, name3.id, 7)

      ratings = Ratings.list_user_ratings(user.id)
      scores = Enum.map(ratings, & &1.score)

      assert scores == [9, 7, 5]
    end

    test "preloads the name association", %{user: user} do
      name = name_fixture(%{name: "Oliver", gender: :male})
      {:ok, _} = Ratings.rate_name(user, name.id, 8)

      [rating] = Ratings.list_user_ratings(user.id)
      assert rating.name.name == "Oliver"
    end
  end
end
