import assert from "node:assert/strict"
import { encodePlaceId, decodePlaceId, StopSearchResponse } from "../core/stockholm-sl/StopSearch.mjs"
import { migrateFavorite } from "../core/Departures.mjs"
import { JourneyRequest as TripRequest, JourneyResponse as TripResponse } from "../core/stockholm-sl/index.mjs"
import { identifyTrips, favoriteEndpoints, matchTrip, minutesToBoard, minutesToPickup, tripBarLabel } from "../core/TripPlanner.mjs"

const from = "9091001000005525"
const to = "9091001000009506"
const origin = "OTA5MTAwMTAwMDAwNTUyNQ=="
const destination = "OTA5MTAwMTAwMDAwOTUwNg=="
assert.equal(encodePlaceId(from), origin)
assert.equal(decodePlaceId(destination), to)
assert.throws(() => decodePlaceId("invalid"))
assert.throws(() => new TripRequest(from, from))
assert.deepEqual(JSON.parse(new TripRequest(origin, destination).body), {
    origin: { placeId: origin }, destination: { placeId: destination }
})
const site = { name: "Väsjöbacken", placeId: origin, locationType: "SITE" }
const hits = new StopSearchResponse(JSON.stringify([
    site, { ...site, siteId: to }, { ...site, locationType: "ADDRESS" }
])).hits
assert.deepEqual(hits, [{ name: site.name, siteId: from }])

const leg = {
    origin: { name: "A", departureTime: { realTime: "2026-12-28T04:42:54Z", planned: "2026-12-28T04:41:24Z" } },
    destination: { name: "B", arrivalTime: { planned: "2026-12-28T04:58:42Z" } },
    transport: { transportType: "BUS", line: "527" }
}
const read = legs => new TripResponse(JSON.stringify({ journeys: [{ durationSeconds: 948, legs }] })).trips
const trip = read([leg])[0]
assert.deepEqual([trip.start, trip.end, trip.minutes, trip.legs[0].line], ["05:42", "05:58", 16, "B527"])
assert.equal(read([leg, { ...leg, transport: { transportType: "WALK" } }])[0].legs[1].walk, true)
assert.deepEqual(read([{ ...leg, isCancelled: true }]), [])
assert.deepEqual(read([]), [])
assert.throws(() => new TripResponse("{}"))


const boarding = Date.parse(leg.origin.departureTime.realTime)
const option = (line, delay) => ({ ...trip, legs: [{ ...trip.legs[0], line, departureMs: boarding + delay }] })
const trips = identifyTrips(from, to, [trip, option("B687", 60000), option("B527", 120000)])
const [first, other, last] = trips
assert.equal(first.id, "trip:" + from + "|" + to)
assert.equal(migrateFavorite(first.id), first.id)
assert.equal(migrateFavorite(first.id + "|%5B%22B527%22%5D"), first.id)
assert.deepEqual(favoriteEndpoints(first.id), { from, to })
assert.equal(favoriteEndpoints("departure:Centralen|Hornsberg|BUS|K|65"), null)
assert.equal(first.id, last.id)
assert.equal(first.id, other.id)
assert.notEqual(identifyTrips(to, from, [trip])[0].id, first.id)
assert.equal(matchTrip([last, other, first], first.id, boarding), first)
assert.equal(matchTrip(trips, first.id, boarding + 1), other)
assert.equal(matchTrip(trips, first.id, boarding + 61000), last)
assert.equal(matchTrip(trips, first.id, boarding + 121000), null)
assert.equal(minutesToBoard(first, boarding - 120000), 2)
assert.equal(minutesToBoard(first, boarding - 59000), 0)
assert.equal(minutesToBoard(first, boarding + 1000), -1)
const walk = { ...leg, transport: { transportType: "WALK" } }
const bus = { ...leg, origin: { name: "Stop", departureTime: { planned: "2026-12-28T04:47:54Z" } } }
assert.equal(minutesToBoard(read([walk, bus])[0], boarding), 5)
assert.equal(tripBarLabel(first, "2 mins"), "★ B527 A → B · 2 mins")
assert.doesNotMatch(tripBarLabel({ ...first, legs: [{ line: "<b>", to: "<img src=x>" }] }, "Now"), /[<>]/)

assert.equal(minutesToPickup(first, boarding - 180000), 3)
assert.equal(minutesToPickup(read([walk, bus])[0], boarding), 5)
const early = read([{ ...leg, origin: { ...leg.origin, arrivalTime: leg.origin.departureTime,
    departureTime: bus.origin.departureTime } }])[0]
assert.equal(minutesToPickup(early, boarding - 120000), 2)
assert.equal(minutesToPickup(early, boarding + 1000), 0)
assert.equal(minutesToPickup(early, boarding + 301000), -1)
assert.equal(minutesToPickup(read([walk])[0], boarding), null)
