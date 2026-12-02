# Starts the local web server for testing the app (Laragon MySQL must be running).
#   powershell -File tool\start_local.ps1
# The router serves files from its working directory, so the server MUST start
# in public/. It checks the JSON body, not just the status code: PHP warnings
# also come back as HTTP 200.
$php = 'J:\laragon\bin\php\php-8.3.1-nts-Win32-vs16-x64\php.exe'
$web = 'J:\laragon\www\ptglobal_web\ptglobaledu'
$adb = "$env:LOCALAPPDATA\Android\Sdk\platform-tools\adb.exe"

if (-not (Test-NetConnection 127.0.0.1 -Port 3306 -WarningAction SilentlyContinue).TcpTestSucceeded) {
    throw 'MySQL is not running: start Laragon first.'
}
Get-Process php -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 2
$env:PHP_CLI_SERVER_WORKERS = '4'
Start-Process $php @('-S', '127.0.0.1:8001', '-t', "$web\public", "$PSScriptRoot\local_router.php") -WorkingDirectory "$web\public" -WindowStyle Hidden
Start-Process $php @('artisan', 'schedule:work') -WorkingDirectory $web -WindowStyle Hidden
Start-Process $php @('artisan', 'queue:work', '--tries=1') -WorkingDirectory $web -WindowStyle Hidden
Start-Sleep -Seconds 6

$body = (Invoke-WebRequest -UseBasicParsing http://127.0.0.1:8001/api/v1/health -TimeoutSec 30).Content
if ($body -notlike '{"success":true*') { throw "Server answered, but not with the API: $body" }
& $adb reverse tcp:8000 tcp:8001
'Local API is up (phone: http://127.0.0.1:8000/api/v1).'
