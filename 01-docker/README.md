# Module 01 - Docker Containerization

This module covers Docker fundamentals through a practical Flask REST API, progressing
from basic containerization to production-hardened patterns.

## What You Will Learn

- **Dockerfile basics** -- layering, caching, and the build context
- **Multi-stage builds** -- separating build-time dependencies from the runtime image
- **Distroless images** -- minimal attack surface for production deployments
- **Docker Compose** -- orchestrating multi-service stacks (app + Redis + PostgreSQL)
- **Security scanning** -- automated vulnerability detection with Trivy

## Project Structure

```
01-docker/
  app/
    server.py            # Flask REST API (task manager with CRUD)
    requirements.txt     # Python dependencies
  Dockerfile.basic       # Single-stage Dockerfile (learning)
  Dockerfile.multistage  # Production-ready multi-stage build
  Dockerfile.distroless  # Distroless variant for maximum security
  .dockerignore          # Build context exclusions
  docker-compose.yml     # Multi-service stack definition
  .env.example           # Environment variable template
  docker-security-scan.sh # Trivy-based vulnerability scanning
```

## Quick Start

```bash
# Build and run with the basic Dockerfile
docker build -f Dockerfile.basic -t taskmanager:basic .
docker run -p 5000:5000 taskmanager:basic

# Build the production image
docker build -f Dockerfile.multistage -t taskmanager:prod .

# Run the full stack with Compose
cp .env.example .env
docker compose up -d

# Scan for vulnerabilities
./docker-security-scan.sh taskmanager:prod
```

## Prerequisites

- Docker Engine 24+ (or Docker Desktop)
- Docker Compose v2
- Trivy (for security scanning -- install instructions in the scan script)
