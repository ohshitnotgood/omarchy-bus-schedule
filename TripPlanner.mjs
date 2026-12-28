import { stockholmWallTime, barStop } from "./Departures.mjs"
import { encodePlaceId } from "./StopSearch.mjs"

export class TripRequest {
    constructor(from, to) {
        if (from === to) throw new Error("Choose different stops")
        this.url = "https://services.c.web.sl.se/journeywebservice-sl/planner/v2"
        this.body = JSON.stringify({
            origin: { placeId: encodePlaceId(from) },
            destination: { placeId: encodePlaceId(to) }
        })
    }

    command() {
        return ["curl", "--disable", "--silent", "--fail", "--max-time", "8",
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

// A trip favorite covers every itinerary for one ordered pair of sites.
export function identifyTrips(from, to, trips) {
    const id = "trip:" + from + "|" + to
    return trips.map(trip => Object.assign({}, trip, { id }))
}

export function favoriteEndpoints(id) {
    const match = /^trip:(\d{16})\|(\d{16})$/.exec(id)
    return match && match[1] !== match[2] ? { from: match[1], to: match[2] } : null
}

function boardingTime(trip) {
    return (trip.legs.find(leg => !leg.walk) || trip.legs[0]).departureMs
}

export function matchTrip(trips, id, now) {
    let next = null
    for (const trip of trips) {
        if (trip.id !== id) continue
        const time = boardingTime(trip)
        if (!Number.isFinite(time) || time < now) continue
        if (!next || time < boardingTime(next)) next = trip
    }
    return next
}

export function minutesToBoard(trip, now) {
    const time = boardingTime(trip)
    return Number.isFinite(time) ? Math.floor((time - now) / 60000) : null
}

export function minutesToPickup(trip, now) {
    const ride = trip.legs.find(leg => !leg.walk)
    if (!ride) return null
    const arrival = ride.arrivalMs ?? ride.departureMs
    if (!Number.isFinite(arrival)) return null
    if (ride.departureMs != null && now > ride.departureMs) return -1
    return Math.max(0, Math.floor((arrival - now) / 60000))
}

export function tripBarLabel(trip, countdown) {
    const firstRide = trip.legs.find(leg => !leg.walk && leg.line)
    const line = firstRide ? barStop(firstRide.line) + " " : ""
    const from = barStop(trip.legs[0].from)
    const to = barStop(trip.legs[trip.legs.length - 1].to)
    return "★ " + line + from + " → " + to + " · " + countdown
}
