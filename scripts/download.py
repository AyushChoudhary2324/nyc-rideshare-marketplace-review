"""Download NYC TLC High Volume FHV (Uber/Lyft) trip files + taxi zone lookup.

Usage:
    python scripts/download.py 2024-01 2024-03          # Jan to Mar 2024
    python scripts/download.py 2024-01 2025-06          # 18 months

Files land in data/raw/. Existing files are skipped, so you can re-run safely.
Each month is roughly 400-500 MB of Parquet.
"""
import sys
import urllib.request
from pathlib import Path

BASE = "https://d37ci6vzurychx.cloudfront.net"
RAW = Path(__file__).resolve().parent.parent / "data" / "raw"


def months_between(start: str, end: str):
    y, m = map(int, start.split("-"))
    ey, em = map(int, end.split("-"))
    while (y, m) <= (ey, em):
        yield f"{y:04d}-{m:02d}"
        y, m = (y + 1, 1) if m == 12 else (y, m + 1)


def fetch(url: str, dest: Path):
    if dest.exists() and dest.stat().st_size > 0:
        print(f"skip  {dest.name} (already downloaded)")
        return
    tmp = dest.with_suffix(dest.suffix + ".part")
    print(f"get   {dest.name} ...", flush=True)
    with urllib.request.urlopen(url) as r, open(tmp, "wb") as f:
        while chunk := r.read(1 << 20):
            f.write(chunk)
    tmp.rename(dest)
    print(f"done  {dest.name} ({dest.stat().st_size / 1e6:.0f} MB)")


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    RAW.mkdir(parents=True, exist_ok=True)
    fetch(f"{BASE}/misc/taxi_zone_lookup.csv", RAW / "taxi_zone_lookup.csv")
    for ym in months_between(sys.argv[1], sys.argv[2]):
        name = f"fhvhv_tripdata_{ym}.parquet"
        try:
            fetch(f"{BASE}/trip-data/{name}", RAW / name)
        except Exception as e:  # month not published yet, network error, etc.
            print(f"FAIL  {name}: {e}")


if __name__ == "__main__":
    main()
