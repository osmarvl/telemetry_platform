use telemetry_platform::transport::http::router::create_router;

use tokio::net::TcpListener;
use tracing_subscriber;

#[tokio::main]
async fn main() {
    // Inicializar logging
    tracing_subscriber::fmt::init();

    let app = create_router();

    let listener = TcpListener::bind("0.0.0.0:3000")
        .await
        .expect("Failed to bind port");

    println!("🚀 Server running on http://localhost:3000");

    axum::serve(listener, app)
        .await
        .expect("Server failed");
}