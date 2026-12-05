# Designer flow: API contract (as built)

Status: **built and tested on the backend, not deployed yet.** It runs on a local backend (`http://localhost:8080`). Production (`130.210.55.68`) does not have it until the next backend deploy. Until then, the app should keep the fallbacks in section 9.

This document describes what the server actually does. Where it differs from the planning version, see section 10.

## 1. Conventions

- **Auth:** `Authorization: Bearer <jwt>` on every non-public call. `/api/my/**` requires role `CUSTOMER`.
- **Project:** every `/api/my/**` call sends the project in the `X-Project-Lead: <leadId>` header. Shortlists, bookings and Choose are stored **per project**.
- **Consultation times** (`slotAt`, `proposedAt`, and a slot's `at`) are ISO-8601 strings **with the studio's market offset**, for example `2026-12-03T11:00:00+05:30` or `2026-12-03T11:00:00+00:00`. Show the wall-clock digits as sent, and send a slot's `at` back unchanged.
- **Other timestamps** (`createdAt`, `doneAt`, `sentAt`, `requestedAt`, `cancelUntil`, …) are UTC instants, for example `2026-12-15T10:42:00Z`. Plain dates (`date`, `proposedStartDate`) are `YYYY-MM-DD`.
- **Missing fields:** null fields are **omitted** from responses. Treat a missing key as null.
- **Errors:** every error has the body `{"timestamp", "status", "error", "message"}`. Show `message` to the user as written. Validation errors (400) also carry `fieldErrors: {field: message}`.
- **Status codes:** `400` means bad input. `401` means the token is missing or expired. `403` means the wrong role. `404` means the record doesn't exist or isn't yours (the server never tells outsiders which). `409` means the request isn't allowed in the current state. `423` means staff are not checked in (attendance gate, staff endpoints only, when enabled).
- **Money:** whole units of the market currency as numbers (`1340000` is ₹13,40,000). Use the market pack's `symbol`.

## 2. Market pack

### `GET /api/public/market?country=IN` (public)
`country` is an ISO-2 code (`IN`, `GB`) and defaults to `IN`. An unknown country returns `404` (`"BeSpoke isn't in that market yet"`). In that case, keep the copy bundled in the app.

```json
{
  "country": "IN", "name": "India", "symbol": "₹", "currency": "INR",
  "taxLine": "Prices include GST.", "areaUnit": "sq ft",
  "timeZone": "Asia/Kolkata", "timeZoneLabel": "India time (IST)",
  "channel": "WhatsApp and email",
  "pricingModel": "PLATFORM_PACKAGES",
  "pricingNote": "BeSpoke packages cost the same with every designer.",
  "packages": [],
  "formats": [{"code": "SITE_VISIT", "label": "Site visit", "minutes": 60},
              {"code": "VIDEO", "label": "Video call", "minutes": 30}],
  "cancelDays": 0,
  "chooseTitle": "Connecting is final",
  "chooseBody": "Once you choose, your project stays with this studio. It can't be moved to another studio later.",
  "steps": [{"title": "Talk", "body": "…"}],
  "protection": [{"title": "When you pay", "body": "…"}]
}
```

| Field | India (`IN`) | UK (`GB`) |
|---|---|---|
| `symbol` / `currency` | `₹` / `INR` | `£` / `GBP` |
| `timeZone` | `Asia/Kolkata` | `Europe/London` |
| `pricingModel` | `PLATFORM_PACKAGES` | `DESIGNER_FEES` (prices come from each designer's `page.fees`) |
| `formats` | `SITE_VISIT` (60 min), `VIDEO` (30 min) | `VIDEO` (30 min) only |
| `cancelDays` | `0` (no cancel link) | `14` |
| `packages` | `[]` for now: hide the block when empty | `[]` |
| `legalLine` | omitted | omitted until counsel approves the wording |

A package, once supplied, has the shape `{"name", "includes", "from": {"2BHK": 650000, "3BHK": 1300000}}`.

## 3. Designer objects

### Designer card (`PublicDesignerDto`)
The same object is used in search results, shortlist entries and the profile. The profile adds more fields (section 4).

```json
{
  "id": 7, "name": "Ananya Rao", "title": "Principal designer", "city": "Bengaluru",
  "avatarUrl": "/uploads/a.jpg", "bio": "…", "yearsExperience": 8, "styles": ["Contemporary"], "role": "DESIGNER",
  "companyId": 3, "companyName": "Studio Kaari", "companySlug": "studio-kaari",
  "country": "IN", "online": false, "verified": true,
  "rating": 4.8, "ratingCount": 12,
  "homesOnPlatform": 12, "sharedHomes": 9,
  "cardPhotoUrl": "/uploads/home.jpg",
  "checks": [{"kind": "IDENTITY", "label": "Identity", "detail": "Checked against PAN", "status": "VERIFIED"}],
  "fit": {"level": "FIT", "likeYours": 6},
  "page": {"headline": "…", "coverUrl": "…", "availableFrom": "2026-12", "acceptingProjects": true}
}
```

Rules the server enforces, so the app can rely on them:
- **Ratings:** `rating` and `ratingCount` count only reviews of projects at stage `COMPLETED`. Both are omitted when there are none, so show "No BeSpoke reviews yet".
- **`homesOnPlatform`** is the number of projects completed through BeSpoke. **`sharedHomes`** is the number of past homes the studio uploaded itself. Never present studio-uploaded homes as checked.
- **`verified`** is true only when the studio's KYC is verified. Show the verified icon **only** on this field.
- **`checks[]`:**
  - `kind` is one of `IDENTITY`, `BUSINESS`, `GST`, `MEMBERSHIP`.
  - `status` is `VERIFIED` or `DECLARED`. `MEMBERSHIP` is always `DECLARED`, and its `label` is the studio's accreditation text, for example `IIID member`.
- **`fit`:**
  - `level` is `FIT`, `PARTIAL` or `NONE`. `PARTIAL` carries a customer-facing `reason` naming the first mismatch, checked in the order city, then home type, then budget.
  - `likeYours` is the number of the designer's published past homes of the same home type as the project.
- **`cardPhotoUrl`** is the cover of the past home most like the brief, or else the newest. It is omitted when there are none.
- **`page`** is the designer's whole page. The designer-flow fields in it are:
  - `homeTypes[]` and `serviceAreas[]`.
  - `timelineDays {min, max}`.
  - `availableFrom`, in the form `"YYYY-MM"`.
  - `fees[]` (UK, at most 3), each `{name, label, price, description}`.
  - `brands[]`.
  - `acceptingProjects`: `false` means the designer is fully booked.

### `GET /api/public/designers/search?country=IN` (public)
### `GET /api/my/designers` (customer, with `X-Project-Lead`)

```json
{"brief": "3BHK · Bengaluru · ₹12–14 L", "designers": [ /* cards */ ]}
```
- The public form has no `brief`, and every `fit.level` is `NONE`.
- In the `/api/my` form, the server works out `brief` and `fit` from the project. If the project has no brief, `brief` is omitted and every fit is `NONE`.
- The list includes only designers who can be booked: the studio is verified and takes leads, and `acceptingProjects` is not `false`.
- Order: same city first, then `likeYours` (highest first), then online. There is no paid ranking.

## 4. Designer profile, past homes, reviews, slots

### `GET /api/public/designers/{id}` (public)
### `GET /api/my/designers/{id}` (customer, with `X-Project-Lead`, so `fit` is computed)
This returns the card above plus:
```json
{
  "priceMin": 800000, "priceMax": 1600000,
  "checks": [{"kind": "IDENTITY", "label": "Identity", "detail": "Checked against PAN", "status": "VERIFIED"},
             {"kind": "MEMBERSHIP", "label": "IIID member", "detail": "Declared by the studio", "status": "DECLARED"}],
  "projects": [{"id": 31, "source": "STUDIO", "title": "Lakeside 3BHK", "homeType": "3BHK", "costMin": 1240000,
                "durationDays": 58, "locality": "Whitefield", "coverUrl": "/uploads/p.jpg",
                "photos": [{"url": "/uploads/p.jpg", "room": "Kitchen"}]}]
}
```
- `priceMin` and `priceMax` appear only when `homesOnPlatform` is 3 or more.
- `projects` are published past homes, newest first. `source` is `STUDIO` or `PLATFORM`.
- If the designer is not publicly listed, the call returns `404`.

### `GET /api/public/projects/{id}` (public)
This returns a whole past home: the card fields plus `area`, `society`, `city`, `costMax`, `style`, `packageName`, `problem`, `did`, `result`, `brands[]`, `photos[{url, room, caption}]`, `designerId` and `designerName`.
- `society` is present only if the customer consented.
- An unpublished or unknown home returns `404`.

### `GET /api/public/designers/{id}/reviews` (public)
```json
[{"stars": 5, "comment": "Clear about costs from the first visit.", "author": "Priya S.",
  "city": "Bengaluru", "homeType": "3BHK", "at": "2026-10-04T00:00:00Z"}]
```
The list includes only reviews the customer agreed to publish (`publicOk`) on completed projects. `author` is the first name plus an initial.

### `GET /api/public/designers/{id}/slots` (public)
```json
[{"date": "2026-12-03", "slots": [{"at": "2026-12-03T11:00:00+05:30"},
                                  {"at": "2026-12-03T12:30:00+05:30", "taken": true}]}]
```
- Slots cover the next **5 working days** (Monday to Friday) at 10:00, 11:00, 12:30, 15:00, 16:30 and 18:00 in the studio's time zone.
- Past times are left out, and a day with no times left is left out.
- `taken: true` means that designer already has a requested or confirmed booking at that time. `taken` is omitted when the slot is free.

## 5. Customer: shortlist, consultations, Choose

All calls below use role `CUSTOMER` and send `X-Project-Lead`.

### `GET /api/my/shortlist`
```json
{
  "max": 3,
  "assignedDesignerId": 7, "assignedStudioSlug": "studio-kaari",
  "entries": [{"designer": { /* card */ }, "status": "CALL_BOOKED", "consultation": { /* section 5.2 */ }}]
}
```
- `assignedDesignerId` and `assignedStudioSlug` are set when the project is with a studio, however it got there (Choose, the older Connect, or admin routing). Both are omitted before that.
- `status` is one of:
  - `SAVED`: no active booking.
  - `CALL_BOOKED`: a booking is `REQUESTED` or `CONFIRMED`.
  - `CALL_DONE`: the call is done.
  - `CHOSEN`: this designer was chosen.
- `consultation` is the entry's latest booking that is not `CANCELLED`, and is omitted if there is none.

### `PUT /api/my/shortlist/{designerId}` returns `204`
This call is idempotent: saving someone already on the list does nothing.

| Error | Message |
|---|---|
| 409 | `Your shortlist already has 3 designers. Remove one to add another.` |
| 409 | `{name} is fully booked right now — pick another designer` |
| 409 | `{name}'s studio isn't taking projects through BeSpoke yet` |
| 404 | `Designer not found` |

### `DELETE /api/my/shortlist/{designerId}` returns `204`
This removes the designer, cancels any active booking with them and notifies them. It works even if the designer has since left or become unbookable.

| Error | Message |
|---|---|
| 409 | `Your project is already with {studio}. The shortlist can't change now.` |

### 5.2 Consultations

#### `POST /api/my/consultations` returns `201` with a consultation
```json
{"designerId": 7, "format": "SITE_VISIT", "slotAt": "2026-12-03T11:00:00+05:30",
 "address": "Flat 1204, Lakeside Habitat, 560066"}
```
- `format` must be one of the market's `formats`.
- `address` is required for `SITE_VISIT` and must be at least 10 characters (at most 500). It is ignored for `VIDEO`.
- If the designer isn't on the shortlist, the server adds them, under the same limit of 3.
- A new booking is **not a confirmation**. Its status is `REQUESTED` until the designer confirms.

| Error | Message |
|---|---|
| 409 | `That time was just taken. Please pick another.` (refresh the slots) |
| 409 | `You already have a booking with {name}. Reschedule or cancel it instead.` |
| 409 | `You already have a booking at that time` |
| 409 | shortlist-limit / fully booked / studio messages from the shortlist call |
| 409 | `Your project is already with {studio}…` (once the project is assigned) |
| 400 | `Add the address the designer should visit (at least 10 characters)` |
| 400 | `Site visits aren't offered in United Kingdom` / `Pick a format: site visit or video call` |
| 400 | `Pick a time that's still ahead` / `slotAt must be an ISO-8601 time, e.g. 2026-12-03T11:00:00+05:30` |

#### Consultation object
The same object is returned by `GET /api/my/consultations` (a list, newest first), by `GET /api/my/consultations/{id}`, and by every action below.
```json
{
  "id": 3, "designerId": 7, "designerName": "Ananya Rao", "designerAvatarUrl": "/uploads/a.jpg",
  "studioName": "Studio Kaari", "format": "SITE_VISIT", "status": "CONFIRMED",
  "slotAt": "2026-12-03T11:00:00+05:30", "durationMin": 60,
  "meetingUrl": "https://meet.example/x", "proposedAt": null, "declineReason": null,
  "address": "Flat 1204, Lakeside Habitat, 560066",
  "summary": {"discussed": ["An open kitchen"], "recommendation": "Premium package", "fee": "included in the package",
              "buildMin": 1340000, "buildMax": 1480000, "start": "December 2026", "sentAt": "2026-12-03T10:00:00Z"},
  "doneAt": "2026-12-03T09:00:00Z", "createdAt": "2026-12-01T06:00:00Z"
}
```
- `status` is one of `REQUESTED`, `CONFIRMED`, `DONE`, `DECLINED`, `CANCELLED`.
- `summary` is omitted until the designer sends it. Label its estimate "not binding".
- The customer always sees their own `address`.
- When `proposedAt` is set on a `REQUESTED` booking, the designer has suggested another time. Show it with Accept and Pick another.

#### Customer actions

| Call | Allowed when | Result |
|---|---|---|
| `POST /api/my/consultations/{id}/reschedule` with `{"slotAt": "…"}` | `REQUESTED`, `CONFIRMED` | Goes back to `REQUESTED` at the new time. `proposedAt` and `meetingUrl` are cleared. If the slot is taken, the call returns 409. |
| `POST /api/my/consultations/{id}/cancel` (no body) | `REQUESTED`, `CONFIRMED` | Becomes `CANCELLED`. The customer is never charged. |
| `POST /api/my/consultations/{id}/proposal` with `{"accept": true}` | `REQUESTED` with `proposedAt` set | `true` means `CONFIRMED` at `proposedAt`. `false` clears `proposedAt` and the booking stays `REQUESTED`. |

In any other state these calls return 409 with `This booking is {status} and can't change` or `There is no proposed time to answer`.

### 5.3 Choose

#### `POST /api/my/choose` with `{"designerId": 7}` returns `204`
- The designer must be on this project's shortlist. A consultation is **not** required.
- The project moves to the designer's studio, the entry becomes `CHOSEN`, and every other active booking on the project is cancelled. Other shortlisted designers get a polite notice.
- Choosing the same designer again returns `204` and sends no second notice.

| Error | Message |
|---|---|
| 409 | `Save {name} to your shortlist before choosing them.` |
| 409 | `Your project is already with {studio}. Message them from your dashboard.` (another studio) |
| 409 | `Your project is already with {designer} at {studio}.` (another designer at the same studio) |
| 409 | fully booked / studio-not-taking messages |

The older `POST /api/my/connect` is unchanged for installed app versions.

Before calling Choose, show the market's `chooseTitle` and `chooseBody`. In India, connecting is final.

## 6. Customer: agreement, UK cancellation, review

### Quote decision (existing): `POST /api/my/quotes/{id}/decision`
```json
{"decision": "APPROVED", "comment": "…", "earlyStart": true}
```
`earlyStart` is optional and UK only: it means the customer agrees to start work inside the cancellation window. Approval works as before: the lead becomes WON, and the project and invoices follow.

### Quote fields (in existing quote responses)
These are omitted when unset:
- `changeNote`: what changed compared with the approved version.
- `proposedStartDate` (`YYYY-MM-DD`).
- `earlyStart` and `earlyStartAt`.

**Changed terms:** a quote with status `SENT` and a `changeNote`, arriving while an `APPROVED` version exists, is a proposed change. Show "{name} proposes changes". The approved version remains the agreement in force until the customer approves the new one through the same decision call. Approving it does not create a second project.

### Journey additions: `GET /api/my/journey`
```json
{"cancelUntil": "2026-12-15T10:42:00Z",
 "cancellation": {"status": "REQUESTED", "requestedAt": "2026-12-03T09:00:00Z",
                  "completedAt": null, "refundAmount": null, "refundedAt": null}}
```
- `cancelUntil` is set only in markets with `cancelDays > 0` that have an approved quote. It equals that quote's `decidedAt` plus `cancelDays`. It is omitted in India and before any quote is approved; in the UK the customer can still leave free of charge before then.
- `cancellation` is omitted until a request exists. Show three states:
  - Requested: `status` is `REQUESTED`.
  - Cancelled: `status` is `COMPLETED`.
  - Refund sent: `refundedAt` or `refundAmount` is present.

### `POST /api/my/cancel-agreement` with `{"reason": "…"}` returns `204`
`reason` is optional, at most 1000 characters. The call creates a request; a BeSpoke admin then completes it and records any refund. A request made inside the window stays valid however long completion takes.

| Error | Message |
|---|---|
| 409 | `Projects in India can't be cancelled through the app once connected.` (hide the link when `cancelDays` is 0) |
| 409 | `Your project isn't with a studio yet — there is nothing to cancel.` |
| 409 | `A cancellation request already exists for this project.` |
| 409 | `The cancellation period ended on 15 Dec 2026.` |

### Review (existing): `POST /api/my/review`
```json
{"stars": 5, "comment": "…", "publicOk": true}
```
- `publicOk` means the customer allows BeSpoke to quote the review on the designer's page.
- A new review defaults to `false`. Re-posting without `publicOk` keeps the earlier answer.
- The response includes `publicOk`.

### Registration and user
- `POST /api/auth/register` accepts an optional `country` (ISO-2, default `IN`).
- `UserDto` (from `/api/me` and the login responses) carries `country`.
- Each project (lead) takes the customer's market, so the app should pick the market pack from the user's `country`.
- `PublicStudioDto` (from `/api/public/studios`) adds `verified` and `country`.

## 7. Staff (CRM) endpoints

**Roles:** `DESIGNER`, `REMOTE_DESIGNER`, `PRINCIPAL_ARCHITECT`, `DESIGN_MANAGER` and `DIRECTOR` of the consultation's studio, plus platform admins (`ADMIN`, `SUPER_ADMIN`). A designer sees their own consultations. Directors, design managers and principal architects see the whole studio's. Admins see everything. Anyone else gets `404`.

### Consultations
- `GET /api/consultations?status=REQUESTED` lists them. `status` is optional, and an unknown value returns 400.
- `GET /api/consultations/{id}` returns one.

The staff consultation object is the customer object plus `leadId`, `customerFirstName`, `customerCity`, `customerHomeType` and `customerBudgetBand`. **`address` and `customerPhone` are present only when the status is `CONFIRMED` or `DONE`.**

| State | Call | Body | Notes |
|---|---|---|---|
| `REQUESTED` | `POST /api/consultations/{id}/confirm` | `{"meetingUrl": "https://…"}` | `meetingUrl` is required for `VIDEO` and must be https (400 otherwise). The body is optional for site visits. |
| `REQUESTED` | `POST /api/consultations/{id}/propose` | `{"slotAt": "…+05:30"}` | Sets `proposedAt`. The customer accepts or picks another time. |
| `REQUESTED`, `CONFIRMED` | `POST /api/consultations/{id}/decline` | `{"reason": "…"}` | `reason` is required. The customer sees it with designers who fit. |
| `CONFIRMED` | `POST /api/consultations/{id}/done` | none | The designer gets a daily reminder if no summary follows within 2 days. |
| `DONE` | `PUT /api/consultations/{id}/summary` | `{"discussed": ["…"], "recommendation": "…", "fee": "…", "buildMin": 1340000, "buildMax": 1480000, "start": "December 2026"}` | `discussed` has at most 20 items. `buildMin` must not exceed `buildMax`. |

Every action returns the updated staff consultation object. Calling an action in the wrong state returns 409, for example `Only a requested booking can be confirmed`.

### Past homes: `/api/showcase-projects`
- `GET /api/showcase-projects` lists the studio's past homes. Designers see their own; directors and design managers see the studio's.
- `GET /api/showcase-projects/{id}` returns one.
- `POST /api/showcase-projects` creates one and returns `201`. `PUT /api/showcase-projects/{id}` updates one. `DELETE /api/showcase-projects/{id}` deletes one and returns `204`.

Request body:
```json
{"designerId": 7, "title": "Lakeside 3BHK", "homeType": "3BHK", "area": 1650, "locality": "Whitefield",
 "society": "Lakeside Habitat", "societyConsent": true, "city": "Bengaluru", "costMin": 1240000, "costMax": 1400000,
 "durationDays": 58, "style": "Contemporary", "packageName": "Premium", "problem": "…", "did": "…", "result": "…",
 "brands": ["Hettich"], "photos": [{"url": "/uploads/p.jpg", "room": "Kitchen", "caption": "…"}], "published": true}
```
- `title` is required, at most 140 characters. `brands` has at most 24 items and `photos` at most 40.
- `designerId` is optional and defaults to yourself. Only a director or design manager can set it to a colleague.
- Homes created here always have `source: "STUDIO"`.
- Upload photos first with the existing `POST /api/uploads`. Remote designers currently get 403 on that call (a known `STAFF_ROLES` gap).
- The staff response also includes `published`, `societyConsent` and `society`.

### Designer page fields
Edit them through the existing `GET` and `PUT /api/designers/{userId}/page`, using the `page` fields listed in section 3.

### Admin cancellations (`ADMIN`, `SUPER_ADMIN`)
- `GET /api/cancellations?status=REQUESTED|COMPLETED` lists them. `GET /api/cancellations/{id}` returns one.
- `POST /api/cancellations/{id}/complete` with `{"refundAmount": 500.00, "refundedAt": "2026-12-05T10:00:00Z", "note": "…"}` completes one. All three fields are optional, and `refundAmount` must not be negative.
  - Completing a cancellation releases the lead from the studio, or marks it LOST if it was already WON.
  - A second completion returns 409 `This cancellation is already complete`.

Admin cancellation object:
```json
{"id": 1, "leadId": 42, "customerName": "Emma Stone", "studioName": "Oak & Lime", "quoteId": 9,
 "reason": "…", "status": "REQUESTED", "requestedAt": "…", "completedAt": null,
 "refundAmount": null, "refundedAt": null, "note": null}
```

## 8. Notices

The server sends these itself, as an in-app notification plus email. The app only shows notifications.

| Event | Customer | Designer / studio |
|---|---|---|
| Booking requested | "Request sent": waiting for confirmation | "New booking request" |
| Confirmed | "You're booked with {name}" (time, time zone, link or visit note) | none |
| Time proposed | "{name} suggests {time}" | none |
| Proposal answered, rescheduled, or cancelled by the customer | none | Notice |
| Declined | Reason and a link to designers who fit | none |
| Done with no summary after 2 days | none | Daily reminder |
| Summary sent | "Your summary is ready" | none |
| Chosen | none | Chosen designer: the existing connect notice. Others: polite notice, bookings cancelled. |
| Changed quote sent | "{name} proposes changes" (in-app only; the email is the usual quote email) | none |
| Cancellation requested or completed | State notice | Studio seniors and BeSpoke admins |

## 9. App fallbacks while production is behind

Until the backend is deployed, production returns 404 for these new routes.

| Missing on the server | App behaviour |
|---|---|
| `/api/public/market` | Use the bundled IN/GB pack. |
| Search endpoints | List today's live designers, with no fit and no brief chip. |
| `/api/my/shortlist` | Profile button is the old "Connect with {name}" (`POST /api/my/connect`), with no heart and no booking. |
| New designer fields | Leave those sections out. Show "No BeSpoke reviews yet". Label portfolio photos "shared by the studio". |

## 10. Differences from the planning document

- **New response fields:** the market pack also returns `currency` and `timeZone`. Consultations also return `doneAt` and `createdAt`. The designer card also has `verified` and the existing profile fields (`bio`, `styles`, `role`, `companyId`, `portfolioUrls`).
- **Booking a fully booked designer:** shortlisting or booking a designer with `acceptingProjects: false` returns 409 `"{name} is fully booked right now — pick another designer"`. The plan only hid them from search.
- **Removing a shortlisted designer:** `DELETE /shortlist/{designerId}` works even if the designer is no longer bookable. Previously the entry could get stuck.
- **Choose error messages:** Choose returns the "already with…" message for any designer once the project is assigned, even one not on the shortlist.
- **`MEMBERSHIP` check detail:** the `detail` is `Declared by the studio`, not `Membership number submitted`. The `label` is the studio's accreditation text.
- **GST check:** it appears only when the studio has a GSTIN **and** is marked as GST-registered.
- **Review consent:** re-posting a review without `publicOk` keeps the earlier consent instead of resetting it to false.
- **Constraint-violation fallback:** if the database refuses a write for a conflict the code didn't catch, the response is 409 `"That was just taken or changed by someone else. Please reload and try again."` instead of 500.

## 11. Still open on the business side

1. **India package prices** by home type. Until they arrive, `packages` stays `[]`.
2. **UK cancellation wording** approved by counsel. Until then, `GB.legalLine` is omitted.
3. **Questions before choosing.** Chat opens only once a studio is assigned. Before that, send questions to BeSpoke support.
4. **Live Connect.** The quick "Connect" on the live-designers list still hands the project over immediately. Keep it as the fast path, or route it through the shortlist?
5. **UK window after changed terms.** Approving a changed-terms quote restarts the 14-day window, because the server uses the latest approved version. Confirm this is intended.
