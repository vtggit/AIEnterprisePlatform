#!/usr/bin/env bash
set -euo pipefail

############################################
# AI ENTERPRISE PLATFORM — DEV BOOTSTRAP
############################################

PROJECT_NAME="AIEnterprisePlatform"

echo "======================================"
echo "$PROJECT_NAME — DEVELOPMENT BOOTSTRAP"
echo "======================================"

############################################
# OS CHECK
############################################

if [[ "$(uname)" != "Linux" ]]; then
  echo "ERROR: Linux is required"
  exit 1
fi

############################################
# SYSTEM PACKAGES
############################################

echo "Installing required system packages..."

if command -v apt >/dev/null 2>&1; then
  sudo apt update
  sudo apt install -y \
    python3 \
    python3-venv \
    python3-pip \
    sqlite3 \
    git \
    curl \
    make
else
  echo "ERROR: Unsupported package manager"
  exit 1
fi

############################################
# PYTHON VIRTUAL ENVIRONMENT
############################################

if [[ ! -d ".venv" ]]; then
  echo "Creating Python virtual environment"
  python3 -m venv .venv
fi

source .venv/bin/activate

pip install --upgrade pip
pip install -r requirements.txt

############################################
# CANONICAL DIRECTORY STRUCTURE
############################################

echo "Creating canonical repository structure..."

mkdir -p \
  domains/crm/{domain,config/{schema,baseline,deltas},db/{schema,migrations,baseline}} \
  domains/erp/{domain,config/{schema,baseline,deltas},db/{schema,migrations,baseline}} \
  app/{api,services,db} \
  scripts/lib \
  verify \
  infra \
  contracts \
  audit/releases

############################################
# CONTRACT FILES (AUTHORITATIVE)
############################################

if [[ ! -f contracts/ARCHITECTURE.contract.yaml ]]; then
cat <<'EOF' > contracts/ARCHITECTURE.contract.yaml
layers:
  domain:
    purpose: "Business meaning and invariants"
    forbidden:
      - database_access
      - filesystem_io
      - http_calls

  app:
    purpose: "Use-case orchestration"
    allowed:
      - database_access
      - call_domain

  config:
    purpose: "Business intent"
    forbidden:
      - executable_logic

  scripts:
    purpose: "Execution orchestration"
    forbidden:
      - business_logic
      - embedded_sql
EOF
fi

if [[ ! -f contracts/DATA_LIFECYCLE.contract.yaml ]]; then
cat <<'EOF' > contracts/DATA_LIFECYCLE.contract.yaml
database:
  dev_authority: sqlite
  prod_authority: postgresql
  migration_policy: portable_sql_only

data_classes:
  baseline_data:
    allowed_locations:
      - config/baseline
      - db/baseline
  migration_data:
    allowed_locations:
      - db/migrations
EOF
fi

############################################
# BASELINE SCHEMA (MINIMAL)
############################################

if [[ ! -f domains/crm/db/schema/current.sql ]]; then
cat <<'EOF' > domains/crm/db/schema/current.sql
-- CRM BASELINE SCHEMA

CREATE TABLE IF NOT EXISTS system_installation (
  installed_at TEXT NOT NULL,
  installed_by TEXT NOT NULL,
  environment TEXT NOT NULL,
  baseline_version TEXT NOT NULL
);
EOF
fi

############################################
# ENV TEMPLATE
############################################

if [[ ! -f .env.example ]]; then
cat <<'EOF' > .env.example
ERP_ENV=dev
ERP_DB_PATH=/opt/erp/shared/data/erp.db
EOF
fi

############################################
# GIT SAFETY
############################################

if [[ ! -f .gitignore ]]; then
cat <<'EOF' > .gitignore
.venv/
__pycache__/
*.log
.env
/opt/erp/
EOF
fi

############################################
# README (MINIMAL BUT CLEAR)
############################################

if [[ ! -f README.md ]]; then
cat <<'EOF' > README.md
# AIEnterprisePlatform

AIEnterprisePlatform is an AI-first business platform.

The platform begins with a CRM domain and is designed to grow
organically into full ERP capabilities.

## Core Principles
- Linux-native
- Install / upgrade separation
- Config-driven business rules
- SQLite-first, PostgreSQL-ready
- AI-authored code with enforced contracts

CRM and ERP are domains — not identities.
EOF
fi

############################################
# COMPLETION
############################################

echo "======================================"
echo "BOOTSTRAP COMPLETE"
echo
echo "Next steps:"
echo "  1) source .venv/bin/activate"
echo "  2) cp .env.example .env"
echo "  3) Review contracts in /contracts"
echo "  4) Commit the baseline"
echo "  5) Proceed to scripts/install.sh"
echo "======================================"

