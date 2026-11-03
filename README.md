# BeSpoke — customer app

The Flutter app for **customers only**. Partners use the separate `../partner_mobile` app or web workspace; this app accepts customer accounts only.

What it does: capture a new customer as a lead, follow the project, browse and respond to
designs, read proposals, watch the payment ledger, and chat with the designer.

Full design and screen spec: [`../docs/MOBILE_APP.md`](../docs/MOBILE_APP.md).

---

## Running it

```bash
flutter pub get

flutter run                                                  # iOS simulator / macOS
flutter run --dart-define=API_URL=http://10.0.2.2:8080       # Android emulator
flutter run --dart-define=API_URL=http://<your-lan-ip>:8080  # physical device
```

The backend must be running (`cd ../backend && ./gradlew bootRun`). The API base defaults
to `http://localhost:8080`, which is only reachable from an iOS simulator or macOS —
Android emulators need `10.0.2.2`, and a real device needs your machine's LAN address.

Checks: `flutter analyze` · `flutter test` · `flutter build apk --debug`

---

## Structure

```
lib/
├── main.dart          entry, session bootstrap, restartToOnboarding()
├── theme.dart         design tokens + ThemeData (blush / terracotta / Fraunces + Inter)
├── api.dart           customer API client, ApiException, fileUrl()
├── models.dart        typed DTOs + the city and property-type lists
├── widgets/           shared kit: app bar, cards, pills, buttons, avatars, formatters
└── screens/
    ├── onboarding · login · signup        first run and lead capture
    ├── shell                              5-tab scaffold + chat FAB
    ├── home                               journey, designer, brief progress
    ├── designs · design_detail            drawings and approval
    ├── explore                            shop: designs, furniture, materials
    ├── payments                           invoice ledger
    ├── profile · brief                    account and requirement brief
    ├── proposals · proposal_detail        quotes and decisions
    └── chat                               conversation with the studio
```

## Signing up captures a lead

The sign-up form asks for name, email, phone, city and property type — nothing else. It
posts to `POST /api/auth/register`, which creates the customer account **and** a lead in
the BeSpoke pool in one transaction, then emails a generated password. There is no password
field and no auto-login: the app ends on "check your email".

In development the backend prints every email to its console behind a `[MAIL]` prefix, so
that is where the password appears.

## SMS code auto-read (Android)

Same as Univest: `sms_autofill` (Android SMS Retriever). The login screen starts
listening right before `/api/auth/otp/phone/start` and on resend; a read code
fills the field and verifies. No SMS permission — Android only hands over an SMS
that **ends with the app's 11-character hash**, which depends on the signing key:

| Build | Hash |
|---|---|
| Release / upload key (sideloaded test APKs) | `St+qeq1Ofx7` |
| Debug key (this machine) | `fxVyK/+sCzp` |
| Play Store (Play App Signing key) | compute from Play Console → App integrity → app signing certificate |

Example SMS: `482913 is your BeSpoke sign-in code. Valid for 10 minutes. St+qeq1Ofx7`
(≤140 bytes, one 6-digit number). iOS fills the code from Messages via the
field's `oneTimeCode` hint, no hash needed.

## Deliberately not built

| Seen in the designs | Why not |
|---|---|
| "Pay outstanding" button | No payment gateway exists; the ledger is read-only and says so |
| Requests tab (site visit / support / revision) | No backend concept — chat covers it |
| Notifications list | Nothing stores notifications; the bell is decorative |
| Drawing decisions | Implemented: real approval/change-request endpoints; the list refreshes on return |
| Online presence dot, chat attachments | No presence data, no customer upload endpoint |

Each is a missing backend capability, not a missing screen. Adding the endpoint is enough
to light the UI up.
# BeSpokeApp

## September 2026 reliability updates

Saved sessions are validated before private screens open. Expired sessions return to onboarding; connection failures retain credentials and offer retry. Android emulators now default to `10.0.2.2:8080`. The backend must include the matching JSON 401/403 response change.
