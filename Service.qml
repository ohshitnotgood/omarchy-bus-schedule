import QtQuick
import Quickshell
import Quickshell.Io
import "Departures.mjs" as SL

// Omarchy creates one service for all instances of the bar widget.
Item {
  id: service

  readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME")
    || Quickshell.env("HOME") + "/.cache") + "/omarchy/stockholm-traffic"
  readonly property string cachePath: cacheDir + "/departures.json"
  property int openPopups: 0
  property bool failed: false
  property bool saving: false
  signal cacheUpdated()

  Process {
    command: ["mkdir", "-p", "--", service.cacheDir]
    running: true
    onExited: function(code) {
      if (code !== 0) {
        service.failed = true
        return
      }
      poll.start()
      service.fetch()
    }
  }

  Timer {
    id: poll
    interval: service.openPopups > 0 ? 5000 : 30000
    repeat: true
    onTriggered: service.fetch()
  }

  function fetch() {
    if (!request.running && !saving)
      request.running = true
  }

  Process {
    id: request
    command: new SL.DepartureRequest("9091001001001080").command()
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          const response = new SL.DepartureResponse(text)
          service.saving = true
          cache.setText(JSON.stringify({
            fetchedAt: Date.now(),
            departures: response.departures
          }))
        } catch (error) {
          service.saving = false
          service.failed = true
        }
      }
    }
    onExited: function(code) {
      if (code !== 0) service.failed = true
    }
  }

  FileView {
    id: cache
    path: service.cachePath
    preload: false
    atomicWrites: true
    onSaved: {
      service.saving = false
      service.failed = false
      service.cacheUpdated()
    }
    onSaveFailed: {
      service.saving = false
      service.failed = true
    }
  }
}
