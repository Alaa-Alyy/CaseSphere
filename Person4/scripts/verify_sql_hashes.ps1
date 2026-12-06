<#
.SYNOPSIS
Generate or verify SHA-256 manifest for Person4/sql/*.sql
#>
param(
    [ValidateSet("verify", "generate")]
    [string]$Mode = "verify"
)

$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$P4Dir = Split-Path -Parent $ScriptDir
$Manifest = Join-Path $P4Dir "evidence\sql_sha256_manifest.txt"

$SqlFiles = @(
    "sql/00_test_harness.sql",
    "sql/01_schema.sql",
    "sql/02_seed_reference.sql",
    "sql/03_positive_tests.sql",
    "sql/04_negative_tests.sql",
    "sql/05_access_control_tests.sql",
    "sql/06_validation_queries.sql",
    "sql/07_identity_security_tests.sql",
    "sql/08_final_security_regression_tests.sql"
)

if ($Mode -eq "generate") {
    $lines = @(
        "# CaseSphere Person 4 — SQL SHA-256 Integrity Manifest",
        "# Generated UTC: $((Get-Date).ToUniversalTime().ToString('yyyy-MM-dd HH:mm:ss UTC'))",
        "# Verify with: powershell -File scripts/verify_sql_hashes.ps1 -Mode verify"
    )
    foreach ($rel in $SqlFiles) {
        $hash = (Get-FileHash -Path (Join-Path $P4Dir $rel) -Algorithm SHA256).Hash.ToLower()
        $lines += "$hash  $rel"
    }
    $lines | Set-Content -Path $Manifest -Encoding UTF8
    Write-Host "Generated $Manifest"
} else {
    $ok = $true
    foreach ($line in (Get-Content $Manifest)) {
        if ($line -match '^\s*#' -or $line -match '^\s*$') { continue }
        $parts = $line -split '\s+', 2
        $expected = $parts[0].ToLower()
        $rel = $parts[1].Trim()
        $actual = (Get-FileHash -Path (Join-Path $P4Dir $rel) -Algorithm SHA256).Hash.ToLower()
        if ($actual -eq $expected) {
            Write-Host "${rel}: OK"
        } else {
            Write-Error "${rel}: FAILED (expected $expected, got $actual)"
            $ok = $false
        }
    }
    if (-not $ok) { exit 1 }
}
