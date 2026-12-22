. (Join-Path $PSScriptRoot 'Common.ps1')
Initialize-LocalEngine
Invoke-LocalDocker compose ps
