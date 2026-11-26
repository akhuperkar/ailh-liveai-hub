"""Verify the generator schema and shared SQL locally with Spark and Parquet."""
from pathlib import Path
from tempfile import TemporaryDirectory

from pyspark.sql import SparkSession
from spark_lab import TABLES, fixture_frames, queries, query_once

EXPECTED_ROWS = {
    "q01_rolling_customer_spend": 9,
    "q02_monthly_region_mix": 27,
    "q03_branch_product_ranking": 36,
    "q04_customer_concentration": 60,
    "q05_daily_trend_change": 9,
}


def main():
    spark = (
        SparkSession.builder.master("local[2]").appName("ailh-parquet-smoke")
        .config("spark.sql.session.timeZone", "UTC")
        .config("spark.sql.shuffle.partitions", "4")
        .config("spark.ui.enabled", "false")
        .getOrCreate()
    )
    spark.sparkContext.setLogLevel("ERROR")
    try:
        with TemporaryDirectory(prefix="ailh-parquet-") as folder:
            frames = fixture_frames(spark, 92_000, 1_000, 4)
            for name in TABLES:
                path = str(Path(folder, name))
                frames[name].write.parquet(path)
                spark.read.parquet(path).createOrReplaceTempView(name)
            assert spark.table("fact_transactions").count() == 92_000
            for query_id, sql in queries().items():
                trial = query_once(spark, query_id, sql, repeat=0)
                assert trial["row_count"] == EXPECTED_ROWS[query_id], trial["row_count"]
                print(f"{query_id}  {trial['row_count']} rows", flush=True)
            print("Spark Parquet smoke passed for 92,000 facts and all five shared queries", flush=True)
    finally:
        spark.stop()


if __name__ == "__main__":
    main()
