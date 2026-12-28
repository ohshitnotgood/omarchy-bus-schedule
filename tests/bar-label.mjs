import assert from "node:assert/strict"
import { barLabel } from "../core/Departures.mjs"

const metro = { mode: "M", line: "11", destination: "Akalla" }
assert.equal(barLabel(metro, "2 mins"), "T11 Akalla · 2 mins")
assert.equal(barLabel({ mode: "B", line: "65", destination: "Hornsberg" }, "Now"), "B65 Hornsberg · Now")
assert.equal(barLabel({ ...metro, destination: "<img src=x>\nAkalla" }, "1 min"), "T11 ‹img src=x› Akalla · 1 min")
assert.equal(barLabel(metro, "2 mins", "T-Centralen"), "T11 T-Centralen → Akalla · 2 mins")
