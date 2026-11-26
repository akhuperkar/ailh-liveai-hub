"""SQL row expressions shared by the Spark generator and the offline smoke."""
from pathlib import Path

START_DATE = "2026-08-01"
DAYS = 92
TABLES = ("fact_transactions", "dim_customers", "dim_products", "dim_branches", "dim_dates")
COUNTRIES = ("US", "IN", "SG", "GB")
REGIONS = ("AMER", "APAC", "APAC", "EMEA")
PRODUCTS = ((1, "Cards"), (2, "Payments"), (3, "Deposits"))
FRESHNESS_ROWS = ((1, 1, 1, 60), (2, 1, 2, 40))
FRESHNESS_APPEND = (3, 1, 2, 50)
QUERY_DIRECTORY = Path(__file__).resolve().parents[1] / "sql" / "queries"


def queries():
    """Use the same source files for both engines."""
    return {
        path.stem: path.read_text(encoding="utf-8").strip().removesuffix(";")
        for path in sorted(QUERY_DIRECTORY.glob("q*.sql"))
    }


def customer_expression(column, values, *, numeric=False):
    """Index country, region, or branch by sequential customer ID."""
    variants = " ".join(
        f"WHEN {index} THEN {value if numeric else repr(value)}"
        for index, value in enumerate(values)
    )
    return f"CASE (({column}-1) % 4) {variants} END"


def fact_expressions(customers, date_expression):
    if customers <= 0:
        raise ValueError("Customer count must be positive")
    return (
        "id+1 AS transaction_id",
        f"id%{customers}+1 AS customer_id",
        f"CAST(FLOOR(id/{customers})%3+1 AS INT) AS product_id",
        "CAST(id%4+1 AS INT) AS branch_id",
        f"{date_expression} AS tx_date",
        "CAST((2500 + (id*7919)%122500)/100.0 AS DECIMAL(18,2)) AS amount",
    )
