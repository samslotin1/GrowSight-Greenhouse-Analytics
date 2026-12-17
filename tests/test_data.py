import csv
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]


def load_csv(name):
    with (ROOT / name).open(newline="", encoding="utf-8") as f:
        return list(csv.DictReader(f))


class DatasetTests(unittest.TestCase):
    def setUp(self):
        self.source = load_csv("growsight_generated_batches.csv")
        self.enriched = load_csv("growsight_with_weather.csv")

    def test_canonical_batch_count_and_unique_keys(self):
        self.assertEqual(len(self.source), 150)
        self.assertEqual(len({r["batch_id"] for r in self.source}), 150)

    def test_loss_rates_and_valid_counts(self):
        for r in self.source:
            planted = int(r["plants_planted"])
            lost = int(r["plants_lost"])
            self.assertGreater(planted, 0)
            self.assertGreaterEqual(lost, 0)
            self.assertLessEqual(lost, planted)
        rates = [100 * int(r["plants_lost"]) / int(r["plants_planted"]) for r in self.source]
        self.assertEqual(sum(x >= 10 for x in rates), 33)
        self.assertAlmostEqual(sum(rates) / len(rates), 7.60, places=2)

    def test_enrichment_never_changes_original_measurements(self):
        self.assertEqual(len(self.enriched), len(self.source))
        indexed = {r["batch_id"]: r for r in self.enriched}
        self.assertEqual(len(indexed), len(self.source))
        for original in self.source:
            with self.subTest(batch=original["batch_id"]):
                joined = indexed[original["batch_id"]]
                self.assertEqual(original, {k: joined[k] for k in original})
                for field in ("outside_temperature_c", "precipitation_mm", "outside_humidity_percent"):
                    self.assertNotEqual(joined[field], "")
                    float(joined[field])
                self.assertTrue(0 <= float(joined["outside_humidity_percent"]) <= 100)


if __name__ == "__main__":
    unittest.main()
