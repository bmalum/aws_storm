# AWS Storm 🌩️

High-performance tools to send massive amounts of messages to AWS SQS using all available CPU cores.

Available in **Rust** and **Elixir** implementations.

---

## Rust Implementation

### Features

- **Parallel Processing**: Uses all CPU cores via Tokio's multi-threaded runtime
- **Template System**: Define message structure with random data placeholders
- **High Throughput**: Sends messages as fast as possible with concurrent async tasks
- **Configurable**: Simple JSON configuration file

### Prerequisites

- Rust (install from https://rustup.rs/)
- AWS credentials configured (via `~/.aws/credentials` or environment variables)
- An SQS queue created in your AWS account

### Configuration

Edit `config.json`:

```json
{
  "queue_url": "https://sqs.us-east-1.amazonaws.com/123456789012/my-queue",
  "message_count": 10000,
  "concurrency": 100,
  "verbose": false,
  "message_template": {
    "id": "{{random_uuid}}",
    "timestamp": "{{random_timestamp}}",
    "user": "{{random_string}}",
    "value": "{{random_number}}"
  }
}
```

### Supported Placeholders

- `{{random_uuid}}` - Generates a UUID-like string
- `{{random_timestamp}}` - Current Unix timestamp
- `{{random_string}}` - Random 10-character alphanumeric string
- `{{random_number}}` - Random number (0-999999)

### Usage

Build and run:

```bash
cargo build --release
cargo run --release
```

Or with a custom config file:

```bash
cargo run --release -- my-config.json
```

### How It Works

1. **Config Loading**: Reads the JSON configuration file
2. **AWS Client Init**: Creates an SQS client using AWS SDK
3. **Task Spawning**: Spawns one async task per message
4. **Parallel Execution**: Tokio distributes tasks across all CPU cores
5. **Message Generation**: Each task generates a message from the template with random data
6. **SQS Send**: Sends the message to the configured queue
7. **Performance Report**: Shows total time and throughput

### Learning Notes

- **Arc (Atomic Reference Counting)**: Allows sharing data safely across threads
- **async/await**: Rust's way of handling asynchronous operations
- **Tokio**: The most popular async runtime for Rust
- **Serde**: Serialization/deserialization framework for JSON
- **Result<T>**: Rust's error handling type (Ok or Err)

---

## Elixir Implementation

### Features

- **Two HTTP Clients**: Choose between `req` (with built-in AWS sig_v4) or plain Erlang `httpc` (manual sig_v4)
- **Concurrent Processing**: Uses Task.async_stream for parallel execution
- **AWS Credentials**: Fetches from environment variables (preferred) or EC2 metadata endpoint
- **Template System**: Same placeholder system as Rust version
- **Configurable**: JSON configuration with concurrency and verbose options

**Note**: The `req` mode is recommended as it uses the battle-tested `:aws_signature` library. The `httpc` mode also uses `:aws_signature` for signing and works correctly.

### Prerequisites

- Elixir (install from https://elixir-lang.org/install.html)
- AWS credentials configured (environment variables or EC2 instance role)
- An SQS queue created in your AWS account

### Configuration

Edit `elixir_storm/config.json` (same format as Rust version)

### Usage

```bash
cd elixir_storm

# Install dependencies
mix deps.get

# Run with req (default - uses built-in AWS signature)
mix run -e "ElixirStorm.CLI.main()"

# Run with plain httpc (manual AWS Signature V4 implementation)
mix run -e "ElixirStorm.CLI.main([\"config.json\", \"httpc\"])"

# Build executable
mix escript.build

# Run executable
./elixir_storm config.json req
./elixir_storm config.json httpc
```

### How It Works

1. **Credentials**: Fetches from `AWS_*` environment variables or EC2 metadata endpoint
2. **HTTP Client Selection**: 
   - `req` mode: Uses Req library with `:aws_sigv4` option
   - `httpc` mode: Manual AWS Signature V4 implementation with Erlang's `:httpc`
3. **Concurrent Execution**: `Task.async_stream` with configurable concurrency
4. **Retry Logic**: Automatic retry (up to 3 attempts) on failures
5. **Performance Stats**: Reports successful sends, duration, and throughput
