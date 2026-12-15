from collections import Counter
from pathlib import Path

import pandas as pd


DATA_DIR = Path(__file__).resolve().parent.parent / "data"
FILE_PATH = DATA_DIR / "2026-12-13_istdaten.csv"

CHUNK_SIZE = 100_000

ENTITY_COLUMNS = (
    "BETREIBER_ID",
    "BPUIC",
    "FAHRT_BEZEICHNER",
    "LINIEN_ID",
)

CATEGORICAL_COLUMNS = (
    "PRODUKT_ID",
    "AN_PROGNOSE_STATUS",
    "AB_PROGNOSE_STATUS",
)


def profile_dataset(file_path: Path) -> dict:
    """Profile the transport dataset using chunk-based processing."""

    total_rows = 0
    missing_counts = Counter()

    unique_entities = {
        column: set() for column in ENTITY_COLUMNS
    }

    category_counts = {
        column: Counter() for column in CATEGORICAL_COLUMNS
    }

    with pd.read_csv(file_path, sep=";", dtype="string", chunksize=CHUNK_SIZE,) as reader:
        for chunk in reader:
            total_rows += len(chunk)

            # Count missing values across all columns
            missing_counts.update(chunk.isna().sum().to_dict())

            # Collect unique identifiers across chunks
            for column, entity_set in unique_entities.items():
                entity_set.update(chunk[column].dropna().unique())

            # Count categorical values across chunks
            for column, counter in category_counts.items():
                counts = chunk[column].value_counts(dropna=False)
                counter.update(counts.to_dict())

    return {
        "total_rows": total_rows,
        "missing_counts": missing_counts,
        "unique_counts": {
            column: len(values)
            for column, values in unique_entities.items()
        },
        "category_counts": category_counts,
    }


def print_missing_values(
    missing_counts: Counter,
    total_rows: int,
) -> None:
    """Display absolute and relative missing values per column."""

    print("\nMISSING VALUES")
    print(f"{'Column':<25} {'Missing':>12} {'Percentage':>14}")
    print("-" * 53)

    for column, count in missing_counts.items():
        percentage = count / total_rows * 100 if total_rows else 0

        print(
            f"{column:<25} "
            f"{count:>12,} "
            f"{percentage:>13.2f}%"
        )


def print_unique_entities(unique_counts: dict) -> None:
    """Display the number of unique identifiers per entity."""

    print("\nUNIQUE ENTITIES")
    print(f"{'Entity':<25} {'Unique Count':>15}")
    print("-" * 41)

    for column, count in unique_counts.items():
        print(f"{column:<25} {count:>15,}")


def print_category_counts(
    category_counts: dict,
    total_rows: int,
) -> None:
    """Display frequency distributions of categorical columns."""

    for column, counter in category_counts.items():
        print(f"\n{column}")
        print(f"{'Value':<25} {'Records':>12} {'Percentage':>14}")
        print("-" * 53)

        for value, count in counter.most_common():
            label = "<MISSING>" if pd.isna(value) else str(value)
            percentage = count / total_rows * 100 if total_rows else 0

            print(
                f"{label:<25} "
                f"{count:>12,} "
                f"{percentage:>13.2f}%"
            )


def print_profile(profile: dict) -> None:
    """Display the complete dataset profiling report."""

    print("=" * 53)
    print("TRANSPORT DATASET PROFILE")
    print("=" * 53)

    print(f"Total rows:    {profile['total_rows']:,}")
    print(f"Total columns: {len(profile['missing_counts'])}")

    print_missing_values(
        profile["missing_counts"],
        profile["total_rows"],
    )

    print_unique_entities(profile["unique_counts"])

    print_category_counts(
        profile["category_counts"],
        profile["total_rows"],
    )


def main() -> None:
    profile = profile_dataset(FILE_PATH)
    print_profile(profile)


if __name__ == "__main__":
    main()