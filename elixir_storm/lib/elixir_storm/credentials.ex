defmodule ElixirStorm.Credentials do
  @moduledoc """
  Fetches AWS credentials from environment variables or EC2 metadata endpoint.
  Prefers environment variables over metadata endpoint.
  """

  @metadata_endpoint "http://169.254.169.254/latest/meta-data/iam/security-credentials/"

  def get_credentials do
    case get_from_env() do
      {:ok, creds} -> {:ok, creds}
      :error -> get_from_metadata()
    end
  end

  defp get_from_env do
    with access_key when not is_nil(access_key) <- System.get_env("AWS_ACCESS_KEY_ID"),
         secret_key when not is_nil(secret_key) <- System.get_env("AWS_SECRET_ACCESS_KEY") do
      {:ok,
       %{
         access_key_id: access_key,
         secret_access_key: secret_key,
         session_token: System.get_env("AWS_SESSION_TOKEN"),
         region: System.get_env("AWS_REGION") || System.get_env("AWS_DEFAULT_REGION") || "us-east-1"
       }}
    else
      _ -> :error
    end
  end

  defp get_from_metadata do
    # Get role name
    case :httpc.request(:get, {@metadata_endpoint, []}, [], []) do
      {:ok, {{_, 200, _}, _, role_name}} ->
        # Get credentials for role
        url = @metadata_endpoint <> to_string(role_name)

        case :httpc.request(:get, {url, []}, [], []) do
          {:ok, {{_, 200, _}, _, body}} ->
            creds = Jason.decode!(to_string(body))

            {:ok,
             %{
               access_key_id: creds["AccessKeyId"],
               secret_access_key: creds["SecretAccessKey"],
               session_token: creds["Token"],
               region: System.get_env("AWS_REGION") || "us-east-1"
             }}

          _ ->
            {:error, "Failed to fetch credentials from metadata endpoint"}
        end

      _ ->
        {:error, "Failed to fetch role name from metadata endpoint"}
    end
  end
end
