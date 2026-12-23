# Operator performance

Run [script 14](../sql/14_operator_performance.sql) after creating the stop event reporting view. The script creates `reporting.v_operator_metrics` and returns an overview and a ranked comparison. Both cover the full loaded history. For a different date range, filter stop events before aggregation.

## Which operators qualify?

The overview groups events by operator ID and retains operators without measurements. The ranking requires at least 1,000 valid arrivals and 80% measurement coverage. These project thresholds limit comparisons based on sparse observations. They do not account for differences in routes, stop frequency or operating conditions.

The [network definitions](network_performance.md) apply throughout. Each valid arrival carries equal weight. The benchmark divides total punctual arrivals by total valid arrivals before applying the ranking filters. Differences are expressed in percentage points. Rounding happens after filtering, ranking and subtraction.

## Benchmark check, 13–18 December 2026

| Population | Operators | Punctual arrivals | Valid arrivals | Punctuality |
|---|---:|---:|---:|---:|
| Full network | 54 | 810,689 | 865,104 | 93.71% |
| Ranking subset | 31 | 777,136 | 828,030 | 93.85% |

Filtering before computing the window sums would remove 37,074 valid arrivals from the benchmark. The ranking uses the full network rate in every row.

| Operator ID | Operator | Valid arrivals | Coverage | Punctuality | Difference (pp) |
|---|---|---:|---:|---:|---:|
| 85:11 | SBB | 352,984 | 92.76% | 92.86% | −0.85 |
| 85:33 | BLS (bls) | 87,929 | 99.30% | 95.76% | +2.05 |
| 85:65 | THURBO | 72,906 | 94.64% | 95.13% | +1.42 |

Among qualifying operators, Sihltal-Zürich-Uetliberg-Bahn recorded 99.79% punctuality across 15,896 valid arrivals. This six-day comparison describes recorded stop arrivals. It cannot establish long-term reliability or passenger impact.
