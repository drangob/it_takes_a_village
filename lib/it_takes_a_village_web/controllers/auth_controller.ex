defmodule ItTakesAVillageWeb.AuthController do
  use ItTakesAVillageWeb, :controller

  @doc """
  Shows the login page with Clerk's sign-in component.
  """
  def login(conn, _params) do
    # If already signed in, redirect to return_to or default path
    if conn.assigns[:current_user] do
      redirect_after_login(conn)
    else
      render(conn, :login)
    end
  end

  defp redirect_after_login(conn) do
    case get_session(conn, "return_to") do
      nil ->
        # Default redirect path after login
        redirect(conn, to: ~p"/app")

      return_to ->
        conn
        |> put_session("return_to", nil)
        |> redirect(to: return_to)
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
