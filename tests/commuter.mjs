import assert from "node:assert/strict"
import { DepartureResponse } from "../core/stockholm-sl/Departures.mjs"
import { matchesMode, barLabel } from "../core/Departures.mjs"
import { defaults, stopRows } from "../core/StopSearch.mjs"

const train = {
    stopAreaName: "Stockholm City", destination: "Märsta", track: "1",
    transport: { transportType: "TRAIN", transportSubType: "COMMUTER_RAIL", line: "41" },
    time: { displayTime: "3 min" }
}
const areas = new DepartureResponse([
    train,
    { ...train, deviations: [{ consequence: "CANCELLED" }], track: "2" },
    { ...train, transport: { ...train.transport, transportSubType: "REGIONAL_RAIL" }, track: "3" }
]).stopsByArea()
const rows = stopRows(defaults().find(s => s.area === train.stopAreaName), areas)
assert.equal(rows.length, 1)
assert.equal(rows[0].mode, "J")
assert.equal(matchesMode(rows[0], ""), true)
assert.equal(matchesMode(rows[0], "M"), true)
assert.equal(matchesMode(rows[0], "B"), false)
assert.equal(barLabel(rows[0], "3 mins"), "J41 Märsta · 3 mins")
