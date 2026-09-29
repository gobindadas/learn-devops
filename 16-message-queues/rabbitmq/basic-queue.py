#!/usr/bin/env python3
"""
RabbitMQ Basic Queue Example

Demonstrates simple producer-consumer pattern with a task queue.

Prerequisites:
    pip install pika

Usage:
    # Terminal 1 - Start consumer:
    python3 basic-queue.py consumer

    # Terminal 2 - Send tasks:
    python3 basic-queue.py producer
"""

import pika
import sys
import time
import json
from datetime import datetime

# Configuration
RABBITMQ_HOST = 'localhost'
RABBITMQ_PORT = 5672
RABBITMQ_USER = 'admin'
RABBITMQ_PASS = 'secret123'
QUEUE_NAME = 'tasks'


def get_connection():
    """
    Create and return a connection to RabbitMQ.

    Returns:
        pika.BlockingConnection: RabbitMQ connection
    """
    credentials = pika.PlainCredentials(RABBITMQ_USER, RABBITMQ_PASS)
    parameters = pika.ConnectionParameters(
        host=RABBITMQ_HOST,
        port=RABBITMQ_PORT,
        credentials=credentials,
        # Heartbeat to keep connection alive
        heartbeat=600,
        blocked_connection_timeout=300,
    )
    return pika.BlockingConnection(parameters)


def producer():
    """
    Producer: Send tasks to the queue.
    """
    print("=" * 60)
    print("RabbitMQ Producer - Sending Tasks")
    print("=" * 60)
    print()

    # Create connection and channel
    connection = get_connection()
    channel = connection.channel()

    # Declare queue (idempotent - safe to call multiple times)
    channel.queue_declare(
        queue=QUEUE_NAME,
        durable=True  # Queue survives broker restart
    )

    # Sample tasks
    tasks = [
        {'task': 'send_email', 'recipient': 'alice@example.com', 'subject': 'Welcome!'},
        {'task': 'resize_image', 'image_id': 12345, 'size': '800x600'},
        {'task': 'generate_report', 'report_type': 'monthly', 'month': 'January'},
        {'task': 'process_payment', 'amount': 99.99, 'currency': 'USD'},
        {'task': 'backup_database', 'database': 'users', 'timestamp': datetime.now().isoformat()},
    ]

    print(f"Sending {len(tasks)} tasks to queue '{QUEUE_NAME}'...\n")

    for i, task in enumerate(tasks, 1):
        # Convert task to JSON
        message = json.dumps(task)

        # Publish message
        channel.basic_publish(
            exchange='',  # Default exchange
            routing_key=QUEUE_NAME,
            body=message,
            properties=pika.BasicProperties(
                delivery_mode=2,  # Make message persistent
                content_type='application/json',
                timestamp=int(time.time()),
            )
        )

        print(f"✓ Task #{i} sent:")
        print(f"  {task}")
        print()

        time.sleep(0.5)

    print(f"All {len(tasks)} tasks sent successfully!")
    print()

    # Close connection
    connection.close()
    print("✓ Connection closed")


def consumer():
    """
    Consumer: Process tasks from the queue.
    """
    print("=" * 60)
    print("RabbitMQ Consumer - Processing Tasks")
    print("=" * 60)
    print()

    # Create connection and channel
    connection = get_connection()
    channel = connection.channel()

    # Declare queue (same as producer)
    channel.queue_declare(
        queue=QUEUE_NAME,
        durable=True
    )

    # Fair dispatch: don't give new task until current one is done
    channel.basic_qos(prefetch_count=1)

    print(f"Waiting for tasks in queue '{QUEUE_NAME}'...")
    print("Press Ctrl+C to exit")
    print("-" * 60)
    print()

    def callback(ch, method, properties, body):
        """
        Callback function to process each message.

        Args:
            ch: Channel
            method: Delivery method
            properties: Message properties
            body: Message body (bytes)
        """
        # Decode message
        task = json.loads(body.decode())

        print(f"✓ Received task:")
        print(f"  {task}")

        # Simulate task processing
        task_type = task.get('task', 'unknown')
        print(f"  → Processing {task_type}...")

        # Simulate work (different tasks take different time)
        if task_type == 'send_email':
            time.sleep(2)
            print(f"  ✓ Email sent to {task.get('recipient')}")
        elif task_type == 'resize_image':
            time.sleep(3)
            print(f"  ✓ Image {task.get('image_id')} resized")
        elif task_type == 'generate_report':
            time.sleep(5)
            print(f"  ✓ {task.get('report_type')} report generated")
        elif task_type == 'process_payment':
            time.sleep(2)
            print(f"  ✓ Payment of ${task.get('amount')} processed")
        elif task_type == 'backup_database':
            time.sleep(4)
            print(f"  ✓ Database {task.get('database')} backed up")
        else:
            time.sleep(1)
            print(f"  ✓ Task completed")

        print()

        # Acknowledge message (task completed successfully)
        ch.basic_ack(delivery_tag=method.delivery_tag)

    # Start consuming
    channel.basic_consume(
        queue=QUEUE_NAME,
        on_message_callback=callback,
        auto_ack=False  # Manual acknowledgment
    )

    try:
        channel.start_consuming()
    except KeyboardInterrupt:
        print("\n\nStopping consumer...")
        channel.stop_consuming()

    connection.close()
    print("✓ Connection closed")


def main():
    """Main function."""
    if len(sys.argv) < 2:
        print("Usage:")
        print("  python3 basic-queue.py producer  # Send tasks")
        print("  python3 basic-queue.py consumer  # Process tasks")
        sys.exit(1)

    mode = sys.argv[1].lower()

    if mode == 'producer':
        producer()
    elif mode == 'consumer':
        consumer()
    else:
        print(f"Unknown mode: {mode}")
        print("Use 'producer' or 'consumer'")
        sys.exit(1)


if __name__ == '__main__':
    main()

# Expected Output (Producer):
# ==============================================================
# RabbitMQ Producer - Sending Tasks
# ==============================================================
#
# Sending 5 tasks to queue 'tasks'...
#
# ✓ Task #1 sent:
#   {'task': 'send_email', 'recipient': 'alice@example.com', 'subject': 'Welcome!'}
#
# ✓ Task #2 sent:
#   {'task': 'resize_image', 'image_id': 12345, 'size': '800x600'}
# ...

# Expected Output (Consumer):
# ==============================================================
# RabbitMQ Consumer - Processing Tasks
# ==============================================================
#
# Waiting for tasks in queue 'tasks'...
# Press Ctrl+C to exit
# --------------------------------------------------------------
#
# ✓ Received task:
#   {'task': 'send_email', 'recipient': 'alice@example.com', 'subject': 'Welcome!'}
#   → Processing send_email...
#   ✓ Email sent to alice@example.com
# ...
