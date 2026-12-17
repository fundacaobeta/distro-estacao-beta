SELECT u.username, c.name
FROM users u
JOIN chrome_extensions c USING (uid);
