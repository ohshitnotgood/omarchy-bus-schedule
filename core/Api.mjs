// Select the city here. No provider imports belong in the UI or service.
import * as provider from "./stockholm-sl/index.mjs"
import { createApi } from "./Transit.mjs"

export const api = createApi(provider)

// Stable public names for consumers that need the provider models directly.
export const DepartureRequest = provider.DeparturesRequest
export const DepartureResponse = provider.DeparturesResponse
export const StopSearchRequest = provider.SearchRequest
export const StopSearchResponse = provider.SearchResponse
export const TripRequest = provider.JourneyRequest
export const TripResponse = provider.JourneyResponse
export const getPlaceId = api.getPlaceId
export const getSiteId = api.getSiteId
