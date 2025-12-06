// Import necessary modules
use anyhow::{Context, Result}; // Error handling with context
use aws_sdk_sqs::Client as SqsClient; // AWS SQS client
use aws_smithy_runtime::client::http::hyper_014::HyperClientBuilder; // HTTP client configuration
use rand::Rng; // Random number generation
use serde::{Deserialize, Serialize}; // JSON serialization
use std::sync::Arc; // Thread-safe reference counting for sharing data across threads
use std::sync::atomic::{AtomicUsize, Ordering}; // Atomic counter for thread-safe counting
use std::time::{Instant, SystemTime, UNIX_EPOCH}; // Time measurement
use tokio::sync::Semaphore; // Concurrency limiting
use tokio::task; // Async task spawning

// Configuration structure - matches our config.json file
#[derive(Debug, Deserialize)]
struct Config {
    queue_url: String, // SQS queue URL
    message_count: usize, // Total number of messages to send
    message_template: serde_json::Value, // Template with placeholders like {{random_uuid}}
    #[serde(default = "default_concurrency")]
    concurrency: usize, // Max concurrent requests (default: 100)
    #[serde(default = "default_verbose")]
    verbose: bool, // Print progress messages (default: true)
}

fn default_concurrency() -> usize {
    100
}

fn default_verbose() -> bool {
    true
}

// Main entry point - tokio::main makes this function async
// The multi_thread flavor uses all available CPU cores
#[tokio::main(flavor = "multi_thread")]
async fn main() -> Result<()> {
    // Load configuration from file
    let config_path = std::env::args()
        .nth(1)
        .unwrap_or_else(|| "config.json".to_string());
    
    let config_content = std::fs::read_to_string(&config_path)
        .context("Failed to read config file")?;
    
    let config: Config = serde_json::from_str(&config_content)
        .context("Failed to parse config JSON")?;

    println!("🚀 AWS Storm starting...");
    println!("📋 Queue: {}", config.queue_url);
    println!("📨 Messages to send: {}", config.message_count);
    println!("🔀 Concurrency: {}", config.concurrency);

    // Create HTTP client with connection pooling and DNS caching
    let http_client = HyperClientBuilder::new()
        .build_https();

    // Initialize AWS SDK - loads credentials from environment/config
    let aws_config = aws_config::defaults(aws_config::BehaviorVersion::latest())
        .region(aws_config::Region::new(
            std::env::var("AWS_REGION")
                .or_else(|_| std::env::var("AWS_DEFAULT_REGION"))
                .unwrap_or_else(|_| "us-east-1".to_string())
        ))
        .http_client(http_client)
        .load()
        .await;
    let sqs_client = SqsClient::new(&aws_config);
    
    // Arc = Atomic Reference Counted pointer - allows sharing the client across threads safely
    let client = Arc::new(sqs_client);
    let queue_url = Arc::new(config.queue_url);
    let template = Arc::new(config.message_template);

    // Start timer to measure performance
    let start = Instant::now();
    
    // Atomic counter for successful sends (thread-safe)
    let success_count = Arc::new(AtomicUsize::new(0));
    
    // Semaphore limits concurrent requests to prevent overwhelming the network/AWS
    let semaphore = Arc::new(Semaphore::new(config.concurrency));
    let verbose = config.verbose;
    
    // Create a vector to hold all our async tasks
    let mut tasks = Vec::new();

    // Spawn one task per message - tokio will distribute across CPU cores
    for i in 0..config.message_count {
        // Clone Arc pointers (cheap operation - just increments reference count)
        let client = Arc::clone(&client);
        let queue_url = Arc::clone(&queue_url);
        let template = Arc::clone(&template);
        let semaphore = Arc::clone(&semaphore);
        let success_count = Arc::clone(&success_count);

        // Spawn an async task - runs concurrently with others
        let task = task::spawn(async move {
            // Acquire permit from semaphore - blocks if 100 tasks are already running
            let _permit = semaphore.acquire().await.unwrap();
            
            // Generate message by replacing placeholders with random data
            let message = generate_message(&template);
            
            // Retry up to 3 times on failure
            let mut attempts = 0;
            let max_attempts = 3;
            
            loop {
                attempts += 1;
                
                // Send message to SQS
                match client
                    .send_message()
                    .queue_url(queue_url.as_str())
                    .message_body(&message)
                    .send()
                    .await
                {
                    Ok(_) => {
                        // Increment success counter atomically
                        let count = success_count.fetch_add(1, Ordering::Relaxed);
                        // Print progress every 100 messages if verbose
                        if verbose && count % 100 == 0 {
                            println!("✓ Sent {} messages", count);
                        }
                        break;
                    }
                    Err(e) => {
                        if attempts >= max_attempts {
                            eprintln!("✗ Failed to send message {} after {} attempts: {:?}", i, max_attempts, e);
                            break;
                        }
                        // Wait a bit before retrying
                        tokio::time::sleep(tokio::time::Duration::from_millis(100 * attempts as u64)).await;
                    }
                }
            }
        });

        tasks.push(task);
    }

    // Wait for all tasks to complete
    // join_all waits for every task in the vector
    for task in tasks {
        let _ = task.await; // Ignore individual task results
    }

    // Calculate and display performance metrics
    let duration = start.elapsed();
    let successful = success_count.load(Ordering::Relaxed);
    let messages_per_second = successful as f64 / duration.as_secs_f64();
    
    println!("\n✅ Storm complete!");
    println!("📨 Successful: {}/{}", successful, config.message_count);
    println!("⏱️  Duration: {:.2}s", duration.as_secs_f64());
    println!("📊 Throughput: {:.2} messages/second", messages_per_second);

    Ok(())
}

// Replace template placeholders with random data
fn generate_message(template: &serde_json::Value) -> String {
    // Convert template to string
    let mut message = template.to_string();
    
    // Create random number generator
    let mut rng = rand::thread_rng();

    // Replace each placeholder type with random data
    // {{random_uuid}} -> generates a simple UUID-like string
    while message.contains("{{random_uuid}}") {
        let uuid = format!(
            "{:x}-{:x}-{:x}-{:x}",
            rng.gen::<u32>(),
            rng.gen::<u32>(),
            rng.gen::<u32>(),
            rng.gen::<u32>()
        );
        message = message.replacen("{{random_uuid}}", &uuid, 1);
    }

    // {{random_timestamp}} -> current Unix timestamp
    while message.contains("{{random_timestamp}}") {
        let timestamp = SystemTime::now()
            .duration_since(UNIX_EPOCH)
            .unwrap()
            .as_secs();
        message = message.replacen("{{random_timestamp}}", &timestamp.to_string(), 1);
    }

    // {{random_string}} -> random alphanumeric string (10 chars)
    while message.contains("{{random_string}}") {
        let random_str: String = (0..10)
            .map(|_| rng.sample(rand::distributions::Alphanumeric) as char)
            .collect();
        message = message.replacen("{{random_string}}", &random_str, 1);
    }

    // {{random_number}} -> random number between 0 and 999999
    while message.contains("{{random_number}}") {
        let num = rng.gen_range(0..1000000);
        message = message.replacen("{{random_number}}", &num.to_string(), 1);
    }

    message
}
