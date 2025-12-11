defmodule ItTakesAVillageWeb.RateNamesLiveTest do
  use ItTakesAVillageWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  setup %{conn: conn} do
    user = user_fixture()
    name1 = name_fixture(%{name: "Oliver", gender: :male})
    name2 = name_fixture(%{name: "Olivia", gender: :female})

    %{conn: log_in_user(conn, user), user: user, names: [name1, name2]}
  end

  describe "rate names page" do
    test "displays a name to rate", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/app/rate")

      # Should show a name after connected mount
      html = render(view)
      assert html =~ "Oliver" or html =~ "Olivia"
      assert html =~ "rated"
      assert html =~ "remaining"
    end

    test "slider updates score display", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/app/rate")

      # Wait for connected mount
      _ = render(view)

      # Change slider value
      html =
        view
        |> element("form")
        |> render_change(%{"score" => "8"})

      # Score is displayed in a large text div
      assert html =~ "text-6xl"
      assert html =~ "8"
    end

    test "submitting a rating advances to next name", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/app/rate")

      # Wait for connected mount
      html = render(view)
      assert html =~ "0 rated"

      # Submit rating
      html =
        view
        |> element("button", "Rate & Next")
        |> render_click()

      assert html =~ "1 rated"
    end

    test "shows completion state when all names rated", %{conn: conn, names: names} do
      {:ok, view, _html} = live(conn, ~p"/app/rate")

      # Wait for connected mount
      _ = render(view)

      # Rate all names
      for _name <- names do
        view
        |> element("button", "Rate & Next")
        |> render_click()
      end

      html = render(view)
      assert html =~ "All done!"
      assert html =~ "Back to Dashboard"
    end

    test "skip button advances without rating", %{conn: conn} do
      {:ok, view, _html} = live(conn, ~p"/app/rate")

      # Wait for connected mount
      html = render(view)
      assert html =~ "0 rated"

      # Skip
      view
      |> element("button", "Skip for now")
      |> render_click()

      html = render(view)
      # Count should still be 0
      assert html =~ "0 rated"
    end
  end
end
