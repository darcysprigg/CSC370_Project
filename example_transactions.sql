-- RUN THIS ALL IN TERMINAL

-- Two People want to attend the event together, 
-- And therefore want to ensure they either both go 
-- Or both dont go
-- This succeeds
START TRANSACTION;
    INSERT INTO Is_Attending (user_id, event_id, rsvp_status)
    VALUES (000002, 450011, 'Attending');

    INSERT INTO Is_Attending (user_id, event_id, rsvp_status)
    VALUES (000003, 450011, 'Attending');
COMMIT;

-- These three people want to go together, 
-- however last person can not get in because 
-- capacity is reached (capacity is 5)

START TRANSACTION;
    INSERT INTO Is_Attending (user_id, event_id, rsvp_status)
    VALUES (000007, 450012, 'Attending');

    INSERT INTO Is_Attending (user_id, event_id, rsvp_status)
    VALUES (000008, 450012, 'Attending');

    INSERT INTO Is_Attending (user_id, event_id, rsvp_status)
    VALUES (000009, 450012, 'Attending');
ROLLBACK;

-- Verify works as expected
SELECT * 
FROM Is_Attending 
WHERE event_id = 450012;
-- users 000007, 000008, and 000009 are not in here, 
-- therefore tuples not added
    
-- Users 000004, 000005, and 000006 try to skirt around capacity 
-- rule by adding one of them as interested and updating later, 
-- this doesnot work out, so they cancel the whole transaction

START TRANSACTION;
    UPDATE Is_Attending
    SET rsvp_status = 'Attending'
    WHERE user_id IN (000004, 000005)
    AND event_id = 450012;

    INSERT INTO Is_Attending (user_id, event_id, rsvp_status)
    VALUES (000007, 450012, 'Interested');

    UPDATE Is_Attending
    SET rsvp_status = 'Attending'
    WHERE user_id = 000007
    AND event_id = 450012;
ROLLBACK;

-- Verify works as expected
SELECT * 
FROM Is_Attending 
WHERE event_id = 450012;


-- Isolation Examples:
SELECT @@transaction_isolation;
-- Returns Repeatable Read, therefore we know 
-- that database allows phantom tuples, and does not 
-- allow dirty writes or non-repeatable reads

-- Phantom Tuple demo:
--If these are ran at the exact same time by different users:
START TRANSACTION;
    SELECT COUNT(*) 
    FROM group_table;

-- run second transaction

    SELECT COUNT(*) 
    FROM group_table;
COMMIT;

START TRANSACTION;
    DELETE FROM group_table
    WHERE group_id = 470004;
COMMIT;

-- The first transaction will show the number of groups as the same 
-- Normally, but if the second transaction is ran in the middle of it, 
-- it will how different numbers. This is because a tuple is removed
-- in the middle of the first transaction, which is known as the
-- phantom tuple phenomemon, which is allowed with our isolation settings.

-- Non-repeatable read and dirty read demo:
START TRANSACTION;
    SELECT *
    FROM Is_Attending
    WHERE event_id = 450012 AND rsvp_status = 'Interested';
    -- Run second transaction
    SELECT *
    FROM Is_Attending
    WHERE event_id = 450012 AND rsvp_status = 'Interested';
COMMIT;

START TRANSACTION;
    UPDATE Is_Attending
    SET rsvp_status = 'RSVP No'
    WHERE event_id = 450012 AND rsvp_status = 'Interested';
COMMIT; -- DONT COMMIT for dirty read demo

-- If a user runs the first transaction and a second person runs the second transaction in the middle
-- of the first transaction, the first person would likely expect to get the same thing twice,
-- and this is what happens because repeatable read does not allow non-repeatable reads
-- or dirty reads
