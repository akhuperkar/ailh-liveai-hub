# Benchmark methodology

The recorded comparison used five analytical SQLs on a frozen synthetic Iceberg dataset. The facts span 1 Aug to 1 Nov 2026, with the upper bound exclusive. Fact population was 1,010,000,000 rows across 92 Parquet data files, about 3.24 GB compressed. The population and file sizes describe the source. Execution plans supply per-query evidence.

## Recorded comparisons

| Cohort | Configuration | Timing population |
|---|---|---|
| Spark S2, 14 Nov | 4 workers × 8 OCPUs plus 2 driver OCPUs. 544 GB provisioned memory and 64 executor slots. No persisted Spark table or DataFrame cache. | First entry and three later executions for each query. |
| Hub136 full cache, 18 Nov | 136 ECPUs, MEDIUM concurrency 1, DLA OFF, complete fact and dimension cache. | First entry and three later executions for each query. |
| Hub128 prepared MV, 17 Nov | 128 ECPUs, DLA OFF, precomputed query outputs. | Three reads of each prepared MV. |
| Paired rewrite, 23 Nov | Small committed-change fixture. Identical Oracle SQL, first against Iceberg and then using validated text-match equivalence under TRUSTED. | One executed-plan pair after an atomic complete refresh. |

Spark S2 and Hub136 used 34 OCPUs to 136 ECPUs as a sizing reference. It expresses the chosen allocation comparison. Physical CPU, memory, and hourly cost equivalence require separate evidence. The dates differ, and the result sets were checked against the same frozen inputs. [Run context and Spark settings](run-context.json)

Compute the speedup as the Spark median divided by the comparison median. Exclude the first entry from the three-repeat median. First entry is an observation label. OS, storage, and runtime state were retained. Spark timing covered the driver's execute, full collect, and row conversion. Oracle timing covered the query through complete fetch. Population, MV build and refresh, plan capture, and service start have their own timing boundaries.

### Verify the cache result

Use the executed SQL Monitor report for the exact execution. Identify the fact cache object and verify its measured starts and output. The initial collector's selected counters covered 15 of 20 executions. The post-run read of the exact native XML reports verified positive fact-cache activity on all 20. The [sanitized operator rows](native-cache-operators.csv) preserve those counters and the fact operator's actual DOP. Q03's fact operator reports DOP 22 in these extracts. The other queries reached 68, with individual captures spanning DOP 23–68. Treat row-source counts as observed at report capture time. This is an observation about those plans. Diagnosing the duration requires evidence on the full query, including joins, shuffle, and resource waits.

The 838.57 s cache construction and validation and the 2.12 GB cache were recorded separately. Q03's repeat median was 41.79 s against Spark's 40.30 s. Report it alongside the four queries that improved. [Oracle Lake Cache and monitoring](https://docs.oracle.com/en-us/iaas/autonomous-database-serverless/doc/improve-application-performance-with-lake-cache.html)

### Verify the MV result

The five prepared-result reads used a different Hub shape and ran from 0.757 s to 0.841 s. The ratios to the historical Spark medians ranged from 43.68× to 55.18×. The original five builds took 274 s in aggregate. Report the [build and complete refresh work](run-context.json) alongside those medians.

For the small fixture, the Oracle direct and rewrite runs returned the same rows. The executed access path changed from external table to materialized view. The paired ratio was 9.21× (4.049 s ÷ 0.440 s when rounded). Complete refresh took 2.29 s and changed day two from 40 to 90. [Freshness and rewrite checkpoints](freshness-rewrite.json)

## Recalculate the published values

```sh
python3 benchmark/summarize.py --check
```

The script reads the [55 observations](observations.csv), checks the expected cohort and repeat coverage, and recalculates [results.csv](results.csv). The original run exports validated result parity. The public CSV retains returned row counts. To validate a rerun, compare values and types on both engines as described below.

## Rerun in your environment

1. Generate a fixture and record table snapshots, file list and size, schema, exact query versions, and planned compute. Select a single date range and identical projection and filters per query. Confirm both engines resolve the same files.
2. Use the Spark notebook or CLI. Start an Oracle MEDIUM worksheet with the same SQL files. Capture execution through complete fetch and save actual rows. Keep session variables, stats, and concurrency fixed for the direct and cached runs. Label the measurement boundaries.
3. Check ordered keys and row counts. Compare integer and currency totals exactly after normalizing decimal types. Use a documented tolerance for non-currency derived averages. Investigate discrepancies before producing ratios.
4. Collect first entry and three subsequent repeats per query and scenario. Alternate query order across passes when practical. Keep failed observations, first-entry values, and capacity separate. Profile end-to-end latency apart from measured elapsed time.
5. Use SQL Monitor or actual cursor statistics to identify the executed operator and DOP. Document cache coverage and population time. For DLA, capture worker activity attributable to that execution before drawing a conclusion.
6. Start with the small fixture. Record any scale, file layout, configuration, or version differences before comparing results to the historical set.
