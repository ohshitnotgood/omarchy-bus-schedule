import assert from "node:assert/strict"
import { DepartureResponse, migrateFavorite } from "../Departures.mjs"

const id = "Centralen|Hornsberg|BUS|K|65"
assert.equal(migrateFavorite("Centralen|2026-12-27T15%3A00|Hornsberg|BUS|K|65"), id)
assert.equal(migrateFavorite(id), id)

function trip(minutes) {
    return {
        stopAreaName: "Centralen", destination: "Hornsberg", track: "K",
        transport: { transportType: "BUS", line: "65" },
        time: { displayTime: minutes + " min", timeTabledDateTime: "2026-12-27T15:0" + minutes + ":00" }
    }
}

for (const times of [[7, 2], [7], [7, 7]]) {
    const rows = new DepartureResponse(times.map(trip)).stopsByArea()[0].departures
    assert.equal(rows.length, times.length)
    assert.deepEqual(rows.filter(r => r.routeId === id && r.nextForRoute).map(r => r.minutes),
        [Math.min(...times)])
}
