# BeSpoke implementation analysis

Reviewed: 13 October 2026. This is an analysis of the existing implementation, not a feature implementation or a claim of end-to-end certification. Application code was not changed.

Updated against the supplied October 2026 [Product Document](/Users/jatinbalani/Downloads/PRODUCT_DOCUMENT.md) and [Technical Document](/Users/jatinbalani/Downloads/TECHNICAL_DOCUMENT.md). There are now 16 numbered findings. Findings 13–16 compare this checkout with documented contracts; they are not live-backend reproductions. Registration compatibility is now the first integration priority, alongside the data-loss fixes.

**What this repo does:** BeSpoke is a Flutter customer app for interior-design projects. Customers register, submit requirements, review drawings and proposals, read project documents and payment records, message a studio, and place vendor orders. The assumed load is one customer session per device, intermittent mobile connectivity, and multiple customers using a separately deployed backend.

## Scope and architecture

The checkout contains one app, with 20 screen files, six Dart test files, Android and iOS hosts, and approximately 8,550 lines under `lib/`. The backend, partner app, website, and `../docs/MOBILE_APP.md` referenced by the source are absent. Server ownership checks, transactions, order deduplication, pricing, email delivery, and deployment behavior cannot be established from this repository.

The supplied documents establish the wider product: a multi-tenant marketplace with customer, studio, vendor, and platform surfaces backed by Spring Boot and PostgreSQL. Signup creates a lead in the platform pool; a preferred studio does not bypass platform routing. The studio accepts the lead, prepares a brief and PRD, shares drawings and a quote, and executes the project. Quote approval creates/wins the project and raises the advance invoice; final drawings trigger later billing. These are documented server responsibilities, not business rules to duplicate in Flutter.

The architecture is small and understandable:

1. `main.dart` initializes credentials, refreshes public options, and validates restored sessions before showing private screens.
2. `api.dart` supplies a static HTTP client, JSON parsing, request timeouts, credential persistence, and session-expiry handling.
3. `models.dart` maps server responses into typed objects. Orders remain maps rather than typed models.
4. Stateful screens own their loading, mutation, and error state using `FutureBuilder`, local fields, and callbacks.
5. `Shell` retains four tabs in an `IndexedStack`. A `briefVersion` notifier refreshes some brief-dependent screens.
6. `theme.dart` and `widgets/widgets.dart` provide a consistent shared UI kit. `widgets.dart` is only an export alias, not a second widget implementation.

This app does not need a new state-management framework to fix the problems below. Most fixes belong in the existing screen state and API boundaries.

## Existing implementation coverage

| Area | Implemented flow | Important limit |
|---|---|---|
| Registration | Customer details → registration → request email code → verify → shell | Incompatible with documented verified-code registration and returned session; see finding 13 |
| Authentication | Password and email OTP UI; customer-role check; native secure token storage; legacy token migration | Documented WhatsApp default is absent; customer password login is rejected by the documented backend; see finding 14 |
| Restored session | `/api/me` validation; retry on connection failure; 401 logout | Role/access enforcement on the backend is unverified |
| Brief | Three-step editor; scalar and room writes; submission; read-only scope; approval; activity history | Save ordering and exit behavior have data-loss paths; separate PRD approval is absent |
| Project tracking | Journey stages, studio routing, brief completion, pending-proposal banner | Timeline is hidden for pre-payment/pre-design leads and the suggested alternate route is absent |
| Drawings | Status filtering, private-file fetch, customer approval/change request, version metadata | No usable PDF viewer; superseded drawings are still included in status-only approval filtering |
| Proposals | Grouped line items, server totals, approval confirmation, change requests | Grouping uses obsolete item categories instead of documented sections/headings; see finding 16 |
| Documents | Lead-scoped list, image preview, acceptance/change requests | Non-image review requires the web portal; concurrent decisions can overwrite displayed state |
| Payments | Read-only invoice ledger, balances, payment history | No payment gateway; this is explicit product behavior |
| Chat | Initial fetch, five-second polling, send, locked-project state | Send/poll races and composer clearing need correction |
| Shop | Categories, room filters, search, product detail, latest product fetch | Full-list API and nested shrink-wrapped grid; no client pagination |
| Checkout | One product, quantity, address, phone, expected total, stable retry key within a screen | Key is lost when the screen is recreated; server reconciliation/deduplication is unverified |
| Orders | Order status, line items, totals, address, refresh | No cancellation or payment flow is implemented |
| Notifications | Fetch, unread count, explicit read/read-all, supported destination routing | No push-notification integration; shell badge refreshes at startup and after closing notifications |
| Profile | Edit contact details, orders/documents/payments navigation, support, sign-out | Shell initials do not refresh after profile edits |
| Platform/release | Android Gradle config and iOS Runner/CocoaPods | No CI workflow found; release builds were not run |

## Must fix

### 1. Saving before the brief loads can replace existing data

**Location:** `lib/screens/brief_wizard_screen.dart:225`, `:281`, `:386`.

**What this is:** The wizard starts with empty scalar and room collections and fills them asynchronously.

**Problem:** The app-bar “Save & exit” action is enabled while loading and after a load error. Clicking it can send `{}` and `[]` to replacement endpoints before existing content has been fetched; the room endpoint explicitly deletes omitted rooms.

**Fix:** Allow writes only after successful prefill, and enforce that condition inside save methods as well as in the UI. Keep retry and non-writing exit available after a load failure.

**If we skip it:** A slow or failed read can be followed by a successful write that clears the customer's rooms and potentially scalar answers.

### 2. Autosaves can commit in the wrong order

**Location:** `lib/screens/brief_wizard_screen.dart:266`, `:302`, `:314`, `:325`.

**What this is:** Next and Back launch `_persist` without awaiting it; final save uses the same endpoints independently.

**Problem:** A customer can save answer A, change it to B, and save again while A is still pending. If the server processes A last, old data replaces B. A pending autosave can also overlap final submission.

**Fix:** Serialize wizard writes, snapshot each payload, and await pending saves before final submission or exit. Disable navigation and editing during the minimal blocking save path if that avoids adding a queue.

**If we skip it:** The UI can show successful completion while the server retains an older answer. This assumes the replacement semantics documented in `api.dart`; server-side conflict checks are unavailable to inspect.

### 3. Back and Close discard unsaved answers without warning

**Location:** `lib/screens/brief_wizard_screen.dart:314`, `:373`.

**What this is:** `_back` on the first step and the system-back handler pop the route directly.

**Problem:** Entering answers and pressing the app-bar back button or system Back bypasses `_saveAndExit`. `_dirty` records successful writes, not unsaved edits, so it does not protect the current form contents.

**Fix:** Route exit through one save/discard policy. Wait for successful saving, or let the customer explicitly discard edits; retain the screen when saving fails.

**If we skip it:** Current-step edits vanish, particularly after a failed autosave.

### 4. Sending one message can erase the next draft

**Location:** `lib/screens/chat_screen.dart:79`, `:281`.

**What this is:** The composer stays editable while sending, and `_send` clears its controller after success.

**Problem:** Send “Hello”, then type additional text during a slow request. The success callback clears that new text even though it was not submitted.

**Fix:** Disable the composer while sending, or clear only the exact submitted draft while preserving subsequent edits.

**If we skip it:** Customers lose unsent messages during ordinary slow-network use.

### 5. Chat polling can remove or duplicate a just-sent message

**Location:** `lib/screens/chat_screen.dart:53`, `:66`, `:87`.

**What this is:** Polling replaces the whole message list while sending independently appends a message.

**Problem:** An older poll can arrive after a send and remove its newly appended message. Conversely, a poll that already includes the sent message can finish before the POST response, after which `_send` appends the same ID again. Polls can overlap because their interval is shorter than the request timeout.

**Fix:** Permit one poll at a time, discard stale poll responses after a mutation, and merge send results by message ID.

**If we skip it:** Sent messages temporarily disappear or appear twice, undermining confidence that a message was delivered.

### 6. Concurrent document decisions restore stale statuses

**Location:** `lib/screens/documents_screen.dart:39`, `:174`.

**What this is:** Only the document matching `_busyId` is disabled, and each response updates the list captured when its action began.

**Problem:** Accept document A and then B before A finishes. Each response starts from the old list; the last response can restore the other document's old status. `_busyId` also stops accurately representing both pending requests.

**Fix:** Serialize decisions across this screen, or merge each response into the current list using per-document pending state. A screen-wide guard is the smaller change.

**If we skip it:** Successfully accepted documents appear undecided again and invite repeated actions. This is a client display race, not proof of server data loss.

### 7. Saved rooms can disappear from the brief summary

**Location:** `lib/screens/brief_screen.dart:239`, `:253`.

**What this is:** The Rooms card is added inside the household-section rendering loop.

**Problem:** Empty household fields cause `continue` before the Rooms card is reached. A brief containing property details and a kitchen, but no optional household answers, hides the kitchen in the scope summary.

**Fix:** Render Rooms independently of whether the household section has scalar rows.

**If we skip it:** Customers review or approve an incomplete representation of their saved scope.

### 8. New customers cannot reach the advertised journey view

**Location:** `lib/screens/projects_screen.dart:171`, `:188`; `lib/screens/profile_screen.dart:180`.

**What this is:** The timeline appears only when there are drawings or recorded invoice payments.

**Problem:** Earlier leads are told to use “Profile → Your design journey”, but Profile contains no such entry. A tree-wide search found no alternate timeline call site.

**Fix:** Show the existing journey timeline for a lead even before it qualifies as an active project, or restore the advertised Profile entry.

**If we skip it:** Customers cannot follow studio matching and early enquiry progress.

### 9. Private PDF drawings cannot be reviewed before approval

**Location:** `lib/screens/design_detail_screen.dart:23`, `:292`; `lib/screens/documents_screen.dart:115`.

**What this is:** Private drawing content is always passed to `Image.memory`; the drawing code explicitly anticipates PDF uploads.

**Problem:** A successful PDF download reaches an image decoder with no error builder. It provides no readable drawing or useful open-file action, while drawing approval is still offered. Document PDFs show a portal message but no working navigation to that portal.

**Fix:** Recognize supported content types and provide authenticated PDF viewing or a working authenticated portal handoff. Handle decoder errors for malformed images too; do not put bearer tokens into public URLs.

**If we skip it:** Customers cannot inspect some files they are asked to approve.

## Should fix

### 10. Registration can request a code for a different email than it registered

**Location:** `lib/screens/signup_screen.dart:64`, `:72`, `:216`.

**What this is:** Registration reads the email, awaits the response, then reads the still-editable field again to request the OTP.

**Problem:** Submit email A and change the field to B while the request runs. The account is created for A, but the code request and success screen use B.

**Fix:** Snapshot submitted registration values and use the same email throughout verification. Disable edits during registration.

**If we skip it:** Customers can reach verification for the wrong address and fail to access the account they just created.

### 11. The test suite misses the most important mutation and session behavior

**Location:** `test/brief_wizard_test.dart`, `test/checkout_test.dart`, `lib/api.dart`, `lib/main.dart`.

**What this is:** There are 19 declared Dart tests across six files. Existing tests cover formatters, some parsers and timeline logic, design version controls, notification reads, and one checkout retry.

**Problem:** There are no session/API tests, wizard save-lifecycle tests, chat concurrency tests, or document-decision concurrency tests. The brief test named “every wizard field” checks only four keys and never verifies an outgoing request against a server contract.

**Fix:** Add focused regression tests for findings 1–10 and session restoration, expired-token handling, logout, and offline retry. Reuse the injected callbacks already used by checkout and notifications where practical.

**If we skip it:** Static analysis and the existing tests can stay green while data loss and stale-state bugs return.

### 12. Setup documentation points developers at the wrong environment

**Location:** `README.md:15`, `README.md:62`; `lib/api.dart:22`.

**What this is:** The README describes local defaults and an older feature set.

**Problem:** Plain `flutter run` actually defaults to `https://bespokedesign.in`, not localhost or the Android emulator. The README also says notifications are decorative and describes an outdated signup flow. A developer following it can unintentionally exercise production writes.

**Fix:** Document the real production default, show explicit local `API_URL` commands, update the feature table and OTP flow, and provide working references for the absent backend/spec.

**If we skip it:** Development and testing assumptions remain wrong, including which environment receives customer registrations and orders.

## Implementation sequence and verification

The documentation reconciliation below adds an integration step before this original reliability sequence: align registration and sign-in with the deployed API contract, then restore PRD completion and quote rendering. Keep the original finding numbers so earlier references remain usable.

| Order | Smallest coherent change | Verification needed |
|---|---|---|
| 1 | Repair wizard loading, save ordering, and exit handling together | Delayed prefill; failed prefill; overlapping saves; Back after failed save; submit waits for writes |
| 2 | Render rooms independently and restore early journey access | Brief with rooms and empty household; lead with no drawings/payments |
| 3 | Correct composer and poll coordination | Type during send; poll resolves before/after POST; slow overlapping polls |
| 4 | Serialize document decisions and snapshot signup email | Two pending decisions; email edited during delayed registration |
| 5 | Provide a usable private-file review path | Authenticated image/PDF, corrupt file, 401, access denial, offline retry |
| 6 | Add session tests, reconcile API contracts, update README | Expired session vs offline; wrong role; stale 401 after new login; no silent production test writes |
| 7 | Run release verification in a writable SDK environment | `flutter analyze`, `flutter test`, Android build, iOS build, device journey with a test backend |

Before touching the wizard API contract, inspect `roomsPayload` at `brief_wizard_screen.dart:186`: it has no call sites, while all three save paths send raw `_rooms`. Its comment says it removes server-owned fields and invalid items, but only the missing backend can establish whether those raw fields are rejected. Wire or remove it only after resolving that contract; this report does not label unverified server rejection as a confirmed bug.

The supplied `RoomRequest`/`RoomDto` tables resolve part of that uncertainty: rooms have `heightFt`, `lengthFt`, `widthFt`, and `depthFt`; room items also have dimensions. The unused helper drops these values, so wiring it in unchanged would lose documented fields. Current raw-map saves preserve them. Preserve every writable field before introducing a whitelist, and test a room with dimensions and nested items. The document does not establish how unknown JSON properties are treated.

The two-request scalar/room save is not atomic. Serializing client requests prevents same-device reordering, but safe concurrent edits by customers and studio staff may need a backend version/conflict check. Checkout also needs a server-backed decision on recovering an uncertain order after the screen/app is closed; the current test covers retry only while its state survives.

For load growth, chat currently downloads its full history every five seconds: 1,000 open chat screens imply approximately 200 requests/second before other traffic. That is arithmetic, not a measured server bottleneck. Confirm expected concurrency before choosing incremental retrieval, pagination, or push delivery. Do not add those systems speculatively.

Release configuration observations: Android permits cleartext traffic in its main manifest and explicitly falls back to debug signing when release keys are absent. The default API uses HTTPS. Scope cleartext to development and make the publishing pipeline verify signing before distribution; no production credential leak or signing failure was demonstrated here.

## Documentation reconciliation — additional must-fix contract gaps

### 13. Registration uses the old order of operations and ignores its session

**Location:** `lib/api.dart:188`; `lib/screens/signup_screen.dart:42`, `:64`. Evidence: Technical Document §4.1, AuthController, AuthResponse, RegisterRequest.

**What this is:** The documented API verifies an email or phone code before registration and returns `AuthResponse` with a token, user, and lead ID. `propertyType` is documented as `NotBlank`.

**Problem:** The app registers without `code` or `phoneCode`, allows property type to remain unset, discards the registration result, and only then requests an existing-account OTP. Against the documented validation this can prevent account creation; even if a compatible server accepts it, the returned session is not persisted.

**Fix:** Complete OTP start/confirm first, distinguish `newAccount` from an authenticated response, collect required registration fields, submit the verified code, and persist the registration session through the existing customer-role check. Verify code-consumption details against the deployed backend before finalizing payloads.

**If we skip it:** The app's first customer journey can fail before a lead or authenticated session is created.

### 14. The sign-in choices conflict with the documented customer authentication rules

**Location:** `lib/screens/login_screen.dart:24`, `:66`; `lib/api.dart:161`. Evidence: Product Document §10; Technical Document §4.1 and AuthController.

**What this is:** Customer mobile sign-in is specified as WhatsApp OTP by default with email fallback; password login is for staff/platform and rejects customers.

**Problem:** This checkout has only email OTP plus a password alternative and no phone-OTP API methods. A customer choosing the offered password path is rejected by the documented backend.

**Fix:** Add the documented phone start/confirm flow with the specified Indian-number normalization, preserve email fallback, and remove customer password UI and stale password-based sign-out copy. Handle both returning and new-account responses.

**If we skip it:** The primary documented channel is unavailable and the UI advertises a sign-in method that cannot work for its intended users.

### 15. Brief approval does not complete the separate PRD sign-off

**Location:** `lib/api.dart:314`; `lib/models.dart` (`RequirementForm`); `lib/screens/brief_screen.dart:189`. Evidence: Product Document §§3, 6, 13; Technical Document §6 and MyController.

**What this is:** The homeowner's brief and the studio's Project Requirement Document have separate approvals. The documented `/api/my/requirement-form/prd-approve` transition opens the quote stage.

**Problem:** The app calls only `/approve`, has no PRD approval action, and does not interpret `prdSentForReviewAt` or `prdApprovedAt`. Once a studio sends the PRD, a mobile-only customer cannot complete that later step here.

**Fix:** Show PRD review status and the actual reviewable PRD/final floor plan, then offer the separate sign-off when eligible. Keep brief approval distinct; do not silently call both endpoints from one button.

**If we skip it:** The documented full customer journey requires a switch to the web portal or the studio-assisted approval path. This is a cross-surface completion gap; the documents' mobile screen list does not explicitly promise full PRD parity.

### 16. Proposal rendering reads the wrong line-item schema

**Location:** `lib/models.dart:387`; `lib/screens/proposal_detail_screen.dart:39`, `:234`. Evidence: Product Document §7.3; Technical Document QuoteDto and QuoteItemDto.

**What this is:** Current documented quotes have a category on the quote and `section`/`heading` on each line item.

**Problem:** The app instead reads `category` from every item, ignores `section` and `heading`, and renders all rows as quantity/rate/GST lines. A documented response groups all items under the empty fallback category and renders section headings as priced items.

**Fix:** Parse the documented fields, preserve sections and line order, render heading rows without prices, and continue displaying server-calculated totals. Remove the obsolete per-item category grouping after confirming no supported API version needs it.

**If we skip it:** Customers see a distorted proposal structure when deciding what scope to approve, even if the grand total is correct.

## Product boundaries and backend dependencies

| Capability | Conclusion after reading the documents |
|---|---|
| Offline invoice payments | Intentional: finance records payments. A payment gateway is not missing work in this app |
| Single-product checkout | Explicitly documented mobile scope; a multi-vendor cart is a web capability |
| Push notifications | Explicit platform roadmap gap, distinct from the implemented in-app feed |
| Multiple projects/family | Documented on web with project contexts and `X-Project-Lead`; absent here. Do not claim full portal parity or add family management without mobile scope being established |
| Floor-plan upload, PRD/invoice PDFs | Backend endpoints exist according to the docs; their absence in this checkout is not explained by missing backend capability |
| Workspace entries | The backend supports site visits, changes, issues and handover entries. This app exposes documents, not the full workspace |
| Room Lab, material library, 3D product viewer | Broader website capabilities; not automatic requirements for this customer-mobile review |
| Account deletion and policies | Documented backend/web capabilities; native profile only has static Terms and support. Mobile parity remains a product decision, not a legal-compliance conclusion from this audit |

Technical Document §11 reports a PostgreSQL drawing-transition failure (`target lists can have at most 1664 entries`) caused by excessive eager joins. Treat it as a reported release blocker affecting customer drawing approval until a matching backend revision passes PostgreSQL integration tests. It was not reproduced in this checkout, and an app-only change cannot fix it.

The same section reports committed integration credentials, a missing `REMOTE_DESIGNER` URL role, migration concerns, and partner-web session behavior. These belong in the backend/partner workstream; none were independently verified here. No credential values were needed or copied into this report.

The documentation also has version drift:

- Technical §8 lists app version `1.0.0+1` and Android ID `in.bespoke.bespoke_customer`; this checkout uses `1.0.3+4` and `in.bespokedesign.customer`.
- The mobile API table still includes `/api/auth/login` and the old registration/OTP sequence, while §4.1 and AuthController specify the newer authentication contract. The detailed auth rules are the working target, subject to deployed-backend confirmation.
- RegisterRequest's prose still mentions generated passwords; this does not override the documented customer password-login rejection.
- Product §14 says the flows were verified while also listing the drawing chain as blocked. Treat the explicit blocker as an exception to that broad claim, not as evidence of a successful current release.
- RoomItemRequest and several nested request types are not fully expanded in the appendix. The supplied documents improve contract knowledge but do not replace backend source or representative API fixtures.

## Updated implementation priorities

1. Confirm the deployed auth contract, then implement verified-code registration, session persistence, WhatsApp/default-email fallback, and required-field validation. Test both `newAccount` and existing-customer responses.
2. Repair wizard data-loss paths and preserve all documented room dimensions. Test delayed reads, reordered writes, failed exits and dimension round trips.
3. Implement faithful quote section/heading rendering and a distinct, reviewable PRD approval flow. Test the two approval stages independently.
4. Complete the original chat, document-state, journey and private-file reliability fixes.
5. Verify the reported drawing blocker in the backend against PostgreSQL, then exercise the full signup → brief → PRD → quote → invoice → drawing journey on a test environment.

## New design reference — Stitch project workspace

Source: [Stitch preview supplied by the user](https://stitch.withgoogle.com/preview/15417265256258361461?node-id=3c30aba55de243b5bbe03d9822c0e50a&raw=1&pli=1), inspected on 13 October 2026. Treat this as the latest supplied direction for the visible workspace. One node was available; the rest of the app's new designs and linked detail screens have not been verified.

The preview's accessible content shows a **My Designs project workspace**, with a project title, phase, reference number, address/area, project switcher, share action, studio card, architect and site-manager contacts, eight workspace cards, an approved-material palette, and bottom navigation for **Orders / My Designs / Site Visit / Support**. This is a change in navigation and feature scope, not just a theme change to the current Home / Designs / My Projects / Profile shell.

The preview's logo description specifies primary `#b85d36`, `notoSerif`, light mode and small rounded corners. These are design metadata, not measured styles for every component. The current Flutter theme uses `#B4552D`, Fraunces headings, Inter body text and 16-pixel card radii. A subsequent successful visual inspection confirms cream backgrounds, a beige studio panel, white cards, terracotta accents, serif headings and restrained corner rounding. Exact font sizes, spacing tokens and contrast ratios were not measured.

| New workspace card | Existing implementation to reuse | Work or contract needed |
|---|---|---|
| My Design Brief | `BriefScreen`, `BriefWizardScreen` | Retain editing, submission and lock states; fix saves before integrating |
| My PRD (Specs Doc) | Requirement-form API and raw response | Dedicated review state, dimensions/specs, final-floor-plan viewing and separate PRD approval |
| BOQ / Quotation | `ProposalsScreen`, `ProposalDetailScreen`, `PaymentsScreen` | Correct sections/headings; distinguish quotation totals from invoice instalments and actual paid amounts |
| Site Visits & Audits | Documented project-workspace entries | Customer-facing list/detail filtered to site visits; appointments, photos and audit fields need verified contracts |
| Drawing Schedule | Documented backend schedule model | No native screen; documented `/api/leads/**` schedule routes are staff-only, so a customer-authorized read path is needed |
| Drawings WIP & Redlines | `DesignsScreen`, revision and change-request metadata | Show only customer-shared versions; no documented native markup editor or redline annotation contract |
| Approved Drawings (GFC) | Drawing list/detail with `FINAL` state | Use customer-finalized drawings; `APPROVED` currently means awaiting customer approval. A GFC stamp is not established by the documented status alone |
| Project Schedule | Documented execution schedule/project data | Customer-authorized schedule retrieval and a native view; do not repurpose the lead-sales timeline as an execution schedule |

Supporting design elements also need explicit mapping:

- **Switch project:** use documented `/api/my/project-contexts` and the selected project header where supported. Reset all project-specific futures and pending views on selection; do not assume every endpoint scopes identically, since the drawing-list documentation also describes all owned leads.
- **Studio and custodians:** existing `Journey` includes a limited company card and one designer. The two named contacts, registration/qualification details, rating, review count and direct role-specific chat are not supplied by those models. The current customer chat API is one lead thread, not separate architect and site-manager conversations.
- **Callback and site booking:** a visible label does not establish scheduling or callback semantics. Verify the workflow before adding a submission action.
- **Palette/spec board:** the brief has finish preferences, and the wider product has a material library. Neither alone establishes a project-specific approved palette with the provenance implied by this design.
- **Navigation:** shop discovery, profile, notifications and payment access still exist in the product. Their new destinations are not established by this single preview. Preserve access during implementation until the complete navigation map is supplied or agreed.
- **Illustrative data:** the project, studio, personnel, review score, amounts, dates, binder counts, LiDAR references and construction milestones in the preview are design examples. Do not ship them as customer data or infer new backend capabilities from the copy.

Implementation order for this design: resolve authentication and data-loss issues first; establish selected-project context; compose the workspace from existing brief/proposal/drawing/order components; then add PRD, site-visit and schedule views against verified customer contracts. Reuse the shared theme and components rather than introducing a second UI kit. Add project-switching isolation checks and tests that internal drawings and staff-only schedule routes are not exposed through customer navigation.

### Latest visual and interaction review

The latest inspection obtained usable Safari screenshots of the upper workspace and lower palette/navigation area, plus the accessibility tree. The visible layout has a project header, a full-width studio/contact panel, a two-column grid of eight equally weighted cards, a palette strip and persistent bottom navigation. The visual direction suits a premium architecture service; the main weakness is task prioritization rather than decoration.

**Keep:** the warm, restrained palette; project identity and phase near the top; separate brief and PRD cards; and separate in-progress versus finalized drawings. Those distinctions help users understand which document they are viewing and where their approval belongs.

| Priority | Observation | Recommended implementation |
|---|---|---|
| High | All eight cards have similar prominence. Three drawings awaiting review, a payment due and tomorrow's visit compete with completed/locked documents. | Place a compact next-action area immediately below the project header, driven by actual review, payment and appointment states. Keep the full document grid below it. |
| High | Clicking the PRD card and project switcher produced no visible content or navigation change. | Specify and implement their destinations, loading/error states and selected-project behavior. This observation establishes a prototype gap for these two controls, not a failure of every preview control. |
| High | Navigation changes to Orders / My Designs / Site Visit / Support. Profile appears as an image, and shopping and notifications have no established destination in this node. | Define a route map that preserves existing customer tasks. Make the profile control an accessible action; decide whether the site-visit card opens the same destination as its tab. |
| High | Accessible card names contain icon ligatures such as `assignment`, `fact_check` and `arrow_forward`. Callback and spec-board text have no exposed button/link in the inspected tree. | Exclude decorative icons from semantics; give actionable elements concise names, roles and adequate touch targets. Verify focus order and screen-reader announcements in the implemented app. |
| Medium | Status chips, metadata and contact actions look small in the wide capture. Long descriptions and unused horizontal space make the grid harder to scan. | Shorten card copy and promote meaningful counts/statuses. Use one column on narrow phones and a constrained two-column layout where space allows. Verify text scaling and contrast on device before choosing final tokens. |
| Medium | Labels include custodians, binders, PRD, BOQ, GFC, MEP, redlines and LiDAR. | Prefer customer-facing labels such as Your Team, Project Documents, Requirements & Specifications, Quote & Payments, and Approved Construction Drawings. Retain technical terms as secondary labels where useful; only use construction-ready claims when supported by the workflow. |
| Medium | Only a populated project is visible. Empty, locked, loading, failure, overdue and revision states are unspecified. | Define states per card, including no assigned team, no uploaded drawings, pending PRD approval and unavailable schedules. Show actual backend status rather than static success chips or sample counts. |

Suggested hierarchy: **project identity and switcher → next required action → project documents → team/contact panel → approved materials**. Keep contact access easy to reach, but avoid having the full studio profile push urgent customer actions below the fold. Group document cards by purpose or lifecycle if the eight-card list remains difficult to scan after shortening the copy.

**Inspection limits:** This is a visual, accessibility-tree and limited interaction review of one wide preview node, not a pixel-accuracy audit. Phone layouts, text scaling, keyboard traversal, measured contrast and linked detail screens remain unverified. The Stitch connector is still unavailable in this session; inspection used Safari. A prepared MCP configuration snippet is not an authenticated connection.

## Checks and limits

- Git working tree was clean before analysis. Only this report was added.
- Inspected entry/session handling, API methods and models, the major read/write paths, all six Dart test files, shared UI, dependency/configuration files, and native launch/build configuration. Secondary layout/copy and generated platform content were sampled rather than exhaustively audited line by line.
- Direct cached Dart analysis of `lib` and `test` printed **“No issues found!”**. Its process then exited with an error because telemetry tried to modify a file outside the permitted workspace. This is not a clean command exit.
- Standard `flutter analyze` and `flutter test` could not start because the SDK attempted to write `engine.stamp` outside the writable roots. Invoking cached Flutter tooling directly also failed to open its SDK `lockfile`. No test-pass or build-pass claim is made.
- No live production API requests or customer-data mutations were performed. Findings are source-backed execution scenarios, not device reproductions.
- Backend authorization, database transactions, actual API response shapes, production infrastructure, dependency vulnerability status, device accessibility/layout, and release signing were not verified.

**Verdict:** Substantial customer functionality exists, but this checkout is behind the documented authentication and proposal contracts and cannot complete the PRD journey. Align those contracts, repair brief data-loss paths and chat/document state races, and verify the reported backend drawing blocker before release sign-off. Keep the existing architecture and add narrow regression tests.

**Not checked:** Runtime tests/builds and backend integration remain unverified; the SDK write restrictions and missing backend prevent complete end-to-end validation.
