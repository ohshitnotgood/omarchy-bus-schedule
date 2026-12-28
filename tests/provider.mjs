import assert from "node:assert/strict"
import { createApi } from "../core/Transit.mjs"
import { api, DepartureRequest, TripResponse, getPlaceId, getSiteId } from "../core/Api.mjs"
import * as sl from "../core/stockholm-sl/index.mjs"

assert.equal(DepartureRequest, sl.DeparturesRequest)
assert.equal(TripResponse, sl.JourneyResponse)
assert.equal(getSiteId(getPlaceId(sl.primarySite)), sl.primarySite)
assert.throws(() => createApi({}), /Missing transit API/)

// A second city with short stop codes, non-Base64 place IDs and unrelated wire data.
// The commands are fixtures only and are never executed.
class Request {
    constructor(...args) { this.args = args }
    command() { return ["fixture", ...this.args] }
}
const city = createApi({
    title: "Example Transit", shortName: "EX", city: "Example", cacheName: "example",
    filters: [{ mode: "", label: "All" }, { mode: "F", label: "Ferry" }],
    validSiteId: id => /^[A-Z]+$/.test(id),
    getPlaceId: id => "dock:" + id, getSiteId: place => place.slice(5),
    defaults: () => [], validStop: stop => !!stop.name, stopChoices: hit => [hit],
    matchesMode: (row, mode) => row.mode === mode, linePrefix: mode => mode,
    routeBelongsToStop: (id, stop) => id.startsWith(stop.siteId + "|"),
    SearchRequest: Request, DeparturesRequest: Request, JourneyRequest: Request,
    SearchResponse: class {
        constructor(body) {
            this.hits = JSON.parse(body).ports.map(([siteId, name]) => ({ siteId, name }))
        }
    },
    DeparturesResponse: class {
        constructor(body) {
            this.departures = typeof body === "string" ? JSON.parse(body).sailings : body
        }
        stopsByArea() {
            return [{ name: "Pier", departures: this.departures.map(line => ({
                mode: "F", line, track: "", destination: "Bay", minutes: 5,
                routeId: "PIER|" + line, nextForRoute: true
            })) }]
        }
    },
    JourneyResponse: class {
        constructor(body) { this.trips = JSON.parse(body).options }
    }
})
assert.deepEqual(city.searchStops("pie"), ["fixture", "pie"])
const [pier] = city.readHits('{"ports":[["PIER","Pier"]]}')
assert.ok(city.validStop(pier))
assert.deepEqual(city.getDepartures(pier.siteId), ["fixture", "PIER"])
const departures = city.readDepartures('{"sailings":["7"]}')
assert.equal(city.getAreas({ departures, fetchedAt: 1 })[0].departures[0].line, "7")
assert.deepEqual(city.planTrip("PIER", "BAY"), ["fixture", "dock:PIER", "dock:BAY"])
assert.deepEqual(city.readTrips('{"options":[]}'), [])
assert.throws(() => city.getDepartures("../PIER"))
