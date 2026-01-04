# Agent Instructions for TPC-H database creation

## Overview
This project sets up a PostgreSQL database with TPC-H benchmark data (18 million records) using Docker. The goal is to create a reproducible environment for database performance testing and analysis without indexes or foreign keys.

## Prerequisites
- Docker and Docker Compose
- PostgreSQL client tools (optional)
- TPC-H dbgen tool (included in the Docker image)

## Project Structure
- `Dockerfile` - defines the PostgreSQL image with TPC-H data loaded
- `docker-compose.yml` - orchestrates database service
- `scripts/` - shell scripts for data generation and loading
- `sql/` - SQL schemas and queries
- `tests/` - validation tests

## Build Commands
```bash
# Docker image
docker build -t tpch-postgres .
docker compose build

# Database
docker compose up -d
docker compose down
docker compose down -v && docker compose up --build
```

## Lint Commands
```bash
# Shell scripts
find scripts -name "*.sh" -exec shellcheck {} \;

# SQL formatting
sqlfluff lint sql/
sqlfluff fix sql/

# Dockerfile
hadolint Dockerfile
```

## Test Commands
```bash
# Connectivity
docker compose exec db pg_isready -U postgres

# Data validation
docker compose exec db psql -U postgres -d tpch -c "SELECT COUNT(*) FROM lineitem;"
docker compose exec db psql -U postgres -d tpch -f tests/validate.sql

# Single test (if using pytest)
pytest tests/test_connection.py -v
pytest tests/test_connection.py::test_database_connection
```

## Code Style Guidelines
### General
- Write clear, maintainable, well‑documented code.
- Prefer simplicity over cleverness.
- Use consistent naming and formatting.

### Shell Scripts
- Shebang: `#!/usr/bin/env bash`
- Set `set -euo pipefail`
- Quote variables: `"${VAR}"`
- Use `[[ ... ]]` for conditionals
- Indent with 2 spaces
- Write functions with descriptive names and local variables
- Include a brief comment at the top of each script

### SQL
- Uppercase SQL keywords (`SELECT`, `FROM`, `WHERE`)
- Indent with 4 spaces
- Align columns in `SELECT` lists
- Use snake_case for table and column names
- Avoid `SELECT *`; explicitly list columns
- Include comments for complex queries

### Python (if used)
- Follow PEP 8
- Use type hints for function arguments and return values
- `snake_case` for variables/functions, `CamelCase` for classes
- Group imports: standard library, third‑party, local
- Use absolute imports for project modules

### Error Handling
- Shell scripts: check exit codes, provide informative error messages
- SQL: use `BEGIN ... EXCEPTION` blocks for procedural code (PL/pgSQL)
- Python: raise specific exceptions, catch at appropriate levels

### Naming Conventions
- Files: lowercase with hyphens (`generate-data.sh`)
- Database objects: snake_case (tables, columns, functions)
- Environment variables: UPPER_SNAKE_CASE (`PG_HOST`)
- Docker services: lowercase with hyphens (`tpch-db`)

### Formatting Tools
- Shell scripts: `shfmt` (optional)
- SQL: `sqlfluff` or `pg_format`
- Python: `black`, `isort`, `mypy`
- YAML: `yamllint`

## Docker & Container Guidelines
- Use official PostgreSQL image as base
- Minimize layer count by combining related RUN commands
- Label images with version and maintainer
- Use `.dockerignore` to exclude unnecessary files
- Set non‑root user for security where possible
- Access PostgreSQL server with `PGPASSWORD=postgres psql -U postgres -h 127.0.0.1 -d tpch`

## Data Generation Notes
- TPC-H dbgen scale factor determines data size (SF=1 ≈ 1GB, ~6M lineitem rows)
- For 18M lineitems, use scale factor 3 (set TPCH_SCALE_FACTOR=3)
- Data generation and loading may take several minutes to hours depending on hardware
- Generate data inside the container to avoid large local files
- Load data with `COPY` or `\copy` for best performance
- Disable indexes and foreign keys during load, then create afterward if needed
- Monitor progress with `docker compose logs -f db`

## Agent‑Specific Instructions
- When editing existing code, follow the existing style
- When adding new features, ensure consistency with project structure
- Run lint and test commands after making changes; fix any issues before committing
- If lint/test commands are missing, propose adding them to this document

## Cursor / Copilot Rules
No Cursor rules (`.cursor/rules/`, `.cursorrules`) or Copilot rules (`.github/copilot-instructions.md`) were found in the repository. If added later, include them here.

## Common Workflows
```bash
# Full setup (first time)
docker compose build
docker compose up -d
docker compose logs -f db

# Teardown and cleanup
docker compose down -v

# Running custom queries
docker compose exec db psql -U postgres -d tpch

# Exporting data
docker compose exec db pg_dump -U postgres -d tpch > tpch_dump.sql
```

## Troubleshooting
- If containers fail to start, check `docker compose logs`
- If out of disk space, increase Docker Desktop resources or clean up unused images
- If PostgreSQL connection fails, verify container is running and ports are exposed
- **dbgen compilation errors**: Modern C compilers may reject old K&R style function declarations
  - Solution 1: The Dockerfile includes compiler flags (`-std=gnu89`) to allow older C standards
  - Solution 2: If still failing, try a different dbgen repository by editing the Dockerfile
  - Solution 3: Manually patch the source code to add proper function prototypes
- **Data loading takes too long**: Scale factor 3 (~18M lineitems) can take hours to generate and load
  - Monitor progress with `docker compose logs -f db`
  - Reduce scale factor for testing (set `TPCH_SCALE_FACTOR=0.1` in docker-compose.yml)
- **Permission errors**: Ensure scripts are executable (`chmod +x scripts/*.sh tests/*.sh`)

## References
- TPC-H Specification: http://www.tpc.org/tpch/
- PostgreSQL Docker Image: https://hub.docker.com/_/postgres
- ShellCheck: https://www.shellcheck.net/
- sqlfluff: https://www.sqlfluff.com/
