defmodule ElixirStorm.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    # Start inets and httpc with connection pooling
    :inets.start()
    :inets.start(:httpc, profile: :default)

    # Configure httpc for connection reuse and pooling
    :httpc.set_options([
      {:max_sessions, 500},
      {:max_keep_alive_length, 500},
      {:keep_alive_timeout, 120_000},
      {:max_pipeline_length, 50}
    ])


    children = [
      # Starts a worker by calling: ElixirStorm.Worker.start_link(arg)
      # {ElixirStorm.Worker, arg}
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: ElixirStorm.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
