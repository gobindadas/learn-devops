# =============================================================================
# Production Dockerfile for Cloud Run
# =============================================================================
#
# Cloud Run container requirements:
#   - Must listen on $PORT (injected by Cloud Run, default 8080)
#   - Linux x86_64 or ARM64 container image
#   - Filesystem is in-memory and writable, but NOT persistent across requests
#   - Max image size: 32 GiB (compressed); smaller = faster cold starts
#   - No privileged mode, no host networking, no GPUs (unless configured)
#
# Build: gcloud builds submit --tag REGION-docker.pkg.dev/PROJECT/REPO/IMAGE
# =============================================================================

# ---------------------------------------------------------------------------
# Stage 1: Install dependencies in a build layer
# ---------------------------------------------------------------------------
FROM python:3.12-slim AS builder

WORKDIR /build

COPY requirements.txt .
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt

# ---------------------------------------------------------------------------
# Stage 2: Production image
# ---------------------------------------------------------------------------
FROM python:3.12-slim

# Security: run as non-root. Cloud Run does not require root.
RUN groupadd -r appuser && useradd -r -g appuser -d /app -s /sbin/nologin appuser

WORKDIR /app

# Copy installed packages from builder stage
COPY --from=builder /install /usr/local

COPY app.py .

# Switch to non-root user
USER appuser

# Cloud Run injects PORT env var; default to 8080 for local testing
ENV PORT=8080

EXPOSE ${PORT}

# Use gunicorn for production concurrency.
# --workers: CPU-bound workloads benefit from multiple workers.
# --threads: I/O-bound workloads benefit from threads within each worker.
# --timeout: should be >= Cloud Run request timeout (default 300s).
# Cloud Run sends SIGTERM for graceful shutdown; gunicorn handles it natively.
CMD exec gunicorn \
    --bind "0.0.0.0:${PORT}" \
    --workers 1 \
    --threads 8 \
    --timeout 300 \
    --graceful-timeout 10 \
    --access-logfile - \
    app:app
