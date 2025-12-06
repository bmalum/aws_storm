defmodule ElixirStorm.SqsReq do
  @moduledoc """
  SQS message sender using Req library with built-in AWS Signature V4.
  """

  def send_message(queue_url, message_body, credentials) do
    # Parse queue URL to get region and endpoint
    region = credentials.region

    # Build SQS SendMessage request
    params = %{
      "Action" => "SendMessage",
      "MessageBody" => message_body,
      "Version" => "2012-11-05"
    }

    body = URI.encode_query(params)

    # Build aws_sigv4 options
    sigv4_opts = [
      access_key_id: credentials.access_key_id,
      secret_access_key: credentials.secret_access_key,
      region: region,
      service: "sqs"
    ]

    sigv4_opts =
      if credentials.session_token do
        Keyword.put(sigv4_opts, :token, credentials.session_token)
      else
        sigv4_opts
      end

    # Use Req with aws_sigv4 authentication and Finch pool
    req_options = [
      method: :post,
      url: queue_url,
      body: body,
      headers: [{"content-type", "application/x-www-form-urlencoded"}],
      aws_sigv4: sigv4_opts,
      finch: ElixirStorm.Finch
    ]

    case Req.request(req_options) do
      {:ok, %{status: 200}} -> :ok
      {:ok, response} -> {:error, "HTTP #{response.status}"}
      {:error, reason} -> {:error, reason}
    end
  end
end
