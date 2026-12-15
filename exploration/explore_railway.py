"""Profile train records and investigate candidate keys in an Ist-Daten export."""

from argparse import ArgumentParser
from pathlib import Path

import pandas as pd


DATA_DIR = Path(__file__).resolve().parents[1] / "data"
DEFAULT_FILE = DATA_DIR / "2026-12-13_istdaten.csv"
CHUNK_SIZE = 100_000

TRIP_KEY = ["BETRIEBSTAG", "FAHRT_BEZEICHNER"]
STOP_KEY = [*TRIP_KEY, "BPUIC"]
CANDIDATES = (
    ["FAHRT_BEZEICHNER"],
    ["FAHRT_BEZEICHNER", "BPUIC"],
    STOP_KEY,
    [*STOP_KEY, "ANKUNFTSZEIT"],
)


def load_railway_data(file_path: Path, chunk_size: int = CHUNK_SIZE) -> pd.DataFrame:
    """Keep only train records in memory and preserve identifiers as strings."""
    parts = []
    with pd.read_csv(file_path, sep=";", dtype="string", chunksize=chunk_size) as reader:
        for chunk in reader:
            is_train = chunk["PRODUKT_ID"].str.strip().str.lower().eq("zug")
            if is_train.any():
                parts.append(chunk.loc[is_train].copy())

    if not parts:
        raise ValueError(f"No train records found in {file_path}")

    return pd.concat(parts, ignore_index=True)


def railway_summary(df: pd.DataFrame) -> dict[str, int]:
    """Count trips by operating day and journey ID. Flags refer to individual rows."""
    cancelled = df["FAELLT_AUS_TF"].str.strip().str.lower().eq("true")
    passing = df["DURCHFAHRT_TF"].str.strip().str.lower().eq("true")
    real = df["AN_PROGNOSE_STATUS"].str.strip().str.upper().eq("REAL")

    trips = df[TRIP_KEY].dropna().drop_duplicates()
    affected = df.loc[cancelled, TRIP_KEY].dropna().drop_duplicates()

    return {
        "Train records": len(df),
        "Distinct trips with complete IDs": len(trips),
        "Distinct operator IDs": df["BETREIBER_ID"].nunique(),
        "Distinct BPUIC codes": df["BPUIC"].nunique(),
        "Rows with REAL arrival status": int(real.sum()),
        "Rows flagged as cancelled": int(cancelled.sum()),
        "Trips with at least one cancellation flag": len(affected),
        "Rows flagged as pass-through": int(passing.sum()),
    }


def profile_keys(df: pd.DataFrame) -> pd.DataFrame:
    """Count every row in a repeated group, including its first occurrence."""
    results = []
    for columns in CANDIDATES:
        keys = df[columns]
        repeated = keys.duplicated(keep=False)
        results.append({
            "Candidate": " + ".join(columns),
            "Repeated rows": int(repeated.sum()),
            "Repeated groups": len(keys.loc[repeated].drop_duplicates()),
            "Rows with nulls": int(keys.isna().any(axis=1).sum()),
        })
    return pd.DataFrame(results)


def repeated_stops(df: pd.DataFrame) -> pd.DataFrame:
    """Keep repeat visits visible for inspection before choosing a stop key."""
    columns = [*STOP_KEY, "HALTESTELLEN_NAME", "ANKUNFTSZEIT", "ABFAHRTSZEIT"]
    mask = df.duplicated(subset=STOP_KEY, keep=False)
    return df.loc[mask, columns].sort_values(STOP_KEY, kind="stable")


def print_report(df: pd.DataFrame) -> None:
    print("RAILWAY OVERVIEW")
    for label, count in railway_summary(df).items():
        print(f"{label:<44} {count:>10,}")

    operator_columns = ["BETREIBER_ID", "BETREIBER_ABK", "BETREIBER_NAME"]
    operators = df[operator_columns].drop_duplicates().sort_values("BETREIBER_ID")
    print("\nOPERATOR IDS AND LABELS")
    print(operators.to_string(index=False))

    print("\nRECORDS BY TRAIN TYPE")
    print(df["VERKEHRSMITTEL_TEXT"].value_counts(dropna=False).to_string())

    print("\nCANDIDATE KEYS")
    print(profile_keys(df).to_string(index=False))

    stops = repeated_stops(df)
    if not stops.empty:
        print("\nREPEATED STOPS (first 12 rows)")
        print(stops.head(12).to_string(index=False))


def main() -> None:
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("file", nargs="?", type=Path, default=DEFAULT_FILE)
    args = parser.parse_args()
    print_report(load_railway_data(args.file))


if __name__ == "__main__":
    main()