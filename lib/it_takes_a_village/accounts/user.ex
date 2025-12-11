defmodule ItTakesAVillage.Accounts.User do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "users" do
    field :clerk_id, :string
    field :email, :string
    field :name, :string
    field :avatar_url, :string

    timestamps()
  end

  @doc """
  Changeset for creating or updating a user from Clerk data.
  """
  def changeset(user, attrs) do
    user
    |> cast(attrs, [:clerk_id, :email, :name, :avatar_url])
    |> validate_required([:clerk_id, :email])
    |> unique_constraint(:clerk_id)
    |> validate_format(:email, ~r/@/)
  end
end
