#!/usr/bin/env bash
# Generate or verify SHA-256 manifest for Person4/sql/*.sql
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
P4_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"
MANIFEST="$P4_DIR/evidence/sql_sha256_manifest.txt"
MODE="${1:-verify}"

cd "$P4_DIR"

if [ "$MODE" = "generate" ]; then
  {
    echo "# CaseSphere Person 4 — SQL SHA-256 Integrity Manifest"
    echo "# Generated UTC: $(date -u '+%Y-%m-%d %H:%M:%S UTC')"
    echo "# Verify with: bash scripts/verify_sql_hashes.sh verify"
    LC_ALL=C sha256sum sql/00_test_harness.sql sql/01_schema.sql sql/02_seed_reference.sql sql/03_positive_tests.sql sql/04_negative_tests.sql sql/05_access_control_tests.sql sql/06_validation_queries.sql sql/07_identity_security_tests.sql sql/08_final_security_regression_tests.sql
  } > "$MANIFEST"
  echo "Generated $MANIFEST"
else
  grep -v '^#' "$MANIFEST" | sha256sum -c -
fi
