import { api } from "./Api.mjs"
export { DepartureRequest, DepartureResponse } from "./Api.mjs"

// The favorite file survives upgrades, including skipped releases. Service.qml
// normalizes it on load and writes back only changed IDs. Keep every legacy
// format readable so an old time or leg signature cannot prevent a match.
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

// Both kinds of favorite put provider text in a single compact bar row.
// Neutralize markup and line breaks here so the popup and route IDs retain
// the original values even when a long bar label needs truncation.
export function barStop(name) {
    const safe = (name || "—").replace(/</g, "‹").replace(/>/g, "›").replace(/[\r\n\t]+/g, " ")
    return safe.length > 24 ? safe.slice(0, 23) + "…" : safe
}

// A departure favorite can outlive its saved stop. Include the origin when
// available so the bar identifies where to board without opening the popup.
// The provider chooses the bar prefix, which can differ from the row mode.
export function barLabel(row, time, origin) {
    const prefix = api.linePrefix(row.mode)
    const from = origin ? barStop(origin) + " → " : ""
    return prefix + barStop(row.line) + " " + from + barStop(row.destination) + " · " + time
}
