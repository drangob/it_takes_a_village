defmodule ItTakesAVillageWeb.Family.FinetuneLiveTest do
  use ItTakesAVillageWeb.ConnCase, async: true

  import Phoenix.LiveViewTest
  import ItTakesAVillage.AccountsFixtures
  import ItTakesAVillage.FamiliesFixtures
  import ItTakesAVillage.NamesFixtures

  alias ItTakesAVillage.Families
  alias ItTakesAVillage.Families.Finetuning

  defp setup_fine_tuned_family(opts \\ []) do
    parent_a = user_fixture()
    family = family_fixture(parent_a)

    parent_b = user_fixture()
    parent_group = Families.get_parent_group(family)
    {:ok, _} = Families.add_member(parent_group, parent_b)

    m_a = Families.get_user_membership(parent_a, family)
    m_b = Families.get_user_membership(parent_b, family)

    names =
      for label <- Keyword.get(opts, :names, ["Eli", "Robin", "William"]) do
        name_fixture(%{name: label, gender: :male})
      end

    for n <- names do
      {:ok, _} = Finetuning.add_to_pool(family.id, n.id, m_a.id)
    end

    %{
      parent_a: parent_a,
      parent_b: parent_b,
      family: family,
      membership_a: m_a,
      membership_b: m_b,
      names: names
    }
  end

  defp record(membership, family, winner, loser, round) do
    {:ok, _} =
      Finetuning.record_comparison(membership.id, family.id, %{
        name_a_id: winner.id,
        name_b_id: loser.id,
        winner_name_id: winner.id,
        round: round
      })
  end

  describe "My Rankings (no % badge)" do
    test "renders rank + W-L-D without a percentage badge", %{conn: conn} do
      %{parent_a: parent, family: family, membership_a: m, names: [eli, robin, _william]} =
        setup_fine_tuned_family()

      # Eli beats Robin twice: enough for a rank
      record(m, family, eli, robin, 1)
      record(m, family, eli, robin, 2)

      {:ok, view, _html} =
        conn |> log_in_user(parent) |> live(~p"/app/families/#{family.id}/finetune")

      render_click(view, "set_view_mode", %{"mode" => "results"})
      html = render(view)

      assert html =~ "Rankings"
      # Rank badges and W-L-D still present
      assert html =~ "#1"
      assert html =~ "2W"
      # No raw percentage badge
      refute html =~ ~r/badge-secondary[^>]*>\s*\d+%/
    end
  end

  describe "Together view" do
    test "dropdown shows each parent's rank as #N, not a percentage", %{conn: conn} do
      %{
        parent_a: parent_a,
        family: family,
        membership_a: m_a,
        membership_b: m_b,
        names: [eli, robin, william]
      } = setup_fine_tuned_family()

      # Parent A: Eli > Robin > William
      record(m_a, family, eli, robin, 1)
      record(m_a, family, eli, william, 1)
      record(m_a, family, robin, william, 2)

      # Parent B: same order, so agreement should be high
      record(m_b, family, eli, robin, 1)
      record(m_b, family, eli, william, 1)
      record(m_b, family, robin, william, 2)

      {:ok, view, _html} =
        conn |> log_in_user(parent_a) |> live(~p"/app/families/#{family.id}/finetune")

      render_click(view, "set_view_mode", %{"mode" => "together"})
      html = render(view)

      assert html =~ "Together"
      # Each parent's rank is shown as "#1" / "#2" / "#3", not a percentage
      assert html =~ "#1"
      assert html =~ "#2"
      assert html =~ "#3"
      refute html =~ ~r/badge-secondary[^>]*>\s*\d+%/
      # Agreement label is present and should be very high since rankings match
      assert html =~ "Very High"
    end

    test "disagreement across parents produces a low agreement label", %{conn: conn} do
      %{
        parent_a: parent_a,
        family: family,
        membership_a: m_a,
        membership_b: m_b,
        names: [eli, robin, william]
      } = setup_fine_tuned_family()

      # Parent A: Eli > Robin > William
      record(m_a, family, eli, robin, 1)
      record(m_a, family, eli, william, 1)
      record(m_a, family, robin, william, 2)

      # Parent B: exact opposite — William > Robin > Eli
      record(m_b, family, william, robin, 1)
      record(m_b, family, william, eli, 1)
      record(m_b, family, robin, eli, 2)

      {:ok, view, _html} =
        conn |> log_in_user(parent_a) |> live(~p"/app/families/#{family.id}/finetune")

      render_click(view, "set_view_mode", %{"mode" => "together"})
      html = render(view)

      # With fully reversed ranks on 3 names, agreement for the top/bottom
      # entries is 1 - 2/2 = 0.0 which buckets as "Low".
      assert html =~ "Low"
    end

    test "name one parent hasn't compared shows 'Not enough data'", %{conn: conn} do
      %{
        parent_a: parent_a,
        family: family,
        membership_a: m_a,
        membership_b: m_b,
        names: [eli, robin, william]
      } = setup_fine_tuned_family()

      # Parent A rates all three
      record(m_a, family, eli, robin, 1)
      record(m_a, family, eli, william, 1)
      record(m_a, family, robin, william, 2)

      # Parent B only compares Eli vs Robin — William is unrated
      record(m_b, family, eli, robin, 1)

      {:ok, view, _html} =
        conn |> log_in_user(parent_a) |> live(~p"/app/families/#{family.id}/finetune")

      render_click(view, "set_view_mode", %{"mode" => "together"})
      html = render(view)

      assert html =~ "Not enough data"
    end
  end

  describe "help popover" do
    test "? button opens the rankings help modal", %{conn: conn} do
      %{parent_a: parent, family: family, membership_a: m, names: [eli, robin, _]} =
        setup_fine_tuned_family()

      record(m, family, eli, robin, 1)

      {:ok, view, _html} =
        conn |> log_in_user(parent) |> live(~p"/app/families/#{family.id}/finetune")

      render_click(view, "set_view_mode", %{"mode" => "results"})
      refute render(view) =~ "How your rankings work"

      render_click(view, "show_help", %{"topic" => "rankings"})
      html = render(view)
      assert html =~ "How your rankings work"
      assert html =~ "Elo"

      render_click(view, "hide_help", %{})
      refute render(view) =~ "How your rankings work"
    end

    test "? button opens the together help modal", %{conn: conn} do
      %{
        parent_a: parent,
        family: family,
        membership_a: m_a,
        membership_b: m_b,
        names: [eli, robin, _]
      } = setup_fine_tuned_family()

      record(m_a, family, eli, robin, 1)
      record(m_b, family, eli, robin, 1)

      {:ok, view, _html} =
        conn |> log_in_user(parent) |> live(~p"/app/families/#{family.id}/finetune")

      render_click(view, "set_view_mode", %{"mode" => "together"})
      render_click(view, "show_help", %{"topic" => "together"})

      html = render(view)
      assert html =~ "How Together works"
      assert html =~ "geometric mean"
      assert html =~ "Landis"
    end
  end
end
