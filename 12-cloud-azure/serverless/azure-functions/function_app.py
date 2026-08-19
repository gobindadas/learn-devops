"""
Azure Functions App — Python v2 Programming Model
==================================================

Azure Functions is a serverless compute service that lets you run event-driven
code without managing infrastructure. The v2 model uses decorators directly on
Python functions to define triggers and bindings.

KEY CONCEPTS:
  Trigger    — The event that causes a function to run (exactly one per function).
  Input Binding  — Data source the function reads from when invoked.
  Output Binding — Data destination the function writes to after execution.

SCALING BEHAVIOR:
  Consumption Plan — Auto-scales from 0 to 200 instances. You pay only for
                     execution time. Subject to cold starts (startup latency
                     when no warm instances exist).
  Premium Plan     — Pre-warmed instances eliminate cold starts. Supports VNet
                     integration, unlimited execution duration, and "always
                     ready" instance counts. Ideal for production workloads.
  Dedicated (App Service) Plan — Runs on your existing App Service VMs. No
                     auto-scale by default; useful when you have spare capacity.

COLD START MITIGATION:
  - Use Premium plan with minimumInstanceCount (always-ready instances)
  - Keep deployment packages small (trim unused dependencies)
  - Use Python's lazy imports for heavy libraries
  - Enable "pre-warmed instance" feature in Premium plan
  - Avoid large initialization code at module level

BEST PRACTICES:
  - Design functions to be stateless and idempotent (safe to retry)
  - Reuse connections — instantiate SDK clients at module level, not per-call
  - Keep functions focused: one trigger, one responsibility
  - Use Durable Functions for workflows instead of chaining HTTP calls
  - Set reasonable timeouts (default 5 min on Consumption, 30 min on Premium)
  - Use Application Insights for monitoring and distributed tracing
"""

import json
import logging
from datetime import datetime, timezone

import azure.functions as func
import azure.functions.durable_functions as df

# Initialize the Function App (v2 programming model)
app = func.FunctionApp(http_auth_level=func.AuthLevel.FUNCTION)

# Reuse clients at module level to avoid per-invocation initialization overhead.
# Azure Functions keeps the host process alive between invocations, so module-level
# objects persist across calls on the same instance.


# =============================================================================
# 1. HTTP TRIGGER
# =============================================================================
# HTTP triggers turn your function into a web API endpoint. The function is
# invoked by an HTTP request and returns an HTTP response.
#
# Auth levels:
#   ANONYMOUS  — No key required (public API)
#   FUNCTION   — Requires a function-specific API key
#   ADMIN      — Requires the host master key

@app.route(route="process", methods=["GET", "POST"], auth_level=func.AuthLevel.FUNCTION)
def http_process(req: func.HttpRequest) -> func.HttpResponse:
    """
    HTTP-triggered function that accepts GET and POST requests.
    GET  /api/process?name=example  — returns a greeting
    POST /api/process               — processes a JSON payload
    """
    logging.info("HTTP trigger function received a %s request.", req.method)

    if req.method == "GET":
        name = req.params.get("name", "World")
        return func.HttpResponse(
            json.dumps({
                "message": f"Hello, {name}!",
                "timestamp": datetime.now(timezone.utc).isoformat(),
                "method": "GET",
            }),
            mimetype="application/json",
            status_code=200,
        )

    # POST — parse JSON body
    try:
        body: dict = req.get_json()
    except ValueError:
        return func.HttpResponse(
            json.dumps({"error": "Invalid JSON payload"}),
            mimetype="application/json",
            status_code=400,
        )

    item_id = body.get("id")
    if not item_id:
        return func.HttpResponse(
            json.dumps({"error": "Missing required field: id"}),
            mimetype="application/json",
            status_code=422,
        )

    # Idempotency: use the caller-provided ID so retries produce the same result
    result = {
        "id": item_id,
        "status": "processed",
        "processed_at": datetime.now(timezone.utc).isoformat(),
        "data": body.get("data"),
    }

    logging.info("Processed item %s", item_id)
    return func.HttpResponse(
        json.dumps(result),
        mimetype="application/json",
        status_code=200,
    )


# =============================================================================
# 2. BLOB STORAGE TRIGGER
# =============================================================================
# Blob triggers fire when a new or updated blob is detected in a specified
# Azure Storage container. The runtime polls the container using Storage Logs
# or Event Grid (Event Grid is faster and recommended for production).
#
# Common use cases: image processing, ETL pipelines, file validation.

@app.blob_trigger(
    arg_name="blob",
    path="uploads/{filename}",               # Container/path pattern
    connection="AzureWebJobsStorage",         # App setting with connection string
)
def blob_processor(blob: func.InputStream) -> None:
    """
    Triggered when a blob is created or updated in the 'uploads' container.
    The {filename} segment is available via blob.name for routing/logging.
    """
    logging.info(
        "Blob trigger fired — Name: %s, Size: %d bytes, URI: %s",
        blob.name,
        blob.length,
        blob.uri,
    )

    content = blob.read()

    # Example: validate file size
    max_size_mb = 50
    if blob.length > max_size_mb * 1024 * 1024:
        logging.warning(
            "Blob %s exceeds %d MB limit (%d bytes). Skipping.",
            blob.name, max_size_mb, blob.length,
        )
        return

    # Example: detect content type and process accordingly
    if blob.name and blob.name.endswith(".json"):
        try:
            data = json.loads(content)
            record_count = len(data) if isinstance(data, list) else 1
            logging.info(
                "Parsed JSON blob %s — %d records found.", blob.name, record_count,
            )
        except json.JSONDecodeError:
            logging.error("Blob %s has .json extension but invalid JSON content.", blob.name)
    else:
        logging.info("Blob %s is not JSON — raw size: %d bytes.", blob.name, len(content))


# =============================================================================
# 3. QUEUE TRIGGER (with output binding)
# =============================================================================
# Queue triggers process messages from Azure Storage Queues. The runtime
# handles message visibility, dequeue counts, and poison-queue routing
# automatically.
#
# If your function throws an exception, the message becomes visible again
# after the visibilityTimeout. After maxDequeueCount failures (default 5),
# it is moved to a "{queue-name}-poison" queue for investigation.
#
# Output bindings let you write data to another service (queue, blob, table,
# Cosmos DB, etc.) declaratively — no SDK boilerplate needed.

@app.queue_trigger(
    arg_name="msg",
    queue_name="incoming-tasks",
    connection="AzureWebJobsStorage",
)
@app.queue_output(
    arg_name="output_msg",
    queue_name="completed-tasks",
    connection="AzureWebJobsStorage",
)
def queue_processor(msg: func.QueueMessage, output_msg: func.Out[str]) -> None:
    """
    Processes messages from the 'incoming-tasks' queue and writes results
    to the 'completed-tasks' queue via an output binding.
    """
    message_body = msg.get_body().decode("utf-8")
    logging.info(
        "Queue trigger fired — ID: %s, Body: %s, DequeueCount: %d",
        msg.id,
        message_body,
        msg.dequeue_count,
    )

    try:
        task = json.loads(message_body)
    except json.JSONDecodeError:
        logging.error("Invalid JSON in queue message %s. Will be retried or poisoned.", msg.id)
        raise

    # Idempotency: check if this task was already processed (e.g., via a
    # database lookup using task["id"]) before doing work. Queue messages
    # may be delivered more than once in at-least-once delivery systems.

    result = {
        "original_id": task.get("id"),
        "status": "completed",
        "processed_at": datetime.now(timezone.utc).isoformat(),
        "message_id": msg.id,
    }

    # Write to the output queue — the binding handles serialization and enqueue
    output_msg.set(json.dumps(result))
    logging.info("Task %s completed. Result enqueued to completed-tasks.", task.get("id"))


# =============================================================================
# 4. TIMER TRIGGER
# =============================================================================
# Timer triggers run on a CRON schedule (using NCrontab 6-field expressions:
# {second} {minute} {hour} {day} {month} {day-of-week}).
#
# Use cases: cleanup jobs, report generation, health checks, cache refresh.
# Timer functions receive a TimerRequest with schedule status and past-due info.

@app.timer_trigger(
    arg_name="timer",
    schedule="0 0 2 * * *",                  # Runs daily at 02:00 UTC
    run_on_startup=False,                     # Don't fire on deployment/restart
    use_monitor=True,                         # Track missed executions
)
def scheduled_cleanup(timer: func.TimerRequest) -> None:
    """
    Daily cleanup job — for example, purging stale temporary data,
    rotating logs, or generating daily summary reports.
    """
    if timer.past_due:
        logging.warning("Timer is past due — this execution was delayed.")

    run_timestamp = datetime.now(timezone.utc).isoformat()
    logging.info("Scheduled cleanup started at %s", run_timestamp)

    # Example cleanup operations (replace with real logic):
    # - Delete blobs older than 30 days from a staging container
    # - Archive completed queue messages to cold storage
    # - Refresh a cache or materialized view
    # - Send a daily health-check report via SendGrid or Logic Apps

    stale_records_purged = 0   # placeholder for actual cleanup count
    logging.info(
        "Cleanup completed at %s — purged %d stale records.",
        datetime.now(timezone.utc).isoformat(),
        stale_records_purged,
    )


# =============================================================================
# 5. DURABLE FUNCTIONS — ORCHESTRATOR PATTERN
# =============================================================================
# Durable Functions extend Azure Functions with stateful workflows. The
# framework manages state, checkpoints, and restarts automatically.
#
# Core patterns:
#   Function Chaining  — Execute activities in sequence (A -> B -> C)
#   Fan-out/Fan-in     — Run activities in parallel, then aggregate
#   Async HTTP APIs    — Start a long-running workflow, poll for status
#   Monitor            — Recurring process with flexible interval
#   Human Interaction  — Workflow pauses until an external event arrives
#
# IMPORTANT: Orchestrator functions must be DETERMINISTIC. They are replayed
# from history on each checkpoint. Never use datetime.now(), random(), or I/O
# directly in an orchestrator — call activities for non-deterministic work.
#
# This example implements Function Chaining for a data processing pipeline:
#   validate_data -> transform_data -> load_data -> send_notification

# --- HTTP starter: kicks off the orchestration ---

@app.route(route="orchestrators/pipeline", methods=["POST"])
@app.durable_client_input(client_name="client")
async def pipeline_start(req: func.HttpRequest, client: df.DurableOrchestrationClient) -> func.HttpResponse:
    """
    HTTP endpoint to start a new data pipeline orchestration.
    Returns status-query URLs so the caller can poll for completion.
    """
    try:
        payload = req.get_json()
    except ValueError:
        return func.HttpResponse("Invalid JSON", status_code=400)

    instance_id = await client.start_new("pipeline_orchestrator", client_input=payload)
    logging.info("Started orchestration %s", instance_id)

    # Returns 202 Accepted with URLs: statusQueryGetUri, sendEventPostUri,
    # terminatePostUri, purgeHistoryDeleteUri
    return client.create_check_status_response(req, instance_id)


# --- Orchestrator: defines the workflow sequence ---
# The orchestrator replays from the beginning each time it resumes. The
# call_activity calls are checkpointed — on replay, they return the saved
# result instead of re-executing.

@app.orchestration_trigger(context_name="context")
def pipeline_orchestrator(context: df.DurableOrchestrationContext) -> str:
    """
    Orchestrates a data pipeline: validate -> transform -> load -> notify.
    Each step is an activity function that can run on a different instance.
    """
    input_data = context.get_input()

    # Step 1 — Validate incoming data
    validated = yield context.call_activity("validate_data", input_data)

    # Step 2 — Transform / enrich the data
    transformed = yield context.call_activity("transform_data", validated)

    # Step 3 — Load into the target data store
    load_result = yield context.call_activity("load_data", transformed)

    # Step 4 — Send completion notification
    notification_result = yield context.call_activity(
        "send_notification",
        {"status": "success", "records_loaded": load_result["count"]},
    )

    return json.dumps({
        "pipeline_status": "completed",
        "records_processed": load_result["count"],
        "notification_sent": notification_result["sent"],
    })


# --- Activity functions: the individual steps ---
# Activities are the "unit of work" in Durable Functions. They can be
# non-deterministic, perform I/O, and take as long as needed. Each
# execution is at-least-once — design them to be idempotent.

@app.activity_trigger(input_name="data")
def validate_data(data: dict) -> dict:
    """Validate incoming data — check required fields and formats."""
    logging.info("Validating data payload")

    required_fields = ["source", "records"]
    missing = [f for f in required_fields if f not in data]
    if missing:
        raise ValueError(f"Validation failed — missing fields: {missing}")

    records = data.get("records", [])
    valid_records = [r for r in records if r.get("id") and r.get("value") is not None]

    logging.info("Validation passed: %d / %d records valid", len(valid_records), len(records))
    return {
        "source": data["source"],
        "records": valid_records,
        "validated_at": str(datetime.now(timezone.utc)),
    }


@app.activity_trigger(input_name="data")
def transform_data(data: dict) -> dict:
    """Transform and enrich validated records."""
    logging.info("Transforming %d records from source '%s'", len(data["records"]), data["source"])

    transformed = []
    for record in data["records"]:
        transformed.append({
            **record,
            "value_normalized": str(record["value"]).strip().lower(),
            "source": data["source"],
            "transformed_at": str(datetime.now(timezone.utc)),
        })

    logging.info("Transformation complete — %d records", len(transformed))
    return {"records": transformed, "source": data["source"]}


@app.activity_trigger(input_name="data")
def load_data(data: dict) -> dict:
    """Load transformed records into the target data store."""
    records = data.get("records", [])
    logging.info("Loading %d records into target store", len(records))

    # Replace with actual database / storage write logic:
    # - Cosmos DB bulk upsert
    # - Azure SQL batch insert
    # - Blob storage write
    loaded_count = len(records)

    logging.info("Loaded %d records successfully", loaded_count)
    return {"count": loaded_count, "status": "loaded"}


@app.activity_trigger(input_name="data")
def send_notification(data: dict) -> dict:
    """Send a notification about pipeline completion."""
    logging.info("Sending notification — status: %s, records: %s",
                 data.get("status"), data.get("records_loaded"))

    # Replace with actual notification logic:
    # - SendGrid email via output binding
    # - Azure Service Bus message
    # - Teams webhook / Slack webhook
    # - Event Grid custom event

    return {"sent": True, "channel": "email", "timestamp": str(datetime.now(timezone.utc))}
