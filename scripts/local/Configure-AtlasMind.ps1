. (Join-Path $PSScriptRoot 'Common.ps1')
Set-LocalApiKeys -UpdateKeys
Write-Host 'Local API configuration saved in .env. Start AtlasMind to apply it.'
