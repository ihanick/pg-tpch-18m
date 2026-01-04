#!/usr/bin/env bash
set -euo pipefail

# validate.sh
# Basic validation tests for TPC-H database

DATABASE=${TPCH_DATABASE:-tpch}
USER=${TPCH_USER:-postgres}
SCALE_FACTOR=${TPCH_SCALE_FACTOR:-3}

# Expected row counts for scale factor 1 (approx)
# Scale factor 1: lineitem ~6M rows
# Multiply by scale factor for expected counts
EXPECTED_LINEITEM=$((SCALE_FACTOR * 6000000))
EXPECTED_ORDERS=$((SCALE_FACTOR * 1500000))
EXPECTED_CUSTOMER=$((SCALE_FACTOR * 150000))
EXPECTED_PART=$((SCALE_FACTOR * 200000))
EXPECTED_PARTSUPP=$((SCALE_FACTOR * 800000))
EXPECTED_SUPPLIER=$((SCALE_FACTOR * 10000))
EXPECTED_NATION=25
EXPECTED_REGION=5

log_info() {
    echo "[INFO] $(date '+%Y-%m-%d %H:%M:%S') $*"
}

log_error() {
    echo "[ERROR] $(date '+%Y-%m-%d %H:%M:%S') $*" >&2
}

check_table_exists() {
    local table="$1"
    if psql -U "$USER" -d "$DATABASE" -t -c "SELECT 1 FROM information_schema.tables WHERE table_name = '$table'" | grep -q 1; then
        log_info "Table $table exists"
        return 0
    else
        log_error "Table $table does not exist"
        return 1
    fi
}

check_row_count() {
    local table="$1"
    local expected="$2"
    local tolerance="$3"
    
    local count
    count=$(psql -U "$USER" -d "$DATABASE" -t -c "SELECT COUNT(*) FROM $table" | tr -d ' ' | tr -d '\n')
    
    if [ -z "$count" ] || [ "$count" = "" ]; then
        log_error "Failed to get row count for $table"
        return 1
    fi
    
    local diff=$((expected - count))
    local abs_diff=${diff#-}
    local percent_diff=$((abs_diff * 100 / expected))
    
    if [ "$percent_diff" -le "$tolerance" ]; then
        log_info "Table $table: $count rows (expected: $expected, diff: $percent_diff% within tolerance $tolerance%)"
        return 0
    else
        log_error "Table $table: $count rows (expected: $expected, diff: $percent_diff% exceeds tolerance $tolerance%)"
        return 1
    fi
}

# Main validation
main() {
    log_info "Starting TPC-H database validation"
    log_info "Scale factor: $SCALE_FACTOR"
    log_info "Database: $DATABASE"
    
    # Check if PostgreSQL is reachable
    if ! pg_isready -U "$USER" -d "$DATABASE"; then
        log_error "PostgreSQL is not ready"
        exit 1
    fi
    
    # Check all tables exist
    local tables=("region" "nation" "supplier" "part" "partsupp" "customer" "orders" "lineitem")
    local all_tables_exist=true
    
    for table in "${tables[@]}"; do
        if ! check_table_exists "$table"; then
            all_tables_exist=false
        fi
    done
    
    if [ "$all_tables_exist" = false ]; then
        log_error "Some tables are missing"
        exit 1
    fi
    
    log_info "All tables exist, checking row counts..."
    
    # Check row counts with tolerance (TPC-H data generation can vary slightly)
    local all_counts_ok=true
    
    # Small tables exact counts
    check_row_count "region" "$EXPECTED_REGION" 0 || all_counts_ok=false
    check_row_count "nation" "$EXPECTED_NATION" 0 || all_counts_ok=false
    
    # Larger tables with 5% tolerance
    check_row_count "supplier" "$EXPECTED_SUPPLIER" 5 || all_counts_ok=false
    check_row_count "part" "$EXPECTED_PART" 5 || all_counts_ok=false
    check_row_count "partsupp" "$EXPECTED_PARTSUPP" 5 || all_counts_ok=false
    check_row_count "customer" "$EXPECTED_CUSTOMER" 5 || all_counts_ok=false
    check_row_count "orders" "$EXPECTED_ORDERS" 5 || all_counts_ok=false
    check_row_count "lineitem" "$EXPECTED_LINEITEM" 5 || all_counts_ok=false
    
    if [ "$all_counts_ok" = true ]; then
        log_info "All validation checks passed!"
        exit 0
    else
        log_error "Some validation checks failed"
        exit 1
    fi
}

main "$@"