/*
==========================================================
FILE: performance_monitoring_queries.sql

Purpose:
Queries used during performance testing
and production monitoring.

Used for:
- load testing
- bottleneck detection
- query optimization
==========================================================
*/


----------------------------------------------------------
-- Request throughput
----------------------------------------------------------

SELECT
    DATE_TRUNC('minute', created_at) AS minute_bucket,
    COUNT(*) AS requests_per_minute
FROM api_requests
GROUP BY minute_bucket
ORDER BY minute_bucket DESC;


----------------------------------------------------------
-- Detect slow queries
----------------------------------------------------------

SELECT
    query,
    calls,
    total_exec_time,
    mean_exec_time
FROM pg_stat_statements
ORDER BY mean_exec_time DESC
LIMIT 20;


----------------------------------------------------------
-- Detect blocked queries
----------------------------------------------------------

SELECT
    blocked_locks.pid AS blocked_pid,
    blocking_locks.pid AS blocking_pid,
    blocked_activity.query AS blocked_query
FROM pg_locks blocked_locks
JOIN pg_stat_activity blocked_activity
ON blocked_activity.pid = blocked_locks.pid
JOIN pg_locks blocking_locks
ON blocking_locks.locktype = blocked_locks.locktype
AND blocking_locks.pid != blocked_locks.pid;


----------------------------------------------------------
-- Index usage analysis
----------------------------------------------------------

SELECT
    relname AS table_name,
    idx_scan,
    seq_scan
FROM pg_stat_user_tables
ORDER BY seq_scan DESC;