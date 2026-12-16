"""Load a complete daily Ist-Daten export into raw.railway."""

from __future__ import annotations
import argparse
import csv
import os
from datetime import date
from pathlib import Path

from dotenv import load_dotenv

ROOT = Path(__file__).resolve().parents[1]
COLUMNS = """BETRIEBSTAG FAHRT_BEZEICHNER BETREIBER_ID BETREIBER_ABK BETREIBER_NAME
PRODUKT_ID LINIEN_ID LINIEN_TEXT UMLAUF_ID VERKEHRSMITTEL_TEXT ZUSATZFAHRT_TF
FAELLT_AUS_TF BPUIC HALTESTELLEN_NAME ANKUNFTSZEIT AN_PROGNOSE AN_PROGNOSE_STATUS
ABFAHRTSZEIT AB_PROGNOSE AB_PROGNOSE_STATUS DURCHFAHRT_TF SLOID""".split()


def railway_rows(path: Path, day: str):
    """Stream rail records in database order. Empty CSV fields become SQL NULL."""
    with path.open(encoding="utf-8-sig", newline="") as source:
        reader = csv.reader(source, delimiter=";", strict=True)
        header = next(reader, [])
        if sorted(header) != sorted(COLUMNS):
            raise ValueError(f"Unexpected CSV header: {header}")
        order = [header.index(name) for name in COLUMNS]
        product = header.index("PRODUKT_ID")
        for row in reader:
            if len(row) != len(header):
                raise ValueError(f"Wrong column count on line {reader.line_num}")
            if row[product].strip().lower() != "zug":
                continue
            if row[order[0]] != day:
                raise ValueError(f"Unexpected operating day on line {reader.line_num}")
            yield [row[i] or None for i in order]


def load_day(conn, path: Path, day: str, expected: int | None = None) -> int:
    """Replace only the selected day. Roll back the entire load on error."""
    with conn.transaction(), conn.cursor() as cur:
        cur.execute("CREATE TEMP TABLE incoming (LIKE raw.railway) ON COMMIT DROP")
        with cur.copy("COPY incoming FROM STDIN") as copy:
            for row in railway_rows(path, day):
                copy.write_row(row)

        cur.execute("SELECT count(*) FROM incoming")
        count = cur.fetchone()[0]
        if count == 0 or (expected is not None and count != expected):
            raise ValueError(f"Unexpected train row count: {count}. Check the export.")

        # Serialize the short replacement step, including first imports.
        cur.execute("LOCK TABLE raw.railway IN SHARE ROW EXCLUSIVE MODE")
        cur.execute("SELECT count(*) FROM raw.railway WHERE betriebstag = %s", (day,))
        previous = cur.fetchone()[0]
        if count < previous:
            raise ValueError(f"Refusing to replace {previous} rows with {count}.")

        cur.execute("DELETE FROM raw.railway WHERE betriebstag = %s", (day,))
        cur.execute("INSERT INTO raw.railway SELECT * FROM incoming")
        if cur.rowcount != count:
            raise RuntimeError("Inserted row count differs from incoming count")
    return count


def main() -> None:
    import psycopg

    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("file", type=Path)
    parser.add_argument("--date", required=True, type=date.fromisoformat)
    parser.add_argument("--expected-rows", type=int)
    args = parser.parse_args()
    day = args.date.strftime("%d.%m.%Y")
    load_dotenv(ROOT / ".env")
    with psycopg.connect(
        host="127.0.0.1",
        port=int(os.getenv("POSTGRES_PORT", "5432")),
        dbname="transport",
        user="transport_admin",
        password=os.environ["POSTGRES_PASSWORD"],
    ) as conn:
        count = load_day(conn, args.file, day, args.expected_rows)
    print(f"{day} | raw.railway | {count:,} train records committed")


if __name__ == "__main__":
    main()
