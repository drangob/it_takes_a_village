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
  Renders a page that triggers Clerk's client-side signout,
  then redirects to complete the backend signout.
  """
  def signout(conn, _params) do
    render(conn, :signout)
  end

  @doc """
  Completes the signout by clearing the backend session and Clerk cookie.
  This is called after Clerk's client-side signOut() completes.
  """
  def signout_complete(conn, _params) do
    conn
    |> configure_session(drop: true)
    |> delete_resp_cookie("__session", path: "/")
    |> put_flash(:info, "You have been signed out.")
    |> redirect(to: ~p"/")
  end
end
