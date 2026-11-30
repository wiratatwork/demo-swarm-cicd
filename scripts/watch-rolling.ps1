param(
    [int]$Seconds = 180
)

$ErrorActionPreference = 'Stop'

$v1 = 0
$v2 = 0
$errors = 0
$samples = 0
$deadline = (Get-Date).AddSeconds($Seconds)

Write-Host "Watching http://localhost:8080 for $Seconds seconds (curl every 0.5s)..."
Write-Host 'Start this script BEFORE committing a new VERSION so both versions are observed.'

while ((Get-Date) -lt $deadline) {
    try {
        $api = & curl.exe -fsS --max-time 2 http://localhost:8080/api/version 2>$null
        if ($LASTEXITCODE -ne 0) { throw 'api request failed' }
        $webRaw = & curl.exe -fsS --max-time 2 http://localhost:8080/assets/version.json 2>$null
        if ($LASTEXITCODE -ne 0) { throw 'web request failed' }
        $health = & curl.exe -fsS --max-time 2 http://localhost:8080/api/health 2>$null
        if ($LASTEXITCODE -ne 0) { throw 'health request failed' }
        $web = [regex]::Match($webRaw, '"version"\s*:\s*"([^"]+)"').Groups[1].Value

        $samples++
        if ($health -ne 'ok') { $errors++ }
        if ($api -ne $web) { $errors++ }
        if ($api -eq 'v1') { $v1++ }
        elseif ($api -eq 'v2') { $v2++ }
        else { $errors++ }

        Write-Host ("sample={0} api={1} web={2} health={3}" -f $samples, $api, $web, $health)
    } catch {
        $errors++
        Write-Host "sample=$samples ERROR: $($_.Exception.Message)"
    }
    Start-Sleep -Milliseconds 500
}

Write-Host "RESULT samples=$samples v1=$v1 v2=$v2 errors=$errors"
if ($samples -eq 0) { Write-Error 'FAIL: no samples collected'; exit 1 }
if ($errors -ne 0) { Write-Error "FAIL: $errors failed requests"; exit 1 }
if ($v1 -eq 0 -or $v2 -eq 0) { Write-Error 'FAIL: did not observe a v1 -> v2 transition'; exit 1 }
Write-Host 'PASS: rolling update had zero failed requests'
