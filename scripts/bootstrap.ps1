$ErrorActionPreference = 'Stop'
Set-Location (Split-Path -Parent $PSScriptRoot)

function Assert([bool]$Condition, [string]$Message) {
    if (-not $Condition) { Write-Error "FAIL: $Message"; exit 1 }
}

$swarm = docker info --format '{{.Swarm.LocalNodeState}}'
if ($swarm -ne 'active') {
    Write-Host 'Initializing Swarm...'
    docker swarm init | Out-Null
}

if (-not (docker network ls --format '{{.Name}}' | Where-Object { $_ -eq 'app-net' })) {
    Write-Host 'Creating app-net overlay network...'
    docker network create -d overlay --attachable app-net | Out-Null
}

Write-Host 'Starting infra (jenkins, dind, registry, postgres)...'
docker compose -f infra/docker-compose.yml up -d --build
Assert ($LASTEXITCODE -eq 0) 'infra compose failed'

Write-Host 'Deploying demo stack...'
docker stack deploy -c swarm-stack.yml demo
Assert ($LASTEXITCODE -eq 0) 'stack deploy failed'

$ready = $false
for ($i = 0; $i -lt 60; $i++) {
    $running = @(docker service ps demo_api --format '{{.CurrentState}}' 2>$null | Where-Object { $_ -like 'Running*' }).Count
    $webRunning = @(docker service ps demo_web --format '{{.CurrentState}}' 2>$null | Where-Object { $_ -like 'Running*' }).Count
    if ($running -eq 3 -and $webRunning -eq 3) { $ready = $true; break }
    Start-Sleep -Seconds 2
}
Assert $ready 'services did not converge to 3/3 within 120s'

$version = & curl.exe -sS http://localhost:8080/api/version
$health = & curl.exe -sS http://localhost:8080/api/health
$web = & curl.exe -sS http://localhost:8080/assets/version.json
Assert ($version -eq 'v1') "expected API version v1, got '$version'"
Assert ($health -eq 'ok') "expected health ok, got '$health'"
Assert ($web -match '"version"\s*:\s*"v1"') "expected web version v1, got '$web'"

Write-Host 'PASS: bootstrap complete, stack healthy at v1'
