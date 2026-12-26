# SQL performance lab

Which matters more for a latest-revision query, the SQL formulation or the index? This experiment checks result equivalence before comparing plans.

## Reproduce

Run `./run` with Python 3.10+, Bash and Docker Compose. Rootless Podman with the Docker Compose plugin also works. The database is isolated and removed after each run. Local plans go to `results/`. The [reference plans](plans) are from PostgreSQL 18.7.

### Latest revision per feed and month

[setup.sql](setup.sql) generates 240,000 synthetic revisions across 1,000 feeds, 24 months and ten revisions. The query requests ten feeds. Both ROW_NUMBER and DISTINCT ON must return the latest 240 rows. [check.sql](check.sql) verifies the winning revision and uses EXCEPT ALL in both directions so duplicate errors remain visible.

| Query | Heap | Covering index |
| --- | ---: | ---: |
| DISTINCT ON | [6.356 ms](plans/heap-distinct.json) | [0.108 ms](plans/covering-distinct.json) |
| ROW_NUMBER | [6.277 ms](plans/heap-window.json) | [0.156 ms](plans/covering-window.json) |

In this run both heap plans scanned and sorted. The index below supports the filter, supplies the requested order and includes the output value. Both resulting plans used index-only scans.

```sql
CREATE UNIQUE INDEX latest
ON revisions (feed, period, revision DESC) INCLUDE (value);
```

[benchmark.py](benchmark.py) alternates query order, discards one warm-up per query and reports the median of seven server execution times per condition. EXPLAIN uses ANALYZE and BUFFERS with per-node timing off. JIT and parallel workers are disabled. Temp tables use local buffers. VACUUM sets visibility information for the indexed case. Timings exclude index construction, write amplification, planning and client transfer. A busy table with frequent updates may need heap fetches.

### Partition pruning across a join

[pruning.sql](pruning.sql) joins daily delivery counts to a feed dimension, groups by region and verifies the same April totals using two predicates. Inspect the scans printed by the runner. On PostgreSQL 18.7 applying date_trunc to the column scanned both quarters. A half-open range let the planner eliminate the first quarter before joining.

```sql
WHERE arrived >= DATE '2025-04-01' AND arrived < DATE '2025-05-01'
```

Try widening the feed filter in both views and updating the expected cardinality in the SQL and Python checks. A less selective predicate changes the cost of reading the index relative to a sequential scan.
