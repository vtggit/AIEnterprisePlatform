-- CRM BASELINE SCHEMA

CREATE TABLE IF NOT EXISTS system_installation (
  installed_at TEXT NOT NULL,
  installed_by TEXT NOT NULL,
  environment TEXT NOT NULL,
  baseline_version TEXT NOT NULL
);
