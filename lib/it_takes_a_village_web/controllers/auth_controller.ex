defmodule ItTakesAVillageWeb.AuthController do
  use ItTakesAVillageWeb, :controller

  @doc """
  Shows the login page with Clerk's sign-in component.
  """
  def login(conn, _params) do
    # If already signed in, redirect to home
    if conn.assigns[:current_user] do
      redirect(conn, to: ~p"/")
    else
      render(conn, :login)
    end
  end

  @doc """
  Signs the user out by clearing the Clerk session cookie.
  """
  def signout(conn, _params) do
    conn
    |> configure_session(drop: true)
    |> delete_resp_cookie("__session", path: "/")
    |> put_flash(:info, "You have been signed out.")
    |> redirect(to: ~p"/")
  end
end
