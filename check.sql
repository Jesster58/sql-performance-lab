DO $$
BEGIN
    IF (SELECT count(*) FROM latest_window) <> 240
       OR EXISTS (SELECT FROM latest_window WHERE revision <> 10)
       OR EXISTS ((TABLE latest_window EXCEPT ALL TABLE latest_distinct)
                  UNION ALL (TABLE latest_distinct EXCEPT ALL TABLE latest_window))
    THEN RAISE EXCEPTION 'Latest-revision results differ'; END IF;
END $$;
