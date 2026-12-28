import { decodePlaceId, encodePlaceId } from "./StopSearch.mjs"
import { stockholmWallTime } from "./Departures.mjs"

export class TripRequest {
    constructor(from, to) {
        // Also accept site IDs from callers of the original TripRequest class.
        if (/^\d{16}$/.test(from)) from = encodePlaceId(from)
        if (/^\d{16}$/.test(to)) to = encodePlaceId(to)
        if (decodePlaceId(from) === decodePlaceId(to)) throw new Error("Choose different stops")
        this.url = "https://services.c.web.sl.se/journeywebservice-sl/planner/v2"
        this.body = JSON.stringify({
            origin: { placeId: from },
            destination: { placeId: to }
        })
    }

    command() {
        return ["curl", "--disable", "--silent", "--fail", "--write-out", "%{stderr}%{response_code}", "--max-time", "8",
                "--max-filesize", "1048576", "--header", "Content-Type: application/json",
                "--data-raw", this.body, this.url]
    }
}

function timestamp(time) {
    if (!time) return null
    for (const stamp of [time.realTime, time.planned]) {
        if (typeof stamp !== "string" || stamp.length > 40 || !/(Z|[+-]\d\d:\d\d)$/.test(stamp)) continue
        const ms = Date.parse(stamp)
        if (Number.isFinite(ms)) return ms
    }
    return null
}

function clock(ms) {
    return ms === null ? "" : new Date(stockholmWallTime(ms)).toISOString().slice(11, 16)
}

function label(value) {
    return typeof value === "string" ? value.slice(0, 120).trim() : ""
}

function readLeg(leg) {
    const mode = leg.transport || {}
    const departureMs = timestamp(leg.origin.departureTime)
    const prefix = mode.transportType === "BUS" ? "B" : mode.transportType === "METRO" ? "T"
        : mode.transportSubType === "COMMUTER_RAIL" ? "J" : ""
    const line = label(mode.line)
    const walk = ["WALK", "FOOT", "WALKING"].includes(mode.transportType)
    return {
        from: label(leg.origin.name),
        to: label(leg.destination.name),
        platform: label(leg.origin.designation),
        departureMs,
        arrivalMs: timestamp(leg.origin.arrivalTime),
        start: clock(departureMs),
        end: clock(timestamp(leg.destination.arrivalTime)),
        line: prefix && line ? prefix + line : label(mode.name) || line,
        walk,
        direction: label(mode.direction)
    }
}

export class TripResponse {
    constructor(text) {
        const data = JSON.parse(text)
        if (!Array.isArray(data?.journeys) || data.journeys.length > 100)
            throw new Error("Invalid journey list")
        this.trips = []
        for (const journey of data.journeys) {
            if (!Array.isArray(journey?.legs) || journey.legs.length > 32 || journey.isCancelled
                || journey.legs.some(l => !l || l.isCancelled)) continue
            const visible = journey.legs.filter(l => !l.hidden)
            if (!visible.length || visible.some(l => !l.origin || !l.destination)) continue
            const legs = visible.map(readLeg)
            const seconds = journey.durationSeconds
            if (!Number.isFinite(seconds) || seconds < 0 || seconds > 172800) continue
            this.trips.push({
                start: legs[0].start,
                end: legs[legs.length - 1].end,
                minutes: Math.max(1, Math.round(seconds / 60)),
                legs
            })
            if (this.trips.length === 10) break
        }
    }
}
