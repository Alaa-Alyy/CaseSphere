<#
.SYNOPSIS
CaseSphere Person 4 — Ephemeral-Cluster Test Runner (V6.6).
Existing-cluster execution is DISABLED in V6.6 because 01_schema.sql and 05/07/08 modify cluster-level roles.
Delegates exclusively to the isolated WSL ephemeral-cluster orchestrator (scripts/run_p4_tests.sh --ephemeral-cluster).
#>
param(
    [string]$DbName = "casesphere_p4_ephemeral"
)

$ErrorActionPreference = "Stop"

if ($DbName -match '^(postgres|template0|template1)$' -or $DbName -match '(p5|integration|prod)') {
    Write-Error "REFUSED: Target DB '$DbName' is not an allowed ephemeral database name."
    exit 2
}

$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$P4Dir = Split-Path -Parent $ScriptDir
$WslPath = ($P4Dir -replace '\\', '/' -replace '^([A-Za-z]):', { '/mnt/' + $_.Groups[1].Value.ToLower() })

Write-Host "Delegating full suite to isolated WSL ephemeral-cluster orchestrator..."
& wsl -u postgres bash -c "bash '$WslPath/scripts/run_p4_tests.sh' --ephemeral-cluster '$DbName'"
exit $LASTEXITCODE
