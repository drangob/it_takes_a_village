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
    |> normalise_name()
    |> validate_length(:name, min: 2, max: 50)
    |> validate_format(:name, ~r/\A[a-zA-Z\-']+\z/,
      message: "can only contain letters, hyphens, and apostrophes"
    )
    |> unique_constraint([:name, :gender])
  end

  defp normalise_name(changeset) do
    case get_change(changeset, :name) do
      nil ->
        changeset

      name ->
        normalised =
          name
          |> String.trim()
          |> String.split(~r/[-']/, include_captures: true)
          |> Enum.map(fn
            sep when sep in ["-", "'"] -> sep
            part -> String.capitalize(part)
          end)
          |> Enum.join()

        put_change(changeset, :name, normalised)
    end
  end
end
