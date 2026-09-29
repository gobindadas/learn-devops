"""
Cloud Run Flask Application
===========================

Cloud Run container contract:
- Must listen on the port specified by the PORT env var (default 8080)
- Must respond to HTTP requests (Cloud Run sends health checks to /)
- Must start within the configured startup timeout (default 300s)
- Container receives SIGTERM on shutdown, then SIGKILL after 10s grace period

Concurrency model:
- Each container instance handles up to --concurrency requests simultaneously
  (default 80, max 1000). This is NOT like Cloud Functions (1 request per instance).
- Design your app to be thread-safe or use async frameworks.
- Set concurrency=1 only if your code is truly single-threaded (e.g., ML inference).

Cold starts:
- First request to a new instance incurs container startup time (cold start).
- Mitigate with: min-instances (keeps warm instances), startup CPU boost,
  small container images, fast application init.
- Cloud Run bills for idle min-instances at a reduced rate.

Request timeout:
- Default 300s, max 3600s (60 min). Long-running requests keep the instance alive.
- For background work, use Cloud Tasks to enqueue jobs and return 202 immediately.
"""

import json
import logging
import os
import signal
import sys
import time
from datetime import datetime, timezone

from flask import Flask, jsonify, request

app = Flask(__name__)

# ---------------------------------------------------------------------------
# Structured JSON logging compatible with Cloud Logging
# ---------------------------------------------------------------------------
# Cloud Logging automatically parses JSON logs written to stdout/stderr.
# Use "severity" instead of "level" and "message" instead of "msg" to match
# the LogEntry format. The "logging.googleapis.com/trace" field correlates
# logs with Cloud Trace spans.

class CloudLoggingFormatter(logging.Formatter):
    """Formats log records as JSON objects that Cloud Logging understands."""

    SEVERITY_MAP = {
        logging.DEBUG: "DEBUG",
        logging.INFO: "INFO",
        logging.WARNING: "WARNING",
        logging.ERROR: "ERROR",
        logging.CRITICAL: "CRITICAL",
    }

    def format(self, record):
        log_entry = {
            "severity": self.SEVERITY_MAP.get(record.levelno, "DEFAULT"),
            "message": record.getMessage(),
            "timestamp": datetime.now(timezone.utc).isoformat(),
            "logging.googleapis.com/sourceLocation": {
                "file": record.pathname,
                "line": record.lineno,
                "function": record.funcName,
            },
        }
        if record.exc_info and record.exc_info[0]:
            log_entry["stack_trace"] = self.formatException(record.exc_info)
        return json.dumps(log_entry)


handler = logging.StreamHandler(sys.stdout)
handler.setFormatter(CloudLoggingFormatter())
logging.root.handlers = [handler]
logging.root.setLevel(logging.INFO)
logger = logging.getLogger(__name__)

# ---------------------------------------------------------------------------
# Graceful shutdown
# ---------------------------------------------------------------------------
# Cloud Run sends SIGTERM when scaling down or during new revision deployment.
# You have 10 seconds (configurable up to 60s) to finish in-flight requests.

shutting_down = False

def handle_sigterm(signum, frame):
    global shutting_down
    logger.info("Received SIGTERM, starting graceful shutdown")
    shutting_down = True

signal.signal(signal.SIGTERM, handle_sigterm)

# ---------------------------------------------------------------------------
# Routes
# ---------------------------------------------------------------------------

@app.route("/")
def index():
    """Sample API endpoint returning service metadata."""
    return jsonify({
        "service": "learn-devops-cloud-run",
        "version": os.environ.get("K_REVISION", "local"),
        "timestamp": datetime.now(timezone.utc).isoformat(),
    })


@app.route("/health")
def health():
    """Liveness check. Returns 503 during shutdown to stop receiving traffic."""
    if shutting_down:
        return jsonify({"status": "shutting_down"}), 503
    return jsonify({"status": "healthy"})


@app.route("/ready")
def ready():
    """Readiness check. Use for startup probes or custom health checks."""
    if shutting_down:
        return jsonify({"status": "not_ready"}), 503
    return jsonify({"status": "ready"})


if __name__ == "__main__":
    port = int(os.environ.get("PORT", 8080))
    logger.info(f"Starting server on port {port}")
    # Use threaded=True to handle concurrent requests within a single instance.
    # In production, Cloud Run uses gunicorn (see Dockerfile CMD).
    app.run(host="0.0.0.0", port=port, threaded=True)
