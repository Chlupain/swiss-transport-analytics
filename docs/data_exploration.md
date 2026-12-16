# Swiss public transport data profile

**13 December 2026 · Sunday · 1,678,245 rows · 22 columns**

## Reproduce the profile

Place `2026-12-13_istdaten.csv` in the local `data/` directory and run the [profiling script](../exploration/explore_transport.py) from the repository root.

```bash
python exploration/explore_transport.py
```

The script reads semicolon-separated fields as strings in chunks of 100,000 rows. Percentages in the all-mode profile use the full row count. The railway section states its own denominators.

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

## Railway overview

The first version of the dashboard focuses on trains. Bus records account for nearly 80% of the full export, so the overall status distribution tells us little about the availability of measured train arrivals.

Run the [railway profiling script](../exploration/explore_railway.py) on the same file. It selects records where `PRODUKT_ID` equals `zug` after trimming whitespace and converting to lowercase.

```bash
python exploration/explore_railway.py data/2026-12-13_istdaten.csv
```

| Metric | Count |
|---|---:|
| Train records | 168,230 |
| Distinct trips by operating day and journey ID | 14,449 |
| Distinct operator IDs | 52 |
| Distinct BPUIC codes | 2,230 |
| Train types | 18 |
| Rows with REAL arrival status | 133,433 |
| Rows flagged as cancelled | 1,704 |
| Trips with at least one cancellation flag | 378 |
| Rows flagged as pass-through | 23 |

Of the 168,230 train records, 79.32% have a `REAL` arrival status. This denominator includes stops without a scheduled arrival. To measure arrival coverage, first exclude cancellations, pass-throughs and rows without a valid scheduled arrival. Then check how many remaining rows have both a `REAL` status and a valid reported arrival time.

The 1,704 cancellation flags affect 378 of the 14,449 trips (2.62%). A single flag is enough to count a trip as affected. Determining how many trips were fully cancelled requires a separate check across all their stops.

### Operator identification

The 52 operator IDs map to 46 distinct pairs of abbreviations and names. For example, `80:800693` and `80:800694` share the same abbreviation and name. Keep `BETREIBER_ID` as the source identifier when joining operator data because grouping by name alone would merge distinct IDs.

### Candidate keys for stop events

One trip can serve the same stop more than once. The table counts every row in a repeated group, including the first occurrence. A row counts as incomplete if any candidate field is missing.

| Candidate fields | Repeated rows | Repeated groups | Incomplete rows |
|---|---:|---:|---:|
| `FAHRT_BEZEICHNER` | 168,230 | 14,449 | 0 |
| `FAHRT_BEZEICHNER`, `BPUIC` | 76 | 38 | 0 |
| `BETRIEBSTAG`, `FAHRT_BEZEICHNER`, `BPUIC` | 76 | 38 | 0 |
| `BETRIEBSTAG`, `FAHRT_BEZEICHNER`, `BPUIC`, `ANKUNFTSZEIT` | 0 | 0 | 14,450 |

On 13 December, journey `ch:1:sjyid:100008:plan1:11` lists Monthey-En Place (`8501229`) at both 07:21 and 07:31. Deduplicating on operating day, journey ID and BPUIC would discard one of these scheduled visits.

Adding scheduled arrival time distinguishes all rows in this file, but 14,450 rows lack that field. None of the four candidates qualifies as a primary key. Adding the operating day cannot distinguish records within this single-day sample.

## SQL-based business key validation

The initial profiling showed that scheduled arrival times
were missing in 14,450 railway records, preventing their
direct use as part of a primary key.

To address this issue, the following composite business
key was evaluated in PostgreSQL:

- Operating date
- Journey identifier
- Stop identifier
- Scheduled event time

The scheduled event time is derived using
\`COALESCE(ankunftszeit, abfahrtszeit)\`, allowing the
scheduled departure time to serve as a fallback when
the scheduled arrival time is missing.

### Validation results

| Validation check | Result |
|---|---:|
| Incomplete key combinations | 0 |
| Duplicate key combinations | 0 |

The proposed business key was complete and unique across
all 168,230 railway records from 13 December 2026.

Further validation across multiple operating days and
after timestamp conversion is required before enforcing
a unique constraint.
