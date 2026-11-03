# Android and iOS release plan — Explore/Orders + My Designs

Updated 26 October 2026. Planning only; no application changes or deployment. This replaces the 13 October plan wherever scope or contract decisions differ. Historical findings remain in `PROJECT_ANALYSIS.md`.

## 1. Confirmed scope and evidence

**User decisions:** Android and iOS, release date based on readiness, **two bottom tabs: Explore/Orders and My Designs**. Order history, profile and existing help open as secondary screens. The new contract is deployed to staging at `https://crm.bespokedesign.in`.

**Working defaults:** label the first tab **Explore**, with a visible Orders action. Returning users with projects open My Designs; users without a project open Explore. Preserve existing product checkout. Full cart and customer material-quote purchasing remain scope questions; do not silently add them. Site visits and schedules are secondary destinations from My Designs cards, not extra tabs. A new Support ticket center is outside this release.

| Evidence | What it establishes | Limit |
|---|---|---|
| [Supplied Stitch preview](https://stitch.withgoogle.com/preview/15417265256258361461?node-id=3c30aba55de243b5bbe03d9822c0e50a&raw=1&pli=1) | Fresh Safari screenshot/accessibility review on 26 October shows Explore: city selector, brief CTA, designer directory, portfolio buttons, Material Library, Modular, Home Center, rooms and consultation CTA. Cream/terracotta, serif headings, restrained cards. | The prototype draws four navigation links; the user's two-tab decision overrides it. Clicking My Designs caused no visible change. Phone/detail layouts were not verified. |
| `PROJECT_ANALYSIS.md:302–350` | Earlier inspection of the same link recorded the eight-card My Designs workspace, team panel and palette. | Historical evidence: the current node opens Explore. Reconfirm the workspace reference before visual sign-off. |
| `/Users/jatinbalani/Downloads/MOBILE_API_CONTRACT.md` (190 lines) | Current customer contract, primary source for auth/projects/documents/visits/orders. Section references below refer to this file. | Handoff summary omits several bodies and DTOs. Deployment is user-confirmed, not independently tested here. |
| `/Users/jatinbalani/Downloads/TECHNICAL_DOCUMENT.md` | Older public directory, materials and catalog contracts omitted by the mobile handoff. | Revalidate against staging; the new contract wins where they conflict. |
| Flutter source and six Dart test files | Current implementation and reusable patterns below. | No runtime/build or authenticated API tests in this planning task. |

Staging access attempt: web fetch failed and terminal DNS resolution failed in this environment (HTTP 000). This does not establish a server outage. Test-account/fixture instructions remain missing; keep staging verification open.

## 2. Changes from the earlier plan

| Earlier assumption | New release decision |
|---|---|
| Four tabs; Support initially opens chat | Two tabs. Project chat belongs to My Designs; existing help is secondary. Ticket APIs exist but are deferred. |
| Customer schedule endpoints need creating | Both customer read APIs are now documented. Integrate and verify them; do not commission duplicates. Schedule 404 means unavailable/unpublished. |
| Visits use generic workspace entries | Use `/api/site-visits` for visits/photos/actions; workspace entries only for linked punch items. |
| Family permission rules undecided | Owner and invited family have equal access per §0. Test both, including decisions and revocation. |
| WIP/redlines area could expose internal work | No WIP. `APPROVED` awaits customer approval; `FINAL` is the approved list. Discussion is drawing-tagged chat, not graphical markup. |
| Palette needs a new material-approval service | Show brief preference chips, labeled “Palette & finishes.” Independent approval provenance is not supplied. |
| Team, rating and callback all need new APIs | Journey fields and review API are documented. Callback path exists but body/response need confirmation. |
| Explore is just the old shop | The new node includes designer discovery, portfolios and materials. Older public contracts cover much of this, pending staging checks. |

## 3. Experience and implementation map

### Explore/Orders

| Task | Implement/reuse | Contract and acceptance |
|---|---|---|
| Landing and city | Rework `lib/screens/explore_screen.dart`; reuse shared theme/widgets. Browsing city is separate from selected project/profile city. | Brief CTA opens the selected project's brief. No-project users need a verified lead-creation path; do not assume consultation creates a usable customer brief. |
| Designer directory | Add focused directory and portfolio views using `GET /api/public/designers`, `GET /api/public/designers/{id}`. | Technical Document 973–987 and 2185–2232: city/styles/profile/portfolio URLs. Filter returned city/styles locally; no list query parameters are documented. No fabricated live presence, public ratings, credentials or project counts. |
| Designer/studio work | Show actual profile and portfolio images; use `GET /api/public/studios/{slug}` if studio detail is needed. | Portfolio URLs do not establish individually named/location-tagged projects. Hide absent values. |
| Modular/Home Center | Extend existing `Api.shopProducts`/`Product`; reuse detail and checkout. | Technical 1023–1025, 2070–2090: `shopCategory`, `shopSubCategory`, `companyId`, `city`, `room`, `q`. Confirm exact store values; order-line classification alone does not define catalog filter values. |
| Material Library | Add category/list/detail using `/api/materials/categories`, `/api/materials`, `/api/materials/{slug}`. | Technical 808–813, 1742–1802. Browse/specs in scope. Quote-request/acceptance needs complete customer DTOs and scope confirmation. Admin `MaterialRequest` is not that schema. |
| Room browsing | Reuse room picklists and catalog `room` filter. | No showcase-feed endpoint found. Use approved bundled assets or real product images; no sample project counts. |
| Orders | Secondary order-history/detail route, reuse `orders_screen.dart`; add nullable item images/category and vendor grouping as needed. | §5: account-wide, newest first. Keep all orders after project switch. Mixed-category orders cannot be classified by first item only. |
| Existing checkout | Preserve single-product purchase, server totals and retry protection. | `POST /api/orders` returns one order per vendor; retain the same `checkoutKey` after uncertain failure and `expectedTotal`. New checkout intent gets a new key. Full cart is not assumed. |
| Consultation | Implement against an agreed customer flow. | Technical 1525–1538: `POST /api/enquiries` requires name/phone/email/city and creates a lead without an account. Existing-project callbacks need the real `/api/my/live-connect` schema. Do not claim a booked appointment or escrow protection without evidence. |

### My Designs

| Surface | Contract-driven implementation | Reuse / additions |
|---|---|---|
| Header/switcher | `/api/my/project-contexts`; persist chosen lead per user and reconcile membership on restore; combine journey/form identity, phase, area and reference. Distinguish studio city from property city. | `shell.dart`, `projects_screen.dart:114`, `models.dart:126–254`. |
| Studio/team/review | Nullable studio hotline/rating, designer registration/avatar and site manager. One review/project via `POST /api/my/review`; handle not-yet-accepted 409. | Existing journey cards, shared avatars/status pills; add consumed fields only. |
| Design Brief | Preserve edit/rooms/submit/brief approval and locks. Repair prefill/save/exit races before reuse. | `brief_screen.dart`, `brief_wizard_screen.dart:266–325`, `api.dart:275–321`. |
| PRD | Dedicated review screen, authenticated PDF and distinct `POST /api/my/requirement-form/prd-approve`; refresh canonical state. | New small `prd_screen.dart`; form raw fields/read-only cards. Never repurpose brief `/approve`. |
| BOQ/payments | Reuse quotes/invoices; verify complete item `section`/`heading` fixture before correcting grouping. Display server total/paid/balance/date; protected invoice PDF. | Proposals/detail/payments screens; `models.dart:354–460`. Preserve richer supported invoice statuses. |
| Visits/audits | Card opens secondary list/detail. Show findings, assignee, result, photos and linked drawing. Request/cancel/confirm/location follow §4 and server states/open-phase flags. | New focused `site_visits_screen.dart` and small detail/request views. |
| Visit punch items | `GET /api/project-workspace?leadId=…&type=PUNCH&siteVisitId=…`; update with `version` and allowed `nextStatuses`. | Narrow API/DTO additions. Refresh on conflicts; resolve paging before totals. |
| Drawing schedule | `/api/my/drawing-schedule`; completed schedule items / all items. | New `schedule_screen.dart`, reused for both documented shapes. Empty approved schedule differs from 404. |
| Awaiting drawings | Parse `leadId`/`section`; filter all-project response before counts/lists/detail links. Current shared `APPROVED` sheets show decision actions. | `designs_screen.dart:49`, `design_detail_screen.dart:49,190–212`; preserve supersession tests. |
| Approved drawings | Selected-lead `FINAL` sheets, correct revisions/files and history. | Existing views. Label “Approved Drawings”; do not add unsupported construction-release claims. |
| Project schedule | `/api/my/execution-schedule`, actual milestones/target date; not lead-sales timeline. | Same small schedule view, separate source/title. Zero items cannot produce a completion percentage. |
| Palette | Chips from `colourPalette`, `woodTone`, `metalFinish`, `flooringPreference`; omit empty values. | Existing brief raw values, no new material-selection backend. |
| Discussion/chat | Extend messages/send with optional `drawingId`; general chat shows drawing title. Preserve 409 project lock. | `chat_screen.dart`, `api.dart:387–396`, `Message`. No separate staff DMs or second chat system. |
| Floor plans/private files | Verify `/api/my/floor-plans` shape; add working authenticated PDF rendering. | Existing zoom/image byte handling in documents/drawing detail and `Api.privateFile`. Download alone does not meet review-before-approval. |

Profile, notifications, terms, signout, existing project documents, finance and help remain reachable. Render actual avatar URL; profile updates refresh the shared header. New avatar upload is deferred unless requested for release acceptance.

## 4. Shared correctness rules

- Capture session token and selected lead when an operation starts. Scope `/api/my/*` and `/api/site-visits*` as documented; orders remain account-wide even if carrying the convention header. Catalog/account/notifications do not become project-filtered. Workspace routes use explicit `leadId`.
- Key project widgets, private-file state and timers by session/project. Old responses cannot repaint a new project. Validate saved selection against membership. Logout clears project state; offline failure alone does not erase valid credentials.
- Resolve unsaved edits before leaving/switching; pending writes remain attached to their original project. Never silently fall back to newest project after a selected-context failure. Backend membership checks remain mandatory; client drawing filtering is not authorization.
- Extend binary loading with exact same-origin allowed routes for document bytes, visit photos, PRD and invoice PDF; Bearer/scope and late-401 protection apply. Never send tokens to arbitrary absolute image URLs. Public `/uploads` remain public.
- Preserve existing JSON error messages/timeouts. Treat 409 by operation: messaging lock, already-decided approval, optimistic conflict. Existing `isLocked` cannot describe every conflict.
- Load independent cards with partial-success/retry. Failed request does not equal zero pending actions. Only schedule 404 has its documented unavailable meaning.
- Convert instants to local display; keep date-only values as calendar dates. Visit completion = COMPLETED/non-cancelled with zero guard. Preserve “Passed with remarks”; assignee attribution is not proof of a separate digital signature.
- Use server-calculated money. Quote approval is not payment. No gateway, escrow guarantee or independent material-approval claims are introduced.

## 5. Phase 0 — documentation and staging gate

Owners below are responsibilities, not assigned people. Produce checked-in fixtures/contract references, an endpoint scope/state table and reproducible test-user setup. Copy exact documented paths/bodies, not guessed APIs.

| ID / owner | Resolve before affected work | Required proof |
|---|---|---|
| C1 Backend + Flutter | Phone/email OTP, `newAccount` registration request/response, session and lead linking. OTP start may return no JSON. | Existing/new/family flows and fixtures; remove assumptions about old `/request`/`verify` aliases. |
| C2 Backend + QA | Two projects, family access, revoked/foreign lead and per-ID authorization; all-project drawing exception. | Read/download/mutation matrix for files, schedules, visits, punch, decisions and chat; no unauthorized fallback. |
| C3 Backend + Flutter | Brief writes/room replacement/submit/approve omitted by handoff; full PRD/floor-plan/quote shapes, stale-revision behavior. | Persistence round trips and representative fixtures. Reproduce/repair or close the previously reported PostgreSQL drawing-transition failure with staging evidence. |
| C4 Backend + Flutter | Older directory/studio/material/shop APIs, category values, city/styles and pagination. | Empty/populated/error fixtures. Controller says `companyId`; do not copy undocumented `vendor` from the old web summary. |
| C5 Backend + product | Callback schema, consultation/new-lead behavior, no-project brief path, schedule statuses, visit site/actions and punch paging/conflicts. | Exact payloads/allowed transitions and truthful unavailable states. Block affected tasks only. |
| C6 Product + QA | Current workspace reference, two-tab labels/default landing, phone layouts and final cart/material quote scope. | Accepted route map and populated/empty/error/locked states; no full-parity claim before this. |

**Exit:** C1–C4 accepted for the first slice; remaining feature gates have owners/decisions. The URL alone does not prove endpoints. No authenticated staging checks have passed in this task.

## 6. Implementation phases

Reuse local state/notifiers, `http`, secure storage, theme, `SectionCard`, `StatusPill` and Loading/Error/Empty views. No new state framework or workflow engine.

| Phase / dependency | Work and copy sources | Verification and guards |
|---|---|---|
| **1. Session, scope and safety** — C1–C3 | Align `api.dart:148–209`, login/signup and SessionGate with phone OTP/email fallback/newAccount. Add context selection using existing request handling at `api.dart:98–142`. Repair successful-prefill guard, serialized brief snapshots/exit handling, chat send/poll and document-decision races. | Failed/delayed prefill cannot write; latest edit survives slow saves; send does not erase next draft. Old-token 401 cannot log out newer session; old-project requests cannot update new project. No undocumented revision parameters. |
| **2. Two-tab shell** — phase 1, C6 | Replace old shell tabs at `shell.dart:55–90`; avatar pushes Profile rather than selecting index 3. Wire Orders/Browse/help/bell/finance, project header and workspace. Adapt existing tokens to approved reference. | No dead tabs/lost features. Zero projects, unassigned studio, long names and partial failures work. Single column on narrow phones; two only where readable. No desktop grid forced onto phones. |
| **3. Explore and stores** — phases 1–2, C4–C6 | Directory/portfolio, material browse and store routes. Extend `Api.shopProducts:399–415` and `Product:611–645`; reuse rooms/product detail/checkout/orders. Consultation only after C5. | Filters/category routing, missing images/data, empty/retry and orders work. Checkout retry/total checks pass. No fake presence/ratings or customer quote DTO inferred from admin CRUD. |
| **4. My Designs documents/team** — phases 1–2, C2–C3/C5 | Header/team/review, safe brief, PRD, BOQ/payments, scoped drawings, palette, floor plans, protected PDF and drawing discussion. Reuse existing decisions/dialogs. | Separate brief/PRD decisions; counts only selected shared sheets. Stale/duplicate decisions, family access, missing manager/review and private PDF expiry work. No WIP or invented signatures. |
| **5. My Designs visits/schedules** — phases 1–2, C2/C5 | Secondary visit list/detail/request, photos, linked sheets, punch confirmation; shared read-only schedule view and summaries. Copy mobile §4 payloads/§3 schedule shape. | Open-phase request gate, required negative-confirmation note, server cancellation rules, photo privacy, conflict reload, timezone/date-only and zero denominator checks. No staff schedule routes/selfies. |
| **6. Integrated release verification** — phases 3–5 | Update fixtures/routes/README/native config; complete gates below and prepare signed candidates. | Every retained feature has data or accepted unavailable state; actual tests/device results recorded. UI composition alone is not completion. |

Dependency path: **contract fixtures → session/scope/safety → shell → Explore + My Designs → visits/schedules completion → native acceptance → release candidate**. Explore and workspace work can proceed independently after shared scope is stable.

Reforecast after Phase 0 and the first complete two-project slice. No fixed date is promised; backend/product decisions and store review remain external dependencies.

### Files, callers, tests and configuration

| Area | Existing scope | Additions/updates |
|---|---|---|
| Session/contracts | `lib/api.dart`, `models.dart`, `main.dart`, login/signup | Narrow DTO additions, scope and binary handling, meaningful auth/context fixtures. |
| Routes/shared UI | Shell/theme/shared widgets/profile/notifications | Two-tab routes, header/profile state and notification routing that establishes target project first. Preserve used `widgets.dart` exports. |
| Explore/orders | Explore/orders/checkout | Focused designer/material destinations, catalog filters and nullable thumbnails. |
| Workspace/documents | Projects/brief/wizard/proposals/detail/payments/designs/detail/documents/chat | PRD view, PDF handling, scoped discussion. All wizard entry points (brief/workspace/Explore) capture project. |
| Visits/schedules | No existing screen/API/DTO support | Small visit/punch/schedule additions; share only genuinely identical schedule shape. |
| Native/dependencies | `pubspec.yaml`, Android Gradle/manifest, iOS project/Info.plist | No package/version selected in planning. PDF rendering needs an actual platform capability/library; dial/email needs OS integration. Evaluate narrowly with current official documentation during implementation. Picker/permissions only if upload enters scope. |
| Tests/docs | Six existing test files, README | Preserve checkout retry, drawing supersession, notification and brief-mapping regressions; add tests for new nontrivial behavior and update affected fixtures. |

## 7. Release checks and rollout

| Gate | Required evidence | Owner |
|---|---|---|
| Contracts | Retained C1–C6 decisions; staging build identified; owner/family fixtures with two projects. | Backend + product |
| Functional | Explore → product/detail → checkout → orders; brief → PRD → quote/invoice; sheet changes/revision/approval; visits/photos/punch; published/unpublished schedules. | Flutter + QA |
| Isolation/integrity | Wrong lead/resource denied; delayed switching; logout/login as different user; family/revoked membership; no internal drawings/selfies/coordinates; no stale decision overwrite. | Backend + QA |
| Automated | `flutter analyze`, `flutter test`; targeted prefill/save order, scoped stale response, auth, PRD separation, schedule 404, visit math/conflicts, protected-file checks. Six existing test files pass or have justified updates. | Flutter |
| Native experience | Narrow and larger phones, scaling, TalkBack/VoiceOver, contrast/touch targets, keyboard, offline/error/resume, authenticated images/PDF. Compare approved Explore/workspace references. | QA + product |
| Upgrade/config | Upgrade preserves valid session and safely initializes project selection. Explicit staging API_URL for QA; explicit verified production API_URL for release. Do not infer production from staging host. | Flutter + release |
| Signing/distribution | Verify real Android signing: `android/app/build.gradle.kts:52–57` currently falls back to debug key when key.properties is absent. Verify iOS bundle/provisioning; choose versions/builds against store state (local `1.0.3+4`). | Release owner |
| Release decision | Signed Android internal + iOS TestFlight candidates accepted; no open data-loss/authorization/approval blocker; release notes and recovery owner. | Product + QA + release |

Candidate checks during implementation, in an SDK-writable environment:

```sh
flutter analyze
flutter test
flutter build appbundle --release --dart-define=API_URL=https://crm.bespokedesign.in
flutter build ipa --release --dart-define=API_URL=https://crm.bespokedesign.in
```

These are staging candidates, not production releases. Build success does not prove signing, authenticated flows or visual acceptance. Production builds require the verified production host/final store numbers.

Keep backend additions backward compatible with installed apps/website. After native acceptance, release through internal/TestFlight validation and a controlled rollout; watch available OTP/file/order/approval errors and authorization/404/409 changes. Halt rollout on integrity failures. Installed mobile releases cannot be instantly rolled back, so recovery depends on server compatibility. No build submission/publication is authorized by this planning task.

## 8. Open items, deferrals and limits

Still needed: staging test-account/fixture process, fresh My Designs visual reference, complete missing DTOs/allowed transitions, callback/new-project consultation rules, final checkout/material-quote scope. Platforms, readiness-based timing, staging URL/deployment and two tabs are already confirmed.

Deferred: standalone Site Visit/Support tabs, new ticket center, avatar upload, graphical redlines, role-specific DMs, independent material approval board, gateway/escrow integration, live designer presence and secure sharing. Full cart/material purchasing stays pending scope answer. Visit/schedule secondary screens remain included because My Designs requires them.

Primary risks: cross-project state leakage, brief data loss, stale approvals, unauthenticated private files, missing Explore data and debug-signed Android builds. Prior reported backend drawing-transition failure stays open until closed with staging evidence.

Not checked: authenticated staging behavior, complete current design flows, runtime tests/builds, production/store configuration. Only this plan changed; no release gate is claimed passed.
