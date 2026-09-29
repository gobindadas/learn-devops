"""
Task Manager REST API
---------------------
A lightweight Flask API that exposes CRUD operations for tasks.
Uses in-memory storage so the focus stays on containerization, not databases.

Endpoints:
    GET    /health          -- Liveness / readiness probe
    GET    /api/tasks       -- List all tasks (supports ?status= filter)
    POST   /api/tasks       -- Create a task
    GET    /api/tasks/<id>  -- Get a single task
    PUT    /api/tasks/<id>  -- Update a task
    DELETE /api/tasks/<id>  -- Delete a task
"""

import os
import uuid
from datetime import datetime, timezone

from flask import Flask, jsonify, request

app = Flask(__name__)

# ---------------------------------------------------------------------------
# In-memory store.  In a real service this would be backed by PostgreSQL or
# Redis -- the Compose file in this module wires those up so you can extend
# this code later.
# ---------------------------------------------------------------------------
tasks: dict[str, dict] = {}


# ---------------------------------------------------------------------------
# Health check -- used by Docker HEALTHCHECK, Kubernetes probes, and load
# balancers.  Returning 200 from a dedicated endpoint is more reliable than
# pinging the root path because it proves the application layer is alive,
# not just the HTTP server.
# ---------------------------------------------------------------------------
@app.route("/health", methods=["GET"])
def health():
    return jsonify({"status": "healthy", "service": "task-manager"}), 200


# ---------------------------------------------------------------------------
# List / filter tasks
# ---------------------------------------------------------------------------
@app.route("/api/tasks", methods=["GET"])
def list_tasks():
    status_filter = request.args.get("status")

    result = list(tasks.values())
    if status_filter:
        result = [t for t in result if t["status"] == status_filter]

    return jsonify({"tasks": result, "count": len(result)}), 200


# ---------------------------------------------------------------------------
# Create a task
# ---------------------------------------------------------------------------
@app.route("/api/tasks", methods=["POST"])
def create_task():
    data = request.get_json(silent=True)
    if not data or "title" not in data:
        return jsonify({"error": "Field 'title' is required"}), 400

    task_id = str(uuid.uuid4())
    now = datetime.now(timezone.utc).isoformat()

    task = {
        "id": task_id,
        "title": data["title"],
        "description": data.get("description", ""),
        "status": data.get("status", "pending"),
        "created_at": now,
        "updated_at": now,
    }
    tasks[task_id] = task

    return jsonify(task), 201


# ---------------------------------------------------------------------------
# Get a single task
# ---------------------------------------------------------------------------
@app.route("/api/tasks/<task_id>", methods=["GET"])
def get_task(task_id: str):
    task = tasks.get(task_id)
    if not task:
        return jsonify({"error": "Task not found"}), 404
    return jsonify(task), 200


# ---------------------------------------------------------------------------
# Update a task
# ---------------------------------------------------------------------------
@app.route("/api/tasks/<task_id>", methods=["PUT"])
def update_task(task_id: str):
    task = tasks.get(task_id)
    if not task:
        return jsonify({"error": "Task not found"}), 404

    data = request.get_json(silent=True)
    if not data:
        return jsonify({"error": "Request body is required"}), 400

    allowed_fields = {"title", "description", "status"}
    for field in allowed_fields:
        if field in data:
            task[field] = data[field]

    task["updated_at"] = datetime.now(timezone.utc).isoformat()

    return jsonify(task), 200


# ---------------------------------------------------------------------------
# Delete a task
# ---------------------------------------------------------------------------
@app.route("/api/tasks/<task_id>", methods=["DELETE"])
def delete_task(task_id: str):
    task = tasks.pop(task_id, None)
    if not task:
        return jsonify({"error": "Task not found"}), 404
    return jsonify({"message": "Task deleted", "id": task_id}), 200


# ---------------------------------------------------------------------------
# Entrypoint
# ---------------------------------------------------------------------------
if __name__ == "__main__":
    # HOST must be 0.0.0.0 inside a container so it binds to the network
    # interface that Docker forwards traffic to.  Binding to 127.0.0.1
    # (the default) makes the server unreachable from outside the container.
    host = os.getenv("FLASK_HOST", "0.0.0.0")
    port = int(os.getenv("FLASK_PORT", "5000"))

    # debug=False in production; the Dockerfile sets FLASK_ENV=production
    debug = os.getenv("FLASK_ENV", "production") != "production"

    app.run(host=host, port=port, debug=debug)
