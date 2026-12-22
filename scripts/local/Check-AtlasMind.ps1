. (Join-Path $PSScriptRoot 'Common.ps1')
Initialize-LocalEngine
Invoke-LocalDocker compose ps
Invoke-LocalDocker compose exec -T atlasmind python scripts/local/verify_services.py
$dashboardUrl = Get-LocalDashboardUrl
$response = Invoke-WebRequest -Uri "$dashboardUrl/_stcore/health" -UseBasicParsing -TimeoutSec 15
if ($response.StatusCode -ne 200) { throw 'The local dashboard did not pass its health check.' }
Write-Host "Dashboard health: OK ($dashboardUrl)"
