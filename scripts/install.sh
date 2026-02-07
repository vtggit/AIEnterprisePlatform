#!/usr/bin/env bash
set -euo pipefail

############################################
# AI ENTERPRISE PLATFORM — INSTALL (SQLite)
############################################

# ---- Service account (role, not identity) ----
ERP_SERVICE_USER="${ERP_SERVICE_USER:-vtg}"
ERP_SERVICE_GROUP="${ERP_SERVICE_GROUP:-$ERP_SERVICE_USER}"

# ---- Paths ----
ERP_ROOT="/opt/erp"
RELEASES_DIR="$ERP_ROOT/releases"
SHARED_DIR="$ERP_ROOT/shared"
DATA_DIR="$SHARED_DIR/data"
LOG_DIR="$SHARED_DIR/logs"

DB_PATH="${ERP_DB_PATH:-$DATA_DIR/erp.db}"

# ---- Release metadata ----
TIMESTAMP="$(date +%Y%m%d_%H%M%S)"
INSTALL_VERSION="install_$TIMESTAMP"
RELEASE_DIR="$RELEASES_DIR/$INSTALL_VERSION"
CURRENT_LINK="$ERP_ROOT/current"

############################################
# Safety checks
############################################

echo "Installing AIEnterprisePlatform"
echo "Service user : $ERP_SERVICE_USER"
echo "Service group: $ERP_SERVICE_GROUP"
echo "DB path      : $DB_PATH"

# Ensure service account exists
if ! id "$ERP_SERVICE_USER" >/dev/null 2>&1; then
  echo "ERROR: Service user '$ERP_SERVICE_USER' does not exist"
  exit 1
fi

# Prevent reinstall
if [[ -L "$CURRENT_LINK" ]]; then
  echo "ERROR: System already installed at $(readlink "$CURRENT_LINK")"
  exit 1
fi

############################################
# Create system directories (authority)
############################################

echo "Creating system directories"

sudo mkdir -p \
  "$RELEASES_DIR" \
  "$DATA_DIR" \
  "$LOG_DIR"

sudo chown -R "$ERP_SERVICE_USER:$ERP_SERVICE_GROUP" "$ERP_ROOT"
sudo chmod -R 775 "$ERP_ROOT"

############################################
# Prepare release
############################################

echo "Creating release directory: $RELEASE_DIR"
mkdir -p "$RELEASE_DIR"

echo "Copying source into release"
rsync -a \
  --exclude='.git' \
  --exclude='.venv' \
  ./ "$RELEASE_DIR/"

############################################
# Create SQLite database
############################################

if [[ -f "$DB_PATH" ]]; then
  echo "ERROR: Database already exists at $DB_PATH"
  exit 1
fi

echo "Creating SQLite database"
sqlite3 "$DB_PATH" "PRAGMA foreign_keys = ON;"

############################################
# Apply baseline schema
############################################

echo "Applying baseline schema"
sqlite3 "$DB_PATH" < "$RELEASE_DIR/domains/crm/db/schema/current.sql"

############################################
# Apply baseline data (if present)
############################################

if [[ -f "$RELEASE_DIR/domains/crm/db/baseline/baseline.sql" ]]; then
  echo "Applying baseline data"
  sqlite3 "$DB_PATH" < "$RELEASE_DIR/domains/crm/db/baseline/baseline.sql"
fi

############################################
# Apply baseline configuration
############################################

echo "Applying baseline configuration"
python3 "$RELEASE_DIR/scripts/apply_config.py" \
  --mode baseline \
  --db "$DB_PATH"

############################################
# Activate release (atomic)
############################################

echo "Activating release"
ln -sfn "$RELEASE_DIR" "$CURRENT_LINK"

############################################
# Record installation
############################################

echo "Recording installation metadata"
sqlite3 "$DB_PATH" <<EOF
INSERT INTO system_installation (
  installed_at,
  installed_by,
  environment,
  baseline_version
) VALUES (
  datetime('now'),
  '$ERP_SERVICE_USER',
  '${ERP_ENV:-dev}',
  '$INSTALL_VERSION'
);
EOF

############################################
# Done
############################################

echo "======================================"
echo "INSTALL COMPLETE"
echo "Release: $INSTALL_VERSION"
echo "DB:      $DB_PATH"
echo "======================================"
