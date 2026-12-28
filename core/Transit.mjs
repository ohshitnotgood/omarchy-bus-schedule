// The adapter owns wire formats. The service runs argv asynchronously and
// only passes validated, normalized data to shared scheduling and UI code.
export function createApi(provider) {
    for (const key of ["getPlaceId", "getSiteId", "validSiteId", "defaults", "validStop",
        "stopChoices", "routeBelongsToStop", "matchesMode", "linePrefix", "SearchRequest", "SearchResponse",
        "DeparturesRequest", "DeparturesResponse", "JourneyRequest", "JourneyResponse"]) {
        if (typeof provider[key] !== "function") throw new Error("Missing transit API method: " + key)
    }
    if (typeof provider.cacheName !== "string" || !/^[a-z0-9-]+$/.test(provider.cacheName)
        || !Array.isArray(provider.filters) || !provider.title || !provider.shortName || !provider.city)
        throw new Error("Invalid provider settings")

    function validSiteId(id) {
        return typeof id === "string" && /^[A-Za-z0-9_-]{1,128}$/.test(id)
            && !(id in Object.prototype) && provider.validSiteId(id)
    }
    function getPlaceId(id) {
        if (!validSiteId(id)) throw new Error("Invalid site ID")
        return provider.getPlaceId(id)
    }
    return {
        cacheName: provider.cacheName, primarySite: provider.primarySite,
        title: provider.title, shortName: provider.shortName, city: provider.city,
        filters: provider.filters, matchesMode: provider.matchesMode, linePrefix: provider.linePrefix,
        routeBelongsToStop: provider.routeBelongsToStop,
        defaults() {
            const stops = provider.defaults()
            if (!Array.isArray(stops) || !stops.every(s => validSiteId(s.siteId) && provider.validStop(s)))
                throw new Error("Invalid default stops")
            return stops
        },
        stopChoices: provider.stopChoices,
        validSiteId, getPlaceId, getSiteId: provider.getSiteId,
        validStop(stop) {
            return !!stop && validSiteId(stop.siteId) && provider.validStop(stop)
        },
        searchStops(query) {
            return new provider.SearchRequest(query).command()
        },
        readHits(body) {
            return new provider.SearchResponse(body).hits.filter(hit => validSiteId(hit.siteId))
        },
        getDepartures(id) {
            if (!validSiteId(id)) throw new Error("Invalid site ID")
            return new provider.DeparturesRequest(id).command()
        },
        readDepartures(body) {
            return new provider.DeparturesResponse(body).departures
        },
        getAreas(snapshot) {
            return new provider.DeparturesResponse(snapshot.departures).stopsByArea(snapshot.fetchedAt)
        },
        planTrip(from, to) {
            return new provider.JourneyRequest(getPlaceId(from), getPlaceId(to)).command()
        },
        readTrips(body) {
            return new provider.JourneyResponse(body).trips
        }
    }
}
