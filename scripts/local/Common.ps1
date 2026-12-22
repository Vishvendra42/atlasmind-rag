Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$script:ProjectRoot = (Resolve-Path (Join-Path $PSScriptRoot '../..')).Path
$script:DistroName = 'AtlasMind'

function Get-LocalDistributions {
    $result = & wsl.exe --list --quiet 2>$null
    if ($LASTEXITCODE -ne 0) { throw 'WSL2 is not ready. Install WSL2 and restart Windows first.' }
    @($result | ForEach-Object { ($_ -replace "`0", '').Trim() } | Where-Object { $_ })
}

function Get-WslPath([string]$Path) {
    $result = & wsl.exe -d $script:DistroName -u root --exec wslpath -a $Path
    if ($LASTEXITCODE -ne 0) { throw "Could not translate project path for WSL: $Path" }
    ($result -join '').Trim()
}

function Get-LocalDashboardUrl {
    $port = 8510
    $envPath = Join-Path $script:ProjectRoot '.env'
    if (Test-Path -LiteralPath $envPath) {
        $portSetting = [regex]::Match([IO.File]::ReadAllText($envPath), '(?m)^ATLASMIND_PORT=(\d+)\s*$')
        if ($portSetting.Success) { $port = [int]$portSetting.Groups[1].Value }
    }
    if ($port -lt 1024 -or $port -gt 65535) { throw 'ATLASMIND_PORT must be between 1024 and 65535.' }
    "http://localhost:$port"
}

function Initialize-LocalEngine {
    $desktopDocker = Get-Command docker -ErrorAction SilentlyContinue
    if ($desktopDocker) {
        & $desktopDocker.Source info *> $null
        if ($LASTEXITCODE -eq 0) { $script:UseDesktopDocker = $true; return }
    }
    if ((Get-LocalDistributions) -notcontains $script:DistroName) {
        & (Join-Path $PSScriptRoot 'Install-LocalDocker.ps1')
    }
    $script:UseDesktopDocker = $false
    $script:LinuxProjectRoot = Get-WslPath $script:ProjectRoot
    $startup = Get-WslPath (Join-Path $PSScriptRoot 'ensure-docker.sh')
    & wsl.exe -d $script:DistroName -u root --exec sh $startup
    if ($LASTEXITCODE -ne 0) { throw 'The local Docker engine could not start.' }
}

function Invoke-LocalDocker {
    $DockerArguments = @($args | ForEach-Object { [string]$_ })
    if ($script:UseDesktopDocker) {
        Push-Location $script:ProjectRoot
        try { & docker @DockerArguments; $dockerExitCode = $LASTEXITCODE }
        finally { Pop-Location }
    } else {
        & wsl.exe -d $script:DistroName -u root --cd $script:LinuxProjectRoot --exec docker @DockerArguments
        $dockerExitCode = $LASTEXITCODE
    }
    if ($dockerExitCode -ne 0) { throw "Docker command failed (exit $dockerExitCode)." }
}

function Set-LocalApiKeys {
    param([switch]$NoPrompt, [switch]$UpdateKeys)
    $envPath = Join-Path $script:ProjectRoot '.env'
    if (-not (Test-Path -LiteralPath $envPath)) {
        Copy-Item -LiteralPath (Join-Path $script:ProjectRoot '.env.example') -Destination $envPath
    }
    $envText = [IO.File]::ReadAllText($envPath)
    foreach ($keyName in @('GEMINI_API_KEY', 'TAVILY_API_KEY')) {
        $match = [regex]::Match($envText, "(?m)^$keyName=(.*)$")
        $hasKey = $match.Success -and $match.Groups[1].Value.Trim() -and $match.Groups[1].Value -notmatch '^YOUR_|^your_'
        if ($hasKey -and -not $UpdateKeys) { continue }
        if ($NoPrompt) { Write-Warning "$keyName is not configured locally. AI features will need this key."; continue }
        $secureValue = Read-Host "Paste $keyName (input is hidden; Enter skips it)" -AsSecureString
        $buffer = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secureValue)
        try { $plainValue = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($buffer) }
        finally { [Runtime.InteropServices.Marshal]::ZeroFreeBSTR($buffer) }
        if (-not $plainValue) { continue }
        if ($plainValue -match '\s|^https?://|^\*+$') {
            throw 'Paste the actual API key, not a URL, masked asterisks, or a value containing spaces.'
        }
        $newLine = "$keyName=$plainValue"
        if ($match.Success) {
            $envText = $envText.Remove($match.Index, $match.Length).Insert($match.Index, $newLine)
        } else { $envText += "`n$newLine`n" }
        [IO.File]::WriteAllText($envPath, $envText, (New-Object Text.UTF8Encoding($false)))
        $plainValue = $null
    }
}
