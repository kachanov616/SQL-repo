/*
==========================================================
FILE: kafka_event_validation.sql

Purpose:
Validate correctness of event-driven architecture.

System flow:

Service → Kafka → Consumer → Database

These queries verify that:
1. Events are produced
2. Events are consumed
3. No events are lost
==========================================================
*/


----------------------------------------------------------
-- TEST CASE 1
-- Verify that event was written to raw event table
----------------------------------------------------------

SELECT
    event_id,
    event_type,
    user_id,
    produced_at
FROM events_raw
WHERE event_id = :event_id;


----------------------------------------------------------
-- TEST CASE 2
-- Verify that event was processed by consumer
----------------------------------------------------------

SELECT
    event_id,
    processed_at
FROM events_processed
WHERE event_id = :event_id;


----------------------------------------------------------
-- TEST CASE 3
-- Validate event processing latency
----------------------------------------------------------

SELECT
    event_id,
    produced_at,
    processed_at,
    processed_at - produced_at AS processing_latency
FROM events_processed
WHERE processed_at IS NOT NULL;


----------------------------------------------------------
-- TEST CASE 4
-- Detect events that were produced but not processed
----------------------------------------------------------

SELECT
    e.event_id
FROM events_raw e
LEFT JOIN events_processed p
ON e.event_id = p.event_id
WHERE p.event_id IS NULL;


----------------------------------------------------------
-- TEST CASE 5
-- Validate schema consistency
----------------------------------------------------------

SELECT
    COUNT(*) AS invalid_events
FROM events_processed
WHERE event_type IS NULL
OR user_id IS NULL
OR processed_at IS NULL;