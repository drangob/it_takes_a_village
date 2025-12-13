defmodule ItTakesAVillageWeb.FamilyLiveTest do
  use ItTakesAVillageWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "PickerLive" do
    test "routing /app uses the rate picker (multi-family renders picker page)", %{conn: conn} do
      user = user_fixture()
      _family = family_fixture(user, %{name: "Smith Family"})
      _family2 = family_fixture(user, %{name: "Jones Family"})

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app")

      assert has_element?(view, "h1", "Rate names")
      assert has_element?(view, "a", "Smith Family")
      assert has_element?(view, "a", "Jones Family")
    end

    test "renders family picker", %{conn: conn} do
      user = user_fixture()
      _family = family_fixture(user, %{name: "Smith Family"})
      _family2 = family_fixture(user, %{name: "Jones Family"})

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/family")

      assert has_element?(view, "h1", "Family")
      assert has_element?(view, "a", "Smith Family")
      assert has_element?(view, "a", "Jones Family")
    end

    test "redirects to family detail with single family", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)

      conn = log_in_user(conn, user)

      assert {:error, {:live_redirect, %{to: path}}} = live(conn, ~p"/app/family")
      assert path == ~p"/app/families/#{family.id}"
    end

    test "redirects to onboarding when no families", %{conn: conn} do
      user = user_fixture()

      conn = log_in_user(conn, user)

      assert {:error, {:redirect, %{to: "/app/onboarding"}}} = live(conn, ~p"/app/family")
    end

    test "rate picker entrypoint redirects to canonical rate page when user has one family", %{
      conn: conn
    } do
      user = user_fixture()
      family = family_fixture(user)

      conn = log_in_user(conn, user)

      assert {:error, {:live_redirect, %{to: path}}} = live(conn, ~p"/app/family/rate")
      assert path == ~p"/app/families/#{family.id}/rate"
    end

    test "shortlist picker entrypoint redirects to canonical shortlist page when user has one family",
         %{
           conn: conn
         } do
      user = user_fixture()
      family = family_fixture(user)

      conn = log_in_user(conn, user)

      assert {:error, {:live_redirect, %{to: path}}} = live(conn, ~p"/app/family/shortlist")
      assert path == ~p"/app/families/#{family.id}/shortlist"
    end
  end

  describe "DetailsLive" do
    test "renders family details for members", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user, %{name: "Test Family"})

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}")

      assert has_element?(view, "h1", "Test Family")
      assert has_element?(view, "h2", "Groups")
      assert has_element?(view, "h3", "Parents")
    end

    test "shows add group button for parents", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}")

      assert has_element?(view, "button", "Add Group")
    end

    test "redirects non-members to onboarding", %{conn: conn} do
      owner = user_fixture()
      family = family_fixture(owner)
      other_user = user_fixture()

      conn = log_in_user(conn, other_user)

      # User without family gets redirected to onboarding first
      assert {:error, {:redirect, %{to: "/app/onboarding"}}} =
               live(conn, ~p"/app/families/#{family.id}")
    end
  end

  describe "RateLive" do
    test "does not render a random name during the initial disconnected render", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      _name = name_fixture(%{name: "TestName"})

      conn =
        conn
        |> log_in_user(user)
        |> get(~p"/app/families/#{family.id}/rate")

      html = html_response(conn, 200)

      assert html =~ "Loading next name"
      refute html =~ "TestName"
    end

    test "renders rating interface", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      _name = name_fixture(%{name: "TestName"})

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/rate")

      assert has_element?(view, "h1", "TestName")
      # Thumb rating buttons
      assert has_element?(view, "button[phx-value-rating='love']")
      assert has_element?(view, "button[phx-value-rating='hate']")
      assert has_element?(view, "a", "Your ratings")
    end

    test "shows back button when user has multiple families", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      _family2 = family_fixture(user)
      _name = name_fixture(%{name: "TestName"})

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/rate")

      assert has_element?(view, "a", "Back to family picker")
    end

    test "does not show back button when user has a single family", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      _name = name_fixture(%{name: "TestName"})

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/rate")

      refute has_element?(view, "a", "Back to family picker")
    end

    test "shows completion when no names left", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      # No names in database

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/rate")

      assert has_element?(view, "h2", "All done!")
      assert has_element?(view, "a", "Your ratings")
    end
  end

  describe "RatingHistoryLive" do
    test "lists and deletes previous ratings", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      name = name_fixture(%{name: "TestName"})

      membership = ItTakesAVillage.Families.get_user_membership_by_family_id(user, family.id)
      {:ok, rating} = ItTakesAVillage.Families.rate_name(membership, family, name.id, 7)

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/rate/history")

      assert has_element?(view, "#rating-history-page")
      assert has_element?(view, "div", "TestName")
      assert has_element?(view, "#delete-rating-#{rating.id}")

      _html =
        view
        |> element("#delete-rating-#{rating.id}")
        |> render_click()

      refute has_element?(view, "#delete-rating-#{rating.id}")
    end
  end

  describe "ShortlistLive" do
    test "renders shortlist page for members (empty state by default)", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/shortlist")

      assert has_element?(view, "#shortlist-page")
      assert has_element?(view, "h1", "Shortlist")
      assert has_element?(view, "form#shortlist-filters")
      assert has_element?(view, "span.label", "Groups")
      assert has_element?(view, "div", "No names meet this threshold")
    end

    test "filters by threshold, gender, and search", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)

      membership = ItTakesAVillage.Families.get_user_membership_by_family_id(user, family.id)

      ava = name_fixture(%{name: "Ava", gender: :female})
      noah = name_fixture(%{name: "Noah", gender: :male})

      {:ok, _} = ItTakesAVillage.Families.rate_name(membership, family, ava.id, 9)
      {:ok, _} = ItTakesAVillage.Families.rate_name(membership, family, noah.id, 6)

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/shortlist")

      # Default parent threshold is 70% (7/10): Ava shows, Noah doesn't
      assert has_element?(view, "div", "Ava")
      refute has_element?(view, "div", "Noah")

      _html =
        view
        |> form("#shortlist-filters", %{
          "filters" => %{
            "threshold_pct" => "0",
            "gender" => "",
            "q" => "",
            "sort" => "avg_desc"
          }
        })
        |> render_change()

      assert has_element?(view, "div", "Ava")
      assert has_element?(view, "div", "Noah")

      _html =
        view
        |> form("#shortlist-filters", %{
          "filters" => %{
            "threshold_pct" => "0",
            "gender" => "male",
            "q" => "",
            "sort" => "avg_desc"
          }
        })
        |> render_change()

      refute has_element?(view, "div", "Ava")
      assert has_element?(view, "div", "Noah")

      _html =
        view
        |> form("#shortlist-filters", %{
          "filters" => %{
            "threshold_pct" => "0",
            "gender" => "",
            "q" => "av",
            "sort" => "avg_desc"
          }
        })
        |> render_change()

      assert has_element?(view, "div", "Ava")
      refute has_element?(view, "div", "Noah")
    end

    test "redirects non-members to the shortlist picker", %{conn: conn} do
      owner = user_fixture()
      family = family_fixture(owner)

      other_user = user_fixture()
      _other_family = family_fixture(other_user)

      conn = log_in_user(conn, other_user)

      assert {:error, {:live_redirect, %{to: path}}} =
               live(conn, ~p"/app/families/#{family.id}/shortlist")

      assert path == ~p"/app/family/shortlist"
    end
  end

  describe "JoinLive" do
    test "renders join page for valid token", %{conn: conn} do
      owner = user_fixture()
      family = family_fixture(owner, %{name: "Welcome Family"})
      group = group_fixture(family, %{name: "Grandparents"})
      new_user = user_fixture()

      {:ok, view, _html} =
        conn
        |> log_in_user(new_user)
        |> live(~p"/join/#{group.invite_token}")

      assert has_element?(view, "h1", "Join Welcome Family")
      assert has_element?(view, "strong", "Grandparents")
      assert has_element?(view, "button", "Join Family")
    end

    test "shows error for invalid token", %{conn: conn} do
      user = user_fixture()

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/join/invalid_token")

      assert has_element?(view, "h1", "Invalid Invite")
    end

    test "joins family on button click", %{conn: conn} do
      owner = user_fixture()
      family = family_fixture(owner)
      group = group_fixture(family)
      new_user = user_fixture()

      conn = log_in_user(conn, new_user)

      {:ok, view, _html} = live(conn, ~p"/join/#{group.invite_token}")

      # Click join - should redirect to family page
      {:ok, _view, html} =
        view
        |> element("button", "Join Family")
        |> render_click()
        |> follow_redirect(conn)

      assert html =~ family.name
    end
  end
end
