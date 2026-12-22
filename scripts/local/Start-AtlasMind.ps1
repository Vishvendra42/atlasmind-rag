param([switch]$NoApiKeyPrompt, [switch]$NoBrowser, [switch]$SkipBuild, [switch]$SkipModelDownload)
. (Join-Path $PSScriptRoot 'Common.ps1')
Set-LocalApiKeys -NoPrompt:$NoApiKeyPrompt
$dashboardUrl = Get-LocalDashboardUrl
foreach ($directory in @('data/raw', 'data/processed', 'src/atlasmind/evaluation/results')) {
    New-Item -ItemType Directory -Path (Join-Path $script:ProjectRoot $directory) -Force | Out-Null
}
Initialize-LocalEngine
Invoke-LocalDocker compose config --quiet
if (-not $SkipBuild) { Invoke-LocalDocker compose build atlasmind postgres }
Invoke-LocalDocker compose up -d
if (-not $SkipModelDownload) {
    Write-Host 'Preparing the reranker model cache (about 1.1 GB on the first run)...'
    $downloadCode = "from huggingface_hub import snapshot_download; snapshot_download(repo_id='BAAI/bge-reranker-base', allow_patterns=['config.json','model.safetensors','tokenizer.json','tokenizer_config.json','special_tokens_map.json','sentencepiece.bpe.model']); print('Reranker model cache ready.')"
    Invoke-LocalDocker compose exec -T atlasmind python -c $downloadCode
}
Invoke-LocalDocker compose ps
Write-Host "AtlasMind is starting at $dashboardUrl"
Write-Host 'The first run downloads dependencies and initializes the enterprise database.'
Write-Host 'Uploaded documents, database contents, and model downloads are kept between normal stops.'
if (-not $NoBrowser) { Start-Process $dashboardUrl }
