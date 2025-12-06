defmodule ItTakesAVillage.Auth.JwksStrategy do
  use JokenJwks.DefaultStrategyTemplate

  def init_opts(opts) do
    issuer = Application.get_env(:it_takes_a_village, :clerk_issuer)

    unless issuer do
      raise "CLERK_ISSUER environment variable is not set"
    end

    jwks_url = URI.merge(issuer, "/.well-known/jwks.json") |> to_string()

    opts
    |> Keyword.put(:jwks_url, jwks_url)
    # Refresh every hour
    |> Keyword.put_new(:time_interval, :timer.hours(1))
    # Ensure keys are loaded at startup
    |> Keyword.put_new(:first_fetch_sync, true)
  end
end
