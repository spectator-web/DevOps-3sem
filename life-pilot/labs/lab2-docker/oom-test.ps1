
$container = "lifepilot-oom-test"
$image = "alpine:3.21"

Write-Host "=== OOM TEST ===" -ForegroundColor Cyan

docker rm -f $container 2>$null | Out-Null

docker run -d `
    --name $container `
    --memory=32m `
    --memory-swap=32m `
    $image `
    sh -c "sleep 3600"

if ($LASTEXITCODE -ne 0) {
    throw "Container creation failed"
}

Write-Host "Container started with 32 MiB RAM limit" -ForegroundColor Green

# Запускаем выделение и заполнение памяти
$job = Start-Job -ScriptBlock {
    param($container)

    docker exec $container sh -c "dd if=/dev/zero of=/dev/shm/memory-test bs=1048576 count=128"
} -ArgumentList $container

# Мониторинг
while ($job.State -eq "Running") {
    Write-Host "`n$(Get-Date -Format 'HH:mm:ss')" -ForegroundColor Yellow

    docker stats --no-stream $container

    $status = docker inspect -f '{{.State.Status}}' $container 2>$null

    if ($status -ne "running") {
        break
    }

    Start-Sleep -Milliseconds 300
}

Wait-Job $job | Out-Null

Write-Host "`n=== RESULT ===" -ForegroundColor Cyan

docker inspect -f 'Status={{.State.Status}} | OOMKilled={{.State.OOMKilled}} | ExitCode={{.State.ExitCode}}' $container

Receive-Job $job
Remove-Job $job

Write-Host "`nTest completed." -ForegroundColor Green
