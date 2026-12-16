import csv
import unittest
from pathlib import Path
from tempfile import TemporaryDirectory

from pipeline.load_railway import COLUMNS, railway_rows


class RailwayCSVTest(unittest.TestCase):
    def setUp(self):
        tmp = TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.path = Path(tmp.name) / "sample.csv"

    def write(self, records):
        with self.path.open("w", encoding="utf-8-sig", newline="") as stream:
            writer = csv.DictWriter(stream, fieldnames=COLUMNS[::-1], delimiter=";")
            writer.writeheader()
            for product, time in records:
                writer.writerow(dict(BETRIEBSTAG="13.12.2026", PRODUKT_ID=product,
                                     BPUIC="001", HALTESTELLEN_NAME="Zürich; HB",
                                     ANKUNFTSZEIT=time, FAHRT_BEZEICHNER="abc"))

    def test_filter_reorder_and_preserve_repeat_visits(self):
        self.write([(" Zug ", ""), ("Bus", ""), ("ZUG", "13.12.2026 10:10")])
        rows = list(railway_rows(self.path, "13.12.2026"))
        self.assertEqual(len(rows), 2)
        self.assertEqual(rows[0][12:15], ["001", "Zürich; HB", None])
        self.assertEqual(rows[1][14], "13.12.2026 10:10")

    def test_wrong_day(self):
        self.write([("Zug", "")])
        with self.assertRaises(ValueError):
            list(railway_rows(self.path, "14.12.2026"))

    def test_wrong_header(self):
        self.path.write_text("BETRIEBSTAG;BPUIC\n", encoding="utf-8")
        with self.assertRaises(ValueError):
            list(railway_rows(self.path, "13.12.2026"))
