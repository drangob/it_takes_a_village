defmodule ItTakesAVillageWeb.DashboardLive do
  use ItTakesAVillageWeb, :live_view

  @impl true
  def mount(_params, _session, socket) do
    {:ok, socket}
  end
end
