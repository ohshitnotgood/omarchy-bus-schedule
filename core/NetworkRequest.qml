import QtQuick
import Quickshell
import Quickshell.Io
import "Api.mjs" as Transit

// Keep the job active through the retry delay so polling cannot overlap it.
// Setting running to false cancels both the delay and any in-flight attempt.
Item {
  id: job
  required property list<string> command
  required property string operation
  required property var parse
  property var isEmpty: value => value.length === 0
  property bool running: false
  property int attempt: 0
  signal result(var value, bool failed)

  onRunningChanged: {
    retry.stop()
    attempt = running ? 1 : 0
    request.running = running
  }

  Timer {
    id: retry
    interval: 300
    onTriggered: {
      job.attempt++
      request.running = true
    }
  }

  function logError(reason) {
    const dir = (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state")
      + "/omarchy/" + Transit.api.cacheName + "/logs"
    const status = http.text.trim()
    const line = new Date().toISOString() + " " + operation + " attempt=" + attempt
      + (/^[1-5][0-9]{2}$/.test(status) ? " http=" + status : "")
      + " " + reason.replace(/[\r\n\t]/g, " ").slice(0, 160)
    // Serialize writers from different sites. Pass data as arguments, never shell code.
    Quickshell.execDetached(["sh", "-ec", `
      umask 077
      mkdir -p -- "$1"
      cd -- "$1"
      exec 9>>.lock
      flock 9
      if [ -f errors.log ] && [ "$(stat -c %s errors.log)" -ge 65536 ]; then
        mv -f errors.log errors.log.1
      fi
      printf '%s\\n' "$2" >>errors.log
    `, "log", dir, line])
  }

  Process {
    id: request
    command: job.command
    stdout: StdioCollector { id: body; waitForEnd: true }
    stderr: StdioCollector { id: http; waitForEnd: true }
    onExited: function(code, status) {
      if (!job.running) return
      let value
      let empty = false
      let error = ""
      if (code !== 0 || status !== 0) {
        error = "network exit=" + code + " status=" + status
      } else if (!body.text.trim()) {
        error = "empty response body"
      } else {
        try {
          value = job.parse(body.text)
          empty = job.isEmpty(value)
        } catch (e) {
          error = "parse " + e.name + ": " + e.message
        }
      }
      if (error) job.logError(error)
      if (job.attempt === 1 && (error || empty)) {
        retry.start()
        return
      }
      job.running = false
      job.result(error ? [] : value, !!error)
    }
  }
}
