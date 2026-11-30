param(
    [string]$ExpectedVersion = 'v2'
)

$ErrorActionPreference = 'Stop'

function Assert([bool]$Condition, [string]$Message) {
    if (-not $Condition) { Write-Error "FAIL: $Message"; exit 1 }
}

Write-Host 'Rolling back demo_api and demo_web to the previous service spec...'
docker service rollback demo_api
Assert ($LASTEXITCODE -eq 0) 'rollback of demo_api failed'
docker service rollback demo_web
Assert ($LASTEXITCODE -eq 0) 'rollback of demo_web failed'

$healthy = $false
for ($i = 0; $i -lt 30; $i++) {
    Start-Sleep -Seconds 2
    $apiRunning = @(docker service ps demo_api --format '{{.CurrentState}}' | Where-Object { $_ -like 'Running*' }).Count
    $webRunning = @(docker service ps demo_web --format '{{.CurrentState}}' | Where-Object { $_ -like 'Running*' }).Count
    if ($apiRunning -eq 3 -and $webRunning -eq 3) { $healthy = $true; break }
}
Assert $healthy 'services did not return to 3/3 after rollback'

$api = & curl.exe -fsS --max-time 5 http://localhost:8080/api/version
Assert ($LASTEXITCODE -eq 0) 'api/version request failed after rollback'
$health = & curl.exe -fsS --max-time 5 http://localhost:8080/api/health
Assert ($health -eq 'ok') "health after rollback returned '$health'"

$webRaw = & curl.exe -fsS --max-time 5 http://localhost:8080/assets/version.json
$web = [regex]::Match($webRaw, '"version"\s*:\s*"([^"]+)"').Groups[1].Value
Assert ($api -eq $ExpectedVersion) "expected api version $ExpectedVersion, got '$api'"
Assert ($web -eq $ExpectedVersion) "expected web version $ExpectedVersion, got '$web'"

Write-Host "PASS: rollback restored $ExpectedVersion with healthy API"
