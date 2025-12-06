defmodule ElixirStorm.SqsHttpc do
  @moduledoc """
  SQS message sender using plain Erlang httpc with :aws_signature library for signing.
  """

  def send_message(queue_url, message_body, credentials) do
    region = credentials.region
    uri = URI.parse(queue_url)

    # Build request body
    params = %{
      "Action" => "SendMessage",
      "MessageBody" => message_body,
      "Version" => "2012-11-05"
    }

    body = URI.encode_query(params)

    # Create timestamp - convert to Erlang calendar format {{Y,M,D},{H,M,S}}
    now = DateTime.utc_now()
    timestamp = {{now.year, now.month, now.day}, {now.hour, now.minute, now.second}}

    # Build headers (add host and session token if present) - all must be binaries
    headers = [
      {"host", uri.host},
      {"content-type", "application/x-www-form-urlencoded"}
    ]

    headers =
      if credentials.session_token do
        [{"x-amz-security-token", credentials.session_token} | headers]
      else
        headers
      end

    # Sign request using aws_signature (sign_v4/10 with options list)
    # All parameters must be binaries
    signed_headers =
      :aws_signature.sign_v4(
        to_string(credentials.access_key_id),
        to_string(credentials.secret_access_key),
        to_string(region),
        "sqs",
        timestamp,
        "POST",
        to_string(queue_url),
        headers,
        to_string(body),
        []
      )

    # Convert headers to charlist format for httpc
    httpc_headers = Enum.map(signed_headers, fn {k, v} -> {to_charlist(k), to_charlist(v)} end)

    # Make request with connection reuse
    url = to_charlist(queue_url)
    request = {url, httpc_headers, ~c"application/x-www-form-urlencoded", to_charlist(body)}

    case :httpc.request(:post, request, [{:timeout, 30000}], [{:body_format, :binary}]) do
      {:ok, {{_, 200, _}, _, _}} -> :ok
      {:ok, {{_, status, _}, _, _}} -> {:error, "HTTP #{status}"}
      {:error, reason} -> {:error, reason}
    end
  end
end
