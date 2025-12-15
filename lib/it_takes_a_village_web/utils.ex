defmodule ItTakesAVillageWeb.Utils do
  @moduledoc """
  Utility functions for formatting and presentation in the web layer.
  """

  @doc """
  Format a score for display. Shows whole numbers without decimals (e.g., "8")
  and decimals with one place (e.g., "7.5").
  """
  def format_score(score) when is_float(score) do
    if score == trunc(score) do
      trunc(score) |> to_string()
    else
      :erlang.float_to_binary(score, decimals: 1)
    end
  end

  def format_score(score) when is_integer(score), do: to_string(score)
  def format_score(_), do: "—"
end
