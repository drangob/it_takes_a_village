defmodule ItTakesAVillage.Auth.Token do
  use Joken.Config

  @doc """
  Validates the token using JWKS from Clerk.
  """
  def validate_token(token) do
    verify_and_validate(token)
  end

  # Add the JWKS hook
  add_hook(JokenJwks, strategy: ItTakesAVillage.Auth.JwksStrategy)

  @impl true
  def token_config do
    default_claims(skip: [:aud])
    |> add_claim("iss", nil, &validate_issuer/1)
  end

  defp validate_issuer(iss) do
    expected = Application.get_env(:it_takes_a_village, :clerk_issuer)
    iss == expected
  end
end
