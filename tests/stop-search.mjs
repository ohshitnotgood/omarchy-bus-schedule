import assert from "node:assert/strict"
import { StopSearchRequest, StopSearchResponse } from "../core/stockholm-sl/StopSearch.mjs"

const request = new StopSearchRequest(" Väsjöbacken (Sollentuna) ")
assert.equal(request.url, "https://services.c.web.sl.se/locationwebservice/lookup/withoutCommercialSites?search=V%C3%A4sj%C3%B6backen+%28Sollentuna%29&type=1")
assert.equal(new URL(new StopSearchRequest("a &type=2").url).searchParams.get("type"), "1")
assert.throws(() => new StopSearchRequest("  "))
assert.throws(() => new StopSearchRequest("a".repeat(101)))
assert.throws(() => new StopSearchResponse("{}"))
assert.throws(() => new StopSearchResponse(" ".repeat(65537)))

const site = { locationType: "SITE", siteId: "9091001000005525", name: "Väsjöbacken (Sollentuna)" }
const hits = rows => new StopSearchResponse(JSON.stringify(rows)).hits
assert.deepEqual(hits([site, site, null, { ...site, siteId: 1 }, { ...site, locationType: "ADDRESS" }]),
    [{ siteId: site.siteId, name: site.name }])
assert.equal(hits(Array.from({ length: 12 }, (_, i) => ({ ...site, siteId: String(i).padStart(16, "0") }))).length, 10)

import { stockholm } from "../core/stockholm-sl/StopSearch.mjs"
import { addStop, defaults, readStops, stopRows } from "../core/StopSearch.mjs"

const original = defaults()
assert.equal(addStop(original, { siteId: stockholm }), null)
assert.equal(addStop(original.slice(1), { siteId: stockholm }).at(-1).area, "Centralen")
assert.equal(original[2].area, "Stockholm City")
const saved = Object.freeze(original.slice(0, 2))
const three = addStop(saved, site)
assert.deepEqual(three, saved.concat({ siteId: site.siteId, name: site.name }))
assert.equal(addStop(three, site), null)
const four = addStop(three, { siteId: "9091001000009205", name: "Stadion" })
const five = addStop(four, { siteId: "9091001000009164", name: "Stureby" })
assert.equal(addStop(five, { siteId: "9091001000009528", name: "Stuvsta" }), null)
assert.deepEqual(readStops(JSON.stringify({ stops: five })).stops, five)
assert.deepEqual(readStops('{"stops":[]}').stops, [])
assert.throws(() => readStops(JSON.stringify({ stops: five.concat(site) })))
const areas = original.map((s, i) => ({ name: s.name, departures: [{ minutes: i }] }))
assert.deepEqual(stopRows(original[1], areas), [{ minutes: 1 }])
