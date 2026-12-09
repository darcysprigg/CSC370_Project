USE project_database;

CREATE VIEW group_members AS
SELECT User.username, group_table.group_name
FROM User
JOIN Member_Of m ON m.user_id = User.user_id
JOIN group_table ON m.group_id = group_table.group_id;

SELECT * FROM group_members;
