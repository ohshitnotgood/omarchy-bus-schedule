import { stockholm } from "./StopSearch.mjs"

export { DepartureRequest as DeparturesRequest, DepartureResponse as DeparturesResponse } from "./Departures.mjs"
export { StopSearchRequest as SearchRequest, StopSearchResponse as SearchResponse,
    encodePlaceId as getPlaceId, decodePlaceId as getSiteId, defaults, validStop, stopChoices } from "./StopSearch.mjs"
export { TripRequest as JourneyRequest, TripResponse as JourneyResponse } from "./TripPlanner.mjs"

export const cacheName = "stockholm-traffic"
export const primarySite = stockholm
export const title = "Stockholm SL"
export const shortName = "SL"
export const city = "Stockholm"
export const filters = [
    { mode: "", key: "allModes" },
    { mode: "M", key: "metros" },
    { mode: "B", key: "buses" }
]

export function validSiteId(id) {
    return typeof id === "string" && /^\d{16}$/.test(id)
}

export function matchesMode(row, filter) {
    return row.mode === filter || (filter === "M" && row.mode === "J")
}

export function linePrefix(mode) {
    return mode === "M" ? "T" : mode
}

export function routeBelongsToStop(routeId, stop) {
    const origin = stop.area || stop.name.split(" (")[0]
    return routeId.split("|")[0] === encodeURIComponent(origin)
}
