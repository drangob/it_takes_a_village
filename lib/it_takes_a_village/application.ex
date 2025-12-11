defmodule ItTakesAVillage.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children =
      [
        ItTakesAVillageWeb.Telemetry,
        ItTakesAVillage.Repo,
        {DNSCluster,
         query: Application.get_env(:it_takes_a_village, :dns_cluster_query) || :ignore},
        {Phoenix.PubSub, name: ItTakesAVillage.PubSub}
      ] ++
        jwks_strategy() ++
        [
          # Start to serve requests, typically the last entry
          ItTakesAVillageWeb.Endpoint
        ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: ItTakesAVillage.Supervisor]
    Supervisor.start_link(children, opts)
  end

  defp jwks_strategy do
    if Application.get_env(:it_takes_a_village, :start_jwks_strategy, true) do
      [{ItTakesAVillage.Auth.JwksStrategy, []}]
    else
      []
    end
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    ItTakesAVillageWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
