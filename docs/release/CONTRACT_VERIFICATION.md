# Release contract and tooling verification

Checked 26 October 2026 for Phase 0 of `DESIGN_IMPLEMENTATION_PLAN.md`.

Status meanings: **documented** = present in supplied documents; **verified** = observed by a successful command in this environment; **unverified** = requires staging credentials/fixtures or working native tooling. No authenticated request, signup, OTP delivery or customer mutation was performed. No real-response fixtures were generated because staging could not be reached.

## Sources and precedence

- Current customer contract: `/Users/jatinbalani/Downloads/MOBILE_API_CONTRACT.md` (190 lines), referenced below as Mobile.
- Older detailed API/DTO reference: `/Users/jatinbalani/Downloads/TECHNICAL_DOCUMENT.md`, referenced as Technical. Its fields supplement Mobile, but contradictory behavior remains unverified.
- Current local code: `lib/api.dart`, `lib/models.dart`; current plan and historical `PROJECT_ANALYSIS.md`.
- No applicable `AGENTS.md` was found in workspace ancestors or within the workspace.

The user confirmed Android/iOS, two tabs (Explore/Orders and My Designs), readiness-based release date, and staging `https://crm.bespokedesign.in`. These decisions do not need reconfirmation.

## Authentication contract — documented, not staging verified

| Operation | Exact documented request | Response handling |
|---|---|---|
| Phone OTP start | `POST /api/auth/otp/phone/start`, `{ "phone": "9876543210" }` | Generic 200; do not require a JSON response body. |
| Phone OTP confirm | `POST /api/auth/otp/phone/confirm`, `{ "phone": "9876543210", "code": "123456" }` | Inspect `newAccount` before reading token/user. |
| Email fallback start | `POST /api/auth/otp/start`, `{ "email": "customer@example.com" }` | Generic 200. |
| Email fallback confirm | `POST /api/auth/otp/confirm`, `{ "email": "customer@example.com", "code": "123456" }` | Same new-account/session distinction. |
| Complete registration | `POST /api/auth/register`, documented fields below | Technical says returns `AuthResponse`; persist only a valid CUSTOMER session. |

Sources: Mobile lines 25–36; Technical auth controller lines 596–603; DTOs 1175–1184, 1905–1916, 1975–1988, 2296–2311. Technical 1977 specifies 10-digit Indian phone input with `+91`/spaces stripped. Technical 145 documents 6-digit OTP, 10-minute TTL and 1-minute resend guard; use those as older documented defaults until staging is verified.

`RegisterRequest` in Technical 2296–2311 requires `name`, `email`, `phone`, `city`, `propertyType`. Optional fields are `budgetBand`, `companyId`, `code`, `phoneCode`; `password` is ignored. Technical 139 states registration consumes a verified email or phone code and returns a session. Do not submit registration before OTP confirmation or assume name/email alone satisfy this older request schema.

**Conflict to resolve:** Mobile says `newAccount: true` → collect name/email then register, but does not define the complete registration request. Technical requires city/propertyType too and names code fields. Mobile's illustrative `AuthResponse` includes token/user/leadId/newAccount together; Technical 1177 says `newAccount` may be the only new-account outcome and leadId appears only on registration. Therefore callers must safely support a new-account result without a token/user and retain the verified identifier/code for the documented registration fields. Staging must confirm exact required fields/code-consumption semantics before new-account acceptance is signed off.

Customer password login must not remain the primary customer route: Technical 136 describes password login as staff/platform-only. Old `/otp/request` and `/otp/verify` paths exist in Technical but are not the new entry flow in Mobile. Do not infer alias behavior.

## Allowed API surface and boundaries

| Surface | Documented paths/behavior | Source |
|---|---|---|
| Context | `GET /api/my/project-contexts`; selected `leadId` as `X-Project-Lead` on `/api/my/*` and `/api/site-visits*`; project can be null. Owner/family have equal access. | Mobile 15–17, 42–55 |
| Account | `GET/PUT /api/me`; public avatar URL; notification list/count/read/read-all. | Mobile 57–61 |
| Brief | `GET/PUT /api/my/requirement-form`, `PUT .../rooms`, `POST .../submit`, `POST .../approve`, `GET .../activities`. Scalars and rooms are separate; room replacement omits/deletes absent rooms. | Technical 854–861, 2375–2428, 2500–2521; existing `api.dart:275–321` |
| PRD | `GET /api/my/requirement-form/pdf`, `POST .../prd-approve`; distinct from brief approval. | Mobile 77; Technical 860, 866 |
| Quotes/invoices | `GET /api/my/quotes`, `POST /api/my/quotes/{id}/decision` with `decision`/optional `comment`; invoices and invoice PDF. Quote item fields include `section` and boolean `heading`, not per-item category. | Mobile 78–79; Technical 2241–2273 |
| Drawings | `GET /api/my/drawings` returns all customer projects; filter `leadId` locally before lists/counts. `APPROVED` awaits customer; `FINAL` approved; internal WIP is not customer-visible. Existing approve/request-changes paths match. | Mobile 83–96 |
| Discussion | `GET /api/my/messages?drawingId=...`, `POST /api/my/messages` with body/optional drawingId; general chat retains drawingId; 409 before studio accepts. | Mobile 98–101 |
| Schedules | `GET /api/my/drawing-schedule`, `/api/my/execution-schedule`; common read shape; 404 until published/approved. Count COMPLETED items. | Mobile 81–82, 103–108 |
| Visits | `GET/POST /api/site-visits`, `POST /{id}/cancel`, `POST /{id}/confirm`, `PUT /location`; respect phase flags and required negative-confirmation note. | Mobile 115–148 |
| Punch | `GET /api/project-workspace?leadId=...&type=PUNCH&siteVisitId=...`; `PUT /api/project-workspace/{id}` with status/version and allowed `nextStatuses`. | Mobile 137 |
| Private bytes | Document content, site photo, PRD/invoice PDF require Bearer; site photos exclude selfies and customer coordinates/IP. | Mobile 19, 77, 79, 139 |
| Orders | `GET /api/my/orders` account-wide; `POST /api/orders` items/address/phone/checkoutKey/expectedTotal, one result per vendor. Keep retry key after uncertain failure. | Mobile 156–167; existing checkout regression |
| Public discovery | `GET /api/public/designers[/{id}]`, `/api/public/studios[/{slug}]`; no designer list query filters documented. | Technical 981–984, 2185–2232 |
| Catalog | `GET /api/shop/products` filters category/room/companyId/q/shopCategory/shopSubCategory/city; detail and `/api/shop/vendors`. Prefer controller `companyId` over old web summary `vendor`. | Technical 1023–1025, 2070–2090 |
| Material browse | Categories, browse/detail/similar and brands under `/api/materials`. No customer quote request schema is established by admin `MaterialRequest`. | Technical 808–813, 1742–1802; Mobile 169 |
| Consultation | `POST /api/enquiries` requires name/phone/email/city; optional propertyType/budgetBand/message/companyId; creates lead without user. Not equivalent to selected-project callback. | Technical 987, 1525–1538 |

Treat `/api/public/**`, `/api/materials` browse, shop browse and OTP as unauthenticated/public exceptions to the generic Bearer convention. Never forward Bearer to arbitrary external image URLs. Keep existing 20-second timeout, server JSON message and late-401 protection when extending shared transport.

## Outstanding contract gates

| Plan gate | Current status | Missing acceptance evidence |
|---|---|---|
| C1 Auth | Documented, with registration ambiguity | Successful existing/new/family flows and actual registration payload/return fixture. |
| C2 Isolation | Documented only | Test users with two leads, owner/family/revoked/foreign resource matrix and authenticated file checks. |
| C3 Documents | Exact older brief/PRD/quote shapes available | Current floor-plan response, state/revision failures and persistence round trips. Prior backend drawing-transition/query-width failure still unverified. |
| C4 Explore | Exact older public contracts available | Current responses, actual shop category values, pagination and optional field behavior. No designer presence/rating/project-count fields documented. |
| C5 Other flows | Visit/schedule/punch paths documented | Callback body/response, complete site shape, visit allowed-action rules, punch paging/conflict shape, no-project brief flow. |
| C6 Visual | Two-tab scope confirmed; root's fresh Safari review now confirms My Designs at the supplied URL | Actual phone layouts/pixel comparison and final cart/material quotation scope. No missing workspace URL remains. |

Do not invent a callback payload, new-project creation API, online designer state, or annotation model. Missing contracts block the affected flow, not unrelated safety/model work. No gate above is marked staging-verified.

## Tooling and baseline results

All commands below ran on 26 October before application edits.

| Command | Actual result |
|---|---|
| `command -v flutter` / `command -v dart` | `/Users/jatinbalani/Desktop/Development/flutter/bin/flutter` and `/bin/dart` in that SDK. Cached Dart SDK and package config are present. |
| `curl --connect-timeout 8 --max-time 12 ... https://crm.bespokedesign.in/api/public/options` | Exit 6, “Could not resolve host”, HTTP 000. No response JSON; no staging fixture captured. |
| `flutter analyze` | Exit 1 before analysis: cannot write SDK `bin/cache/engine.stamp` outside writable roots. |
| `flutter test` | Exit 1 before tests: same SDK engine.stamp permission error. No test-pass claim. |
| `CI=true FLUTTER_SUPPRESS_ANALYTICS=true DART_SUPPRESS_ANALYTICS=true /Users/jatinbalani/Desktop/Development/flutter/bin/cache/dart-sdk/bin/dart analyze lib test` | **Exit 0, “No issues found!”** Static baseline is verified; this is not a Flutter test/build result. |
| Cached Dart invoking `bin/cache/flutter_tools.snapshot test --no-pub` | Exit 1: cannot open SDK `bin/cache/lockfile`. No tests executed. |
| `xcrun simctl list devices booted` | CoreSimulatorService connection invalid/refused and log access denied; no device inventory obtainable. |
| `adb devices` | ADB daemon cannot install listener, “Operation not permitted”; no device inventory obtainable. |

### Writable SDK follow-up

An existing writable SDK copy was found at `/private/tmp/bespoke-flutter-sdk` (3.9 GB), with Flutter 3.41.9 / Dart 3.11.5. No new SDK download or clone was necessary. Existing cached dependencies were sufficient; no tracked package/config changes resulted.

Commands used `CI=true FLUTTER_SUPPRESS_ANALYTICS=true DART_SUPPRESS_ANALYTICS=true`:

| Command | Actual result |
|---|---|
| `/private/tmp/bespoke-flutter-sdk/bin/flutter --version` | Exit 0. Version available; optional GitHub tag refresh could not resolve github.com. |
| `/private/tmp/bespoke-flutter-sdk/bin/flutter pub get --offline` | **Exit 0, Got dependencies!** No network dependency download needed. |
| `/private/tmp/bespoke-flutter-sdk/bin/flutter analyze --no-pub` | **Exit 0, No issues found! (7.0s)** Full Flutter static baseline verified. |
| `/private/tmp/bespoke-flutter-sdk/bin/flutter test --no-pub` | Exit 1: all six test files failed at loading, before assertions, because the test runner could not bind a server socket at `127.0.0.1:0` (`Operation not permitted`, errno 1). Zero tests passed; these are environment failures, not observed application assertion failures. |

The SDK write barrier is resolved using the writable copy. Test-runner localhost socket access, native simulator/device access, staging DNS and test fixtures still block E2E and pixel comparison. Run the same test command in an execution environment with authorized localhost socket and native-device access. Do not mark native acceptance complete based on static analysis.

No application files were edited for Phase 0. No account secrets, customer data or unverified sample fixtures were added.

### Visual-reference update

Root's fresh Safari screenshot/accessibility review now confirms the My Designs workspace at the supplied Stitch URL. Accessible metadata identifies primary `#b85d36`, `notoSerif`, light mode and `rounded-sm`. Wide layout shows cream background, compact serif header and uppercase MY DESIGNS, phase/reference/share row, title/address, tinted studio panel with rating and two white contact rows (avatar/call/chat), hotline footer, Project Folio heading, two-column white document cards, palette and fixed prototype navigation. The user's two-tab scope overrides the prototype's four links. Phone rendering remains unverified.

### Socket-free local test execution investigation

A temporary runner at `/private/tmp/bespoke_run_socket_free_tests.sh` generates imports of existing `test/*_test.dart`, uses the installed `test_api` Declarer/Suite/LiveTest APIs to execute their unchanged setup/assertions/teardown, compiles with Flutter's installed frontend server and directly invokes `flutter_tester --disable-vm-service --non-interactive`. This avoids the outer Flutter CLI's socket-based test controller. It does not replace native-device or authenticated E2E tests.

Final Phase 1 local verification: `/private/tmp/bespoke_run_socket_free_tests.sh` compiled with exit 0 and ran the engine with exit 0: **41 passed, zero failed, zero skipped across 11 test files**. This includes 12 API contract/session/isolation tests, two auth widget tests, five brief-save safety tests, two chat safety tests, one document safety test, and the original 19 tests. The runner imports actual test files rather than rewriting assertions. Compile and run logs: `/private/tmp/bespoke_socket_free_compile.log`, `/private/tmp/bespoke_socket_free_run.log`.

Early diagnostic runs caught two incorrect test-label expectations (shared labels are uppercase); those tests were corrected by their owning implementers and included in the clean final run. A transient concurrent-edit signature mismatch was also resolved before the accepted compilation. The reusable script stops on compiler errors, and failed assertions return a nonzero engine exit.

This temporary runner uses internal APIs of the installed `test_api` version and deliberately remains outside application source. Standard `flutter test` remains the canonical check when localhost access is available. Script failures propagate nonzero exit; skipped tests are counted separately. Logs are in `/private/tmp/bespoke_socket_free_compile.log`.

This proves local unit/widget assertions only. It does not verify authenticated staging, native platform plugins, physical-device behavior or pixel parity. Targeted font inventory found no Noto Serif files in project/Google Fonts app caches or `/private/tmp`; Inter fonts exist in a cached dependency asset, while Inter Tight and Work Sans are different fonts. Exact-reference typography still requires actual matching font assets.
