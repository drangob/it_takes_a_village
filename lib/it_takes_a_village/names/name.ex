defmodule ItTakesAVillage.Names.Name do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "names" do
    field :name, :string
    field :gender, Ecto.Enum, values: [:male, :female, :neutral]

    timestamps()
  end

  @doc false
  def changeset(name, attrs) do
    name
    |> cast(attrs, [:name, :gender])
    |> validate_required([:name, :gender])
    |> unique_constraint([:name, :gender])
  end
end
