# ClubSprint API

Run these commands from `backend/` on Windows with Python 3.13.

```powershell
python -m venv .venv
.venv/Scripts/python -m pip install -r requirements.txt
.venv/Scripts/python -m flask --app app init-db
.venv/Scripts/waitress-serve --listen=127.0.0.1:8000 app:app
```

Use a reverse proxy for HTTPS and forward the dashboard's same-origin `/api` requests to this service. The mobile client uses the server's HTTPS address. Set `CLUBSPRINT_DB` to choose the SQLite file on persistent storage. Use one shared database on one host.

Send JSON bodies and pass the login token as `Authorization: Bearer <token>`. Tokens expire after seven days. Times are Unix seconds in UTC. Lists are JSON arrays. Validation errors return an `error` string. Expect 401 for missing login, 403 for insufficient access, and 409 for booking conflicts.

| Method and path (prefix /api) | Body or result |
|---|---|
| POST /register, POST /login | email, password. Registration returns id, login returns token and user_id. |
| POST /logout | Revoke current token. |
| GET /me/orgs | Clubs managed by this account. |
| GET, POST /orgs/{id}/sprints | List or create activities with title, activity, topic, level. |
| GET, POST /sprints/{id}/sessions | List or create draft sessions with starts, ends, capacity, location, facilitator. Creation returns id. |
| POST /sessions/{id}/publish | Publish a future session. |
| PUT /sprints/{id} | Update the activity using the same fields as creation. |
| PUT /sessions/{id} | Update a draft using the same fields as creation. Published sessions return 409. |
| GET /sessions | Public upcoming sessions. Optional q, topic, level filters. |
| GET /sessions/{id} | Published session details including remaining seats. |
| PUT, GET /me/preferences | interest, goal, available_from, available_until. One availability window per student. |
| GET /me/recommendations | Available sessions within the window, ordered by topic and goal matches with reasons. |
| PUT, DELETE /sessions/{id}/booking | Reserve or cancel the signed-in student's seat before start. |
| GET /me/bookings | Sessions booked by current user. |
| GET /sessions/{id}/participants | Owner's roster with user_id, email and attended. |
| PUT /sessions/{id}/participants/{user_id}/attendance | Confirm a booked attendee after the session begins. |
| PUT /sessions/{id}/reflection | After the session ends, confirmed attendees can save or revise note and next_step (join, another_session, explore, undecided). |

For the pilot an administrator provisions each UKM with one owner after that user registers.

```powershell
.venv/Scripts/python -m flask --app app add-org "Design Club" organizer@example.com
.venv/Scripts/python -m unittest discover
```

