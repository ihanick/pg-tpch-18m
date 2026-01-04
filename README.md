# TPC-H PostgreSQL Database with 18 Million Records

A Docker‑based PostgreSQL 18 database pre‑loaded with TPC‑H benchmark data at scale factor 3 (~18 million `lineitem` rows). The schema contains **no indexes, foreign keys, or constraints**, making it ideal for performance testing and index creation experiments.

## Quick Start

```bash
# Build and start the database (may take 10–20 minutes for data generation)
docker compose build
docker compose up -d

# Connect using psql
psql -h localhost -p 5432 -U postgres -d tpch
```

## Prerequisites

- **Docker** and **Docker Compose** (the `docker compose` plugin, not the legacy `docker‑compose` binary)
- **PostgreSQL client** (`psql`) optional but recommended for queries

## Building and Running

### First‑time setup
```bash
# Build the Docker image (includes TPC‑H dbgen tool)
docker compose build

# Start the container in the background
docker compose up -d
```

The container will:
1. Start PostgreSQL 18
2. Create the `tpch` database
3. Generate TPC‑H data at scale factor 3 (≈18 M `lineitem` rows)
4. Load all tables without any indexes or constraints

### Monitoring progress
```bash
# Watch the initialization logs
docker compose logs -f db

# Check container status
docker compose ps

# Verify PostgreSQL is ready
docker compose exec db pg_isready -U postgres -d tpch
```

### Stopping and restarting
```bash
# Stop the container (data persists in a Docker volume)
docker compose down

# Start again (existing data is retained)
docker compose up -d
```

## Connecting to the Database

**Connection details** (exposed on host port 5432):

| Parameter  | Value      |
|------------|------------|
| Host       | `localhost` |
| Port       | `5432`     |
| Database   | `tpch`     |
| User       | `postgres` |
| Password   | `postgres` |

### Using `psql` from the host
```bash
psql -h localhost -p 5432 -U postgres -d tpch
```

### Inside the container
```bash
docker compose exec db psql -U postgres -d tpch
```

### Example queries
```sql
-- Count rows in each table
SELECT 'lineitem' AS table, COUNT(*) FROM lineitem
UNION ALL SELECT 'orders', COUNT(*) FROM orders
UNION ALL SELECT 'customer', COUNT(*) FROM customer
UNION ALL SELECT 'part', COUNT(*) FROM part
UNION ALL SELECT 'partsupp', COUNT(*) FROM partsupp
UNION ALL SELECT 'supplier', COUNT(*) FROM supplier
UNION ALL SELECT 'nation', COUNT(*) FROM nation
UNION ALL SELECT 'region', COUNT(*) FROM region;

-- Inspect table structure (no indexes, primary keys, or foreign keys)
\d lineitem

-- Sample query
SELECT l_returnflag, l_linestatus,
       SUM(l_quantity) AS sum_qty,
       SUM(l_extendedprice) AS sum_base_price
FROM lineitem
WHERE l_shipdate <= DATE '1998-12-01' - INTERVAL '90 days'
GROUP BY l_returnflag, l_linestatus
ORDER BY l_returnflag, l_linestatus
LIMIT 10;
```

## Data Details

- **Scale factor**: 3 (≈18 GB raw data, ≈6 GB in PostgreSQL)
- **Total rows**: ≈18 million in `lineitem` table
- **Tables**: `lineitem`, `orders`, `customer`, `part`, `partsupp`, `supplier`, `nation`, `region`
- **Schema**: Pure TPC‑H schema with **no indexes, primary keys, or foreign keys** (NOT NULL column constraints are present as per TPC‑H specification). All tables are “heap only” – ideal for testing index creation and query performance.

### Expected row counts (scale factor 3)

| Table     | Rows        |
|-----------|-------------|
| lineitem  | ~18,000,000 |
| orders    | ~4,500,000  |
| customer  | ~450,000    |
| part      | ~600,000    |
| partsupp  | ~2,400,000  |
| supplier  | ~30,000     |
| nation    | 25          |
| region    | 5           |

## Project Structure

```
.
├── Dockerfile                 # PostgreSQL 18 + pre‑built TPC‑H dbgen
├── docker‑compose.yml         # Container orchestration
├── scripts/
│   └── 02‑generate‑load‑tpch.sh  # Data generation & loading script
├── sql/
│   └── 01‑schema.sql          # TPC‑H table definitions (no indexes, primary keys, or foreign keys)
├── tests/                     # Validation scripts
├── AGENTS.md                  # Development guidelines & commands
└── README.md                  # This file
```

### Key design decisions

1. **Pre‑built dbgen**: Uses `tabbbb/tpch‑dbgen` Docker image to avoid compilation issues with old K&R C code.
2. **No indexes, primary keys, or foreign keys during load**: Tables are created cleanly; indexes/keys can be added later for experiments.
3. **PostgreSQL 18**: Latest stable version with optimizations for large datasets.
4. **Docker volume persistence**: Data survives container restarts (`day1_postgres_data` volume).

## Advanced Configuration

### Modifying PostgreSQL Parameters

PostgreSQL parameters are configured in the `command` section of `docker‑compose.yml`. The current settings are optimized for loading ~18 million rows:

```yaml
command: >
  postgres
  -c shared_buffers=256MB
  -c effective_cache_size=1GB
  -c maintenance_work_mem=256MB
  -c checkpoint_completion_target=0.9
  -c wal_buffers=16MB
  -c default_statistics_target=100
```

To change parameters (e.g., increase `shared_buffers` to 512 MB):

1. Edit `docker‑compose.yml` and update the `command` section.
2. Restart the container with the new configuration (data is preserved in the Docker volume):
   ```bash
   docker compose up -d --force-recreate
   ```

   If you also modified the `Dockerfile` (e.g., to install extensions), rebuild the image:
   ```bash
   docker compose down
   docker compose up --build -d
   ```

**Note**: Some parameters like `shared_preload_libraries` (needed for extensions like `pg_cron`) must be set at server start. Add them to the `command` section:
```yaml
command: >
  postgres
  -c shared_buffers=256MB
  -c shared_preload_libraries='pg_cron'
  # ... other parameters
```

Alternatively, use environment variables supported by the PostgreSQL Docker image (e.g., `POSTGRES_SHARED_PRELOAD_LIBRARIES=pg_cron`). See the [PostgreSQL Docker image documentation](https://hub.docker.com/_/postgres) for all available variables.

### Installing PostgreSQL Extensions

To install extensions like `pg_hint_plan` or `pg_cron`, you need to modify the `Dockerfile` and install the required packages. Ensure extensions are compatible with PostgreSQL 18.

#### Using APT packages (if available)

Many PostgreSQL extensions are available via the official PostgreSQL APT repository. Check available packages with:

```bash
docker compose exec db apt-cache search postgresql-18-
```

Example Dockerfile addition for `pg_hint_plan` (if package exists):

```dockerfile
# Install extension packages
RUN apt-get update && apt-get install -y \
    postgresql-client \
    postgresql-18-hint-plan \
    postgresql-18-cron \
    && rm -rf /var/lib/apt/lists/*
```

#### Installing from source

If packages are not available, compile extensions from source:

```dockerfile
# Install build dependencies
RUN apt-get update && apt-get install -y \
    postgresql-client \
    postgresql-server-dev-18 \
    build-essential \
    git \
    && rm -rf /var/lib/apt/lists/*

# Build and install pg_hint_plan
RUN git clone https://github.com/ossc-db/pg_hint_plan.git /tmp/pg_hint_plan \
    && cd /tmp/pg_hint_plan \
    && git checkout REL_18_STABLE \
    && make && make install \
    && rm -rf /tmp/pg_hint_plan

# Build and install pg_cron
RUN git clone https://github.com/citusdata/pg_cron.git /tmp/pg_cron \
    && cd /tmp/pg_cron \
    && git checkout v1.7 \
    && make && make install \
    && rm -rf /tmp/pg_cron
```

**Note**: Check the extension repositories for the appropriate branch/tag compatible with PostgreSQL 18.

#### Enabling extensions in the database

Create a SQL file to enable extensions after the database is initialized:

1. **Create `sql/99-extensions.sql`**:
   ```sql
   -- Enable extensions
   CREATE EXTENSION IF NOT EXISTS pg_hint_plan;
   CREATE EXTENSION IF NOT EXISTS pg_cron;
   ```

2. **Update Dockerfile** to copy this file:
   ```dockerfile
   COPY sql/99-extensions.sql /docker-entrypoint-initdb.d/99-extensions.sql
   ```

3. **Rebuild the image and restart**:
   ```bash
   docker compose down
   docker compose up --build -d
   ```

**If the database already exists** (data loaded), extensions can be enabled manually:
```bash
docker compose exec db psql -U postgres -d tpch -c "CREATE EXTENSION IF NOT EXISTS pg_hint_plan;"
docker compose exec db psql -U postgres -d tpch -c "CREATE EXTENSION IF NOT EXISTS pg_cron;"
```

**Note**: Extensions like `pg_cron` may require additional configuration in `postgresql.conf` (e.g., `shared_preload_libraries = 'pg_cron'`). Consult the extension documentation for specific setup instructions.

### Custom Configuration Files

For complex PostgreSQL configurations beyond command‑line arguments, you can provide a custom `postgresql.conf`.

#### Method 1: Mount as volume (may be overwritten by entrypoint script)

```yaml
volumes:
  - ./postgresql-custom.conf:/var/lib/postgresql/data/postgresql.conf:ro
  - postgres_data:/var/lib/postgresql
```

#### Method 2: Copy via Dockerfile (recommended for production)

1. **Create a custom configuration file** `postgresql-custom.conf`.
2. **Add to Dockerfile**:
   ```dockerfile
   COPY postgresql-custom.conf /tmp/postgresql-custom.conf
   RUN cat /tmp/postgresql-custom.conf >> /usr/share/postgresql/postgresql.conf.sample
   ```
3. **Rebuild and restart**:
   ```bash
   docker compose down
   docker compose up --build -d
   ```

**Note**: The PostgreSQL Docker image’s entrypoint script generates the final `postgresql.conf` from environment variables and command‑line flags. For production deployments, consider extending the official image with your own Dockerfile that sets up configuration appropriately.

## Cleaning Up

### Remove the container and its data volume
```bash
docker compose down -v
```

### Remove all Docker artifacts (containers, images, volumes, networks)
```bash
docker system prune --all --volumes
```

**Warning**: `docker system prune --all` will delete **all** unused Docker resources, not just those from this project. Use with caution.

### Remove only this project’s resources
```bash
# Stop and remove containers
docker compose down -v

# Remove the built image
docker image rm day1-db

# Remove the Docker volume (if not removed by down -v)
docker volume rm day1_postgres_data 2>/dev/null || true
```

## Troubleshooting

### “docker‑compose” vs “docker compose”
This project uses the modern `docker compose` (space) command, not the legacy `docker‑compose` (hyphen). If you see “command not found”, ensure you have Docker Compose V2 installed.

### Data loading takes a long time
Scale factor 3 generates ≈18 million rows and can take **10–20 minutes** on typical hardware. Monitor progress with:

```bash
docker compose logs -f db
```

### Port 5432 already in use
Stop any local PostgreSQL instance or change the port mapping in `docker‑compose.yml`:

```yaml
ports:
  - "5433:5432"   # Map host port 5433 to container port 5432
```

### Out of disk space
The database requires ≈6 GB for the loaded data. Increase Docker Desktop’s resource limits or free up space.

### Container fails to start
Check the logs for errors:

```bash
docker compose logs db
```

Common issues:
- **PostgreSQL 18 volume compatibility**: The `docker‑compose.yml` already uses the correct volume mount path (`/var/lib/postgresql`).
- **dbgen compilation**: Already handled by using a pre‑built image.

## References

- [TPC‑H Specification](http://www.tpc.org/tpch/)
- [PostgreSQL Docker Image](https://hub.docker.com/_/postgres)
- [Docker Compose CLI](https://docs.docker.com/compose/)
- [AGENTS.md](./AGENTS.md) – detailed development guidelines and commands

---

**Note**: This database is intended for performance testing and educational purposes. The data is synthetic and follows the TPC‑H benchmark specification.