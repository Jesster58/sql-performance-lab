-- Each synthetic feed delivers ten revisions per month for two years.
-- These are generated workload values, not historical counts.
SET jit=off;
SET max_parallel_workers_per_gather=0;
CREATE TEMP TABLE revisions AS
SELECT f AS feed, ('1854-04-01'::date + m * interval '1 month')::date AS period,
       r AS revision, (f*17+m*13+r)%3000 AS value
FROM generate_series(1,1000) f CROSS JOIN generate_series(0,23) m
CROSS JOIN generate_series(1,10) r;
ANALYZE revisions;
CREATE TEMP VIEW latest_window AS
SELECT feed, period, revision, value FROM (
    SELECT *, row_number() OVER (PARTITION BY feed,period ORDER BY revision DESC) AS position
    FROM revisions WHERE feed BETWEEN 10 AND 19
) ranked WHERE position=1;
CREATE TEMP VIEW latest_distinct AS
SELECT DISTINCT ON (feed, period) feed, period, revision, value
FROM revisions WHERE feed BETWEEN 10 AND 19
ORDER BY feed, period, revision DESC;
