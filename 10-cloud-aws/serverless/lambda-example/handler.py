"""
S3 Event Processor Lambda Function

Triggered by S3 PUT events, this function extracts metadata from uploaded files
and stores the results in a DynamoDB table for downstream consumers.

COLD STARTS:
  When Lambda creates a new execution environment, it must download your code,
  start the runtime, and run module-level initialization. This "cold start"
  adds 100ms-2s of latency depending on runtime and package size. To minimize:
    - Keep deployment packages small (use Lambda Layers for large dependencies)
    - Initialize SDK clients and DB connections OUTSIDE the handler (module scope)
      so they persist across warm invocations
    - Use Provisioned Concurrency for latency-sensitive workloads
    - Prefer arm64 (Graviton2) -- faster cold starts and 20% cheaper

MEMORY TUNING:
  Lambda allocates CPU proportionally to memory. At 1769 MB you get one full vCPU.
  For CPU-bound work (image processing, compression), increase memory even if you
  don't need the RAM -- you're buying CPU time. Use AWS Lambda Power Tuning
  (open-source tool) to find the optimal memory/cost balance for your workload.

TIMEOUT SETTINGS:
  Default is 3 seconds, max is 900 seconds (15 min). Set your timeout to the
  expected p99 duration plus a safety margin. Too short = unnecessary failures.
  Too long = runaway invocations burning budget. For S3-triggered functions
  processing small files, 30-60 seconds is typical.
"""

import json
import logging
import os
import time
import urllib.parse
from datetime import datetime, timezone

import boto3
from botocore.exceptions import ClientError

# ---------------------------------------------------------------------------
# Module-scope initialization (runs once per cold start, reused on warm calls)
# ---------------------------------------------------------------------------
logger = logging.getLogger()
logger.setLevel(os.environ.get("LOG_LEVEL", "INFO"))

# Reuse SDK clients across invocations to avoid repeated TCP/TLS handshakes
s3_client = boto3.client("s3")
dynamodb = boto3.resource("dynamodb")
table = dynamodb.Table(os.environ["METADATA_TABLE_NAME"])


def handler(event, context):
    """
    Entry point for the Lambda function.

    Args:
        event: S3 event notification payload containing bucket/key info.
               See: https://docs.aws.amazon.com/lambda/latest/dg/with-s3.html
        context: Lambda runtime context with request ID, remaining time, etc.

    Returns:
        dict with statusCode and processing summary.
    """
    logger.info(
        "Invocation started | request_id=%s remaining_ms=%d",
        context.aws_request_id,
        context.get_remaining_time_in_millis(),
    )

    processed = 0
    errors = 0

    for record in event.get("Records", []):
        try:
            result = _process_record(record, context.aws_request_id)
            if result:
                processed += 1
        except Exception:
            errors += 1
            logger.exception(
                "Failed to process record | bucket=%s key=%s",
                record.get("s3", {}).get("bucket", {}).get("name", "unknown"),
                record.get("s3", {}).get("object", {}).get("key", "unknown"),
            )

    response = {
        "statusCode": 200,
        "body": {
            "processed": processed,
            "errors": errors,
            "request_id": context.aws_request_id,
        },
    }

    if errors > 0:
        logger.warning("Completed with errors | processed=%d errors=%d", processed, errors)
        # Raise so the invocation is marked as failed and retried (S3 events
        # are delivered at-least-once, so your processing must be idempotent)
        raise RuntimeError(
            f"Partial failure: {errors} record(s) failed out of {processed + errors}"
        )

    logger.info("Completed successfully | processed=%d", processed)
    return response


def _process_record(record, request_id):
    """
    Process a single S3 event record: fetch object metadata from S3, then
    write an entry to DynamoDB.

    Returns:
        dict of metadata written to DynamoDB, or None if skipped.
    """
    s3_info = record["s3"]
    bucket = s3_info["bucket"]["name"]

    # S3 event keys are URL-encoded (spaces become '+', special chars are %XX)
    key = urllib.parse.unquote_plus(s3_info["object"]["key"])
    event_time = record.get("eventTime", datetime.now(timezone.utc).isoformat())
    event_name = record.get("eventName", "Unknown")

    logger.info(
        "Processing | bucket=%s key=%s event=%s",
        bucket, key, event_name,
    )

    # Skip S3 inventory or temporary files
    if key.startswith("_") or key.endswith(".tmp"):
        logger.info("Skipping non-content key | key=%s", key)
        return None

    # HEAD the object to get metadata without downloading the full body
    start = time.monotonic()
    try:
        head = s3_client.head_object(Bucket=bucket, Key=key)
    except ClientError as exc:
        error_code = exc.response["Error"]["Code"]
        if error_code == "404":
            # Object was deleted between event and processing (eventual consistency)
            logger.warning("Object not found (likely deleted) | bucket=%s key=%s", bucket, key)
            return None
        raise
    duration_ms = int((time.monotonic() - start) * 1000)

    # Build metadata record
    file_extension = os.path.splitext(key)[1].lstrip(".").lower() or "none"
    metadata = {
        "pk": f"{bucket}/{key}",
        "sk": event_time,
        "bucket": bucket,
        "key": key,
        "size_bytes": head["ContentLength"],
        "content_type": head.get("ContentType", "application/octet-stream"),
        "etag": head.get("ETag", "").strip('"'),
        "file_extension": file_extension,
        "last_modified": head["LastModified"].isoformat(),
        "event_name": event_name,
        "event_time": event_time,
        "server_side_encryption": head.get("ServerSideEncryption", "none"),
        "storage_class": head.get("StorageClass", "STANDARD"),
        "user_metadata": json.dumps(head.get("Metadata", {})),
        "processed_at": datetime.now(timezone.utc).isoformat(),
        "request_id": request_id,
        "head_latency_ms": duration_ms,
    }

    # Write to DynamoDB with a condition to make the operation idempotent:
    # only write if this exact event hasn't been processed before (same pk + sk)
    try:
        table.put_item(
            Item=metadata,
            ConditionExpression="attribute_not_exists(pk) AND attribute_not_exists(sk)",
        )
    except ClientError as exc:
        if exc.response["Error"]["Code"] == "ConditionalCheckFailedException":
            logger.info("Duplicate event skipped (idempotency) | pk=%s sk=%s", metadata["pk"], metadata["sk"])
            return metadata
        raise

    logger.info(
        "Metadata stored | pk=%s size=%d content_type=%s latency_ms=%d",
        metadata["pk"],
        metadata["size_bytes"],
        metadata["content_type"],
        duration_ms,
    )

    return metadata
