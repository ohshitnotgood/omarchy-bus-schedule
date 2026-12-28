import { api } from "./Api.mjs"
export { StopSearchRequest, StopSearchResponse, getPlaceId as encodePlaceId, getSiteId as decodePlaceId } from "./Api.mjs"

export const maxStops = 5
export const defaults = api.defaults
const validStop = api.validStop

export function stopKey(stop) {
    return stop.siteId + "|" + (stop.area || "")
}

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

export function addStop(stops, hit) {
    if (stops.length >= maxStops) return null
    const choices = api.stopChoices(hit)
    const next = choices.find(s => validStop(s) && !stops.some(t => stopKey(t) === stopKey(s)))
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
