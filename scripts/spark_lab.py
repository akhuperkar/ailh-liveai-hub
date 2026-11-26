"""Generate synthetic Iceberg tables and measure the shared Spark SQLs."""
from __future__ import annotations

import argparse
import hashlib
import json
import os
from datetime import datetime, timezone
from pathlib import Path
from statistics import median
import sys
from time import perf_counter
from urllib.parse import urlparse

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
from data.fixture import (  # noqa: E402
    COUNTRIES, DAYS, FRESHNESS_APPEND, FRESHNESS_ROWS, PRODUCTS, REGIONS,
    START_DATE, TABLES, customer_expression, fact_expressions, queries,
)

ICEBERG_RUNTIME = "org.apache.iceberg:iceberg-spark-runtime-3.5_2.12:1.10.0"
NAMESPACE = "lab.bench"
EVENTS = f"{NAMESPACE}.iceberg_events"


def open_spark(warehouse, master="local[2]", jar=None):
    from pyspark.sql import SparkSession

    uri = warehouse if urlparse(warehouse).scheme else Path(warehouse).resolve().as_uri()
    builder = (
        SparkSession.builder.master(master).appName("live-ailh-lab")
        .config("spark.sql.extensions", "org.apache.iceberg.spark.extensions.IcebergSparkSessionExtensions")
        .config("spark.sql.catalog.lab", "org.apache.iceberg.spark.SparkCatalog")
        .config("spark.sql.catalog.lab.type", "hadoop")
        .config("spark.sql.catalog.lab.warehouse", uri)
        .config("spark.sql.session.timeZone", "UTC")
        .config("spark.sql.ansi.enabled", "true")
        .config("spark.sql.shuffle.partitions", "8" if master.startswith("local") else "200")
    )
    if jar:
        runtime = Path(jar).expanduser().resolve(strict=True)
        builder = builder.config("spark.jars", str(runtime))
    else:
        builder = builder.config("spark.jars.packages", ICEBERG_RUNTIME)
    return builder.getOrCreate()


def fixture_frames(spark, rows, customers, partitions):
    """Build the typed source rows before choosing a storage format."""
    from pyspark.sql import functions as F

    if min(rows, customers, partitions) <= 0:
        raise ValueError("Rows, customers, and partitions must be positive")
    date_expr = f"date_add(DATE '{START_DATE}',CAST(FLOOR(id/{customers})%{DAYS} AS INT))"
    return {
        "dim_customers": spark.range(1, customers + 1).selectExpr(
            "id AS customer_id",
            f"{customer_expression('id', COUNTRIES)} AS country",
            f"{customer_expression('id', REGIONS)} AS region",
            "CAST((id-1)%4+1 AS INT) AS branch_id",
        ),
        "dim_products": spark.createDataFrame(PRODUCTS, "product_id INT, category STRING"),
        "dim_branches": spark.createDataFrame(tuple(enumerate(COUNTRIES, 1)), "branch_id INT, country STRING"),
        "dim_dates": spark.range(DAYS).select(
            F.date_add(F.lit(START_DATE).cast("date"), F.col("id").cast("int")).alias("date_value")
        ),
        "fact_transactions": spark.range(rows, numPartitions=partitions).selectExpr(
            *fact_expressions(customers, date_expr)
        ),
        "iceberg_events": spark.createDataFrame(
            FRESHNESS_ROWS, "event_id BIGINT, account_id BIGINT, day_no INT, amount BIGINT"
        ),
    }


def generate(spark, rows, customers, partitions):
    from pyspark.sql import functions as F

    frames = fixture_frames(spark, rows, customers, partitions)
    spark.sql(f"CREATE NAMESPACE IF NOT EXISTS {NAMESPACE}")
    names = [f"{NAMESPACE}.{name}" for name in frames]
    existing = [name for name in names if spark.catalog.tableExists(name)]
    if existing:
        raise ValueError("Existing lab tables. Choose a new warehouse or use its saved manifest.")

    for name, frame in frames.items():
        writer = frame.writeTo(f"{NAMESPACE}.{name}").using("iceberg")
        if name == "fact_transactions":
            writer = writer.partitionedBy(F.days("tx_date")).tableProperty(
                "write.target-file-size-bytes", "134217728"
            )
        writer.tableProperty("format-version", "2").create()

    manifest = {
        "fact_rows_requested": rows,
        "customers": customers,
        "spark_version": spark.version,
        "tables": {name: table_state(spark, name) for name in names},
    }
    if manifest["tables"][f"{NAMESPACE}.fact_transactions"]["row_count"] != rows:
        raise RuntimeError("Generated fact row count differs from the requested count")
    return manifest

def table_state(spark, table):
    snapshot = spark.sql(
        f"SELECT snapshot_id, committed_at FROM {table}.snapshots "
        "ORDER BY committed_at DESC LIMIT 1"
    ).first()
    files = spark.sql(
        f"SELECT COUNT(*) AS files, SUM(record_count) AS rows, "
        f"SUM(file_size_in_bytes) AS bytes FROM {table}.files WHERE content=0"
    ).first()
    return {
        "snapshot_id": str(snapshot.snapshot_id),
        "data_files": files.files,
        "row_count": files.rows,
        "data_file_bytes": files.bytes,
    }


def bind_snapshot(spark, manifest):
    """Verify and bind five source tables to the saved snapshot IDs."""
    for alias in TABLES:
        physical = f"{NAMESPACE}.{alias}"
        expected = manifest["tables"][physical]
        if table_state(spark, physical) != expected:
            raise RuntimeError(f"Frozen benchmark input changed for {alias}")
        view = spark.read.option("snapshot-id", expected["snapshot_id"]).table(physical)
        if spark.catalog.isCached(physical):
            raise RuntimeError(f"A Spark cache is active for {alias}")
        view.createOrReplaceTempView(alias)
        if spark.catalog.isCached(alias):
            raise RuntimeError(f"A Spark cache is active for the {alias} view")


def query_once(spark, query_id, sql, repeat, clock=perf_counter):
    started = datetime.now(timezone.utc).isoformat()
    start = clock()
    frame = spark.sql(sql)
    rows = [row.asDict(recursive=True) for row in frame.collect()]
    elapsed = clock() - start
    finished = datetime.now(timezone.utc).isoformat()
    return {
        "engine": "spark",
        "query_id": query_id,
        "repeat": repeat,
        "observation_kind": "first_entry" if repeat == 0 else "subsequent",
        "seconds": round(elapsed, 9),
        "row_count": len(rows),
        "rows": rows,
        "started_utc": started,
        "finished_utc": finished,
        "sql_sha256": hashlib.sha256(sql.encode()).hexdigest(),
        "timing_scope": "Spark driver SQL execution through complete collect and row conversion",
        "executed_plan": frame._jdf.queryExecution().executedPlan().toString(),
    }


def measure(spark, manifest, repeats=3):
    if repeats < 1:
        raise ValueError("Request at least one subsequent execution")
    bind_snapshot(spark, manifest)
    statements = list(queries().items())
    trials = []
    for repeat in range(repeats + 1):
        order = statements if repeat % 2 == 0 else reversed(statements)
        for query_id, sql in order:
            trials.append(query_once(spark, query_id, sql, repeat))
    for alias in TABLES:
        name = f"{NAMESPACE}.{alias}"
        if table_state(spark, name) != manifest["tables"][name]:
            raise RuntimeError(f"Frozen benchmark input changed during the run for {alias}")
    return trials


def summarize(trials):
    query_ids = sorted({trial["query_id"] for trial in trials})
    return [
        {
            "query_id": query_id,
            "first_s": next(t["seconds"] for t in trials if t["query_id"] == query_id and t["repeat"] == 0),
            "median_subsequent_s": median(
                t["seconds"] for t in trials if t["query_id"] == query_id and t["repeat"] > 0
            ),
            "row_count": next(t["row_count"] for t in trials if t["query_id"] == query_id),
        }
        for query_id in query_ids
    ]


def append_event(spark):
    """Repeatable isolated proof. A second append is rejected."""
    before = table_state(spark, EVENTS)
    values = [tuple(row) for row in spark.table(EVENTS).orderBy("event_id").collect()]
    if values != list(FRESHNESS_ROWS):
        raise RuntimeError("Freshness fixture is already changed or mismatched. Start with a new warehouse.")
    spark.createDataFrame([FRESHNESS_APPEND], spark.table(EVENTS).schema).writeTo(EVENTS).append()
    after = table_state(spark, EVENTS)
    if after["snapshot_id"] == before["snapshot_id"] or after["row_count"] != 3:
        raise RuntimeError("Freshness append did not produce the expected Iceberg commit")
    return {"before": before, "after": after}


def write_json(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("x", encoding="utf-8") as output:
        json.dump(value, output, default=str, indent=2, allow_nan=False)
        output.write("\n")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--warehouse", default=str(ROOT / ".work" / "warehouse"))
    parser.add_argument("--master", default="local[2]")
    parser.add_argument("--iceberg-jar", default=os.environ.get("ICEBERG_SPARK_JAR"))
    actions = parser.add_subparsers(dest="action", required=True)
    generate_arguments = actions.add_parser("generate")
    generate_arguments.add_argument("--rows", type=int, default=92_000)
    generate_arguments.add_argument("--customers", type=int, default=1_000)
    generate_arguments.add_argument("--partitions", type=int, default=4)
    generate_arguments.add_argument("--manifest", type=Path, default=ROOT / ".work" / "manifest.json")
    benchmark = actions.add_parser("benchmark")
    benchmark.add_argument("--manifest", type=Path, default=ROOT / ".work" / "manifest.json")
    benchmark.add_argument("--output", type=Path, default=ROOT / ".work" / "spark-observations.json")
    benchmark.add_argument("--repeats", type=int, default=3)
    actions.add_parser("append-event")
    args = parser.parse_args()
    output = args.manifest if args.action == "generate" else getattr(args, "output", None)
    if output and output.exists():
        parser.error("Output already exists. Select a new output path.")

    spark = open_spark(args.warehouse, args.master, args.iceberg_jar)
    try:
        if args.action == "generate":
            manifest = generate(spark, args.rows, args.customers, args.partitions)
            write_json(args.manifest, manifest)
            print(f"Created {args.rows:,} synthetic facts and a two-event freshness fixture")
        elif args.action == "benchmark":
            manifest = json.loads(args.manifest.read_text(encoding="utf-8"))
            trials = measure(spark, manifest, args.repeats)
            write_json(args.output, {"manifest": manifest, "trials": trials})
            print(json.dumps(summarize(trials), indent=2))
        else:
            print(json.dumps(append_event(spark), indent=2))
    finally:
        spark.stop()


if __name__ == "__main__":
    main()
