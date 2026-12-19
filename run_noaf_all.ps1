# run_noaf_all.ps1
# Thin Windows PowerShell wrapper around run_noaf_all.py. ASCII only.
$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$script = Join-Path (Join-Path $root "code") "run_noaf_all.py"
$python = Get-Command python -ErrorAction SilentlyContinue
if ($null -ne $python) {
    & $python.Source $script @args
    exit $LASTEXITCODE
}
$py = Get-Command py -ErrorAction SilentlyContinue
if ($null -ne $py) {
    & $py.Source -3 $script @args
    exit $LASTEXITCODE
}
Write-Error "Python 3 was not found on PATH. Install Python 3 and retry."
exit 1