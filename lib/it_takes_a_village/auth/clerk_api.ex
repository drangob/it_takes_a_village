defmodule ItTakesAVillage.Auth.ClerkAPI do
  @moduledoc """
  Client for interacting with Clerk's Backend API.
  """
  require Logger

  @base_url "https://api.clerk.com/v1"

  @doc """
  Fetches user data from Clerk's API.

  Returns {:ok, user_data} on success or {:error, reason} on failure.

  ## Examples

      iex> get_user("user_123")
      {:ok, %{
        "id" => "user_123",
        "email_addresses" => [%{"email_address" => "user@example.com"}],
        "first_name" => "John",
        "last_name" => "Doe",
        "image_url" => "https://..."
      }}
  """
  def get_user(user_id) do
    secret_key = Application.get_env(:it_takes_a_village, :clerk_secret_key)

    if !secret_key do
      Logger.error("CLERK_SECRET_KEY is not configured")
      {:error, :missing_secret_key}
    else
      url = "#{@base_url}/users/#{user_id}"

      case Req.get(url, auth: {:bearer, secret_key}) do
        {:ok, %{status: 200, body: body}} ->
          {:ok, body}

        {:ok, %{status: status, body: body}} ->
          Logger.error("Clerk API error (#{status}): #{inspect(body)}")
          {:error, {:clerk_api_error, status, body}}

        {:error, reason} ->
          Logger.error("Failed to fetch user from Clerk API: #{inspect(reason)}")
          {:error, reason}
      end
    end
  end

  @doc """
  Extracts user attributes from Clerk API response.

  ## Examples

      iex> extract_user_attrs(clerk_user_data)
      %{
        clerk_id: "user_123",
        email: "user@example.com",
        name: "John Doe",
        avatar_url: "https://..."
      }
  """
  def extract_user_attrs(clerk_user) do
    # Primary email address
    email =
      clerk_user
      |> Map.get("email_addresses", [])
      |> Enum.find(&(Map.get(&1, "id") == Map.get(clerk_user, "primary_email_address_id")))
      |> case do
        nil -> get_any_email(clerk_user)
        email_obj -> Map.get(email_obj, "email_address")
      end

    # Full name
    first_name = Map.get(clerk_user, "first_name")
    last_name = Map.get(clerk_user, "last_name")

    name =
      cond do
        first_name && last_name -> "#{first_name} #{last_name}"
        first_name -> first_name
        last_name -> last_name
        true -> nil
      end

    %{
      clerk_id: Map.get(clerk_user, "id"),
      email: email,
      name: name,
      avatar_url: Map.get(clerk_user, "image_url")
    }
  end

  defp get_any_email(clerk_user) do
    clerk_user
    |> Map.get("email_addresses", [])
    |> List.first()
    |> case do
      nil -> nil
      email_obj -> Map.get(email_obj, "email_address")
    end
  end
end
