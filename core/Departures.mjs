import { api } from "./Api.mjs"
export { DepartureRequest, DepartureResponse } from "./Api.mjs"

export function migrateFavorite(id) {
    if (!id || id.startsWith("departure:")) return id
    // Earlier trip IDs included an encoded leg signature after the two sites.
    if (id.startsWith("trip:")) return id.split("|", 2).join("|")
    const fields = id.split("|")
    // The old six-field ID stored a scheduled time after the origin.
    if (fields.length === 6) fields.splice(1, 1)
    return "departure:" + fields.join("|")
}

export function matchesMode(row, filter) {
    return !filter || api.matchesMode(row, filter)
}

export function barStop(name) {
    const safe = (name || "—").replace(/</g, "‹").replace(/>/g, "›").replace(/[\r\n\t]+/g, " ")
    return safe.length > 24 ? safe.slice(0, 23) + "…" : safe
}

export function barLabel(row, time, origin) {
    const prefix = api.linePrefix(row.mode)
    const from = origin ? barStop(origin) + " → " : ""
    return prefix + barStop(row.line) + " " + from + barStop(row.destination) + " · " + time
}
