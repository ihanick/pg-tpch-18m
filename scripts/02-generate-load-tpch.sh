#!/usr/bin/env bash
set -euo pipefail

# generate-load-tpch.sh
# Generates TPC-H data using dbgen and loads it into PostgreSQL.
# Run inside the Docker container during initialization.

# Default scale factor (can be overridden by environment variable)
SCALE_FACTOR=${TPCH_SCALE_FACTOR:-3}
DATABASE=${TPCH_DATABASE:-tpch}
USER=${TPCH_USER:-postgres}

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
NC='\033[0m' # No Color

log_info() {
    echo -e "${GREEN}[INFO]${NC} $(date '+%Y-%m-%d %H:%M:%S') $*" >&2
}

log_warn() {
    echo -e "${YELLOW}[WARN]${NC} $(date '+%Y-%m-%d %H:%M:%S') $*" >&2
}

log_error() {
    echo -e "${RED}[ERROR]${NC} $(date '+%Y-%m-%d %H:%M:%S') $*" >&2
}

# Function to check if PostgreSQL is ready
wait_for_postgres() {
    local max_attempts=30
    local attempt=1
    
    log_info "Waiting for PostgreSQL to be ready..."
    
    while [ $attempt -le $max_attempts ]; do
        if pg_isready -U "$USER" -d "$DATABASE" >/dev/null 2>&1; then
            log_info "PostgreSQL is ready!"
            return 0
        fi
        
        log_info "Attempt $attempt/$max_attempts: PostgreSQL not ready yet, waiting 2 seconds..."
        sleep 2
        attempt=$((attempt + 1))
    done
    
    log_error "PostgreSQL failed to become ready after $max_attempts attempts"
    return 1
}

# Function to generate TPC-H data
generate_tpch_data() {
    local workdir="/tmp/tpch-data"
    
    log_info "Generating TPC-H data with scale factor $SCALE_FACTOR..."
    
    # Create working directory
    mkdir -p "$workdir"
    cd "$workdir"
    
    # Copy distribution file needed by dbgen
    cp /usr/local/bin/dists.dss .
    
    # Generate data files using dbgen
    # -s sets the scale factor
    # -f forces overwrite of existing files
    log_info "Running dbgen to create tables..."
    dbgen -s "$SCALE_FACTOR" -f
    
    # The generated files are:
    # customer.tbl, lineitem.tbl, nation.tbl, orders.tbl
    # part.tbl, partsupp.tbl, region.tbl, supplier.tbl
    
    log_info "Data generation completed in $workdir"
    echo "$workdir"
}

# Function to load data into PostgreSQL
load_tpch_data() {
    local data_dir="$1"
    
    log_info "Loading TPC-H data into PostgreSQL database '$DATABASE'..."
    
    cd "$data_dir"
    
    # Disable indexes and foreign keys for faster loading
    log_info "Disabling indexes and foreign keys..."
    psql -U "$USER" -d "$DATABASE" -c "SET session_replication_role = replica;" 2>/dev/null || true
    
    # Load each table using COPY
    # Order matters due to foreign key constraints (load dimension tables first)
    local tables=("nation" "region" "part" "supplier" "partsupp" "customer" "orders" "lineitem")
    
    for table in "${tables[@]}"; do
        local tbl_file="$table.tbl"
        if [ -f "$tbl_file" ]; then
            log_info "Loading table $table from $tbl_file..."
            
            # Use COPY with delimiter '|' (default for dbgen)
            # Replace the trailing '|' that dbgen adds with empty string
            sed 's/|$//' "$tbl_file" | \
                psql -U "$USER" -d "$DATABASE" -c "COPY $table FROM STDIN WITH DELIMITER '|' NULL '';" 2>&1 | \
                while read -r line; do
                    if [[ "$line" =~ "ERROR" ]]; then
                        log_error "Failed to load $table: $line"
                        return 1
                    fi
                done
                
            local row_count=$(wc -l < "$tbl_file")
            log_info "Loaded $row_count rows into $table"
        else
            log_error "Data file $tbl_file not found!"
            return 1
        fi
    done
    
    # Re-enable indexes and foreign keys
    log_info "Re-enabling indexes and foreign keys..."
    psql -U "$USER" -d "$DATABASE" -c "SET session_replication_role = DEFAULT;" 2>/dev/null || true
    
    log_info "Data loading completed successfully!"
}

# Main execution
main() {
    log_info "Starting TPC-H data generation and loading"
    log_info "Scale factor: $SCALE_FACTOR"
    log_info "Database: $DATABASE"
    log_info "User: $USER"
    
    # Wait for PostgreSQL to be ready
    wait_for_postgres || exit 1
    
    # Generate data
    data_dir=$(generate_tpch_data)
    
    # Load data
    load_tpch_data "$data_dir"
    
    # Cleanup temporary data
    log_info "Cleaning up temporary data..."
    rm -rf "$data_dir"
    
    log_info "TPC-H database setup completed successfully!"
}

# Run main function
main "$@"