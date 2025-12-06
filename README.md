# AWS Storm 🌩️

A high-performance Rust tool to send massive amounts of messages to AWS SQS using all available CPU cores.

## Features

- **Parallel Processing**: Uses all CPU cores via Tokio's multi-threaded runtime
- **Template System**: Define message structure with random data placeholders
- **High Throughput**: Sends messages as fast as possible with concurrent async tasks
- **Configurable**: Simple JSON configuration file

## Prerequisites

- Rust (install from https://rustup.rs/)
- AWS credentials configured (via `~/.aws/credentials` or environment variables)
- An SQS queue created in your AWS account

## Configuration

Edit `config.json`:

```json
{
  "queue_url": "https://sqs.us-east-1.amazonaws.com/123456789012/my-queue",
  "message_count": 10000,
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

## Usage

Build and run:

```bash
cargo build --release
cargo run --release
```

Or with a custom config file:

```bash
cargo run --release -- my-config.json
```

## How It Works

1. **Config Loading**: Reads the JSON configuration file
2. **AWS Client Init**: Creates an SQS client using AWS SDK
3. **Task Spawning**: Spawns one async task per message
4. **Parallel Execution**: Tokio distributes tasks across all CPU cores
5. **Message Generation**: Each task generates a message from the template with random data
6. **SQS Send**: Sends the message to the configured queue
7. **Performance Report**: Shows total time and throughput

## Learning Notes

- **Arc (Atomic Reference Counting)**: Allows sharing data safely across threads
- **async/await**: Rust's way of handling asynchronous operations
- **Tokio**: The most popular async runtime for Rust
- **Serde**: Serialization/deserialization framework for JSON
- **Result<T>**: Rust's error handling type (Ok or Err)
