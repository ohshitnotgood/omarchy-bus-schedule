import { api } from "./Api.mjs"
export { StopSearchRequest, StopSearchResponse, getPlaceId as encodePlaceId, getSiteId as decodePlaceId } from "./Api.mjs"

export const maxStops = 5
export const defaults = api.defaults
const validStop = api.validStop

export function stopKey(stop) {
    return stop.siteId + "|" + (stop.area || "")
}

// Service.qml passes FileView.text() from stops.json directly. Validate the
// whole file before replacing savedStops and the optional pinned favorite.
// Search responses are parsed separately by the provider.
export function readStops(text) {
    const config = JSON.parse(text)
    const stops = config.stops
    if (!Array.isArray(stops) || stops.length > maxStops || !stops.every(validStop)
        || new Set(stops.map(stopKey)).size !== stops.length)
        throw new Error("Invalid saved stops")
    if (config.pinned && (!validStop(config.pinned.stop) || typeof config.pinned.route !== "string"))
        throw new Error("Invalid favorite source")
    return config
}

// Service.qml owns savedStops and commits the new list only after a successful
// write. Return a fresh array or null so a failed save leaves the UI unchanged.
export function addStop(stops, hit) {
    if (stops.length >= maxStops) return null
    const savedKeys = new Set(stops.map(stopKey))
    const next = api.stopChoices(hit).find(stop => validStop(stop) && !savedKeys.has(stopKey(stop)))
    return next ? stops.concat(next) : null
}

export function stopRows(stop, areas) {
    const rows = []
    for (const area of areas) {
        if (stop.area && stop.area !== area.name) continue
        for (const row of area.departures) rows.push(row)
    }
    return rows.sort((a, b) => a.minutes - b.minutes)
}
