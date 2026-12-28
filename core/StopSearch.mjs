// Stop-only place IDs encode the ASCII digits, including any leading zeroes.
function asciiBuffer(text) {
    const bytes = new Uint8Array(text.length)
    for (let i = 0; i < text.length; i++) bytes[i] = text.charCodeAt(i)
    return bytes.buffer
}

export function encodePlaceId(siteId) {
    if (typeof siteId !== "string" || !/^\d{16}$/.test(siteId))
        throw new Error("Invalid site ID")
    return typeof Qt !== "undefined" ? String(Qt.btoa(asciiBuffer(siteId))) : btoa(siteId)
}

export function decodePlaceId(placeId) {
    if (typeof placeId !== "string" || !/^[A-Za-z0-9+/]{22}==$/.test(placeId))
        throw new Error("Invalid place ID")
    const siteId = typeof Qt !== "undefined" ? String(Qt.atob(asciiBuffer(placeId))) : atob(placeId)
    if (encodePlaceId(siteId) !== placeId) throw new Error("Invalid stop encoding")
    return siteId
}

export class StopSearchRequest {
    constructor(query) {
        const term = query.trim()
        if (!term || term.length > 100) throw new Error("Invalid search length")
        this.url = "https://services.c.web.sl.se/locationwebservice/lookup/withoutCommercialSites"
            + "?search=" + encodeURIComponent(term).replace(/%20/g, "+")
                .replace(/[!'()~]/g, c => "%" + c.charCodeAt(0).toString(16).toUpperCase())
            + "&type=1"
    }

    command() {
        return ["curl", "--disable", "--silent", "--fail", "--max-time", "4",
                "--max-filesize", "65536", "--header", "Accept: application/json", this.url]
    }
}

export class StopSearchResponse {
    constructor(body) {
        if (body.length > 65536) throw new Error("Search response too large")
        const rows = JSON.parse(body)
        if (!Array.isArray(rows) || rows.length > 100) throw new Error("Invalid search response")
        this.hits = []
        const seen = new Set()
        for (const row of rows) {
            if (!row || row.locationType !== "SITE"
                || typeof row.name !== "string" || row.name.length > 120) continue
            let siteId = row.siteId
            if (row.placeId) {
                try {
                    const decoded = decodePlaceId(row.placeId)
                    if (siteId && siteId !== decoded) continue
                    siteId = decoded
                } catch (error) { continue }
            }
            if (typeof siteId !== "string" || !/^\d{16}$/.test(siteId) || seen.has(siteId)) continue
            const name = row.name.trim().replace(/[\r\n\t]+/g, " ")
            if (!name) continue
            seen.add(siteId)
            this.hits.push({ siteId, name })
            if (this.hits.length === 10) break
        }
    }
}

export const stockholm = "9091001001001080"
export const maxStops = 5

// The original Stockholm lookup supplies three independently removable areas.
export function defaults() {
    return ["Centralen", "T-Centralen", "Stockholm City"].map(name => ({ siteId: stockholm, name, area: name }))
}

function validStop(stop) {
    return stop && typeof stop.siteId === "string" && /^\d{16}$/.test(stop.siteId)
        && typeof stop.name === "string" && stop.name.trim() && stop.name.length <= 120
        && (stop.siteId === stockholm ? defaults().some(d => d.area === stop.area) : !stop.area)
}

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
    const choices = hit.siteId === stockholm ? defaults() : [{ siteId: hit.siteId, name: hit.name }]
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
