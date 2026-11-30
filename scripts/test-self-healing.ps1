$ErrorActionPreference = 'Stop'

function Assert([bool]$Condition, [string]$Message) {
    if (-not $Condition) { Write-Error "FAIL: $Message"; exit 1 }
}

$before = @(docker ps -q --filter label=com.docker.swarm.service.name=demo_api)
Assert ($before.Count -eq 3) "expected 3 running api tasks before kill, got $($before.Count)"

$target = $before | Select-Object -First 1
Write-Host "Killing api task $target"
docker kill $target | Out-Null
Assert ($LASTEXITCODE -eq 0) 'docker kill failed'

$converged = $false
for ($i = 0; $i -lt 20; $i++) {
    Start-Sleep -Seconds 1
    $states = @(docker service ps demo_api --format '{{.CurrentState}}')
    $running = @($states | Where-Object { $_ -like 'Running*' }).Count
    $ids = @(docker ps -q --filter label=com.docker.swarm.service.name=demo_api)
    $newTask = @($ids | Where-Object { $before -notcontains $_ }).Count
    Write-Host "t=$($i + 1)s running=$running newTasks=$newTask"
    if ($running -eq 3 -and $newTask -ge 1) { $converged = $true; break }
}
Assert $converged 'api did not self-heal back to 3/3 within 20s'

$health = & curl.exe -fsS http://localhost:8080/api/health
Assert ($health -eq 'ok') "health check after heal returned '$health'"
Write-Host 'PASS: Swarm replaced the killed task and kept 3/3 running'
