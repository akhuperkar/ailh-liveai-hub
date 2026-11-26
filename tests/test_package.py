"""Checks for the bench evidence and the public package's core contract."""
import ast
import csv
import json
from pathlib import Path
import re
import unittest

from benchmark.summarize import summarize
from data.fixture import queries

ROOT = Path(__file__).resolve().parents[1]


class PackageTests(unittest.TestCase):
    def test_observation_ratios_match_csv(self):
        with (ROOT / "benchmark/results.csv").open(newline="") as f:
            saved = list(csv.DictReader(f))
        actual = summarize(ROOT / "benchmark/observations.csv")
        self.assertEqual(saved, [{k: str(v) for k, v in r.items()} for r in actual])
        self.assertEqual(sum(float(r["spark_over_full_cache_x"]) > 1 for r in actual), 4)
        self.assertAlmostEqual(float(actual[-1]["spark_over_full_cache_x"]), 4.752602, places=6)

    def test_native_cache_activity_covers_exact_query_repeats(self):
        with (ROOT / "benchmark/native-cache-operators.csv").open(newline="") as f:
            operators = list(csv.DictReader(f))
        keys = {(r["query_id"], int(r["repeat"])) for r in operators}
        self.assertEqual(len(operators), 20)
        self.assertEqual(keys, {(query_id, r) for query_id in queries() for r in range(4)})
        self.assertTrue(all(int(r["starts"]) > 0 and int(r["output_rows"]) > 0 for r in operators))

    def test_notebook_calls_public_generator_and_python_parses(self):
        nb = json.loads((ROOT / "notebooks/spark-benchmark.ipynb").read_text())
        code = "\n".join(
            "".join(cell["source"]) for cell in nb["cells"] if cell["cell_type"] == "code"
        )
        ast.parse(code)
        self.assertIn("generate(spark,", code)
        self.assertIn("measure(spark,", code)
        self.assertNotIn("metadata.json", code)

    def test_shared_fixture_and_five_sql_names(self):
        self.assertEqual(
            {q.split("_")[0] for q in queries()}, {"q01", "q02", "q03", "q04", "q05"}
        )
        for path in sorted((ROOT / "sql/queries").glob("*.sql")):
            name = path.name
            self.assertIn(name, (ROOT / "sql/07-run-benchmark.sql").read_text())
        source = (ROOT / "sql/02c-rewrite-proof.sql").read_text()
        start = source.index("source_stmt=>q'[") + len("source_stmt=>q'[")
        end = source.index("]'", start)
        same_query = (ROOT / "sql/02d-daily-query.sql").read_text().strip().removesuffix(";")
        self.assertEqual(source[start:end].strip(), same_query)

    def test_relative_markdown_links(self):
        for file in ROOT.rglob("*.md"):
            relative_file = file.relative_to(ROOT)
            if relative_file.parts[0].startswith("."):
                continue
            for href in re.findall(r"\]\(([^)]+)\)", file.read_text()):
                if href.startswith(("https://", "#")):
                    continue
                self.assertTrue((file.parent/href.split("#",1)[0]).exists(), f"{relative_file}: {href}")


if __name__ == "__main__":
    unittest.main()
