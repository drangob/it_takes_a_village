defmodule ItTakesAVillage.Repo do
  use Ecto.Repo,
    otp_app: :it_takes_a_village,
    adapter: Ecto.Adapters.Postgres
end
