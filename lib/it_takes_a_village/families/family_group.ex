defmodule ItTakesAVillage.Families.FamilyGroup do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "family_groups" do
    field :name, :string
    field :score_threshold, :integer, default: 0
    field :is_parent_group, :boolean, default: false
    field :invite_token, :string

    belongs_to :family, ItTakesAVillage.Families.Family
    has_many :memberships, ItTakesAVillage.Families.FamilyMembership

    timestamps()
  end

  @doc false
  def changeset(group, attrs) do
    group
    |> cast(attrs, [:name, :score_threshold, :is_parent_group])
    |> validate_required([:name])
    |> validate_length(:name, min: 1, max: 100)
    |> validate_number(:score_threshold, greater_than_or_equal_to: 0, less_than_or_equal_to: 100)
    |> maybe_generate_invite_token()
  end

  defp maybe_generate_invite_token(changeset) do
    if get_field(changeset, :invite_token) do
      changeset
    else
      put_change(changeset, :invite_token, generate_token())
    end
  end

  defp generate_token do
    :crypto.strong_rand_bytes(16) |> Base.url_encode64(padding: false)
  end

  @doc """
  Regenerates the invite token for a group.
  """
  def regenerate_token_changeset(group) do
    change(group, invite_token: generate_token())
  end
end
