defmodule ItTakesAVillageWeb.PageController do
  use ItTakesAVillageWeb, :controller

  def home(conn, _params) do
    render(conn, :home)
  end
end
