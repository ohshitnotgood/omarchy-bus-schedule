import QtQuick
import Quickshell
import Quickshell.Io
import "Departures.mjs" as SL
import "StopSearch.mjs" as Search
import "TripPlanner.mjs" as Planner

// Omarchy creates one service for all instances of the bar widget.
Item {
  id: service

  readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME")
    || Quickshell.env("HOME") + "/.cache") + "/omarchy/stockholm-traffic"
  property bool failed: false
  property var savedStops: []
  property var pinned: null
  property var workers: ({})
  property var pendingStops: null
  property bool stopsReady: false
  property bool stopWriteFailed: false
  readonly property bool canEdit: stopsReady && !pendingStops
  readonly property bool full: savedStops.length >= Search.maxStops
  readonly property var sources: {
    if (pinned && pinned.route === departureId &&
        !savedStops.some(s => Search.stopKey(s) === Search.stopKey(pinned.stop)))
      return savedStops.concat(pinned.stop)
    return savedStops
  }
  onSourcesChanged: syncWorkers()

  // Each popup owns its lookup, independent of the departure polling timer.
  function lookupStop(owner, query) {
    const request = new Search.StopSearchRequest(query)
    return lookupComponent.createObject(owner, { command: request.command() })
  }

  function planTrip(owner, from, to) {
    const request = new Planner.TripRequest(from, to)
    return lookupComponent.createObject(owner, { command: request.command(), fromId: from, toId: to })
  }

  Component {
    id: lookupComponent
    Process {
      id: lookup
      property string fromId: ""
      property string toId: ""
      signal result(var hits, bool failed)
      stdout: StdioCollector {
        waitForEnd: true
        onStreamFinished: {
          let hits
          try {
            hits = lookup.fromId
              ? Planner.identifyTrips(lookup.fromId, lookup.toId, new Planner.TripResponse(text).trips)
              : new Search.StopSearchResponse(text).hits
          } catch (error) {
            lookup.result([], true)
            return
          }
          lookup.result(hits, false)
        }
      }
    }
  }

  property string favoriteId: ""
  property string pendingFavorite: ""
  property bool favoriteReady: false
  property bool favoriteFailed: false

  readonly property string departureId: favoriteId.startsWith("departure:") ? favoriteId.slice(10) : ""
  readonly property var tripEndpoints: Planner.favoriteEndpoints(favoriteId)
  property var tripOptions: []
  property double nowMs: Date.now()
  readonly property var favoriteTrip: tripEndpoints ? Planner.matchTrip(tripOptions, favoriteId, nowMs) : null
  property var pendingTrips: null
  property var tripJob: null
  property bool tripFailed: false

  function saveFavorite(id, trips = null) {
    if (!favoriteReady) return
    favoriteReady = false
    pendingFavorite = id
    pendingTrips = trips
    favoriteFile.setText(id)
  }

  function cancelTripJob() {
    tripTimeout.stop()
    if (!tripJob) return
    const old = tripJob
    tripJob = null
    old.running = false
    old.destroy()
  }

  function refreshTrip() {
    if (!tripEndpoints || tripJob) return
    const id = favoriteId
    try {
      const job = planTrip(service, tripEndpoints.from, tripEndpoints.to)
      tripJob = job
      job.result.connect(function(trips, failed) {
        if (service.tripJob !== job) return
        tripTimeout.stop()
        service.tripJob = null
        job.destroy()
        if (service.favoriteId !== id) return
        service.tripFailed = failed
        service.nowMs = Date.now()
        if (!failed) service.tripOptions = trips
      })
      tripTimeout.start()
      job.running = true
    } catch (error) {
      cancelTripJob()
      tripFailed = true
    }
  }

  Timer {
    id: tripTimeout
    interval: 9000
    onTriggered: {
      service.cancelTripJob()
      service.tripFailed = true
    }
  }

  FileView {
    id: favoriteFile
    printErrors: false
    preload: true
    atomicWrites: true
    onLoaded: {
      const saved = text().trim()
      service.favoriteId = SL.migrateFavorite(saved)
      // Let FileView finish its read before starting a migration write.
      Qt.callLater(function() {
        service.favoriteReady = true
        if (saved !== service.favoriteId) service.saveFavorite(service.favoriteId)
        else if (service.tripEndpoints) service.refreshTrip()
      })
    }
    onLoadFailed: service.favoriteReady = true
    onSaved: {
      service.cancelTripJob()
      service.tripFailed = false
      service.nowMs = Date.now()
      service.tripOptions = service.pendingTrips || []
      service.pendingTrips = null
      service.favoriteId = service.pendingFavorite
      if (service.tripEndpoints && !service.tripOptions.length) service.refreshTrip()
      service.favoriteFailed = false
      service.favoriteReady = true
    }
    onSaveFailed: {
      service.favoriteFailed = true
      service.favoriteReady = true
    }
  }

  function saveStops(stops, pin) {
    if (!canEdit) return
    pendingStops = { stops: stops, pinned: pin }
    stopFile.setText(JSON.stringify(pendingStops))
  }

  function addStop(hit) {
    if (!canEdit || full) return false
    const next = Search.addStop(savedStops, hit)
    if (!next) return false
    saveStops(next, pinned)
    return true
  }

  function removeStop(stop) {
    const next = savedStops.filter(s => Search.stopKey(s) !== Search.stopKey(stop))
    const rows = Search.stopRows(stop, workers[stop.siteId]?.areas ?? [])
    const origin = stop.area || stop.name.split(" (")[0]
    const keep = departureId && (rows.some(row => row.routeId === departureId)
      || departureId.split("|")[0] === encodeURIComponent(origin))
    saveStops(next, keep ? { stop: stop, route: departureId } : pinned)
  }

  FileView {
    id: stopFile
    preload: true
    atomicWrites: true
    printErrors: false
    onLoaded: {
      try {
        const config = Search.readStops(text())
        service.savedStops = config.stops
        service.pinned = config.pinned || null
        service.stopsReady = true
      } catch (error) {
        service.failed = true
      }
    }
    onLoadFailed: function(error) {
      if (error !== FileViewError.FileNotFound) {
        service.failed = true
        return
      }
      service.savedStops = Search.defaults()
      service.stopsReady = true
    }
    onSaved: {
      service.pinned = service.pendingStops.pinned
      service.savedStops = service.pendingStops.stops
      service.pendingStops = null
      service.stopWriteFailed = false
    }
    onSaveFailed: {
      service.pendingStops = null
      service.stopWriteFailed = true
    }
  }

  Process {
    command: ["mkdir", "-p", "--", service.cacheDir]
    running: true
    onExited: function(code) {
      if (code !== 0) {
        service.failed = true
        return
      }
      favoriteFile.path = service.cacheDir + "/favorite"
      stopFile.path = service.cacheDir + "/stops.json"
      poll.start()
    }
  }

  Timer {
    id: poll
    interval: 5000
    repeat: true
    onTriggered: {
      service.nowMs = Date.now()
      for (const id in service.workers) service.workers[id].fetch()
      service.refreshTrip()
    }
  }

  function syncWorkers() {
    const next = {}
    for (const stop of sources) {
      const id = stop.siteId
      if (next[id]) continue
      next[id] = workers[id] || siteWorker.createObject(service, { siteId: id })
    }
    for (const id in workers) {
      if (!next[id]) workers[id].destroy()
    }
    workers = next
  }

  function reloadCaches() {
    for (const id in workers) workers[id].reload()
  }

  Component {
    id: siteWorker
    Item {
      id: worker
      required property string siteId
      readonly property string cachePath: service.cacheDir + (siteId === Search.stockholm
        ? "/departures.json" : "/departures-" + siteId + ".json")
      property bool failed: false
      property bool saving: false
      property bool ready: false
      property bool stale: false
      property var areas: []

      Component.onCompleted: fetch()
      function reload() { reader.reload() }
      function fetch() {
        if (!request.running && !saving) request.running = true
      }

      Process {
        id: request
        command: new SL.DepartureRequest(worker.siteId).command()
        stdout: StdioCollector {
          waitForEnd: true
          onStreamFinished: {
            try {
              const response = new SL.DepartureResponse(text)
              worker.saving = true
              cache.setText(JSON.stringify({
                fetchedAt: Date.now(), departures: response.departures
              }))
            } catch (error) {
              worker.saving = false
              worker.failed = true
            }
          }
        }
        onExited: function(code) {
          if (code !== 0) worker.failed = true
        }
      }

      FileView {
        id: cache
        path: worker.cachePath
        preload: false
        atomicWrites: true
        onSaved: {
          worker.saving = false
          worker.failed = false
          reader.reload()
        }
        onSaveFailed: {
          worker.saving = false
          worker.failed = true
        }
      }

      FileView {
        id: reader
        path: worker.cachePath
        preload: true
        printErrors: false
        onLoaded: {
          try {
            const snapshot = JSON.parse(text())
            const age = Date.now() - snapshot.fetchedAt
            if (!Number.isFinite(snapshot.fetchedAt) || age < 0)
              throw new Error("Invalid cache timestamp")
            const response = new SL.DepartureResponse(snapshot.departures)
            const next = response.stopsByArea(snapshot.fetchedAt)
            if (JSON.stringify(next) !== JSON.stringify(worker.areas)) worker.areas = next
            worker.ready = true
            worker.stale = age > 45000
          } catch (error) {
            worker.stale = true
          }
        }
      }
    }
  }
}
