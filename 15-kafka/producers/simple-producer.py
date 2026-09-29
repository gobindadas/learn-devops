#!/usr/bin/env python3
"""
Simple Kafka Producer Example

This script demonstrates how to send messages to a Kafka topic.

Prerequisites:
    pip install kafka-python

Usage:
    python3 simple-producer.py
"""

from kafka import KafkaProducer
from kafka.errors import KafkaError
import json
import time
from datetime import datetime

# Configuration
KAFKA_BOOTSTRAP_SERVERS = ['localhost:9092']
TOPIC_NAME = 'orders'


def create_producer():
    """
    Create and return a Kafka producer instance.

    Returns:
        KafkaProducer: Configured Kafka producer
    """
    producer = KafkaProducer(
        bootstrap_servers=KAFKA_BOOTSTRAP_SERVERS,

        # Serialization: Convert Python dict to JSON bytes
        value_serializer=lambda v: json.dumps(v).encode('utf-8'),
        key_serializer=lambda k: k.encode('utf-8') if k else None,

        # Reliability settings
        acks='all',  # Wait for all replicas to acknowledge
        retries=3,   # Retry failed sends

        # Performance settings
        batch_size=16384,           # Batch messages for efficiency
        linger_ms=10,               # Wait 10ms to batch more messages
        compression_type='snappy',  # Compress batches

        # Idempotence (exactly-once semantics)
        enable_idempotence=True,
    )
    return producer


def send_message_sync(producer, key, value):
    """
    Send a message synchronously (wait for acknowledgment).

    Args:
        producer: Kafka producer instance
        key: Message key (for partitioning)
        value: Message value (dict)

    Returns:
        RecordMetadata: Metadata about the sent message
    """
    try:
        # Send message and wait for acknowledgment
        future = producer.send(TOPIC_NAME, key=key, value=value)
        record_metadata = future.get(timeout=10)

        print(f"✓ Message sent successfully:")
        print(f"  Topic: {record_metadata.topic}")
        print(f"  Partition: {record_metadata.partition}")
        print(f"  Offset: {record_metadata.offset}")
        print(f"  Key: {key}")
        print(f"  Value: {value}")
        print()

        return record_metadata

    except KafkaError as e:
        print(f"✗ Failed to send message: {e}")
        raise


def send_message_async(producer, key, value):
    """
    Send a message asynchronously (non-blocking).

    Args:
        producer: Kafka producer instance
        key: Message key
        value: Message value (dict)
    """
    def on_success(record_metadata):
        print(f"✓ Async message sent: partition={record_metadata.partition}, offset={record_metadata.offset}")

    def on_error(exception):
        print(f"✗ Async message failed: {exception}")

    # Send message with callback
    producer.send(TOPIC_NAME, key=key, value=value) \
        .add_callback(on_success) \
        .add_errback(on_error)


def main():
    """Main function to demonstrate Kafka producer."""

    print("=" * 60)
    print("Kafka Simple Producer Example")
    print("=" * 60)
    print()

    # Create producer
    print("Creating Kafka producer...")
    producer = create_producer()
    print("✓ Producer created successfully")
    print()

    try:
        # Example 1: Send a single message synchronously
        print("Example 1: Sending single message (synchronous)")
        print("-" * 60)
        order = {
            'order_id': 1001,
            'customer_id': 'CUST-123',
            'product': 'MacBook Pro',
            'quantity': 1,
            'price': 2499.99,
            'timestamp': datetime.now().isoformat()
        }
        send_message_sync(producer, key='CUST-123', value=order)

        # Example 2: Send multiple messages
        print("Example 2: Sending multiple messages (synchronous)")
        print("-" * 60)
        for i in range(5):
            order = {
                'order_id': 1002 + i,
                'customer_id': f'CUST-{100 + i}',
                'product': f'Product-{i}',
                'quantity': i + 1,
                'price': (i + 1) * 99.99,
                'timestamp': datetime.now().isoformat()
            }
            send_message_sync(producer, key=f'CUST-{100 + i}', value=order)
            time.sleep(0.5)

        # Example 3: Send messages asynchronously (high throughput)
        print("Example 3: Sending messages asynchronously (high throughput)")
        print("-" * 60)
        for i in range(10):
            order = {
                'order_id': 2000 + i,
                'customer_id': f'CUST-{200 + i}',
                'product': f'Product-{i}',
                'quantity': 1,
                'price': 49.99,
                'timestamp': datetime.now().isoformat()
            }
            send_message_async(producer, key=f'CUST-{200 + i}', value=order)

        # Wait for async messages to complete
        print("\nWaiting for async messages to complete...")
        producer.flush()
        print("✓ All async messages sent")
        print()

        # Example 4: Send with partition key for ordering
        print("Example 4: Messages with same key go to same partition (ordering)")
        print("-" * 60)
        customer_id = 'CUST-PRIORITY-001'
        for i in range(3):
            order = {
                'order_id': 3000 + i,
                'customer_id': customer_id,
                'product': f'Priority-Product-{i}',
                'quantity': 1,
                'price': 999.99,
                'timestamp': datetime.now().isoformat()
            }
            send_message_sync(producer, key=customer_id, value=order)

        print("=" * 60)
        print("All messages sent successfully!")
        print("=" * 60)

    except Exception as e:
        print(f"Error: {e}")

    finally:
        # Always close the producer
        print("\nClosing producer...")
        producer.close()
        print("✓ Producer closed")


if __name__ == '__main__':
    main()

# Output Example:
# ==============================================================
# Kafka Simple Producer Example
# ==============================================================
#
# Creating Kafka producer...
# ✓ Producer created successfully
#
# Example 1: Sending single message (synchronous)
# --------------------------------------------------------------
# ✓ Message sent successfully:
#   Topic: orders
#   Partition: 2
#   Offset: 0
#   Key: CUST-123
#   Value: {'order_id': 1001, 'customer_id': 'CUST-123', ...}
#
# ...
