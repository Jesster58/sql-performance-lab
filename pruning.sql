-- Show why a half-open date predicate is useful in partitioned reports.
CREATE TEMP TABLE deliveries(feed int, arrived date, rows_loaded int) PARTITION BY RANGE(arrived);
CREATE TEMP TABLE deliveries_q1 PARTITION OF deliveries FOR VALUES FROM ('2025-01-01') TO ('2025-04-01');
CREATE TEMP TABLE deliveries_q2 PARTITION OF deliveries FOR VALUES FROM ('2025-04-01') TO ('2025-07-01');
INSERT INTO deliveries
SELECT f, date '2025-01-01'+d, (f+d)%150
FROM generate_series(1,100) f CROSS JOIN generate_series(0,180) d;
CREATE TEMP TABLE feeds AS SELECT f AS feed, f%4 AS region FROM generate_series(1,100) f;
ANALYZE deliveries;
ANALYZE feeds;
CREATE TEMP VIEW by_expression AS
SELECT region, sum(rows_loaded) AS total FROM deliveries JOIN feeds USING(feed)
WHERE date_trunc('month',arrived::timestamp)=timestamp '2025-04-01' GROUP BY region;
CREATE TEMP VIEW by_bounds AS
SELECT region, sum(rows_loaded) AS total FROM deliveries JOIN feeds USING(feed)
WHERE arrived >= date '2025-04-01' AND arrived < date '2025-05-01' GROUP BY region;
DO $$
BEGIN
    IF EXISTS ((TABLE by_expression EXCEPT ALL TABLE by_bounds)
               UNION ALL (TABLE by_bounds EXCEPT ALL TABLE by_expression))
    THEN RAISE EXCEPTION 'Different region totals'; END IF;
END $$;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF) TABLE by_expression;
EXPLAIN (ANALYZE, COSTS OFF, TIMING OFF, SUMMARY OFF) TABLE by_bounds;
