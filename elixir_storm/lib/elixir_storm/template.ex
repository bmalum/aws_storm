defmodule ElixirStorm.Template do
  @moduledoc """
  Generates messages from templates by replacing placeholders with random data.
  """

  def generate(template) when is_map(template) do
    template
    |> Jason.encode!()
    |> replace_placeholders()
  end

  defp replace_placeholders(message) do
    message
    |> replace_uuid()
    |> replace_timestamp()
    |> replace_string()
    |> replace_number()
  end

  defp replace_uuid(message) do
    String.replace(message, "{{random_uuid}}", fn _ ->
      :crypto.strong_rand_bytes(16)
      |> Base.encode16(case: :lower)
      |> String.slice(0, 32)
      |> format_uuid()
    end)
  end

  defp format_uuid(hex) do
    <<p1::binary-size(8), p2::binary-size(4), p3::binary-size(4), p4::binary-size(4),
      p5::binary>> = hex

    "#{p1}-#{p2}-#{p3}-#{p4}-#{p5}"
  end

  defp replace_timestamp(message) do
    String.replace(message, "{{random_timestamp}}", fn _ ->
      System.system_time(:second) |> to_string()
    end)
  end

  defp replace_string(message) do
    String.replace(message, "{{random_string}}", fn _ ->
      :crypto.strong_rand_bytes(10)
      |> Base.encode64()
      |> String.slice(0, 10)
    end)
  end

  defp replace_number(message) do
    String.replace(message, "{{random_number}}", fn _ ->
      :rand.uniform(1_000_000) |> to_string()
    end)
  end
end
