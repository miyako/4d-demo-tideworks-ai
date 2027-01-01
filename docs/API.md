# External Public API Integrations — TideWorks

TideWorks integrates **four keyless public HTTP endpoints** across three independent providers using 4D's built-in `4D.HTTPRequest.new($url; $opts).wait($timeoutSec)` client inside `Project/Sources/Classes/ExternalApiService.4dm`.

All responses are parsed, validated, timestamped, and persisted in the `ApiCache` table (`cacheKey`, `provider`, `requestURL`, `fetchedAt`, `statusCode`, `payloadText`, `summaryText`) with resilient offline/cached fallback so harbour operations never stall if internet connectivity drops at the quay.

---

## 1. Integrated Endpoints

| Cache Key | Provider | Endpoint URL | Operational Purpose in TideWorks |
|---|---|---|---|
| `open_meteo_weather` | Open-Meteo Weather API | `https://api.open-meteo.com/v1/forecast?latitude=50.15&longitude=-5.06&current=temperature_2m,wind_speed_10m,wind_gusts_10m,wind_direction_10m,surface_pressure&wind_speed_unit=kn` | Real-time Falmouth / Bluehaven wind speed (knots), wind gusts, direction, air temperature, and barometric pressure. Triggers automatic **35t Travel-Lift High-Wind Caution** whenever gusts exceed **25 kt**. |
| `open_meteo_marine` | Open-Meteo Marine API | `https://marine-api.open-meteo.com/v1/marine?latitude=50.15&longitude=-5.06&current=wave_height,swell_wave_height,wave_period` | Live significant wave height (m), swell height (m), and wave period (s) at harbour approaches, surfaced on the Harbour Overview telemetry card and Harbourmaster Berth Plan PDF. |
| `frankfurter_fx_gbp` | Frankfurter Exchange Rate API (ECB) | `https://api.frankfurter.dev/v1/latest?base=GBP&symbols=EUR,USD,NOK,CHF` | Live GBP conversion rates (`EUR`, `USD`, `NOK`, `CHF`) for foreign-flagged visiting vessels (*SV Belle Etoile* FRA, *SY Nordlys* NOR, *TY Zephyr Pro* CHE, *SY Chesapeake Star* USA) in the Billing & FX preview and top status header. |
| `nager_uk_holidays_2027` | Nager.Date Public Holidays API | `https://date.nager.at/api/v3/PublicHolidays/2027/GB` | Official 2027 UK Bank Holiday dates (`Spring Bank Holiday` May 31, `Summer Bank Holiday`, etc.), driving peak-demand weekend markers on the 14-day SVG Berth Timeline and Harbour Watch status bar. |

---

## 2. Caching, Validation & Offline Resilience

1. **Bounded Timeouts**: Every `4D.HTTPRequest` executes with an explicit timeout (`6s` default) inside `Try ... Catch` blocks.
2. **Schema Validation**: JSON responses are validated (`response.body` / `JSON Parse`) for expected numeric/collection keys (`current.wind_speed_10m`, `current.wave_height`, `rates.EUR`, array of holiday dates) before updating `ApiCache`.
3. **Provenance & Auditability**:
   - Page 1 (*Harbour Overview*) displays the active telemetry source, retrieval timestamp, and HTTP status code (e.g., `Source: Open-Meteo (2027-01-01 09:53:17, HTTP 200)`).
   - Page 7 (*Preferences & API Cache*) exposes the full `ApiCache` provenance table (`Provider`, `HTTP`, `Fetched At`, `Parsed Summary`) alongside a one-click **Fetch Live Open-Meteo, Frankfurter & Nager.Date APIs** refresh button.
4. **Offline Fallback**: Seeded baseline `ApiCache` records ensure deterministic offline startup and headless unit testing (`TEST_Run`), while live refreshes seamlessly overwrite `ApiCache` when online (verified in `docs/evidence/api-run.json` with `statusCode: 200` across all 4 endpoints).
