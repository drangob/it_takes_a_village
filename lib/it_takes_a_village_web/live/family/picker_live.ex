defmodule ItTakesAVillageWeb.Family.PickerLive do
  use ItTakesAVillageWeb, :live_view

  alias ItTakesAVillage.Families

  @impl true
  def mount(_params, _session, socket) do
    user = socket.assigns.current_user
    destination = destination_from_action(socket.assigns.live_action)
    families = Families.list_user_families(user)

    case families do
      [family] ->
        {:ok, push_navigate(socket, to: family_path(destination, family))}

      [] ->
        # Should be unreachable due to LiveAuth :require_authenticated_with_family,
        # but keep a safe fallback in case of data inconsistency.
        {:ok,
         socket
         |> put_flash(:error, "You must be a member of a family")
         |> push_navigate(to: ~p"/app")}

      _ ->
        {:ok, assign(socket, families: families, destination: destination)}
    end
  end

  defp destination_from_action(:details), do: :details
  defp destination_from_action(:rate), do: :rate
  defp destination_from_action(:shortlist), do: :shortlist
  defp destination_from_action(:finetune), do: :finetune
  defp destination_from_action(_), do: :details

  defp family_path(:details, family), do: ~p"/app/families/#{family.id}"
  defp family_path(:rate, family), do: ~p"/app/families/#{family.id}/rate"
  defp family_path(:shortlist, family), do: ~p"/app/families/#{family.id}/shortlist"
  defp family_path(:finetune, family), do: ~p"/app/families/#{family.id}/finetune"

  @impl true
  def render(assigns) do
    ~H"""
    <.page max_width={:two_xl} class="flex flex-col gap-8">
      <.page_header
        title={page_title(@destination)}
        subtitle={page_subtitle(@destination)}
      />

      <div class="grid gap-4">
        <.card_link
          :for={family <- @families}
          navigate={family_path(@destination, family)}
          title={family.name}
        >
        </.card_link>
      </div>
    </.page>
    """
  end

  defp page_title(:details), do: "Family"
  defp page_title(:rate), do: "Rate names"
  defp page_title(:shortlist), do: "Shortlist"
  defp page_title(:finetune), do: "Fine-tune"

  defp page_subtitle(:details), do: "Choose a family"
  defp page_subtitle(:rate), do: "Choose a family to rate names"
  defp page_subtitle(:shortlist), do: "Choose a family to view the shortlist"
  defp page_subtitle(:finetune), do: "Choose a family to fine-tune names"
end
