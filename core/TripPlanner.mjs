import { api } from "./Api.mjs"
export { TripRequest, TripResponse } from "./Api.mjs"
import { barStop } from "./Departures.mjs"

// A trip favorite covers every itinerary for one ordered pair of sites.
export function identifyTrips(from, to, trips) {
    const id = "trip:" + from + "|" + to
    return trips.map(trip => Object.assign({}, trip, { id }))
}

export function favoriteEndpoints(id) {
    const match = /^trip:([^|]+)\|([^|]+)$/.exec(id)
    return match && api.validSiteId(match[1]) && api.validSiteId(match[2]) && match[1] !== match[2] ? { from: match[1], to: match[2] } : null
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
