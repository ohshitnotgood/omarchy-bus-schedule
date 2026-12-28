export class DepartureRequest {
    constructor(siteId) {
        if (typeof siteId !== "string" || !/^\d{16}$/.test(siteId))
            throw new Error("Invalid SL site ID")
        this.siteId = siteId
        this.method = "GET"
        this.url = "https://services.c.web.sl.se/departurewebservice/departures/site/" + siteId
    }

    command() {
        // Disable curlrc so local defaults cannot add retries or redirects.
        return ["curl", "--disable", "--silent", "--fail", "--max-time", "4",
                "--max-filesize", "1048576", "--request", this.method,
                "--header", "Accept: application/json", this.url]
    }
}

// SL's timestamps have no offset. Convert the current instant to Stockholm
// wall time using EU summer time (last Sundays of March and October, 01 UTC).
export function stockholmWallTime(now) {
    const year = new Date(now).getUTCFullYear()
    function lastSunday(month) {
        const end = Date.UTC(year, month + 1, 0, 1)
        return end - new Date(end).getUTCDay() * 86400000
    }
    const summer = now >= lastSunday(2) && now < lastSunday(9)
    return now + (summer ? 2 : 1) * 3600000
}

function minutesLeft(time, wallTime) {
    if (!time) return null
    const display = String(time.displayTime || "").trim()
    if (/^(nu|now)$/i.test(display)) return 0
    const relative = /^(\d{1,3})\s*min$/i.exec(display)
    if (relative) return Number(relative[1])

    // For clock labels use the dated prediction so midnight works too.
    const stamp = time.expectedDateTime || time.timeTabledDateTime
    if (typeof stamp !== "string" || stamp.length > 30) return null
    const diff = Date.parse(stamp + "Z") - wallTime
    return Number.isFinite(diff) && diff >= -60000 ? Math.max(0, Math.floor(diff / 60000)) : null
}

function label(value, limit) {
    return typeof value === "string" && value.length <= limit ? value.trim() : ""
}

export function migrateFavorite(id) {
    if (!id || id.startsWith("departure:")) return id
    // Earlier trip IDs included an encoded leg signature after the two sites.
    if (id.startsWith("trip:")) return id.split("|", 2).join("|")
    const fields = id.split("|")
    // The old six-field ID stored a scheduled time after the origin.
    if (fields.length === 6) fields.splice(1, 1)
    return "departure:" + fields.join("|")
}

export class DepartureResponse {
    constructor(body) {
        // Keep the full SL records, including journeyNumber, track, deviations,
        // scheduled/expected/display times and all transport metadata.
        this.departures = typeof body === "string" ? JSON.parse(body) : body
        if (!Array.isArray(this.departures) || this.departures.length > 1000 ||
            this.departures.some(row => !row || !row.transport || !row.time))
            throw new Error("Invalid departure list")
    }

    stopsByArea(now = Date.now()) {
        const wallTime = stockholmWallTime(now)
        const stops = []
        const earliest = new Map()
        for (const row of this.departures) {
            const type = row.transport.transportType
            const commuter = type === "TRAIN" && row.transport.transportSubType === "COMMUTER_RAIL"
            if (type !== "BUS" && type !== "METRO" && !commuter) continue
            const mode = commuter ? "J" : type === "BUS" ? "B" : "M"
            if (Array.isArray(row.deviations) &&
                row.deviations.some(d => d && d.consequence === "CANCELLED")) continue

            const name = label(row.stopAreaName, 100)
            const line = label(row.transport.line, 10)
            const track = label(row.track, 10)
            const destination = label(row.destination || row.transport.destination, 120)
            const minutes = minutesLeft(row.time, wallTime)
            if (!name || !line || !destination || minutes === null) continue

            const routeId = [name, destination, type, track, line]
                .map(value => encodeURIComponent(value)).join("|")

            let stop = stops.find(s => s.name === name)
            if (!stop) {
                if (stops.length >= 5) continue
                stop = { name, departures: [] }
                stops.push(stop)
            }
            if (stop.departures.length >= 100) continue
            const rowData = { routeId, mode, line, track, destination, minutes, nextForRoute: false }
            stop.departures.push(rowData)

            // Keep every departure visible, but mark only the first in a tie.
            const previous = earliest.get(routeId)
            if (!previous || minutes < previous.minutes) {
                if (previous) previous.nextForRoute = false
                rowData.nextForRoute = true
                earliest.set(routeId, rowData)
            }
        }
        return stops
    }
}

export function matchesMode(row, filter) {
    return !filter || filter === row.mode || (filter === "M" && row.mode === "J")
}

export function barStop(name) {
    const safe = (name || "—").replace(/</g, "‹").replace(/>/g, "›").replace(/[\r\n\t]+/g, " ")
    return safe.length > 24 ? safe.slice(0, 23) + "…" : safe
}

export function barLabel(row, time, origin) {
    const prefix = row.mode === "M" ? "T" : row.mode
    const from = origin ? barStop(origin) + " → " : ""
    return prefix + barStop(row.line) + " " + from + barStop(row.destination) + " · " + time
}
