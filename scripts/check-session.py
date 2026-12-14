"""Inspect the phone's JSON Lines export using only the Python standard library."""
import argparse
import sys
import json
import math
from pathlib import Path


def inspect(path):
    streams = {k: [] for k in ("accel", "gyro", "mag", "motion")}
    start = stop = None
    elapsed = 0
    for number, line in enumerate(path.open("rb"), 1):
        if not line.endswith(b"\n"):
            print("Ignored incomplete final row")
            break
        row = json.loads(line)
        name, t = row["type"], row["t"]
        if number == 1:
            if name != "start" or row["info"]["schema"] != 1:
                raise ValueError("Expected a ZeroTrack schema 1 start row")
            start = row["wall"]
        if not math.isfinite(t) or t < 0 or stop is not None:
            raise ValueError(f"Unexpected row {number}")
        elapsed = max(elapsed, t)
        if name in streams:
            values = row["values"]
            if len(values) != (10 if name == "motion" else 3) or not all(map(math.isfinite, values)):
                raise ValueError(f"Invalid {name} values on row {number}")
            streams[name].append(t)
        elif name == "stop":
            stop = row["wall"]
            elapsed = max(elapsed, stop - start)
            if abs((stop - start) - t) > 1:
                print("Warning: clock mismatch, check for suspension or a clock change")
        elif name != "start":
            print(f"{t:8.2f} s   {name}   {row.get('note', '')}")

    if start is None:
        raise ValueError("No session header")
    print("Finished" if stop is not None else "Interrupted", f"· {elapsed:.2f} s")
    ok = stop is not None
    for name, times in streams.items():
        gaps = [b-a for a, b in zip([0] + times, times + [elapsed])]
        gap = max(gaps)
        disordered = sum(b <= a for a, b in zip(times, times[1:]))
        rate = len(times) / elapsed if elapsed else 0
        print(f"{name:7s} {len(times):7d} samples  {rate:6.1f} Hz  max gap {gap:7.3f} s  "
              f"non-increasing {disordered}")
        if name in ("accel", "gyro") and (len(times) < 2 or gap > 0.25 or disordered):
            ok = False
    return ok


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("log", type=Path)
    args = parser.parse_args()
    try:
        healthy = inspect(args.log)
    except (OSError, KeyError, ValueError, TypeError) as error:
        print(f"Could not read session: {error}", file=sys.stderr)
        raise SystemExit(2)
    raise SystemExit(0 if healthy else 1)
