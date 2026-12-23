# Railway network performance

The [network queries](../sql/13_network_performance.sql) report arrival punctuality, measurement coverage and journey cancellations across the railway events in the warehouse. The sample includes cross-border services. Each valid stop arrival has equal weight, regardless of passenger volume.

## Reproduce the analysis

After the [fact load](fact_loading.md), run the anomaly investigation in script 11a, create [the reporting view](../sql/12_create_reporting_layer.sql) and execute the three statements in script 13. The first two report the full period and individual operating days. The third groups events into journeys. All three cover the loaded history.

## Why the reporting view filters timestamps

Of 865,192 measured arrivals from 13–18 December 2026, 88 were at least one hour early. All 88 matched the suspected date offset rule. Another 149 were at least one hour late. The rule retains those late arrivals.

For journey `ch:1:sjyid:100001:31895-607` on 13 December, all six reported arrival dates in the raw table precede their scheduled dates by one day. The offset appears on both sides of midnight. At Biasca the train was scheduled for 14 December at 00:42:00 and reported on 13 December at 00:36:15. The resulting delay of −86,745 seconds would count as punctual and lower the mean.

The cause is unconfirmed. The view flags a measured arrival when its reported date is the previous calendar day and its signed delay is between −90,000 and −82,800 seconds inclusive. Departures use the same test independently. The view keeps every event and leaves source timestamps unchanged. Flagged measurements contribute to anomaly counts and are excluded from delay and punctuality metrics.

## KPI definitions

| Metric | Definition |
|---|---|
| Expected arrivals | Scheduled arrival present, cancellation and pass-through flags both false |
| Measured arrivals | Arrivals that meet the measurement rules in staging |
| Valid arrivals | Measured arrivals without a suspected arrival date offset |
| Measurement coverage | Valid arrivals divided by expected arrivals |
| Punctuality | Valid arrivals with a signed delay below 180 seconds divided by valid arrivals |
| Delay distribution | Mean, median and 95th percentile of valid signed delays in seconds, including early arrivals |
| Affected trips | Distinct operating day and trip ID pairs with at least one cancellation flag, divided by all observed trips for the percentage |

At exactly 180 seconds an arrival is delayed. An invalid arrival has a NULL punctuality flag. Rates with no eligible observations return NULL. Period rates use the underlying counts, so days with more observations carry more weight. Stop counts refer to source location codes, which can include platforms.

## Six-day reference values

The figures below follow from the observed counts and the reporting rule. Compare them with script 13 when reproducing this sample.

| Measure | Expected value |
|---|---:|
| Stop events | 1,098,622 |
| Valid arrivals | 865,104 |
| Punctual arrivals | 810,689 |
| Delayed arrivals | 54,415 |
| Arrival punctuality | 93.71% |
| Observed trips | 94,953 |
| No cancellation flags | 93,023 |
| Partial cancellations | 1,593 |
| Full cancellations | 337 |
| Trips affected | 1,930 (2.03%) |

All 88 flagged arrivals had delays below 180 seconds. Removing them from both numerator and denominator leaves the rounded rate at 93.71%. Compare the unfiltered and valid means to assess the effect on average delay.

A trip is fully cancelled when all observed events are flagged and partially cancelled when only some are flagged. Trips with missing flags are unclassified. Any confirmed cancellation still contributes to the affected count. These categories describe the recorded events. A six-day sample cannot establish a typical weekend pattern.
