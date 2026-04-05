use axum::{Router, routing::get};
use tower_http::trace::TraceLayer;

use super::handlers::health::health_check;

pub fn create_router() -> Router {
    Router::new()
        .route("/health", get(health_check))
        .layer(TraceLayer::new_for_http())
}