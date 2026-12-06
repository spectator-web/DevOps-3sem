
# Запускать из корня репозитория:
# .\life-pilot\labs\lab1-nginx\check.ps1

$ErrorActionPreference = "Continue"

$HTTP  = "http://lifepilot.local:8080"
$HTTPS = "https://lifepilot.local"
$ADMIN = "https://admin.lifepilot.local"

$passed = 0
$failed = 0

function Test-Result {
    param(
        [string]$Name,
        [bool]$Success,
        [string]$Details = ""
    )

    if ($Success) {
        Write-Host "[PASS] $Name $Details" -ForegroundColor Green
        $script:passed++
    }
    else {
        Write-Host "[FAIL] $Name $Details" -ForegroundColor Red
        $script:failed++
    }
}

function Get-HttpCode {
    param([string]$Url)

    $result = & curl.exe -k -sS -o NUL -w "%{http_code}" $Url
    return "$result".Trim()
}

Write-Host "`n===== LIFEPILOT NGINX CHECKS =====" -ForegroundColor Cyan

# 1. HTTP -> HTTPS redirect
$redirect = & curl.exe -sS -o NUL -w "%{http_code} %{redirect_url}" "$HTTP"
$redirectParts = "$redirect".Trim() -split " ", 2

Test-Result "HTTP redirects to HTTPS" `
    ($redirectParts.Count -eq 2 -and $redirectParts[0] -eq "301" -and $redirectParts[1] -like "https://*") `
    "$redirect"

# 2. Frontend served by Nginx
$code = Get-HttpCode $HTTPS
Test-Result "Frontend is available" ($code -eq "200") "HTTP $code"

# 3. API proxy
$code = Get-HttpCode "$HTTPS/api/products"
Test-Result "API proxy returns 200" ($code -eq "200") "HTTP $code"

# 4. Load balancing: both backend IDs must appear
$instances = @()

for ($i = 0; $i -lt 20; $i++) {
    $headers = & curl.exe -k -sS -D - -o NUL "$HTTPS/api/products"
    $match = $headers | Select-String -Pattern "^X-Server-Instance:\s*(.+)" |
        Select-Object -First 1

    if ($match) {
        $instances += $match.Matches[0].Groups[1].Value.Trim()
    }
}

$uniqueInstances = @($instances | Sort-Object -Unique)
$bothInstances = ($uniqueInstances -contains "server-1") -and
                 ($uniqueInstances -contains "server-2")

Test-Result "Load balancing uses both instances" $bothInstances `
    "Found: $($uniqueInstances -join ', ')"

# 5. Alias /docs
$code = Get-HttpCode "$HTTPS/docs/"
Test-Result "Alias /docs works" ($code -eq "200") "HTTP $code"

# 6. Virtual hosts / Basic Auth
$mainCode = Get-HttpCode $HTTPS
$adminCode = Get-HttpCode $ADMIN

Test-Result "Main virtual host is available" ($mainCode -eq "200") "HTTP $mainCode"
Test-Result "Admin virtual host requires authentication" ($adminCode -eq "401") "HTTP $adminCode"

# 7. Unknown Host must not return the main website
$unknownCode = & curl.exe -k -sS --resolve "unknown.local:443:127.0.0.1" `
    -o NUL -w "%{http_code}" "https://unknown.local/"

$unknownCode = "$unknownCode".Trim()
Test-Result "Unknown Host is rejected" `
    ($unknownCode -eq "000" -or $unknownCode -eq "444" -or $unknownCode -eq "404") `
    "HTTP $unknownCode"

# 8. Custom 404
$code = Get-HttpCode "$HTTPS/this-page-does-not-exist"
Test-Result "Unknown page returns 404" ($code -eq "404") "HTTP $code"

# 9. Rate limiting
Write-Host "`nTesting rate limit..." -ForegroundColor Yellow
Start-Sleep -Seconds 3

$rateLimited = 0

for ($i = 0; $i -lt 30; $i++) {
    $code = Get-HttpCode "$HTTPS/api/products"

    if ($code -eq "429") {
        $rateLimited++
    }
}

Test-Result "Rate limiting returns HTTP 429" ($rateLimited -gt 0) `
    "429 responses: $rateLimited / 30"

# 10. Failover — stop backend 5002 manually
Write-Host "`n===== FAILOVER TEST =====" -ForegroundColor Cyan
Write-Host "Stop backend on port 5002 (press Ctrl+C)." -ForegroundColor Yellow
Read-Host "Press Enter after stopping backend"

$failoverOk = $true

for ($i = 0; $i -lt 10; $i++) {
    $code = Get-HttpCode "$HTTPS/api/products"

    if ($code -ne "200") {
        $failoverOk = $false
    }

    Write-Host "Request $($i + 1): HTTP $code"
}

Test-Result "API survives backend-2 failure" $failoverOk

Write-Host "`n===== RESULTS =====" -ForegroundColor Cyan
Write-Host "Passed: $passed" -ForegroundColor Green
Write-Host "Failed: $failed" -ForegroundColor Red

if ($failed -gt 0) {
    exit 1
}
else {
    exit 0
}
