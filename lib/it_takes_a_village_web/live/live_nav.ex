defmodule ItTakesAVillageWeb.LiveNav do
  @moduledoc """
  Derives navigation-related assigns (like active sidebar section) from the current URI.

  This is attached once via `on_mount` in the router, so individual LiveViews don't
  need to manually assign navigation state.
  """

  import Phoenix.Component, only: [assign: 3]
  import Phoenix.LiveView, only: [attach_hook: 4]

  @type nav_section :: :rate | :family | :shortlist | :finetune | nil

  def on_mount(:default, _params, _session, socket) do
    {:cont,
     attach_hook(socket, :live_nav, :handle_params, fn _params, uri, socket ->
       path = uri |> URI.parse() |> Map.get(:path) || "/"

       {:cont,
        socket
        |> assign(:current_path, path)
        |> assign(:nav_section, nav_section_from_path(path))}
     end)}
  end

  defp nav_section_from_path(path) when path in ["/app", "/app/"], do: :rate

  defp nav_section_from_path(path) when is_binary(path) do
    cond do
      String.contains?(path, "/finetune") -> :finetune
      String.contains?(path, "/shortlist") -> :shortlist
      String.contains?(path, "/rate") -> :rate
      String.contains?(path, "/family") -> :family
      String.contains?(path, "/families") -> :family
      true -> nil
    end
  end

  defp nav_section_from_path(_path), do: nil
end
