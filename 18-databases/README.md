# Databases — Data Persistence & Management for DevOps

Master database deployment, high availability, backup/restore, and operational best practices for PostgreSQL, MySQL, and MongoDB in production environments.

## Why Database DevOps?

Developers focus on queries and schema. DevOps engineers focus on:
- **High availability** (replication, failover)
- **Backup & recovery** (point-in-time restore)
- **Performance tuning** (connection pooling, indexing, caching)
- **Monitoring** (query performance, disk usage, replication lag)
- **Security** (encryption, access control, audit logging)
- **Disaster recovery** (multi-region, automated failover)

This module teaches the operational side of running databases at scale.

## Prerequisites

| Tool | Version | Install |
|------|---------|---------|
| Docker | 24.x+ | [docs.docker.com](https://docs.docker.com/engine/install/) |
| Docker Compose | v2.x+ | Included with Docker Desktop |
| kubectl | 1.28+ | (For Kubernetes deployments) |
| psql | 14+ | `sudo dnf install postgresql` |
| mongosh | 2.0+ | [mongodb.com/docs/mongodb-shell/install](https://www.mongodb.com/docs/mongodb-shell/install/) |

## Module Structure

```
18-databases/
├── README.md                    # You are here
│
├── postgresql/                  # PostgreSQL
│   ├── docker-compose.yml       # PostgreSQL standalone
│   ├── replication/
│   │   ├── docker-compose.yml   # Primary + replica setup
│   │   └── setup-replication.sh # Configure streaming replication
│   ├── backup-restore/
│   │   ├── pg_dump-backup.sh    # Logical backup
│   │   ├── pg_basebackup.sh     # Physical backup
│   │   ├── wal-archiving.sh     # Point-in-time recovery
│   │   └── restore.sh           # Restore procedures
│   ├── monitoring/
│   │   ├── prometheus-exporter.yml # pg_exporter for metrics
│   │   └── queries.yml          # Custom metrics queries
│   ├── performance/
│   │   ├── connection-pooling.yml # PgBouncer setup
│   │   ├── tuning.conf          # Performance tuning
│   │   └── explain-analyze.sql  # Query optimization
│   └── kubernetes/
│       ├── statefulset.yml      # PostgreSQL on K8s
│       └── operator.yml         # Postgres Operator (Zalando)
│
├── mongodb/                     # MongoDB
│   ├── docker-compose.yml       # MongoDB standalone
│   ├── replica-set/
│   │   ├── docker-compose.yml   # 3-node replica set
│   │   └── init-replica-set.sh  # Initialize replica set
│   ├── sharding/
│   │   ├── docker-compose.yml   # Sharded cluster
│   │   └── init-sharding.sh     # Configure sharding
│   ├── backup-restore/
│   │   ├── mongodump.sh         # Logical backup
│   │   ├── snapshot.sh          # Filesystem snapshot
│   │   └── oplog-restore.sh     # Point-in-time recovery
│   ├── monitoring/
│   │   ├── prometheus-exporter.yml # MongoDB exporter
│   │   └── profiling.js         # Slow query profiling
│   └── kubernetes/
│       ├── statefulset.yml      # MongoDB on K8s
│       └── operator.yml         # MongoDB Operator
│
├── mysql/                       # MySQL / MariaDB
│   ├── docker-compose.yml       # MySQL standalone
│   ├── replication/
│   │   ├── docker-compose.yml   # Primary + replicas
│   │   └── setup-replication.sh # Configure replication
│   ├── backup-restore/
│   │   ├── mysqldump.sh         # Logical backup
│   │   ├── xtrabackup.sh        # Hot backup (Percona)
│   │   └── restore.sh           # Restore procedures
│   └── monitoring/
│       └── prometheus-exporter.yml # MySQL exporter
│
└── backup-restore/              # Common backup strategies
    ├── s3-backup.sh             # Backup to S3
    ├── retention-policy.sh      # Automated cleanup
    ├── backup-verification.sh   # Test restore process
    └── disaster-recovery.md     # DR playbook
```

## Quick Start - PostgreSQL

### 1. Run PostgreSQL Standalone

```bash
cd postgresql/
docker-compose up -d

# Connect to database
docker exec -it postgres psql -U postgres

# Run queries
postgres=# CREATE DATABASE myapp;
postgres=# \l  -- list databases
postgres=# \q  -- quit
```

### 2. PostgreSQL Replication (Primary + Replica)

```bash
cd postgresql/replication/

# Start primary + replica
docker-compose up -d

# Verify replication status
docker exec postgres-primary psql -U postgres -c "SELECT * FROM pg_stat_replication;"

# Test replication
docker exec postgres-primary psql -U postgres -c "CREATE TABLE test (id int);"
docker exec postgres-replica psql -U postgres -c "\dt"  # Should see 'test' table
```

**Replication Architecture**:
```
┌─────────────────┐        Streaming          ┌─────────────────┐
│  Primary DB     │──────── WAL ────────────►  │  Replica DB     │
│  (Read/Write)   │       Replication          │  (Read-Only)    │
└─────────────────┘                            └─────────────────┘
         │                                              │
         ▼                                              ▼
    Write queries                                  Read queries
    (100% traffic)                                 (scale reads)
```

### 3. Backup & Restore

**Logical Backup (pg_dump)**:
```bash
# Backup single database
docker exec postgres pg_dump -U postgres myapp > myapp_backup.sql

# Backup all databases
docker exec postgres pg_dumpall -U postgres > all_databases.sql

# Restore
docker exec -i postgres psql -U postgres myapp < myapp_backup.sql
```

**Physical Backup (pg_basebackup)**:
```bash
# Create base backup (for point-in-time recovery)
pg_basebackup -h localhost -U replicator -D /backup/base -Fp -Xs -P

# Continuous WAL archiving
# In postgresql.conf:
wal_level = replica
archive_mode = on
archive_command = 'cp %p /backup/wal/%f'

# Point-in-time recovery to 2024-01-15 14:30:00
# In recovery.conf:
restore_command = 'cp /backup/wal/%f %p'
recovery_target_time = '2024-01-15 14:30:00'
```

### 4. Connection Pooling with PgBouncer

```yaml
# docker-compose.yml with PgBouncer
services:
  postgres:
    image: postgres:16
    environment:
      POSTGRES_PASSWORD: secret
  
  pgbouncer:
    image: edoburu/pgbouncer:latest
    environment:
      DATABASE_URL: postgres://postgres:secret@postgres/myapp
      POOL_MODE: transaction
      MAX_CLIENT_CONN: 1000
      DEFAULT_POOL_SIZE: 20
    ports:
      - "6432:5432"
```

**Why PgBouncer?**
- PostgreSQL creates a process per connection (expensive)
- PgBouncer pools connections (1000 clients → 20 DB connections)
- Reduces memory usage, improves performance

### 5. Performance Tuning

```sql
-- postgresql.conf tuning (for 16 GB RAM server)
shared_buffers = 4GB            -- 25% of RAM
effective_cache_size = 12GB     -- 75% of RAM
work_mem = 16MB                 -- Per operation
maintenance_work_mem = 512MB    -- For VACUUM, CREATE INDEX
max_connections = 100           -- Use PgBouncer for more

-- Query optimization
EXPLAIN ANALYZE SELECT * FROM orders WHERE customer_id = 123;

-- Create index
CREATE INDEX idx_orders_customer ON orders(customer_id);

-- Vacuum & analyze
VACUUM ANALYZE orders;
```

## Quick Start - MongoDB

### 1. Run MongoDB Standalone

```bash
cd mongodb/
docker-compose up -d

# Connect to MongoDB
docker exec -it mongodb mongosh

# Run commands
test> use myapp
myapp> db.users.insertOne({name: "Alice", email: "alice@example.com"})
myapp> db.users.find()
myapp> exit
```

### 2. MongoDB Replica Set

```bash
cd mongodb/replica-set/

# Start 3-node replica set
docker-compose up -d

# Initialize replica set
docker exec mongo1 mongosh --eval '
rs.initiate({
  _id: "rs0",
  members: [
    { _id: 0, host: "mongo1:27017", priority: 2 },
    { _id: 1, host: "mongo2:27017", priority: 1 },
    { _id: 2, host: "mongo3:27017", priority: 1 }
  ]
})
'

# Check replica set status
docker exec mongo1 mongosh --eval "rs.status()"
```

**Replica Set Architecture**:
```
┌─────────────────┐       Oplog         ┌─────────────────┐
│  Primary        │──────Replication───►│  Secondary 1    │
│  (Read/Write)   │                     │  (Read-Only)    │
└────────┬────────┘                     └─────────────────┘
         │                                      │
         │           Oplog Replication          │
         └──────────────────┬───────────────────┘
                            │
                   ┌────────▼────────┐
                   │  Secondary 2    │
                   │  (Read-Only)    │
                   └─────────────────┘

Automatic failover: If primary fails, a secondary is elected primary
```

### 3. Backup & Restore

**mongodump** (logical backup):
```bash
# Backup database
docker exec mongodb mongodump --db myapp --out /backup

# Backup collection
docker exec mongodb mongodump --db myapp --collection users --out /backup

# Restore
docker exec mongodb mongorestore --db myapp /backup/myapp
```

**Oplog-based Point-in-Time Restore**:
```bash
# Backup with oplog
docker exec mongodb mongodump --oplog --out /backup

# Restore to specific timestamp
docker exec mongodb mongorestore \
  --oplogReplay \
  --oplogLimit 1705318200:1 \
  /backup
```

### 4. Sharding (Horizontal Scaling)

```bash
cd mongodb/sharding/

# Start sharded cluster (config servers, shard servers, mongos routers)
docker-compose up -d

# Initialize sharding
docker exec mongos mongosh --eval '
  sh.addShard("shard1/shard1-a:27017,shard1-b:27017");
  sh.addShard("shard2/shard2-a:27017,shard2-b:27017");
  sh.enableSharding("myapp");
  sh.shardCollection("myapp.orders", {customer_id: 1});
'
```

**Sharding Architecture**:
```
┌──────────┐   ┌──────────┐
│ Client 1 │   │ Client 2 │
└────┬─────┘   └────┬─────┘
     │              │
     └──────┬───────┘
            │
      ┌─────▼─────┐
      │  mongos   │  Query router
      │ (Router)  │
      └─────┬─────┘
            │
     ┌──────┴──────┐
     │             │
┌────▼────┐   ┌────▼────┐
│ Shard 1 │   │ Shard 2 │
│ (A-M)   │   │ (N-Z)   │
└─────────┘   └─────────┘

Data partitioned by shard key (e.g., customer_id)
```

## Quick Start - MySQL

### 1. Run MySQL Standalone

```bash
cd mysql/
docker-compose up -d

# Connect to MySQL
docker exec -it mysql mysql -u root -p

# Run queries
mysql> CREATE DATABASE myapp;
mysql> SHOW DATABASES;
mysql> exit;
```

### 2. MySQL Replication

```bash
cd mysql/replication/

# Start primary + replicas
docker-compose up -d

# Verify replication
docker exec mysql-primary mysql -u root -psecret -e "SHOW MASTER STATUS\G"
docker exec mysql-replica1 mysql -u root -psecret -e "SHOW SLAVE STATUS\G"
```

### 3. Backup with Percona XtraBackup

```bash
# Hot backup (no downtime)
xtrabackup --backup --target-dir=/backup/full

# Incremental backup
xtrabackup --backup --target-dir=/backup/inc1 --incremental-basedir=/backup/full

# Restore
xtrabackup --prepare --target-dir=/backup/full
xtrabackup --copy-back --target-dir=/backup/full
```

## Monitoring Databases

### PostgreSQL Metrics
```yaml
# prometheus-exporter for PostgreSQL
services:
  postgres-exporter:
    image: prometheuscommunity/postgres-exporter
    environment:
      DATA_SOURCE_NAME: postgresql://postgres:secret@postgres:5432/postgres?sslmode=disable
    ports:
      - "9187:9187"
```

**Key Metrics**:
- `pg_stat_database_tup_fetched` — Rows read
- `pg_stat_database_tup_inserted` — Rows inserted
- `pg_locks_count` — Active locks
- `pg_stat_replication_lag` — Replication lag

### MongoDB Metrics
```yaml
# prometheus-exporter for MongoDB
services:
  mongodb-exporter:
    image: percona/mongodb_exporter:latest
    environment:
      MONGODB_URI: mongodb://mongodb:27017
    ports:
      - "9216:9216"
```

**Key Metrics**:
- `mongodb_op_counters_total` — Operations (insert, query, update, delete)
- `mongodb_connections` — Active connections
- `mongodb_replset_oplog_head_timestamp` — Replication lag
- `mongodb_mongod_storage_engine_cache_bytes` — Cache usage

## Best Practices

### High Availability
- **Run 3+ replicas**: Survive 1-2 failures
- **Auto-failover**: Use Patroni (PostgreSQL), replica sets (MongoDB)
- **Health checks**: Liveness/readiness probes in K8s
- **Connection pooling**: Use PgBouncer, ProxySQL

### Backup & Recovery
- **3-2-1 rule**: 3 copies, 2 different media, 1 offsite
- **Automated backups**: Daily full, hourly incremental
- **Test restores**: Monthly restore drills
- **Point-in-time recovery**: Enable WAL/oplog archiving

### Security
- **Encryption at rest**: Use encrypted volumes (LUKS, cloud KMS)
- **Encryption in transit**: Require TLS/SSL
- **Least privilege**: Grant minimal permissions
- **Audit logging**: Track all DDL/DML changes

### Performance
- **Indexing**: Index foreign keys and WHERE clause columns
- **Query optimization**: Use EXPLAIN ANALYZE
- **Monitoring**: Track slow queries (log queries >1s)
- **Connection pooling**: Reduce connection overhead

## Integration with Other Modules

- **01-docker**: Run databases in containers
- **02-terraform**: Provision cloud databases (RDS, Cloud SQL)
- **13-kubernetes**: Deploy databases with StatefulSets/Operators
- **04-monitoring**: Export metrics to Prometheus
- **15-kafka**: Change data capture (CDC) to Kafka

## Resources

- [PostgreSQL Documentation](https://www.postgresql.org/docs/)
- [MongoDB Manual](https://www.mongodb.com/docs/manual/)
- [MySQL Reference Manual](https://dev.mysql.com/doc/)
- [Database Reliability Engineering](https://www.oreilly.com/library/view/database-reliability-engineering/9781491925935/)

## Next Steps

After mastering database ops:
1. **Kubernetes Operators** — Automate database management on K8s
2. **Cloud Databases** — Use managed services (RDS, Cloud SQL, Atlas)
3. **Change Data Capture** — Stream DB changes to Kafka with Debezium
