# TPC-H PostgreSQL Database
# Builds a PostgreSQL 18 database with TPC-H benchmark data (scale factor 1 = ~1GB, ~6M lineitems)
# For 18M lineitems, we need scale factor ~3 (scale factor 1 has ~6M lineitems)

# Stage 1: Get dbgen from pre-built image
FROM tabbbb/tpch-dbgen AS dbgen-source

# Stage 2: PostgreSQL with loaded data
FROM postgres:18

# Install runtime dependencies
RUN apt-get update && apt-get install -y \
    postgresql-client \
    && rm -rf /var/lib/apt/lists/*

# Copy dbgen and distribution file from pre-built image
COPY --from=dbgen-source /src/tpch-dbgen/dbgen /usr/local/bin/dbgen
COPY --from=dbgen-source /src/tpch-dbgen/dists.dss /usr/local/bin/dists.dss

# Verify dbgen works
RUN dbgen -h 2>&1 | head -5

# Create directory for data and scripts
WORKDIR /docker-entrypoint-initdb.d
COPY scripts/*.sh /docker-entrypoint-initdb.d/
COPY sql/01-schema.sql /docker-entrypoint-initdb.d/01-schema.sql

# Set environment variables for data generation
ENV TPCH_SCALE_FACTOR=3
ENV TPCH_DATABASE=tpch
ENV TPCH_USER=postgres

# Make scripts executable
RUN chmod +x /docker-entrypoint-initdb.d/*.sh 2>/dev/null || true

# Health check to verify PostgreSQL is ready
HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
    CMD pg_isready -U postgres -d tpch || exit 1