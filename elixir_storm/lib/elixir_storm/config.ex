defmodule ElixirStorm.Config do
  @moduledoc """
  Loads and parses configuration from JSON file.
  """

  defstruct [
    :queue_url,
    :message_count,
    :message_template,
    concurrency: 100,
    verbose: true
  ]

  def load(path \\ "config.json") do
    with {:ok, content} <- File.read(path),
         {:ok, json} <- Jason.decode(content) do
      {:ok,
       %__MODULE__{
         queue_url: json["queue_url"],
         message_count: json["message_count"],
         message_template: json["message_template"],
         concurrency: json["concurrency"] || 100,
         verbose: Map.get(json, "verbose", true)
       }}
    end
  end
end
