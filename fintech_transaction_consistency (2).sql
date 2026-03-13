/*
==========================================================
FILE: fintech_transaction_consistency.sql

Purpose:
Validate financial transaction integrity.

Critical checks:
- balance consistency
- duplicate transactions
- invalid references
==========================================================
*/


----------------------------------------------------------
-- TEST CASE 1
-- Verify debit / credit totals
----------------------------------------------------------

SELECT
    account_id,
    SUM(CASE WHEN type = 'DEBIT' THEN amount ELSE 0 END) AS total_debits,
    SUM(CASE WHEN type = 'CREDIT' THEN amount ELSE 0 END) AS total_credits
FROM transactions
GROUP BY account_id;


----------------------------------------------------------
-- TEST CASE 2
-- Detect negative balances
----------------------------------------------------------

SELECT
    account_id,
    balance
FROM accounts
WHERE balance < 0;


----------------------------------------------------------
-- TEST CASE 3
-- Detect duplicate transactions
----------------------------------------------------------

SELECT
    external_tx_id,
    COUNT(*)
FROM transactions
GROUP BY external_tx_id
HAVING COUNT(*) > 1;


----------------------------------------------------------
-- TEST CASE 4
-- Validate transaction references
----------------------------------------------------------

SELECT
    t.id,
    t.account_id
FROM transactions t
LEFT JOIN accounts a
ON t.account_id = a.id
WHERE a.id IS NULL;


----------------------------------------------------------
-- TEST CASE 5
-- Daily transaction validation
----------------------------------------------------------

SELECT
    COUNT(*) AS tx_count,
    SUM(amount) AS tx_volume
FROM transactions
WHERE created_at >= CURRENT_DATE - INTERVAL '1 day';