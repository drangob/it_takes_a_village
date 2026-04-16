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

    test "shows gender lock card for parents", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}")

      assert has_element?(view, "h2", "Baby's Gender")
      assert has_element?(view, "button", "Boy")
      assert has_element?(view, "button", "Girl")
      assert has_element?(view, "button", "Not set")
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
      _name = name_fixture(%{name: "Testname"})

      conn =
        conn
        |> log_in_user(user)
        |> get(~p"/app/families/#{family.id}/rate")

      html = html_response(conn, 200)

      assert html =~ "Loading next name"
      refute html =~ "Testname"
    end

    test "renders rating interface", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      _name = name_fixture(%{name: "Testname"})

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/rate")

      assert has_element?(view, "h1", "Testname")
      # Thumb rating buttons
      assert has_element?(view, "button[phx-value-rating='love']")
      assert has_element?(view, "button[phx-value-rating='hate']")
      assert has_element?(view, "a", "Your ratings")
    end

    test "shows back button when user has multiple families", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      _family2 = family_fixture(user)
      _name = name_fixture(%{name: "Testname"})

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/rate")

      assert has_element?(view, "a", "Back to family picker")
    end

    test "does not show back button when user has a single family", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      _name = name_fixture(%{name: "Testname"})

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

    test "thumb rating buttons submit correct scores", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      membership = ItTakesAVillage.Families.get_user_membership_by_family_id(user, family.id)

      # Create a name to rate
      _name = name_fixture(%{name: "Testname"})

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/rate")

      # Click the love button (should give 10.0)
      view
      |> element("button[phx-value-rating='love']")
      |> render_click()

      # Verify the score was saved correctly
      ratings = ItTakesAVillage.Families.list_membership_ratings(membership)
      assert length(ratings) == 1
      [rating] = ratings
      assert rating.score == 10.0
    end

    test "skip button advances to next name without rating", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      membership = ItTakesAVillage.Families.get_user_membership_by_family_id(user, family.id)

      _name1 = name_fixture(%{name: "Firstname"})
      _name2 = name_fixture(%{name: "Secondname"})

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/rate")

      # Click skip
      view
      |> element("button", "Skip for now")
      |> render_click()

      # Verify no ratings were created
      ratings = ItTakesAVillage.Families.list_membership_ratings(membership)
      assert ratings == []
    end

    test "parent can open add-name modal and add a new name", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      _name = name_fixture(%{name: "Existing"})

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/rate")

      # Parent should see the add name button
      assert has_element?(view, "button", "Add name")

      # Open the modal
      view |> element("button", "Add name") |> render_click()
      assert has_element?(view, "#add-name-form")

      # Submit a new name
      view
      |> form("#add-name-form", %{add_name: %{name: "percy", gender: "male"}})
      |> render_submit()

      # Should show the new name as current card (normalized to "Percy")
      assert has_element?(view, "h1", "Percy")
    end

    test "add-name modal shows on completion card for parents", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      # No names - shows completion

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/rate")

      assert has_element?(view, "h2", "All done!")
      assert has_element?(view, "button", "Add a name")
    end

    test "add-name handles duplicate name gracefully", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      _name = name_fixture(%{name: "Percy", gender: :male})

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/rate")

      # Rate the existing name first
      view |> element("button[phx-value-rating='love']") |> render_click()

      # Now open add-name from the completion card and try to add "Percy" again
      view |> element("button", "Add a name") |> render_click()

      view
      |> form("#add-name-form", %{add_name: %{name: "percy", gender: "male"}})
      |> render_submit()

      # Should flash about already rated
      assert render(view) =~ "already rated"
    end
  end

  describe "RatingHistoryLive" do
    test "lists and deletes previous ratings", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      name = name_fixture(%{name: "Testname"})

      membership = ItTakesAVillage.Families.get_user_membership_by_family_id(user, family.id)
      {:ok, rating} = ItTakesAVillage.Families.rate_name(membership, family, name.id, 7)

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/rate/history")

      assert has_element?(view, "#rating-history-page")
      assert has_element?(view, "div", "Testname")
      assert has_element?(view, "#delete-rating-#{rating.id}")

      # Click delete button - shows confirmation modal
      _html =
        view
        |> element("#delete-rating-#{rating.id}")
        |> render_click()

      # Confirm deletion in modal
      _html = render_click(view, "confirm_action")

      refute has_element?(view, "#delete-rating-#{rating.id}")
    end

    test "displays float scores correctly formatted", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      name1 = name_fixture(%{name: "FloatName"})
      name2 = name_fixture(%{name: "WholeName"})

      membership = ItTakesAVillage.Families.get_user_membership_by_family_id(user, family.id)
      {:ok, _} = ItTakesAVillage.Families.rate_name(membership, family, name1.id, 7.5)
      {:ok, _} = ItTakesAVillage.Families.rate_name(membership, family, name2.id, 8.0)

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/rate/history")

      # Float score should show decimal
      assert has_element?(view, ".badge", "7.5/10")
      # Whole number float should show without decimal
      assert has_element?(view, ".badge", "8/10")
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

      # Lower threshold to show both names
      _html =
        view
        |> form("#shortlist-filters", %{"filters" => %{"threshold_pct" => "0"}})
        |> render_change()

      assert has_element?(view, "div", "Ava")
      assert has_element?(view, "div", "Noah")

      # Filter by gender using dropdown event (gender/sort now use select_filter event)
      _html = render_click(view, "select_filter", %{"key" => "gender", "value" => "male"})

      refute has_element?(view, "div", "Ava")
      assert has_element?(view, "div", "Noah")

      # Reset gender and filter by search
      _html = render_click(view, "select_filter", %{"key" => "gender", "value" => ""})

      _html =
        view
        |> form("#shortlist-filters", %{"filters" => %{"q" => "av"}})
        |> render_change()

      assert has_element?(view, "div", "Ava")
      refute has_element?(view, "div", "Noah")
    end

    test "dropdown filters do not interfere with each other", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)

      membership = ItTakesAVillage.Families.get_user_membership_by_family_id(user, family.id)

      ava = name_fixture(%{name: "Ava", gender: :female})
      noah = name_fixture(%{name: "Noah", gender: :male})

      {:ok, _} = ItTakesAVillage.Families.rate_name(membership, family, ava.id, 9)
      {:ok, _} = ItTakesAVillage.Families.rate_name(membership, family, noah.id, 8)

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/shortlist")

      # Lower threshold to show both names
      _html =
        view
        |> form("#shortlist-filters", %{"filters" => %{"threshold_pct" => "0"}})
        |> render_change()

      assert has_element?(view, "div", "Ava")
      assert has_element?(view, "div", "Noah")

      # Change sort to "name_asc" - both names should still be visible
      _html = render_click(view, "select_filter", %{"key" => "sort", "value" => "name_asc"})

      assert has_element?(view, "div", "Ava")
      assert has_element?(view, "div", "Noah")

      # Now filter by gender (female only) - sort should remain "name_asc"
      _html = render_click(view, "select_filter", %{"key" => "gender", "value" => "female"})

      # Only Ava should show (female filter applied)
      assert has_element?(view, "div", "Ava")
      refute has_element?(view, "div", "Noah")

      # Change sort again - gender filter should still be applied
      _html = render_click(view, "select_filter", %{"key" => "sort", "value" => "avg_desc"})

      # Still only Ava (gender filter preserved)
      assert has_element?(view, "div", "Ava")
      refute has_element?(view, "div", "Noah")

      # Reset gender to "all" - Noah should reappear
      _html = render_click(view, "select_filter", %{"key" => "gender", "value" => ""})

      assert has_element?(view, "div", "Ava")
      assert has_element?(view, "div", "Noah")
    end

    test "select_filter event sends correct values for each option", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)

      membership = ItTakesAVillage.Families.get_user_membership_by_family_id(user, family.id)

      ava = name_fixture(%{name: "Ava", gender: :female})
      noah = name_fixture(%{name: "Noah", gender: :male})
      sam = name_fixture(%{name: "Sam", gender: :neutral})

      {:ok, _} = ItTakesAVillage.Families.rate_name(membership, family, ava.id, 9)
      {:ok, _} = ItTakesAVillage.Families.rate_name(membership, family, noah.id, 8)
      {:ok, _} = ItTakesAVillage.Families.rate_name(membership, family, sam.id, 7)

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/shortlist")

      # Lower threshold to show all names
      _html =
        view
        |> form("#shortlist-filters", %{"filters" => %{"threshold_pct" => "0"}})
        |> render_change()

      # Test male filter - should show Noah and Sam (neutral)
      _html = render_click(view, "select_filter", %{"key" => "gender", "value" => "male"})
      refute has_element?(view, "div", "Ava")
      assert has_element?(view, "div", "Noah")
      assert has_element?(view, "div", "Sam")

      # Test female filter - should show Ava and Sam (neutral)
      _html = render_click(view, "select_filter", %{"key" => "gender", "value" => "female"})
      assert has_element?(view, "div", "Ava")
      refute has_element?(view, "div", "Noah")
      assert has_element?(view, "div", "Sam")

      # Test "all" filter - should show everyone
      _html = render_click(view, "select_filter", %{"key" => "gender", "value" => ""})
      assert has_element?(view, "div", "Ava")
      assert has_element?(view, "div", "Noah")
      assert has_element?(view, "div", "Sam")
    end

    test "filters persist across multiple filter changes", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)

      membership = ItTakesAVillage.Families.get_user_membership_by_family_id(user, family.id)

      ava = name_fixture(%{name: "Ava", gender: :female})
      anna = name_fixture(%{name: "Anna", gender: :female})
      noah = name_fixture(%{name: "Noah", gender: :male})

      {:ok, _} = ItTakesAVillage.Families.rate_name(membership, family, ava.id, 9)
      {:ok, _} = ItTakesAVillage.Families.rate_name(membership, family, anna.id, 8)
      {:ok, _} = ItTakesAVillage.Families.rate_name(membership, family, noah.id, 7)

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/shortlist")

      # Lower threshold
      _html =
        view
        |> form("#shortlist-filters", %{"filters" => %{"threshold_pct" => "0"}})
        |> render_change()

      # Filter by female gender
      _html = render_click(view, "select_filter", %{"key" => "gender", "value" => "female"})
      assert has_element?(view, "div", "Ava")
      assert has_element?(view, "div", "Anna")
      refute has_element?(view, "div", "Noah")

      # Add search filter - should combine with gender filter
      _html =
        view
        |> form("#shortlist-filters", %{"filters" => %{"q" => "av"}})
        |> render_change()

      # Only Ava matches both filters
      assert has_element?(view, "div", "Ava")
      refute has_element?(view, "div", "Anna")
      refute has_element?(view, "div", "Noah")

      # Change sort - gender and search should persist
      _html = render_click(view, "select_filter", %{"key" => "sort", "value" => "name_asc"})

      # Still only Ava
      assert has_element?(view, "div", "Ava")
      refute has_element?(view, "div", "Anna")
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

  describe "FinetuneLive" do
    test "shows empty pool state", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/finetune")

      assert has_element?(view, "h2", "Start Fine-Tuning")
    end

    test "shows ready-to-rate view after adding names", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      membership = ItTakesAVillage.Families.get_user_membership(user, family)
      name_a = name_fixture(%{name: "Percy", gender: :male})
      name_b = name_fixture(%{name: "Oliver", gender: :male})

      ItTakesAVillage.Families.Finetuning.add_to_pool(family.id, name_a.id, membership.id)
      ItTakesAVillage.Families.Finetuning.add_to_pool(family.id, name_b.id, membership.id)

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/finetune")

      assert has_element?(view, "button", "Start Round")
      assert has_element?(view, "button", "Manage pool")
    end

    test "can complete a round of H2H comparisons", %{conn: conn} do
      user = user_fixture()
      family = family_fixture(user)
      membership = ItTakesAVillage.Families.get_user_membership(user, family)
      name_a = name_fixture(%{name: "Percy", gender: :male})
      name_b = name_fixture(%{name: "Oliver", gender: :male})

      ItTakesAVillage.Families.Finetuning.add_to_pool(family.id, name_a.id, membership.id)
      ItTakesAVillage.Families.Finetuning.add_to_pool(family.id, name_b.id, membership.id)

      {:ok, view, _html} =
        conn
        |> log_in_user(user)
        |> live(~p"/app/families/#{family.id}/finetune")

      # Start round
      view |> element("button", "Start Round") |> render_click()

      # Should show matchup UI with "vs"
      assert render(view) =~ "vs"
      assert render(view) =~ "Round 1"

      # Pick a winner by name ID
      view
      |> element("button[phx-value-winner-id='#{name_a.id}']")
      |> render_click()

      # Round should be complete (only 1 pair for 2 names)
      assert render(view) =~ "Round 1 complete"
    end
  end
end
