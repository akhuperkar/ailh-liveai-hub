"""Recompute results.csv from the sanitized, per-execution measurements."""
from __future__ import annotations

import argparse
import csv
from pathlib import Path
from statistics import median

ROOT = Path(__file__).resolve().parent
COHORTS = {"spark_s2": {0, 1, 2, 3}, "hub136_full_cache": {0, 1, 2, 3}, "hub128_prepared_mv": {1, 2, 3}}


def summarize(path):
    grouped = {}
    with path.open(newline="", encoding="utf-8") as source:
        for row in csv.DictReader(source):
            cohort = row["cohort"]
            repeat = int(row["repeat"])
            elapsed = float(row["elapsed_seconds"])
            key = (row["query_id"], cohort)
            trials = grouped.setdefault(key, {})
            if cohort not in COHORTS or repeat in trials or not 0 < elapsed < float("inf"):
                raise ValueError(f"Invalid timing observation for {key}")
            trials[repeat] = (elapsed, int(row["returned_rows"]))

    result = []
    query_ids = sorted({query_id for query_id, _ in grouped})
    if len(query_ids) != 5:
        raise ValueError("Expected exactly five query IDs")
    for query_id in query_ids:
        timings = {}
        counts = set()
        for cohort, repeats in COHORTS.items():
            trials = grouped[(query_id, cohort)]
            if set(trials) != repeats:
                raise ValueError(f"Incomplete repeat coverage for {query_id} / {cohort}")
            counts.update(count for _, count in trials.values())
            timings[cohort] = median(seconds for r, (seconds, _) in trials.items() if r > 0)
        if len(counts) != 1:
            raise ValueError(f"Recorded result counts disagree for {query_id}")
        baseline = timings["spark_s2"]
        lake = timings["hub136_full_cache"]
        mv = timings["hub128_prepared_mv"]
        result.append({
            "query_id":query_id,
            "returned_rows":counts.pop(),
            "spark_s2_first_s":f'{grouped[(query_id,"spark_s2")][0][0]:.6f}',
            "spark_s2_median_s":f"{baseline:.6f}",
            "hub136_full_cache_first_s":f'{grouped[(query_id,"hub136_full_cache")][0][0]:.6f}',
            "hub136_full_cache_median_s":f"{lake:.6f}",
            "spark_over_full_cache_x":f"{baseline/lake:.6f}",
            "hub128_prepared_mv_median_s":f"{mv:.6f}",
            "spark_over_prepared_mv_x":f"{baseline/mv:.6f}",
        })
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true", help="Verify the committed results")
    args = parser.parse_args()
    rows = summarize(ROOT / "observations.csv")
    path = ROOT / "results.csv"
    if args.check:
        with path.open(newline="", encoding="utf-8") as f:
            if list(csv.DictReader(f)) != [{k:str(v) for k,v in row.items()} for row in rows]:
                raise SystemExit("results.csv differs from the supplied observations")
        print(f"Reconciled {len(rows)} query summaries")
    else:
        with path.open("w", newline="", encoding="utf-8") as f:
            writer = csv.DictWriter(f, fieldnames=list(rows[0]), lineterminator='\n')
            writer.writeheader()
            writer.writerows(rows)


if __name__ == "__main__":
    main()
