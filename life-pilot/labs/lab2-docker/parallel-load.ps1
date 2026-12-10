
$workers = 10
$requestsPerWorker = 100

$job = Start-Job -ScriptBlock {
    param($workers, $requestsPerWorker)

    docker exec lifepilot-nginx sh -c "for i in `$(seq 1 $workers); do (for j in `$(seq 1 $requestsPerWorker); do wget -q -O /dev/null http://backend:8080/api/products || echo FAIL; done) & done; wait"
} -ArgumentList $workers, $requestsPerWorker

while ($job.State -eq "Running") {
    Write-Host "`n$(Get-Date -Format 'HH:mm:ss')" -ForegroundColor Yellow
    docker stats --no-stream
    Start-Sleep -Milliseconds 500
}

Receive-Job $job
Remove-Job $job

Write-Host "Parallel test completed." -ForegroundColor Green
