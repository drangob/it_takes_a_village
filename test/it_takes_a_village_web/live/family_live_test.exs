defmodule ItTakesAVillageWeb.FamilyLiveTest do
  use ItTakesAVillageWeb.ConnCase, async: true

  import Phoenix.LiveViewTest

  describe "ListLive" do
    test "renders family list", %{conn: conn} do
      user = user_fixture()
      _family = family_fixture(user, %{name: "Smith Family"})
      _family2 = family_fixture(user, %{name: "Jones Family"})

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families")

      assert has_element?(view, "h1", "Your Families")
      assert has_element?(view, "h2", "Smith Family")
      assert has_element?(view, "h2", "Jones Family")
    end

    test "redirects to family detail with single family", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)

      conn = log_in_user(conn, user)

      assert {:error, {:live_redirect, %{to: path}}} = live(conn, ~p"/app/families")
      assert path == ~p"/app/families/#{family.id}"
    end

    test "redirects to onboarding when no families", %{conn: conn} do
      user = user_fixture()

      conn = log_in_user(conn, user)

      assert {:error, {:redirect, %{to: "/app/onboarding"}}} = live(conn, ~p"/app/families")
    end
  end

  describe "ShowLive" do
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
      assert has_element?(view, "button", "Rate & Next")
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
