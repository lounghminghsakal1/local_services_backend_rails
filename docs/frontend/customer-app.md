# Customer App: Frontend Integration Guide

Audience: frontend / mobile developers building the **customer app**.
Backend: Rails API (JSON). Interactive docs to try every call: `http://localhost:3000/api-docs` (Swagger UI).

> Seeded test account (development): `sakal@example.com` / `Sakal@123`.
> Partner `leo@example.com` / `Leo@123` and admin `mingh@example.com` / `Mingh@123` exist so you can play the other side of a flow.

---

## 1. Basics

### 1.1 Base URL and format
- All endpoints start with `/api/v1/customer/...`.
- Send and receive JSON. For POST requests send `Content-Type: application/json`.
- All timestamps are ISO 8601 in **UTC** (`2026-12-05T04:30:00.000Z`). Convert to the user's time zone for display. Send `scheduled_at` with an offset (`2026-12-05T10:00:00+05:30`) or in UTC.
- There is **no pagination**. List endpoints return everything.
- Web (browser) clients: CORS is enabled for `/api/*`. In development every origin is allowed. In production the backend must set `CORS_ORIGINS` (comma separated list of your web app origins). Native mobile apps are not affected.

### 1.2 The response envelope
Every response, success or failure, has the same four keys:

```json
{ "status": "success", "data": { }, "errors": null, "message": "Booking created successfully" }
{ "status": "failure", "data": null, "errors": "Booking is not waiting for a decision (status: pending_admin_review)", "message": "App error" }
```

- Success: `data` holds the result, `errors` is `null`.
- Failure: `data` is `null`. `errors` is a **string or an array of strings**, so handle both. `message` is a short category.
- Use the **HTTP status code** to decide what to do, and `errors` to show the user.

### 1.3 Status codes and what to do

| Code | Meaning | `message` | What the app does |
|---|---|---|---|
| 200 / 201 | OK / created | varies | Continue |
| 401 | No token, bad token, expired token, or wrong email/password | `App error` | On any call except login: **clear the token and show the login screen**. On login: show "Invalid email or password" |
| 403 | Logged in, but not a customer account | `App error` | Should not happen in the customer app. Log the user out |
| 404 | Record does not exist **or is not yours** | `Not found` | Show "not found" and go back. Do not show `errors` (it is a technical text) |
| 422 | Validation or business-rule failure | `Invalid request`, `App error`, `Missing params` | Show `errors` to the user (join the array with newlines) |
| 5xx | Server problem | | Show a generic "Something went wrong, try again" |

### 1.4 Authentication
1. Sign up or log in to get a **token** (JWT, valid **24 hours**, no refresh).
2. Send it on every other request: `Authorization: Bearer <token>`.
3. Store it securely (Keychain / Keystore, not plain storage).
4. On **401** (any endpoint except login/signup) the token has expired or is invalid. Clear it and show login. There is no refresh endpoint and no logout endpoint, so logging out means deleting the token on the device.
5. Never send a `customer_id`. The server reads the customer from the token.

---

## 2. API reference

### 2.1 Sign up: `POST /api/v1/customer/signup`
No token needed.

Request (flat JSON, no wrapper):
```json
{ "name": "Sakal", "email": "sakal@example.com", "password": "Sakal@123", "password_confirmation": "Sakal@123" }
```

| Field | Required | Validation |
|---|---|---|
| `name` | yes | not blank |
| `email` | yes | valid email format. Unique, case-insensitive. Trimmed and lowercased by the server |
| `password` | yes | at least **8 characters** |
| `password_confirmation` | no | if sent, must equal `password` |

**201**:
```json
{ "status": "success", "message": "Customer registered successfully", "errors": null,
  "data": { "token": "eyJ...", "token_type": "Bearer",
            "user": { "id": 11, "name": "Sakal", "email": "sakal@example.com", "role": "customer" },
            "customer_id": 11 } }
```
Save `data.token`. The user is now logged in.

**422** examples (`errors` is an array, `message` is `Invalid request`):
`["Email has already been taken"]`, `["Email is invalid"]`, `["Password is too short (minimum is 8 characters)"]`, `["Password confirmation doesn't match Password"]`, `["Name can't be blank"]`.
Show each message next to the matching field when you can (the message starts with the field name).

### 2.2 Log in: `POST /api/v1/customer/login`
```json
{ "email": "sakal@example.com", "password": "Sakal@123" }
```
**200**: same `data` shape as signup. **401**: `errors: "Invalid email or password"`. The server gives the same message for a wrong password, unknown email and a partner or admin email, so show it as is. Do not try to say which part was wrong.

### 2.3 Service categories: `GET /api/v1/service_categories` (public, no token)
`data` is an array: `{ "id": 4, "name": "plumber", "description": "Plumbing and pipe repair", "min_price": "299.0" }`.
`name` is one of `cook, maid, electrician, plumber, painter`. Use `id` as `service_category_id`. Load this list once per app start and cache it. `min_price` is a decimal **string**.

### 2.4 Addresses
A booking is made for one of the customer's saved addresses. Latitude and longitude are **required**, so get them from a map pin or a geocoding service in the app.

**Address object**
```json
{ "id": 1, "address_line": "Flat 101, Banjara Hills", "door_no": "100", "street": "Banjara Hills Main Road",
  "city": "Hyderabad", "state": "Telangana", "country": "India",
  "latitude": "17.4126", "longitude": "78.4482", "is_default": true }
```
(`latitude` / `longitude` come as strings.)

| Call | Body | Result |
|---|---|---|
| `GET /api/v1/customer/addresses` | none | array, **default first**. Can be empty (new customer: show "Add your first address" before booking) |
| `POST /api/v1/customer/addresses` | `{ "address": { ... } }` | **201** the new address |
| `PATCH /api/v1/customer/addresses/{id}` | `{ "address": { only the fields to change } }` | **200** the address |
| `DELETE /api/v1/customer/addresses/{id}` | none | **200**, `data: null` |

Create fields (inside the `address` wrapper):

| Field | Required | Rules |
|---|---|---|
| `address_line` | yes | not blank |
| `door_no` | yes | not blank (text) |
| `street` | yes | not blank |
| `city` | yes | not blank |
| `state` | yes | not blank |
| `country` | no | defaults to `India` |
| `latitude` | yes | number -90 to 90 |
| `longitude` | yes | number -180 to 180 |
| `is_default` | no | see below |

Rules:
- The **first** address becomes the default automatically.
- Sending `is_default: true` makes it the default and removes the flag from the others. There is always exactly one default.
- You **cannot un-default** the default (422 `Choose another address as the default instead of un-setting this one`). Set another address as default instead.
- An address that **any booking uses cannot be deleted** (422 `This address is used by a booking and cannot be deleted`). Hide or disable the delete button when you know it was used, and handle the 422 anyway.
- Deleting the default makes the newest remaining address the default.
- 422 for bad input has `errors` as an array, e.g. `["Street can't be blank", "Latitude must be less than or equal to 90"]`. A missing `address` wrapper gives 422 `Missing params`. Another customer's address id gives **404**.

### 2.5 Professionals I can book again: `GET /api/v1/customer/previous_partners`
Optional query: `?service_category_id=4` keeps only professionals who offer that service.

**200** `data` is an array (can be empty):
```json
[ { "id": 1, "partner_name": "Leo", "available_now": true, "completed_bookings": 1,
    "services": [ { "service_category_id": 4, "service": "plumber" } ] } ]
```
- Only people who **completed** a booking for this customer appear.
- `available_now` is `false` when the partner is inactive or busy with another job. Disable or warn on the "Book again" button, because creating the booking would fail with 422.
- Use `id` as `preferred_partner_id` in section 2.6.

### 2.6 Create a booking: `POST /api/v1/customer/bookings`
Request. Note the **`booking` wrapper**:
```json
{ "booking": { "service_category_id": 4, "address_id": 1, "scheduled_at": "2026-12-05T10:00:00+05:30",
               "duration_mins": 60, "description": "Kitchen sink is leaking" } }
```
Book-again version: add `"preferred_partner_id": 1` inside `booking`.

| Field | Required | Rules |
|---|---|---|
| `service_category_id` | yes | an existing category. Otherwise **404** |
| `address_id` | yes | one of **your own** addresses. Otherwise **404** |
| `scheduled_at` | yes | ISO 8601 date-time. The server does **not** reject past times, so **block past times in the UI** |
| `duration_mins` | yes | integer greater than 0 |
| `description` | no | text |
| `preferred_partner_id` | no | see below |

Rules for `preferred_partner_id` (all **422**):
- `"You can only book again a professional who has completed a booking for you"`
- `"<name> is not active right now"`
- `"<name> does not provide <service> service"`
- `"<name> is busy with another booking right now"`

Missing the `booking` wrapper gives **422** with `message: "Missing params"`.

**201** `data` is a **Booking** (section 3). Normal booking: `status: "pending_admin_review"`. Book-again: `status: "awaiting_partner_response"` and `preferred_partner` is filled.

Get `service_category_id` from section 2.3 and `address_id` from section 2.4. Do not hard-code ids.

### 2.7 My bookings: `GET /api/v1/customer/bookings`
`data` is an array of **Booking**. Order is not guaranteed, so sort by `scheduled_at` or `id` on the client.

### 2.8 One booking: `GET /api/v1/customer/bookings/{id}`
`data` is one **Booking**. Another customer's id gives 404. **This is the endpoint to poll.**

### 2.9 Cancel a booking: `POST /api/v1/customer/bookings/{id}/cancel`
No body. Allowed **until a professional is confirmed**: statuses `pending_admin_review`, `searching_partner`, `awaiting_partner_response`, `awaiting_customer_decision`, `preferred_partner_unavailable`. Open offers are closed and the search stops, so nobody can accept it afterwards.

**200** `data` is the Booking with `status: "cancelled"`. **422** `A booking cannot be cancelled when it is confirmed` (also for `in_progress`, `completed`, `cancelled`, `expired`, `partner_not_available`): show the message and refresh the booking. Once a professional is confirmed, the customer must contact support (no API for that yet). Show a **Cancel booking** button only for the statuses above, with a confirmation dialog.

### 2.10 "No professional found": `POST /api/v1/customer/bookings/{id}/search_decision`
Use when `status == "awaiting_customer_decision"`.

```json
{ "decision": "wait", "wait_minutes": 60 }
{ "decision": "cancel" }
```
| Field | Rules |
|---|---|
| `decision` | `wait` or `cancel` |
| `wait_minutes` | required for `wait`, integer **10 to 120** |

- `cancel` -> status `cancelled`.
- `wait` -> status `searching_partner` for `wait_minutes` (one-time, up to 50 km). If nobody accepts, status `partner_not_available`. If nobody is within 50 km, it becomes `partner_not_available` immediately in the same response.

**200** `data` is the updated Booking. **422** examples: `decision must be 'wait' or 'cancel'`, `wait_minutes must be between 10 and 120`, `Booking is not waiting for a decision (status: ...)`, `The time to decide is over`.
After a 422 about the state or the time, **re-fetch the booking** and show the screen for its real status.

### 2.11 "Your professional is not available": `POST /api/v1/customer/bookings/{id}/preferred_partner_decision`
Use when `status == "preferred_partner_unavailable"`.

```json
{ "decision": "other_partner" }
{ "decision": "cancel" }
```
- `other_partner` -> status `pending_admin_review` (the normal flow starts; the partner who said no is not offered the job again).
- `cancel` -> status `cancelled`.

**422**: `decision must be 'other_partner' or 'cancel'`, `Booking is not waiting for this decision (status: ...)`, `The time to decide is over`. Handle like 2.10.

---

## 3. The Booking object

```json
{
  "id": 12, "status": "preferred_partner_unavailable", "service": "plumber", "service_category_id": 4, "address_id": 1,
  "customer_name": "Sakal",
  "address": { "address_line": "Flat 101, Banjara Hills", "door_no": "100", "street": "Banjara Hills Main Road",
               "city": "Hyderabad", "state": "Telangana", "country": "India" },
  "partner": null,
  "preferred_partner": { "id": 1, "partner_name": "Leo" },
  "scheduled_at": "2026-12-05T04:30:00.000Z", "duration_mins": 60, "description": "Same leak again",
  "decision_deadline_at": "2026-11-29T06:10:00.000Z",
  "extended_search_deadline_at": null
}
```
- `partner`: the professional **doing the job**. `null` until someone accepts. When present: `id`, `partner_name`, `partner_current_lat`, `partner_current_long` (decimals come as **strings**, parse them for a map).
- `preferred_partner`: the professional the customer asked for. `null` for a normal booking. It stays filled even if someone else ends up doing the job.
- `decision_deadline_at`: filled **only** while the status is `awaiting_customer_decision` or `preferred_partner_unavailable`. Use it for the countdown.
- `extended_search_deadline_at`: filled **only** while the one-time extended search runs. Show "Searching until ...".
- `service` is one of `cook, maid, electrician, plumber, painter`. `service_category_id` and `address_id` are the ids used when the booking was created (handy for a "Book again" prefill).

---

## 4. Status guide: what to show and what to call

There is **no push channel yet**. The app learns about changes only by calling the API.

| `status` | Show the customer | Allowed actions (besides **Cancel booking**, allowed in the first five rows) | Keep polling? |
|---|---|---|---|
| `pending_admin_review` | "We are finding a professional" (an admin reviews it first) | none | yes |
| `searching_partner` | "Searching nearby professionals". If `extended_search_deadline_at` is set: "Searching until <time>" | none | yes |
| `awaiting_partner_response` | If `preferred_partner` is set: "Waiting for <name> to confirm (up to 30 min)". Otherwise: "A professional was assigned, waiting for confirmation" | none | yes |
| `awaiting_customer_decision` | Decision screen with countdown (`decision_deadline_at`): **Cancel** or **Wait** (slider 10 to 120 min) | `search_decision` | yes |
| `preferred_partner_unavailable` | "<preferred_partner.partner_name> is not available". **Choose another professional** or **Cancel**, with countdown | `preferred_partner_decision` | yes |
| `confirmed` | "Confirmed". Show `partner` | none | yes |
| `in_progress` | "Service in progress" | none | yes |
| `completed` | Done. Offer **Book again** (via `previous_partners`) | none | **no** |
| `cancelled` | "Cancelled" | none | **no** |
| `expired` | "You did not answer in time, the request expired". Offer to create a new booking | none | **no** |
| `partner_not_available` | "No professional could be found. Try a different time" | none | **no** |

Polling advice:
- On a booking detail screen, call `GET /bookings/{id}` every **5 to 10 seconds** while the status is not final. Stop on a final status (`completed`, `cancelled`, `expired`, `partner_not_available`), and when the screen closes.
- On the bookings list screen, refresh on open and on pull-to-refresh. The list is cheap but not paginated.
- Always render from the **latest response**. Never assume a status because of what the app did last.

---

## 5. Flows

### 5.1 Normal booking
1. Create the booking -> `pending_admin_review`.
2. An admin reviews it and either assigns a professional or broadcasts it. The customer does nothing.
3. Broadcast search (automatic): nearby professionals within **10 km** get the job for **10 minutes**. If nobody accepts, **20 km** for another 10 minutes. The status stays `searching_partner`.
4. Someone accepts -> `confirmed` (the `partner` field is filled). Then `in_progress`, then `completed`.
5. Nobody accepts after both rounds -> `awaiting_customer_decision` for **30 minutes**:
   - **Cancel** -> `cancelled`.
   - **Wait N minutes** -> one-time search up to 50 km -> `confirmed`, or `partner_not_available` when N minutes pass.
   - No answer in 30 minutes -> `expired`.
6. If the admin assigned professionals by hand and all of them reject or ignore the job (10 minutes), the booking goes **back to `pending_admin_review`**. For the customer this just looks like "still finding".

### 5.2 Book the same professional again
1. Call `previous_partners` and let the customer pick one (disable it when `available_now` is false).
2. Create the booking with `preferred_partner_id` -> `awaiting_partner_response`. The professional has **30 minutes**.
3. Accepts -> `confirmed`.
4. Rejects, or does not answer in 30 minutes -> `preferred_partner_unavailable`. Show the decision screen with a countdown to `decision_deadline_at` (30 minutes):
   - **Choose another professional** -> `pending_admin_review` -> normal flow (5.1).
   - **Cancel** -> `cancelled`.
   - No answer in 30 minutes -> `expired`.

---

## 6. Screens to build (checklist)
1. Sign up, log in (store token, redirect on 401).
2. Address book: list, add (with map pin), edit, set default, delete.
3. Booking form: service (from categories), address (from the address book), date and time (future only), duration, notes, optional "book again" picker.
4. Bookings list with a status badge per row.
5. Booking detail with the status UI from section 4, polling, and **Cancel booking**.
6. Decision screens: "No professional found" and "Your professional is not available" (with countdowns).
7. Completed booking: **Book again** button.

## 7. Not available yet (ask the backend before relying on these)
- Push notifications or a live channel. Polling only.
- Customer profile, logout, token refresh, password reset.
- Pagination and filtering of the bookings list.
- Cancelling a booking after a professional is confirmed.
- Ratings, payments.
