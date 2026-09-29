#!/usr/bin/env python3
"""
Simple Kafka Consumer Example

This script demonstrates how to consume messages from a Kafka topic.

Prerequisites:
    pip install kafka-python

Usage:
    python3 simple-consumer.py
"""

from kafka import KafkaConsumer, TopicPartition
from kafka.errors import KafkaError
import json
import signal
import sys

# Configuration
KAFKA_BOOTSTRAP_SERVERS = ['localhost:9092']
TOPIC_NAME = 'orders'
GROUP_ID = 'order-processors'


def create_consumer(group_id=GROUP_ID, auto_offset_reset='earliest'):
    """
    Create and return a Kafka consumer instance.

    Args:
        group_id: Consumer group ID
        auto_offset_reset: Where to start reading ('earliest', 'latest')

    Returns:
        KafkaConsumer: Configured Kafka consumer
    """
    consumer = KafkaConsumer(
        TOPIC_NAME,
        bootstrap_servers=KAFKA_BOOTSTRAP_SERVERS,
        group_id=group_id,

        # Deserialization: Convert JSON bytes to Python dict
        value_deserializer=lambda m: json.loads(m.decode('utf-8')),
        key_deserializer=lambda k: k.decode('utf-8') if k else None,

        # Offset management
        auto_offset_reset=auto_offset_reset,  # 'earliest' or 'latest'
        enable_auto_commit=False,  # Manual commit for better control

        # Performance settings
        fetch_min_bytes=1024,       # Min data per fetch (1 KB)
        fetch_max_wait_ms=500,      # Max wait time for data
        max_poll_records=100,       # Records per poll

        # Session management
        session_timeout_ms=30000,   # 30 seconds
        heartbeat_interval_ms=10000, # 10 seconds
    )
    return consumer


def consume_messages_manual_commit():
    """
    Consume messages with manual offset commit.
    This provides better control over when messages are marked as processed.
    """
    print("=" * 60)
    print("Kafka Consumer - Manual Commit")
    print("=" * 60)
    print(f"Topic: {TOPIC_NAME}")
    print(f"Group: {GROUP_ID}")
    print()

    consumer = create_consumer()

    # Graceful shutdown on Ctrl+C
    def signal_handler(sig, frame):
        print("\n\nShutting down consumer...")
        consumer.close()
        print("✓ Consumer closed")
        sys.exit(0)

    signal.signal(signal.SIGINT, signal_handler)

    print("Waiting for messages... (Press Ctrl+C to stop)")
    print("-" * 60)

    message_count = 0

    try:
        for message in consumer:
            message_count += 1

            # Process the message
            print(f"\n✓ Message #{message_count} received:")
            print(f"  Partition: {message.partition}")
            print(f"  Offset: {message.offset}")
            print(f"  Key: {message.key}")
            print(f"  Value: {message.value}")
            print(f"  Timestamp: {message.timestamp}")

            # Simulate processing
            process_order(message.value)

            # Commit offset after successful processing
            consumer.commit()
            print("  ✓ Offset committed")

    except KafkaError as e:
        print(f"✗ Error consuming messages: {e}")

    finally:
        consumer.close()


def consume_messages_auto_commit():
    """
    Consume messages with automatic offset commit.
    Simpler but less control - offsets committed periodically.
    """
    print("=" * 60)
    print("Kafka Consumer - Auto Commit")
    print("=" * 60)

    consumer = KafkaConsumer(
        TOPIC_NAME,
        bootstrap_servers=KAFKA_BOOTSTRAP_SERVERS,
        group_id=GROUP_ID,
        value_deserializer=lambda m: json.loads(m.decode('utf-8')),
        auto_offset_reset='earliest',
        enable_auto_commit=True,  # Enable auto commit
        auto_commit_interval_ms=5000,  # Commit every 5 seconds
    )

    print("Consuming messages with auto-commit...")
    print("-" * 60)

    try:
        for message in consumer:
            print(f"\n✓ Message received:")
            print(f"  Value: {message.value}")
            process_order(message.value)

    except KeyboardInterrupt:
        print("\n\nStopping consumer...")
    finally:
        consumer.close()


def consume_specific_partition():
    """
    Consume from a specific partition.
    Useful for manual partition assignment.
    """
    print("=" * 60)
    print("Kafka Consumer - Specific Partition")
    print("=" * 60)

    consumer = KafkaConsumer(
        bootstrap_servers=KAFKA_BOOTSTRAP_SERVERS,
        value_deserializer=lambda m: json.loads(m.decode('utf-8')),
        auto_offset_reset='earliest',
    )

    # Manually assign partition 0
    partition = TopicPartition(TOPIC_NAME, 0)
    consumer.assign([partition])

    print(f"Consuming from partition 0 only...")
    print("-" * 60)

    message_count = 0
    max_messages = 10

    try:
        for message in consumer:
            message_count += 1
            print(f"\n✓ Message #{message_count}:")
            print(f"  Partition: {message.partition}")
            print(f"  Offset: {message.offset}")
            print(f"  Value: {message.value}")

            if message_count >= max_messages:
                print(f"\nRead {max_messages} messages, stopping...")
                break

    finally:
        consumer.close()


def consume_from_latest():
    """
    Consume only new messages (from latest offset).
    Ignores existing messages in the topic.
    """
    print("=" * 60)
    print("Kafka Consumer - From Latest")
    print("=" * 60)

    consumer = create_consumer(
        group_id='order-processors-latest',
        auto_offset_reset='latest'  # Start from latest
    )

    print("Waiting for NEW messages only...")
    print("(Send messages using simple-producer.py)")
    print("-" * 60)

    try:
        for message in consumer:
            print(f"\n✓ New message:")
            print(f"  Value: {message.value}")
            process_order(message.value)
            consumer.commit()

    except KeyboardInterrupt:
        print("\n\nStopping consumer...")
    finally:
        consumer.close()


def process_order(order):
    """
    Process an order message.

    Args:
        order: Order dictionary
    """
    # Simulate order processing logic
    order_id = order.get('order_id')
    customer_id = order.get('customer_id')
    product = order.get('product')
    quantity = order.get('quantity')
    price = order.get('price')

    total = quantity * price if quantity and price else 0

    print(f"  → Processing order {order_id}")
    print(f"    Customer: {customer_id}")
    print(f"    Product: {product}")
    print(f"    Quantity: {quantity}")
    print(f"    Total: ${total:.2f}")

    # Here you would:
    # - Validate order
    # - Update inventory
    # - Send confirmation email
    # - Update database
    # etc.


def main():
    """Main function to demonstrate different consumer patterns."""

    print("\nKafka Consumer Examples:")
    print("1. Manual commit (recommended for production)")
    print("2. Auto commit (simpler, less control)")
    print("3. Specific partition")
    print("4. From latest (new messages only)")
    print()

    choice = input("Select example (1-4) [1]: ").strip() or "1"

    if choice == "1":
        consume_messages_manual_commit()
    elif choice == "2":
        consume_messages_auto_commit()
    elif choice == "3":
        consume_specific_partition()
    elif choice == "4":
        consume_from_latest()
    else:
        print("Invalid choice")


if __name__ == '__main__':
    main()

# Expected Output:
# ==============================================================
# Kafka Consumer - Manual Commit
# ==============================================================
# Topic: orders
# Group: order-processors
#
# Waiting for messages... (Press Ctrl+C to stop)
# --------------------------------------------------------------
#
# ✓ Message #1 received:
#   Partition: 2
#   Offset: 0
#   Key: CUST-123
#   Value: {'order_id': 1001, 'customer_id': 'CUST-123', ...}
#   Timestamp: 1705318200000
#   → Processing order 1001
#     Customer: CUST-123
#     Product: MacBook Pro
#     Quantity: 1
#     Total: $2499.99
#   ✓ Offset committed
