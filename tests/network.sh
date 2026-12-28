#!/bin/bash
# Exercise the real service against a fake curl, with isolated cache and logs.
set -eu
cd "$(dirname "$0")/.."
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export XDG_CACHE_HOME="$tmp/cache" XDG_STATE_HOME="$tmp/state" XDG_RUNTIME_DIR="$tmp/run"
export QT_QPA_PLATFORM=offscreen PATH="$tmp:$PATH"
mkdir -m 700 "$tmp/run"
logs="$XDG_STATE_HOME/omarchy/stockholm-traffic/logs"
mkdir -p "$logs"
truncate -s 65536 "$logs/errors.log"
cp -r core "$tmp/"
cat > "$tmp/curl" <<'STUB'
#!/bin/bash
case "${!#}" in
  */site/*) kind=departures ;;
  *planner*) kind=trip ;;
  *search=cancel*) kind=cancel ;;
  *search=fail*) kind=fail ;;
  *) kind=search ;;
esac
file="$XDG_RUNTIME_DIR/$kind"
echo attempt >> "$file"
case "$kind:$(wc -l < "$file")" in
  departures:1) echo 503 >&2; echo '[]'; exit 22 ;;
  departures:2) echo '[{"stopAreaName":"Centralen","destination":"Town","transport":{"transportType":"BUS","line":"1"},"time":{"displayTime":"Now"}}]' ;;
  departures:*) echo 'invalid JSON' ;;
  trip:*) echo '{"journeys":[]}' ;;
  search:1) echo '{}' ;;
  search:2) echo '[{"locationType":"SITE","siteId":"9091001000005525","name":"Town"}]' ;;
  fail:*) exit 0 ;;
  cancel:*) echo '[]' ;;
esac
STUB
chmod +x "$tmp/curl"
cat > "$tmp/shell.qml" <<'QML'
import QtQuick
import Quickshell
import "core"
ShellRoot {
  Service { id: service }
  Component.onCompleted: {
    function start(name, job) {
      job.result.connect(function(rows, failed) {
        console.log("result", name, rows.length, failed)
        job.destroy()
      })
      job.running = true
    }
    start("search", service.lookupStop(service, "Town"))
    start("fail", service.lookupStop(service, "fail"))
    start("trip", service.planTrip(service, "9091001001001080", "9091001000005525"))
    const cancelled = service.lookupStop(service, "cancel")
    cancelled.attemptChanged.connect(function() {
      if (cancelled.attempt === 2) console.log("unexpected retry")
    })
    start("cancel", cancelled)
    cancelTimer.job = cancelled
  }
  Timer {
    id: cancelTimer
    property var job
    interval: 150
    running: true
    onTriggered: { job.running = false; job.destroy() }
  }
  // Simulate another polling cycle after the recovered snapshot is saved.
  Timer {
    interval: 800
    running: true
    onTriggered: service.workers["9091001001001080"].fetch()
  }
  Timer { interval: 2000; running: true; onTriggered: Qt.quit() }
}
QML
timeout 5 qs -p "$tmp" > "$tmp/output" 2>&1 || { cat "$tmp/output"; exit 1; }
test "$(wc -l < "$tmp/run/departures")" = 4
for kind in search fail trip; do
  test "$(wc -l < "$tmp/run/$kind")" = 2
done
test "$(wc -l < "$tmp/run/cancel")" = 1
if grep -Eq 'unexpected retry|result cancel' "$tmp/output"; then exit 1; fi
grep -q 'result search 1 false' "$tmp/output"
grep -q 'result fail 0 true' "$tmp/output"
grep -q 'result trip 0 false' "$tmp/output"
jq -e '.departures[0].destination == "Town"' "$tmp"/cache/omarchy/*/departures.json >/dev/null
log="$logs/errors.log"
test "$(stat -c %s "$log.1")" = 65536
test "$(wc -l < "$log")" = 6
test "$(grep -c 'departures .*parse SyntaxError' "$log")" = 2
grep -q 'departures .*attempt=1 http=503 network exit=22' "$log"
grep -q 'search attempt=1 parse .*Invalid search response' "$log"
grep -q 'search attempt=2 empty response body' "$log"
