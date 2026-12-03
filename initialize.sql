CREATE DATABASE project_database;
USE project_database;

CREATE TABLE User (
    user_id INT PRIMARY KEY,
    username VARCHAR(20) NOT NULL UNIQUE,
    email VARCHAR(40) NOT NULL UNIQUE,
    CONSTRAINT chk_uvic_email
        CHECK (email LIKE '%@uvic.ca')
);

CREATE TABLE group_table (group_id INT PRIMARY KEY,
                        group_name VARCHAR(50) NOT NULL UNIQUE);

CREATE TABLE Event (
    event_id INT PRIMARY KEY,
    event_name VARCHAR(50) NOT NULL,
    event_date_time DATETIME NOT NULL,
    created_by INT NOT NULL,
    text_details VARCHAR(200) NOT NULL,
    group_id INT NOT NULL,  -- hosts
    capacity INT DEFAULT 255,
    FOREIGN KEY(group_id) REFERENCES group_table(group_id) ON DELETE CASCADE,  -- hosts
    FOREIGN KEY(created_by) REFERENCES User(user_id) ON DELETE RESTRICT
);

CREATE TABLE Post (
    post_id INT PRIMARY KEY,
    post_name VARCHAR(150),
    date_time_posted TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    text_content VARCHAR(2000) NOT NULL,
    user_id INT NOT NULL,  -- uploads
    FOREIGN KEY(user_id) REFERENCES User(user_id) ON DELETE CASCADE  -- uploads
);

CREATE TABLE Event_Post (
    post_id INT PRIMARY KEY,          -- same key as the superclass
    event_id INT NOT NULL,  -- advertises
    FOREIGN KEY (post_id) REFERENCES Post(post_id) ON DELETE CASCADE,
    FOREIGN KEY (event_id) REFERENCES Event(event_id) ON DELETE RESTRICT  -- advertises
);

CREATE TABLE Comment (
    comment_id INT NOT NULL,
    post_id INT NOT NULL,
    commenter_id INT NOT NULL,
    date_time_commented TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    text_response VARCHAR(2000) NOT NULL,
    PRIMARY KEY (post_id, comment_id),
    FOREIGN KEY (post_id) REFERENCES Post(post_id) ON DELETE CASCADE,
    FOREIGN KEY (commenter_id) REFERENCES User(user_id) ON DELETE CASCADE
);

CREATE TABLE Member_Of (
    user_id INT NOT NULL,
    group_id INT NOT NULL,
    role_type ENUM('Regular Group Member', 'Group Admin', 'Moderator') NOT NULL DEFAULT 'Regular Group Member',
    PRIMARY KEY(user_id, group_id),
    FOREIGN KEY (user_id) REFERENCES User(user_id) ON DELETE CASCADE,
    FOREIGN KEY (group_id) REFERENCES group_table(group_id) ON DELETE CASCADE
);

CREATE TABLE Is_Attending (
    user_id INT NOT NULL,
    event_id INT NOT NULL,
    rsvp_status ENUM('RSVP No', 'Interested', 'Attending') NOT NULL, -- only added to table if person has responded
    rsvp_date TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
    PRIMARY KEY (user_id, event_id),
    FOREIGN KEY (user_id) REFERENCES User(user_id) ON DELETE CASCADE,
    FOREIGN KEY (event_id) REFERENCES Event(event_id) ON DELETE CASCADE
);
    
-- Indices added based on information that may want to be frequently accessed, e.g. by visiting a user/group profile that would list all posts/events, etc.
-- This was based on what information is visible on other social media sites (e.g. on Twitter and Reddit one can see all comments made by a user)

-- speeds up searching for all events created by a user
CREATE INDEX idx_event_created_by
ON Event(created_by);

-- speeds up retrieving all events from a group
CREATE INDEX idx_event_group_id
ON Event(group_id);

-- speeds up all posts from a user
CREATE INDEX idx_post_user_id
ON Post(user_id);

-- speeds up seeing all comments from a user
CREATE INDEX idx_comment_commenter_id
ON Comment(commenter_id);

-- improves searches for admins of a specific group
-- therefore improves reassign_events_after_demotion trigger (see below)
CREATE INDEX idx_member_group_role
ON Member_Of(group_id, role_type);

-- speeds up getting all attending/interested users in an event
CREATE INDEX idx_attending_event_status
ON Is_Attending(event_id, rsvp_status);


DELIMITER //

CREATE TRIGGER event_capacity_insert
BEFORE INSERT ON Is_Attending
FOR EACH ROW
BEGIN
    DECLARE cur_capacity INT;
    DECLARE cur_attending INT;

    -- Get the event's capacity
    SELECT capacity
    INTO cur_capacity
    FROM Event
    WHERE event_id = NEW.event_id;

    -- Count current attendees
    SELECT COUNT(*)
    INTO cur_attending
    FROM Is_Attending
    WHERE event_id = NEW.event_id
      AND rsvp_status = 'Attending';

    -- Prevent attendance from exceeding capacity
    IF NEW.rsvp_status = 'Attending'
       AND cur_attending >= cur_capacity THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Event has reached maximum capacity';

    END IF;
END //

CREATE TRIGGER event_capacity_update
BEFORE UPDATE ON Is_Attending
FOR EACH ROW
BEGIN
    DECLARE cur_capacity INT;
    DECLARE cur_attending INT;

    -- Get the event's capacity
    SELECT capacity
    INTO cur_capacity
    FROM Event
    WHERE event_id = NEW.event_id;

    -- Count current attendees, excluding the user being updated
    SELECT COUNT(*)
    INTO cur_attending
    FROM Is_Attending
    WHERE event_id = NEW.event_id
      AND rsvp_status = 'Attending'
      AND user_id != OLD.user_id;

    -- Prevent attendance from exceeding capacity
    IF NEW.rsvp_status = 'Attending'
       AND cur_attending >= cur_capacity THEN

        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Event has reached maximum capacity';

    END IF;
END //


/* Contraint: No regular group member can create an event for their group
 * Relations: Member_Of(user_id, group_id, role_type), Event(event_id, created_by, group_id)
 * There does not exist an event in which the creator is a 'Regular Group Member' of the group hosting the event
 */    
CREATE TRIGGER event_creation_constraint
BEFORE INSERT ON Event
FOR EACH ROW
BEGIN 
    IF NOT EXISTS (
        SELECT 1
        FROM Member_Of
        WHERE user_id = NEW.created_by AND group_id = NEW.group_id AND role_type = 'Group Admin' -- checks the user is apart of the group and is group admin
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Does not have admin privileges to create an event';
    END IF;
END //


# Created trigger to reassign event owner (created_by values) to a different admin in the event of a demoted admin
CREATE TRIGGER reassign_events_after_demotion
AFTER UPDATE ON Member_Of
FOR EACH ROW
BEGIN
    # Check if the update on Member_Of changed role_type from admin value to something else
    IF OLD.role_type = 'Group Admin'
       AND NEW.role_type != 'Group Admin' THEN

        # Check if there is another admin to switch ownership of demoted the admin's events
        IF NOT EXISTS (
            SELECT 1
            FROM Member_Of
            WHERE group_id = NEW.group_id
              AND role_type = 'Group Admin'
        ) THEN
        # If another admin doesn't exist, raise an error with a message and end the trigger
            SIGNAL SQLSTATE '45000'
            SET MESSAGE_TEXT = 'One admin left. Demotion denied.';
        END IF;

        # With a valid admin to switch created_by values to, carry on with the reassigning
        UPDATE Event
        SET created_by = (
            SELECT user_id
            FROM Member_Of
            WHERE group_id = NEW.group_id
              AND role_type = 'Group Admin'
            LIMIT 1
        )
        WHERE group_id = NEW.group_id
          AND created_by = OLD.user_id;

    END IF;
END //

DELIMITER ;
