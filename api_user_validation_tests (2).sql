/*
==========================================================
FILE: api_user_validation_tests.sql

Purpose:
SQL checks used in automated API tests to validate that
REST API operations correctly persist data in the database.

Typical workflow:
1. Test framework sends API request
2. Response ID is captured
3. SQL validation query verifies database state

Used in:
Postman/Newman
RestAssured
Python pytest
Java TestNG
==========================================================
*/


----------------------------------------------------------
-- TEST CASE 1
-- Validate that user created via API exists in database
----------------------------------------------------------

SELECT
    u.id,
    u.email,
    u.status,
    u.created_at
FROM users u
WHERE u.email = :email_from_api_response;


----------------------------------------------------------
-- TEST CASE 2
-- Validate user activation endpoint
--
-- API:
-- POST /api/users/{id}/activate
--
-- Expected result:
-- user.status = ACTIVE
----------------------------------------------------------

SELECT
    id,
    status,
    activated_at
FROM users
WHERE id = :user_id
AND status = 'ACTIVE';


----------------------------------------------------------
-- TEST CASE 3
-- Verify audit log record creation
--
-- Every critical action must be logged
----------------------------------------------------------

SELECT
    event_type,
    entity_id,
    created_at,
    actor_id
FROM audit_log
WHERE entity_id = :user_id
AND event_type = 'USER_ACTIVATED';


----------------------------------------------------------
-- TEST CASE 4
-- Data integrity validation
--
-- Ensures mandatory fields are always populated
----------------------------------------------------------

SELECT
    COUNT(*) AS invalid_records
FROM users
WHERE email IS NULL
OR created_at IS NULL
OR status IS NULL;


----------------------------------------------------------
-- TEST CASE 5
-- Detect duplicate users
--
-- Emails must be unique in the system
----------------------------------------------------------

SELECT
    email,
    COUNT(*)
FROM users
GROUP BY email
HAVING COUNT(*) > 1;


----------------------------------------------------------
-- TEST CASE 6
-- Verify user profile creation
----------------------------------------------------------

SELECT
    p.user_id,
    p.first_name,
    p.last_name,
    p.created_at
FROM user_profiles p
WHERE p.user_id = :user_id;


----------------------------------------------------------
-- TEST CASE 7
-- Validate foreign key consistency
----------------------------------------------------------

SELECT
    u.id,
    p.user_id
FROM users u
LEFT JOIN user_profiles p
ON u.id = p.user_id
WHERE p.user_id IS NULL;