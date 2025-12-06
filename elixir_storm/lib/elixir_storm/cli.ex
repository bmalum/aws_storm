defmodule ElixirStorm.CLI do
  @moduledoc """
  Main CLI entry point for ElixirStorm.
  """

  def main(args \\ []) do
    # Parse arguments
    config_path = Enum.at(args, 0, "config.json")
    mode = Enum.at(args, 1, "req")

    IO.puts("🚀 ElixirStorm starting...")
    IO.puts("📋 Mode: #{mode}")

    # Load config and credentials
    {:ok, config} = ElixirStorm.Config.load(config_path)
    {:ok, credentials} = ElixirStorm.Credentials.get_credentials()

    IO.puts("📋 Queue: #{config.queue_url}")
    IO.puts("📨 Messages to send: #{config.message_count}")
    IO.puts("🔀 Concurrency: #{config.concurrency}")

    # Select sender module
    sender_module =
      case mode do
        "httpc" -> ElixirStorm.SqsHttpc
        _ -> ElixirStorm.SqsReq
      end

    # Start timer
    start_time = System.monotonic_time(:millisecond)

    # Spawn concurrent tasks
    success_count =
      1..config.message_count
      |> Task.async_stream(
        fn i ->
          send_with_retry(
            sender_module,
            config.queue_url,
            config.message_template,
            credentials,
            i,
            config.verbose
          )
        end,
        max_concurrency: config.concurrency,
        timeout: 30_000,
        on_timeout: :kill_task
      )
      |> Enum.count(fn
        {:ok, :ok} -> true
        _ -> false
      end)

    # Calculate stats
    duration = (System.monotonic_time(:millisecond) - start_time) / 1000
    throughput = success_count / duration

    IO.puts("\n✅ Storm complete!")
    IO.puts("📨 Successful: #{success_count}/#{config.message_count}")
    IO.puts("⏱️  Duration: #{Float.round(duration, 2)}s")
    IO.puts("📊 Throughput: #{Float.round(throughput, 2)} messages/second")
  end

  defp send_with_retry(sender_module, queue_url, template, credentials, i, verbose, attempt \\ 1) do
    message = ElixirStorm.Template.generate(template)

    case sender_module.send_message(queue_url, message, credentials) do
      :ok ->
        if verbose and rem(i, 100) == 0 do
          IO.puts("✓ Sent message #{i}")
        end

        :ok

      {:error, reason} ->
        if attempt < 3 do
          Process.sleep(100 * attempt)
          send_with_retry(sender_module, queue_url, template, credentials, i, verbose, attempt + 1)
        else
          IO.puts("✗ Failed to send message #{i} after 3 attempts: #{inspect(reason)}")
          {:error, reason}
        end
    end
  end
end
