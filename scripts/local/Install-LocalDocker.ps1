param([string]$RuntimeDirectory = 'D:\AtlasMindRuntime')
. (Join-Path $PSScriptRoot 'Common.ps1')
$runtimePath = [IO.Path]::GetFullPath($RuntimeDirectory)
if ((Get-LocalDistributions) -notcontains $script:DistroName) {
    $runtimeDrive = Get-PSDrive ([IO.Path]::GetPathRoot($runtimePath).Substring(0,1))
    if ($runtimeDrive.Free -lt 15GB) { throw "At least 15 GB free is required on $($runtimeDrive.Name):. Choose another RuntimeDirectory." }
    New-Item -ItemType Directory -Path $runtimePath -Force | Out-Null
    $archive = Join-Path $runtimePath 'alpine-minirootfs-3.25.1-x86_64.tar.gz'
    $expectedHash = 'b1382140c8e6c1b83d2aa7a1e2f1ea96d049110e9e75f79ea64af63ec0fa5a53'
    Write-Host 'Downloading the official Alpine Linux root filesystem to the runtime drive...'
    Invoke-WebRequest -Uri 'https://dl-cdn.alpinelinux.org/alpine/v3.25/releases/x86_64/alpine-minirootfs-3.25.1-x86_64.tar.gz' -OutFile $archive -UseBasicParsing
    if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash.ToLowerInvariant() -ne $expectedHash) {
        throw 'The root filesystem checksum did not match. Installation stopped.'
    }
    $distroDirectory = Join-Path $runtimePath 'wsl'
    New-Item -ItemType Directory -Path $distroDirectory -Force | Out-Null
    & wsl.exe --import $script:DistroName $distroDirectory $archive --version 2
    if ($LASTEXITCODE -ne 0) { throw 'WSL could not create the AtlasMind environment.' }
}
$engineInstaller = Get-WslPath (Join-Path $PSScriptRoot 'install-engine.sh')
& wsl.exe -d $script:DistroName -u root --exec sh $engineInstaller
if ($LASTEXITCODE -ne 0) { throw 'Docker package installation failed. Check the WSL network connection.' }
Write-Host "Docker installed. Runtime data is stored at $runtimePath."
