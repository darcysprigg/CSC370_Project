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


-- Isolation
SELECT @@transaction_isolation;
-- Returns Repeatable Read, therefore we know 
-- that is allows phantom tuples, and does not 
-- allow dirty writes or non-repeatable reads

