defmodule ElixirStorm.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    # Start inets and httpc
    :inets.start()
    :inets.start(:httpc, profile: :default)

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
