# Partner and Admin App: Frontend Integration Guide

Audience: frontend / mobile developers building the **combined partner + admin app** (one app, two roles).
Backend: Rails API (JSON). Interactive docs to try every call: `http://localhost:3000/api-docs` (Swagger UI).

> Seeded test accounts (development): partner `leo@example.com` / `Leo@123`, admin `mingh@example.com` / `Mingh@123`, customer `sakal@example.com` / `Sakal@123` (to create bookings).

---

## 1. Basics (shared by partner and admin)

### 1.1 Base URL and format
- Partner endpoints: `/api/v1/partner/...`. Admin endpoints: `/api/v1/admin/...`.
- JSON in and out. For POST requests send `Content-Type: application/json`. Action endpoints (accept, reject, broadcast ...) need no body.
- Timestamps are ISO 8601 in **UTC** (`2026-12-05T04:30:00.000Z`). Convert for display.
- No pagination. Lists return everything.
- Web clients: CORS is enabled for `/api/*`. In development every origin is allowed. In production the backend must set `CORS_ORIGINS` (comma separated list of your web app origins). Native mobile apps are not affected.

### 1.2 The response envelope
```json
{ "status": "success", "data": { }, "errors": null, "message": "Booking offer accepted successfully" }
{ "status": "failure", "data": null, "errors": "Booking offer already expired", "message": "App error" }
```
- Failure: `errors` is a **string or an array of strings**. Handle both.
- Decide with the **HTTP status**, show `errors` to the user.

| Code | Meaning | What the app does |
|---|---|---|
| 200 / 201 | OK / created | Continue |
| 401 | No token, bad or expired token, wrong credentials | Not on login: **clear the token, go to login**. On login: "Invalid email or password" |
| 403 | Wrong role for this endpoint, or you do not own the record | Show `errors`. Partner and admin screens must call only their own role's endpoints |
| 404 | Record does not exist, **or is not yours** (a partner asking for another partner's offer) | "Not found", go back. Do not show `errors` |
| 422 | Validation or business rule failed | Show `errors` (join arrays with newlines). Usually **re-fetch** the record afterwards, because its state changed |
| 5xx | Server problem | Generic retry message |

### 1.3 Authentication and roles
- Partner and admin have **separate login endpoints**. One account has one role. The login endpoint for the wrong role gives the same 401 as a wrong password.
- The login response contains `data.user.role` (`partner` or `admin`). The app can offer a role chooser on the login screen and call the matching endpoint, then keep the role next to the token to pick the right screens.
- Send `Authorization: Bearer <token>` on every other call. Token lifetime **24 hours**, no refresh, no logout endpoint (delete the token on the device). Store it securely.
- On any **401**: clear the token and show login.
- Never send `partner_id` or `admin_id`. The server reads them from the token.

---

# PART A: PARTNER

## A1. Auth

### Sign up: `POST /api/v1/partner/signup` (no token)
```json
{ "name": "Ravi", "email": "ravi@example.com", "password": "Ravi@1234", "password_confirmation": "Ravi@1234",
  "current_lat": 17.4126, "current_long": 78.4482 }
```
| Field | Required | Validation |
|---|---|---|
| `name` | yes | not blank |
| `email` | yes | valid format, unique (case-insensitive), trimmed and lowercased |
| `password` | yes | at least **8 characters** |
| `password_confirmation` | no | must match when sent |
| `current_lat` | yes | number from -90 to 90 (ask for location permission and send the device location) |
| `current_long` | yes | number from -180 to 180 |

**201** `data`: `{ "token", "token_type": "Bearer", "user": { "id", "name", "email", "role": "partner" }, "partner_id" }`. Save the token. **422** `errors` is an array such as `["Email has already been taken"]`, `["Current lat can't be blank"]`, `["Password is too short (minimum is 8 characters)"]`.
Note: a new partner is `active` but has **no services yet**. A partner with no matching service never receives offers and cannot accept. **Right after signup, send the partner to the "My services" screen** (section A1b) so they add at least one service.

### Log in: `POST /api/v1/partner/login`
`{ "email": "...", "password": "..." }` -> same `data` shape (with `partner_id`). **401** `Invalid email or password`.

## A1b. Profile, services, location, availability

**Partner object** (returned by profile, location and availability calls, and by the admin partner list):
```json
{ "id": 1, "partner_name": "Leo", "email": "leo@example.com", "status": "active",
  "is_currently_working": false, "available_now": true,
  "current_lat": "17.4126", "current_long": "78.4482", "location_updated_at": "2026-11-29T05:00:00.000Z",
  "services": [ { "id": 1, "service_category_id": 4, "service": "plumber", "experience": "4 years", "is_active": true } ] }
```
`available_now` = `status` is `active` **and** `is_currently_working` is `false`. `current_lat` / `current_long` are decimal **strings**.

| Call | Body | Notes |
|---|---|---|
| `GET /api/v1/partner/profile` | none | the partner object. Call on app start and after accepting or completing a job |
| `PATCH /api/v1/partner/location` | `{ "current_lat": 17.4135, "current_long": 78.4495 }` | both required. lat -90..90, long -180..180. **200** partner object |
| `PATCH /api/v1/partner/availability` | `{ "status": "active" }` or `"inactive"` | the online/offline switch. **422** `status must be one of: active, inactive` |

**Location:** send the device location when the app opens, on app resume, and every few minutes while the partner is online. Offers are matched on the partner's distance to the customer. The live location counts only while it is **fresher than 3 hours**; after that the system falls back to a residential address, and a partner without one (all new signups) is **skipped**. So a partner whose app has not sent a location for 3 hours stops receiving offers.
**Online switch:** `inactive` stops **new** offers and blocks manual assignment. Accepted jobs continue. Show the switch on the home screen.

### My services (a partner only gets offers for services listed here and switched on)
Service object: `{ "id": 1, "service_category_id": 4, "service": "plumber", "experience": "4 years", "is_active": true }`.

| Call | Body | Result |
|---|---|---|
| `GET /api/v1/partner/services` | none | array |
| `POST /api/v1/partner/services` | `{ "service": { "service_category_id": 4, "experience": "4 years", "is_active": true } }` | **201** the service |
| `PATCH /api/v1/partner/services/{id}` | `{ "service": { "experience": "5 years", "is_active": false } }` | **200** the service |
| `DELETE /api/v1/partner/services/{id}` | none | **200**, `data: null` |

- `service_category_id` is required on create. Get the list of categories from `GET /api/v1/service_categories` (public, no token): `[ { "id": 4, "name": "plumber", "description": "...", "min_price": "299.0" } ]`.
- `experience` is optional text (max 100 characters). `is_active` is optional and defaults to `true`; use it as an on/off switch per service.
- Each category can be added **once**: **422** `["Service category is already in your services"]` (show the add button only for categories not yet in the list). Unknown category id: **404**. Another partner's service id: **404**. A missing `service` wrapper: **422** `Missing params`.
- Removing a service does not affect offers or jobs already accepted.

## A2. The offer object (`BookingOffer`)
Returned by the list, detail, accept and reject calls.
```json
{
  "id": 7, "booking_id": 12,
  "partner": { "id": 1, "partner_name": "Leo", "current_lat": "17.4126", "current_long": "78.4482" },
  "response": "pending",
  "assigned_by": "Mingh",
  "source": "preferred",
  "offered_at": "2026-11-29T05:00:00.000Z", "expires_at": "2026-11-29T05:30:00.000Z",
  "search_radius_km": null, "responded_at": null,
  "booking": { "id": 12, "status": "awaiting_partner_response", "service": "plumber",
               "scheduled_at": "2026-12-05T04:30:00.000Z", "duration_mins": 60,
               "description": "Same leak again", "city": "Hyderabad" }
}
```
- `response`: `pending` (waiting for you), `accepted`, `rejected` (you said no), `expired` (time ran out), `closed` (someone else got the job, or it was withdrawn).
- `source`: `manual` (an admin picked you), `broadcast` (nearby search; `search_radius_km` is 10, 20 or 50), `preferred` (**a returning customer asked for you by name**: show a "Repeat customer" badge, you have 30 minutes), `assigned_by` is the admin's name for manual offers and `null` otherwise.
- **Privacy:** until **you accept**, `booking` has only: id, status, service, time, duration, description, city. After you accept it also contains `customer_name` and a full `address` (`address_line, door_no, street, city, state, country`).
- Decimals (`current_lat`) come as strings.

## A3. Offers
### List: `GET /api/v1/partner/booking_offers`
Optional `?response=pending|accepted|rejected|expired|closed`. Any other value gives **422** (`response must be one of: ...`). Newest first.
Typical use: "New offers" tab = `?response=pending`. "My jobs" tab = `?response=accepted`.

### Detail: `GET /api/v1/partner/booking_offers/{id}`
One offer. Not your offer -> **404**.

### Accept: `POST /api/v1/partner/booking_offers/{id}/accept` (no body)
**200** `data` is the updated offer (`response: "accepted"`, now with customer name and address).
Effects: the booking becomes `confirmed`, **you are marked as working** (you cannot accept another offer until you complete this job), and every other pending offer for this booking is `closed`.

**422** (`message: "App error"`; show `errors`):
- `Booking offer already expired`
- `Booking status should be awaiting_partner_response but its already in <status>`
- `Booking status should be searching_partner but its already in <status>` (another partner won, or the search ended)
- `Booking offer must be at pending status, but its already <response>`
- `You are currently in working status, so cannot accept another booking offer`
- `Requested service is not in your services list so you cannot provide this service`

Several partners can tap Accept at the same time. Exactly one wins, the others get a 422. After any 422, **refresh the offer** and show its real state ("Already taken").

### Reject: `POST /api/v1/partner/booking_offers/{id}/reject` (no body)
**200** `data` is the offer (`response: "rejected"`). **422**: `Booking must be at awaiting partner response status, but its already <status>`, `Booking must be at searching_partner status, but its already <status>`, `Booking offer must be at pending status, but its already <response>`.
What rejecting causes (not visible to the partner): for a `preferred` offer, the customer is told you are unavailable; for a `broadcast` offer, nothing until every partner in that round has answered or the round time ends.

### Start the job: `POST /api/v1/partner/booking_offers/{id}/in_progress` (no body)
Only for an **accepted** offer whose booking is `confirmed`. **200** `data` is a **Booking** (not an offer): `status: "in_progress"`.
**422**: `Booking offer is not in accepted status`, `Booking is not in confirmed to status, so cannot make it in_progress`. **403**: `You cannot acces this booking`.

### Finish the job: `POST /api/v1/partner/booking_offers/{id}/complete` (no body)
Only when the booking is `in_progress`. **200** `data` is a **Booking** with `status: "completed"`, and you are **free again** (can accept new offers).
**422**: `Booking offer is not in accepted status`, `Booking is not in in progress status, so cannot make it in_progress` (message wording is as returned by the server).

### The Booking object returned by in_progress / complete
```json
{ "id": 12, "status": "in_progress", "service": "plumber", "service_category_id": 4, "address_id": 1, "customer_name": "Sakal",
  "address": { "address_line": "...", "door_no": "100", "street": "...", "city": "Hyderabad", "state": "Telangana", "country": "India" },
  "partner": { "id": 1, "partner_name": "Leo", "partner_current_lat": "17.4126", "partner_current_long": "78.4482" },
  "preferred_partner": { "id": 1, "partner_name": "Leo" },
  "scheduled_at": "...", "duration_mins": 60, "description": "...",
  "decision_deadline_at": null, "extended_search_deadline_at": null }
```
`preferred_partner` is `null` unless the customer booked a specific professional.

## A4. When to show which button (offer screen)
| Offer state | Buttons |
|---|---|
| `response = pending` **and** `expires_at` in the future **and** `booking.status` is `awaiting_partner_response` or `searching_partner` | **Accept**, **Reject**, plus a countdown to `expires_at` |
| `pending` but `expires_at` passed | "Expired" (the server expires it a moment later). Hide the buttons |
| `accepted` and `booking.status = confirmed` | **Start job** (`in_progress`), show customer name and address |
| `accepted` and `booking.status = in_progress` | **Complete job** |
| `accepted` and `booking.status = completed` | Done |
| `rejected`, `expired`, `closed` | Read only history |

Do not trust the UI state alone: the server re-checks everything, so always handle the 422 responses above.

## A5. How the partner learns about new offers
There is **no push channel yet**. Poll `GET /partner/booking_offers?response=pending` every **10 to 15 seconds** while the app is open (and on app resume), and show new items. When the app is closed, nothing reaches the partner. Push notifications are the recommended addition (ask the backend).

## A6. Offer timers (so the countdown is right)
| Offer source | Time to respond |
|---|---|
| `manual` (admin picked you) | 10 minutes (the offer's `expires_at`) |
| `broadcast` | the round length: 10 min (10 km), 10 min (20 km), or the customer's chosen wait (50 km). Every offer of a round expires together |
| `preferred` | 30 minutes |

Always use `expires_at` from the offer, never hard-coded numbers.

---

# PART B: ADMIN

## B1. Log in: `POST /api/v1/admin/login`
`{ "email": "mingh@example.com", "password": "Mingh@123" }` -> `data` has `token`, `user`, `admin_id`. There is **no admin signup**. **401** `Invalid email or password`.

## B2. Booking list: `GET /api/v1/admin/bookings`
Without a parameter it returns only bookings in **`pending_admin_review`** (the ones waiting for an admin), ordered by `scheduled_at`, then `id`. `data` is an array of **Booking** (the shape in A3).
Filter: `?status=<one status>` (for example `confirmed`) or `?status=all`. An unknown value gives **422** `status must be 'all' or one of: ...`. Suggested tabs: **Needs action** (default), **Active** (`searching_partner`, `awaiting_partner_response`, `awaiting_customer_decision`, `preferred_partner_unavailable`, `confirmed`, `in_progress` : one call per status), **History** (`completed`, `cancelled`, `expired`, `partner_not_available`).
The Booking object contains `service_category_id` and `address_id`; use `service_category_id` to filter partners in B3a.
Bookings come here when:
1. A customer creates a normal booking.
2. A customer, after their preferred professional declined, chose **"another professional"**. `preferred_partner` is filled: show "Customer wanted <name>, who was not available".
3. Every professional assigned by hand rejected or ignored it.

Once an admin broadcasts or assigns, the booking **leaves this list**.

## B3. Booking detail: `GET /api/v1/admin/bookings/{id}`
Any booking, any status. Use it to refresh one booking you are watching.

## B3a. Partner list (for manual assign): `GET /api/v1/admin/partners`
Query (all optional):
- `service_category_id=4`: partners offering that service (active service only). Pass the booking's `service_category_id`.
- `available=true`: only partners who are **active and not busy** (exactly who manual assignment accepts).
- `status=active|inactive` (422 for any other value).

`data` is an array of the **Partner object** (A1b: name, email, `status`, `is_currently_working`, `available_now`, last location and `services`). `GET /api/v1/admin/partners/{id}` returns one (404 if unknown).
Manual-assign picker: call with `?service_category_id=<booking.service_category_id>&available=true`, show name, experience and `location_updated_at`, let the admin tick one or more, then send their `id`s as `partner_ids` (B4). Partners who are busy or inactive are rejected by the server with a 422 that names them.

## B4. Manual assign: `POST /api/v1/admin/bookings/{id}/manual_assign`
```json
{ "partner_ids": [1, 2] }
```
Only for a booking in `pending_admin_review`. **200** `data` is the Booking with `status: "awaiting_partner_response"`.
Each chosen partner gets a **manual offer valid for 10 minutes**.
- First to accept wins, the others' offers become `closed`.
- If all of them reject or let it expire, the booking returns to `pending_admin_review` (it reappears in the list).

**422** (`message: "App error"`):
- `Booking which is in pending admin review status only can be assigned, currently the booking is <status>`
- `At least one partner is required`
- `These partner ids are not found, missing: 5, 9`
- `These partners are inactive, inactive: <names>`
- `This partner <name> cannot provide this service that the booking requires`
- `This parnter <name> is currently working in another booking` (spelling is as the server returns it)

## B5. Broadcast: `POST /api/v1/admin/bookings/{id}/broadcast` (no body)
Only for `pending_admin_review`. **200** `data` is the Booking with `status: "searching_partner"`.
From here everything is **automatic**:
1. Nearby partners (within 10 km, offering the service, active and not busy) all get the offer for 10 minutes.
2. No acceptance -> the search widens to 20 km for 10 minutes (new partners only).
3. Still nobody -> the **customer** decides (cancel, or wait up to 50 km).
The admin does nothing more.

**422**: `Booking must be at status of pending admin review, but its <status>`, `No eligible partner found within 10 km` (nothing changed, the booking stays in the list: assign manually instead, or try again later).

## B6. What the admin can see happen
There is no live feed. After broadcast or assign, call `GET /admin/bookings/{id}` to read the status:
`awaiting_partner_response`, `searching_partner`, `awaiting_customer_decision`, `preferred_partner_unavailable`, `confirmed`, `in_progress`, `completed`, `cancelled`, `expired`, `partner_not_available`.
Refresh the admin list on open and every **15 to 30 seconds**.

---

# PART C: Combined app notes

## C1. App structure
- Login screen with a role choice (partner or admin) -> calls `/partner/login` or `/admin/login`. Keep `{ token, role }`.
- Partner area: Home (online switch, location), New offers, My jobs (accepted), History, Job detail, My services.
- Admin area: Bookings (Needs action / Active / History), Booking detail with **Assign** (manual, with partner picker) and **Broadcast**.
- Role switching needs a separate login (different accounts).

## C2. Not available yet (ask the backend before relying on these)
- Push notifications / live updates (polling only).
- Partner: residential address, ratings, earnings, job history beyond the offers list.
- Admin: cancelling or reassigning a booking after a professional is confirmed, creating partners or admins.
- Pagination and search; logout, token refresh, password reset.
