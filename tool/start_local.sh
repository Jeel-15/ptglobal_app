#!/bin/bash
# Starts the local web server for testing the app on the Mac (Mac version of
# start_local.ps1). DBngin's MySQL must be running (port 3306).
#
#   tool/start_local.sh          start (or restart) the server, queue and scheduler
#   tool/start_local.sh stop     stop them
#
# The router serves files from its working directory, so the server MUST start
# in public/. The health check reads the JSON body, not only the status code:
# PHP warnings also come back as HTTP 200.
set -u

PHP="${PHP:-$HOME/Library/Application Support/Herd/bin/php}"
WEB="${PTG_WEB:-$HOME/Herd/ptglobaledu}"
ROUTER="$(cd "$(dirname "$0")" && pwd)/local_router.php"
ADB="${ADB:-$HOME/Library/Android/sdk/platform-tools/adb}"
LOGS="${TMPDIR:-/tmp}"

stop() {
  pkill -f "127.0.0.1:8001" 2>/dev/null
  pkill -f "artisan schedule:work" 2>/dev/null
  pkill -f "artisan queue:work" 2>/dev/null
  sleep 1
}

if [ "${1:-}" = "stop" ]; then
  stop
  echo "Local API stopped."
  exit 0
fi

if ! nc -z 127.0.0.1 3306 2>/dev/null; then
  echo "MySQL is not running: start it in DBngin first." >&2
  exit 1
fi

stop
export PHP_CLI_SERVER_WORKERS=4
(cd "$WEB/public" && nohup "$PHP" -S 127.0.0.1:8001 -t "$WEB/public" "$ROUTER" >"$LOGS/ptg-local-server.log" 2>&1 &)
(cd "$WEB" && nohup "$PHP" artisan schedule:work >"$LOGS/ptg-local-schedule.log" 2>&1 &)
(cd "$WEB" && nohup "$PHP" artisan queue:work --tries=1 >"$LOGS/ptg-local-queue.log" 2>&1 &)
sleep 5

body="$(curl -s -m 30 http://127.0.0.1:8001/api/v1/health)"
case "$body" in
  '{"success":true'*) ;;
  *) echo "Server answered, but not with the API: $body" >&2; exit 1 ;;
esac

if [ -x "$ADB" ] && "$ADB" devices | grep -q "device$"; then
  "$ADB" reverse tcp:8000 tcp:8001 >/dev/null && echo "Phone: adb reverse tcp:8000 -> 8001 done."
else
  echo "No phone connected yet: run 'adb reverse tcp:8000 tcp:8001' after it is."
fi
echo "Local API is up (phone: http://127.0.0.1:8000/api/v1). Logs: $LOGS/ptg-local-*.log"
