# Swiss public transport data profile

**13 December 2026 · Sunday · 1,678,245 rows · 22 columns**

## Reproduce the profile

Place `2026-12-13_istdaten.csv` in the local `data/` directory and run the [profiling script](../exploration/explore_transport.py) from the repository root.

```bash
python exploration/explore_transport.py
```

The script reads semicolon-separated fields as strings in chunks of 100,000 rows. All percentages below use the full row count as their denominator.

## Transport types

| Raw product label | Rows | Share |
|---|---:|---:|
| Bus | 1,326,933 | 79.07% |
| Tram | 171,683 | 10.23% |
| Zug | 168,230 | 10.02% |
| BUS | 6,316 | 0.38% |
| Metro | 3,235 | 0.19% |
| Zahnradbahn | 1,336 | 0.08% |
| Schiff | 512 | 0.03% |

Preserve original labels in the raw layer. Trimming whitespace and normalizing case in staging would combine the two bus labels into 1,333,249 records.

## Identifier coverage

| Field | Distinct values | Missing |
|---|---:|---:|
| BETREIBER_ID | 139 | 0 |
| BPUIC | 37,960 | 0 |
| FAHRT_BEZEICHNER | 98,392 | 0 |
| LINIEN_ID | 13,808 | 0 |

Keep identifiers as text. The [source documentation](https://opentransportdata.swiss/de/cookbook/historic-and-statistics-cookbook/actual-data/) describes several BPUIC formats, including platform-level identifiers. A station may have multiple codes. Before defining a unique constraint, inspect repeated combinations of operating day, journey ID and BPUIC for legitimate repeat visits.

## Missing values

| Field | Missing | Share |
|---|---:|---:|
| UMLAUF_ID | 889,702 | 53.01% |
| HALTESTELLEN_NAME | 551 | 0.03% |
| ANKUNFTSZEIT | 98,241 | 5.85% |
| AN_PROGNOSE | 115,049 | 6.86% |
| AN_PROGNOSE_STATUS | 98,047 | 5.84% |
| ABFAHRTSZEIT | 98,332 | 5.86% |
| AB_PROGNOSE | 115,304 | 6.87% |
| AB_PROGNOSE_STATUS | 98,088 | 5.84% |
| SLOID | 25,280 | 1.51% |

The other 13 columns had no missing values under the parser settings. Check whether missing times occur at journey endpoints before treating them as errors.

## Arrival and departure status

| Status | Arrivals | Departures |
|---|---:|---:|
| REAL | 1,501,211 | 1,501,264 |
| Missing | 98,047 | 98,088 |
| PROGNOSE | 52,638 | 53,943 |
| UNBEKANNT | 15,545 | 14,342 |
| GESCHAETZT | 10,804 | 10,608 |

Each status distribution and the product distribution independently sum to 1,678,245. The 89.45% share of REAL arrival statuses covers all modes. Rail-specific coverage requires a separate calculation.

