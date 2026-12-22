. (Join-Path $PSScriptRoot 'Common.ps1')
Initialize-LocalEngine
Invoke-LocalDocker compose stop
Write-Host 'AtlasMind stopped. Saved data has been kept.'
