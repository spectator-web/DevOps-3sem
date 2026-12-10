
$requests = 300
$success = 0
$failed = 0

Write-Host "Starting backend load test..." -ForegroundColor Cyan

$job = Start-Job -ScriptBlock {
    param($requests)

    for ($i = 1; $i -le $requests; $i++) {
        docker exec lifepilot-nginx wget -q -O /dev/null http://backend:8080/api/products
    }
} -ArgumentList $requests

while ($job.State -eq "Running") {
    $stats = docker stats --no-stream --format "{{.Name}} | CPU={{.CPUPerc}} | RAM={{.MemUsage}}"
    Write-Host "`n$(Get-Date -Format 'HH:mm:ss')" -ForegroundColor Yellow
    $stats | ForEach-Object { Write-Host $_ }
    Start-Sleep -Milliseconds 500
}

Wait-Job $job | Out-Null
Receive-Job $job | Out-Null
Remove-Job $job

Write-Host "`nLoad test completed." -ForegroundColor Green
