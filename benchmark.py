"""Benchmark in one session. Keep the plan and timing of the median measured run."""

import json
import subprocess
from pathlib import Path
from statistics import median

queries = {"Window": "TABLE latest_window", "Distinct": "TABLE latest_distinct"}
setup = Path("setup.sql").read_text()
check = Path("check.sql").read_text()
index = """CREATE UNIQUE INDEX latest ON revisions(feed,period,revision DESC) INCLUDE (value);
VACUUM ANALYZE revisions;"""
sql = ["SHOW server_version;", setup]
labels = []
for phase, ddl in [("Heap", ""), ("Covering index", index)]:
    sql.extend([ddl, check])
    for iteration in range(8):
        # Alternate the order after warming both paths.
        for name in list(queries)[:: (-1 if iteration % 2 else 1)]:
            labels.append((phase, name, iteration))
            sql.append(
                "EXPLAIN (ANALYZE, BUFFERS, TIMING OFF, FORMAT JSON) "
                + queries[name]
                + ";"
            )
output = subprocess.check_output(["./db", "-qAt"], input="\n".join(sql), text=True)
version, remaining = output.split("\n", 1)
measurements = {}
decoder = json.JSONDecoder()
for phase, name, i in labels:
    remaining = remaining.lstrip()
    plan, end = decoder.raw_decode(remaining)
    remaining = remaining[end:]
    if plan[0]["Plan"]["Actual Rows"] != 240:
        raise RuntimeError("Expected 240 rows")
    if i:
        measurements.setdefault((phase, name), []).append(plan[0])
if remaining.strip():
    raise RuntimeError("Unexpected output")
print(f"PostgreSQL {version} · median of seven executions, milliseconds")
for (phase, name), runs in measurements.items():
    runs.sort(key=lambda r: r["Execution Time"])
    middle = runs[len(runs) // 2]
    node = middle["Plan"]
    path = []
    while True:
        path.append(node["Node Type"])
        if not node.get("Plans"):
            break
        node = node["Plans"][0]
    print(phase, name, median(r["Execution Time"] for r in runs), " → ".join(path))
    Path("results").mkdir(exist_ok=True)
    Path(f"results/{phase.split()[0].lower()}-{name.lower()}.json").write_text(
        json.dumps(middle, indent=2) + "\n"
    )
