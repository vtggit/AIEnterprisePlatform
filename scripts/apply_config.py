#!/usr/bin/env python3
import argparse
import os
import sqlite3
import yaml
from pathlib import Path

############################################
# ARGUMENTS
############################################

parser = argparse.ArgumentParser(description="Apply platform configuration")
parser.add_argument("--mode", choices=["baseline", "delta"], required=True)
parser.add_argument("--db", required=True, help="Path to SQLite DB")
args = parser.parse_args()

############################################
# DB CONNECTION
############################################

def get_connection(db_path):
    conn = sqlite3.connect(db_path)
    conn.row_factory = sqlite3.Row
    conn.execute("PRAGMA foreign_keys = ON;")
    return conn

############################################
# CONFIG DISCOVERY
############################################

REPO_ROOT = Path(__file__).resolve().parents[1]
DOMAINS_DIR = REPO_ROOT / "domains"

def discover_config_files(mode):
    files = []
    for domain in DOMAINS_DIR.iterdir():
        if not domain.is_dir():
            continue
        config_dir = domain / "config" / ("baseline" if mode == "baseline" else "deltas")
        if config_dir.exists():
            files.extend(sorted(config_dir.glob("*.yaml")))
    return files

############################################
# APPLY LOGIC (EXAMPLE: GENERIC KEY/VALUE)
############################################

def ensure_config_table(conn):
    conn.execute("""
        CREATE TABLE IF NOT EXISTS platform_config (
            domain TEXT NOT NULL,
            config_key TEXT NOT NULL,
            config_value TEXT NOT NULL,
            PRIMARY KEY (domain, config_key)
        );
    """)

def apply_config_file(conn, path):
    domain = path.parts[path.parts.index("domains") + 1]

    with open(path, "r") as f:
        data = yaml.safe_load(f) or {}

    if not isinstance(data, dict):
        raise ValueError(f"{path} must contain a YAML mapping")

    for key, value in data.items():
        conn.execute("""
            INSERT INTO platform_config (domain, config_key, config_value)
            VALUES (?, ?, ?)
            ON CONFLICT(domain, config_key)
            DO UPDATE SET config_value = excluded.config_value;
        """, (domain, key, str(value)))

############################################
# MAIN EXECUTION
############################################

def main():
    print(f"Applying {args.mode} configuration")
    print(f"Database: {args.db}")

    conn = get_connection(args.db)

    try:
        ensure_config_table(conn)

        files = discover_config_files(args.mode)
        print(f"Found {len(files)} config files")

        for path in files:
            print(f"Applying {path}")
            apply_config_file(conn, path)

        conn.commit()
        print("Configuration applied successfully")

    except Exception as e:
        conn.rollback()
        raise

    finally:
        conn.close()

if __name__ == "__main__":
    main()

