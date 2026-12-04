# PTGLOBALEDU Mobile — Build Tracker

> **Rule for Claude + owner:** every time work is done, update this file in the same turn
> (status, Log, Decisions, Known issues). When a phase/module completes, also update the
> docs in `j:\PTglobal\docs\mobile-app\` (README status, 02 architecture, 03 milestones).
> **Web project `J:\laragon\www\ptglobal_web\ptglobaledu` is read-only** (only exception: the
> owner-approved local `.env`, which is gitignored).

_Last updated: 2026-11-23_

---

## 1. Local dev environment

| Item | Value |
|------|-------|
| Local DB | MySQL (Laragon) database `ptgl_db`, imported from `J:\all_folder_of_C_drive\ptgl_db (3).sql`; 119 tables, 149/149 migrations applied. **Never `migrate:fresh`.** |
| API server | `cd J:\laragon\www\ptglobal_web\ptglobaledu` → `J:\laragon\bin\php\php-8.3.1-nts-Win32-vs16-x64\php.exe artisan serve --host=0.0.0.0 --port=8000` |
| App → API | default `http://192.168.0.193:8000/api/v1` (PC LAN IP, real phone on same Wi-Fi). Emulator: `--dart-define=API_BASE_URL=http://10.0.2.2:8000/api/v1` |
| Test login | `demo1@gmail.com` / `Test@12345` (local DB copy only; password was reset for testing) |
| USB/wireless adb (no firewall needed) | `adb reverse tcp:8000 tcp:8000` then `flutter run --release -d <device> --dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1` (adb is in the Android SDK platform-tools folder under your user AppData Local Android Sdk) |
| phone can't connect over wi-fi? | Windows firewall: allow inbound TCP 8000 (admin): `netsh advfirewall firewall add rule name="ptg-api-8000" dir=in action=allow protocol=TCP localport=8000` |
| Release build | `cd ptglobal_app && flutter build apk --release` → `build\app\outputs\flutter-apk\app-release.apk` |
| Checks | `flutter analyze` + `flutter test` must be clean before every build |

## 2. Phases / modules

Legend: ✅ done · 🟡 partial · ⬜ not started · ⛔ blocked (backend)

| Phase | Module | API slice | Status | Notes |
|-------|--------|-----------|--------|-------|
| P0 | Splash, onboarding (5 steps), Pip mascot, design system | — | ✅ | Pip is now the **owl** from `learning-process-video.mp4` (navy, cream belly, orange glasses, grad cap + tassel); `CustomPainter` state machine, 8 moods (no Rive file) |
| P0 | Sign-in screen (Pip reactions) | S1 | ✅ | Real `POST /auth/login` |
| P1 | Foundation: Dio client, envelope, errors, token vault, SWR cache, Riverpod, session | S0 | ✅ | `lib/core/` |
| P1 | Auth: login, OTP verify/resend, session restore, logout, 401 handling | S1 | ✅ | Forgot/reset password UI ⬜ (toast only) |
| P1 | App shell + bottom nav (Home / Contests / Profile) | — | ✅ | |
| P1 | Home dashboard (stats, next action, completion, open contests) | S2 | ✅ | Cached + pull-to-refresh |
| P1 | Contests list (search, type filter, infinite scroll) + detail | S3 | ✅ | Brochure/reading downloads ⬜ |
| P1 | Profile: full view (Account/Campus/Personal), edit with cascading pickers, avatar upload/remove, sign out | S2+S8 | ✅ | |
| P2 | Register + pay (free/bypass tested; Razorpay SDK wired, live keys untested) | S4 | ✅ | category picker, SRN dialog |
| P3 | Quiz player (all answer modes, palette, timer, autosave+retry, resume) | S5 | ✅ | API e2e tested; UI to verify on phone |
| P3 | Result, leaderboard, winners, certificates tab + PDF download | S6 | ✅ | Scores hidden until published |
| P4 | Upload contests (file picker, limits, entry status) | S7 | 🟡 | Built, not tested (no upload contest in local DB) |
| P1 | My contests tab, Certificates tab, Home journeys | S2 | ✅ | |
| P1 | Forgot / reset password | S1 | ✅ | |
| — | Native sign-up | `POST /auth/register` | ⛔ | Not in API yet |
| — | Events, gallery, parent/teacher/jury | — | ⛔ | Not in API yet |

## 2b. Web parity audit (student portal) — 2026-11-23

Source: web `my/profile/{dashboard|profile|contests|certificates}` + public contest flow. ✅ in app · 🟡 partial · ❌ missing · ⛔ no REST API yet.

| Web feature | App | API |
|-------------|-----|-----|
| Dashboard: welcome + campus line + avatar | ✅ | S2 ✅ |
| Dashboard: best score % | ✅ | `dashboard.best_percent` ✅ |
| Dashboard: Next up actions | ✅ (profile action only routes to profile) | ✅ |
| Dashboard: profile strength | ✅ | ✅ |
| Dashboard: open contests | ✅ | ✅ |
| Dashboard: snapshot stats | ✅ | ✅ |
| Dashboard: Continue contests (journeys + level steps) | ✅ | `dashboard.journeys` ✅ |
| My contests tab (registrations, SRN, payment, levels, reading) | ✅ | `registrations[]`, `journeys[]` ✅ |
| Certificates tab (list, download PDF, verify) | ✅ | `certificates[]`, S6 ✅ |
| Profile view: Account / Campus / Personal | ✅ | `GET /profile` ✅ |
| Profile edit (all fields + cascades) | ✅ | `PUT /profile` + S8 masters ✅ |
| Avatar upload / remove | ✅ | ✅ |
| Contest list + detail | ✅ | S3 ✅ |
| Brochure / essay form / reading materials | ✅ | S3 ✅ |
| Register + pay (Razorpay) | ✅ | S4 ✅ |
| Quiz play (levels, timer, autosave, submit) | ✅ | S5 ✅ |
| Result, leaderboard, winners | ✅ (ceremony page ❌) | S6 ✅ |
| Certificate download/verify | ✅ | S6 ✅ |
| Upload / essay contest entry | 🟡 built, untested | S7 ✅ |
| Forgot / reset password | ✅ | S1 ✅ |
| Sign-up (student/campus) | ❌ | ⛔ `POST /auth/register` missing |
| Social login (Google etc.) | ❌ | ⛔ |
| Events (list, register, pay, certificate) | ❌ | ⛔ |
| Art gallery / Art Exhibition (like, share, inquire) | ❌ | ⛔ |
| Books (browse, pay, read) + cart | ❌ | ⛔ |
| Blog / Educator speaks | ❌ | ⛔ |
| Assessments, country profiles, kalakriti, about, contact, legal | ❌ | ⛔ (could be WebView/static) |

**Status 2026-11-23:** every row marked ✅ is implemented in the app. What remains is only what has no REST API yet (⛔ rows) plus upload-contest testing.

## 3. Architecture decisions (keep consistent)

- **State:** `flutter_riverpod` (Notifier/FutureProvider, no codegen). **HTTP:** `dio`. **Token:** `flutter_secure_storage`. **Cache:** `shared_preferences` (SWR, per-user scope, wiped on logout). **Images:** `cached_network_image` with decode-size cap.
- **Layers:** `core/` (config, network, storage, ui, theme, providers) · `features/<name>/data` (models + repository + notifiers) · `features/<name>/presentation`.
- **Models:** hand-written, tolerant (`core/util/json.dart`); never throw on missing fields.
- **Scale rules:** lists use `SliverList` builders + 12-per-page pagination; searches debounced (380 ms) and cancellable; identical in-flight GETs are shared; GET retries once on network error; only page 1 / dashboard cached; images decoded at display size; one shared shimmer ticker per skeleton.
- **Errors:** everything becomes `ApiException(kind, code, errors)`; screens show `StateMessage.error` (Pip) or `StaleBanner` over cached data.
- **Media URLs:** `Env.media()` rewrites local-host URLs (127.0.0.1, *.test) to the API host so phones can load images.
- **Offline/cached start:** session restored before first frame; Home shows cached dashboard instantly.
- **No business math in Flutter** (fees, eligibility) — display what the API returns.

## 4. Known issues / TODO before production

- **Deep P2 spec for the web dev:** `docs/mobile-app/11-BACKEND-P2-API-SPEC.md` (written 2026-11-23).
- **Backend requests (docs/mobile-app/10-BACKEND-API-REQUESTS.md): P0 + P1 are DONE by the web dev (commit e920ce43, 2026-11-23)** and verified: dashboard 500 fixed, pending college/school allowed on PUT /profile, submit hides score until published (A.63), contest detail exposes promo_video/faqs/info+award sections/partners/includes/ceremony/results_gallery/related/featured/discover, level details, uuid on dashboard rows, audio passage listen. Still pending (P2): register, social login, change password/delete account, events, gallery, books/cart, blog, content pages, app/config, device tokens, notifications.

- **Backend bug (web repo, read-only for us):** `app/Services/Api/ProfileService.php` selects `contests.card_image`, which no migration creates -> `GET /dashboard` returns 500 for any student with a registration. Locally worked around with `ALTER TABLE contests ADD card_image VARCHAR(255) NULL`. Must be fixed on the real server/DB too.
- **Local test data changed (ptgl_db only):** 5 sample questions attached to contest 1 level 1; contest + `contest_schedule_windows` dates moved to "live now" (originals: contest 2026-12-16..20; backup table `_bak_windows`); demo1 and ivraj2025 passwords = Test; demo1 registered to contest 1. Restore dates: `UPDATE contests SET contest_start_at='2026-12-16 00:00:00', contest_end_at='2026-12-20 00:00:00' WHERE id=1;` + copy `_bak_windows` back.
- `POST /contests/{uuid}/attempts/{a}/submit` returns score even before results are published; the app ignores it and reads `/result` (rule A.63). Worth fixing on the backend.
- Quiz question types audio/video media only open externally (no inline player yet); drawing/file_upload answer modes not built.

- Android: `usesCleartextTraffic="true"` for local HTTP → restrict (network security config) when staging/prod HTTPS URLs are set.
- Release APK is **debug-signed**, `applicationId com.example.ptglobal_app` → needs keystore + real id before Play Store.
- Contest image for rows uses `logo-book.png` fallback from API when no banner.
- Dashboard rows lack contest `uuid` → resolved via `/contests?q=name` (extra request on tap). Ask backend to include `uuid`.
- 60 fps on a real mid-range phone not yet measured.
- Forgot/reset password flow not built.

## 5. Log (newest first)

### 2026-12-03 - Moved to a Mac (app setup)
- Paths now: app `~/Documents/PTglobal/ptglobal_app`, web `~/Documents/ptglobal_web/ptglobaledu`. Windows `tool/start_local.ps1` does not run here.
- Installed Flutter 3.44.0 (`~/development/flutter`) and Android Studio; restored `~/.android/debug.keystore`; removed Windows `build` / `.dart_tool`; new `android/local.properties`; Gradle memory 8G -> 3G (8 GB Mac).
- Checked: pub get, analyze clean, 190 tests pass. Left: Android SDK (Android Studio wizard), phone pairing, release build. Web setup and Xcode/iOS not done.

### 2026-12-03 - Admin app colours v3 (professional)
- User feedback on v2: gradients and many colours looked like a circus. Same layout, now solid navy + white + grey; colour only where it means something (status, trend, import result, reject / delete).
- Removed the per-subject colour system from the staff code. Student app unchanged. No web changes.
- Checked: analyze clean, 190 tests pass, rendered screenshots reviewed, release build installed on the phone (local server).

### 2026-12-03 - Admin app redesign v2 (colourful)
- User feedback: the flat admin design was too bland. Redone as a "premium campus console": gradient headers, shadow cards, a colour per subject, colourful avatars and icons, small reveal / count-up motion.
- Dashboard now has quick actions, student status bar, "Waiting for approval", and colourful "Today" tiles. Student app design unchanged. No web changes.
- Checked: analyze clean, 190 tests pass, screens checked from rendered screenshots, release build installed on the phone (local server).
- Left: "Account & security" and "Contact support" still use the student style.

### 2026-12-03 - Admin app design + Students module complete
- Staff/admin logins have their own plain "admin panel" theme and components (`lib/features/staff/ui/`); the student app is unchanged. Rules and research: `docs/mobile-app/23-ADMIN-DESIGN-SYSTEM.md`.
- Redone: Dashboard, Manage, Profile, Edit profile, Students list / detail; flat bottom bar.
- Students module finished: add, edit, delete (only if the server allows), CSV import, bulk Verify OTP in a "Select" mode with confirm.
- Fixed while building: boards / countries / states lists are not searched by the server, so the form filters them itself.
- Web: API only (`Api/V1/Console/StudentFormController`, routes, `StudentFormTest`).
- Checked: app analyze clean, 190 tests pass; local server add -> prefill -> edit OK, staff delete 403 as on web; release build installed on the phone.
- Left: "Account & security" and "Contact support" pages still use the student style.

### 2026-11-24 — API check: web commit e1e3c259 ("newapi", Events B1)
- New and verified live: `GET /events` (public, `q`, `when=upcoming|past`, pagination meta, drafts hidden, `online_url` always null in lists), `GET /events/{uuid}` (overview_html, highlights, attend_for, fee, `registration`, `can_register` + `block_reason`; `online_url` only when the registration is confirmed/paid), `POST /events/{uuid}/register` (free -> confirmed, idempotent, capacity enforced "fully booked", past event "closed", paid -> `pending_payment`), `POST /events/{uuid}/pay` (validation OK; Razorpay order fails locally with "Authentication failed" because the local Razorpay secret is invalid, same as contests), `GET /events/{uuid}/certificate` (404 `certificate_unavailable` before issue, 401 without token), `GET /me/events` (not paginated, 401 without token). Contest endpoints + `POST /payments/razorpay/verify` still behave as before. `features.events` is now true in `/app/config`.
- Notes: fully-booked/closed errors have no machine `code` (only `errors.event`); `/me/events` has no pagination meta; `fee.gateways` is a list of `{code,label}`.
- Product decision (see below): the app does NOT need Events, so no Events screen will be built unless the client asks.

### 2026-11-23 — Decision: notifications (A6) OUT OF SCOPE
- The client did not request push/inbox notifications and email already covers the important events, so A6 (devices, notifications, preferences) is dropped, not just deferred. Web dev keeps any local A6 work on a branch, not merged/migrated. Revisit only if the client asks.

### 2026-11-23 — API check: web commit 34a3b214 ("newapi")
- New and verified live (curl, local server): `GET /app/config` (ETag + 304 works), `GET /auth/availability`, `POST /auth/register` (student; school + college + "other name" fallbacks; role forced to student; duplicates/terms/validation OK), OTP verify -> token, `POST /auth/change-password` (wrong current, mismatch/weak, success, `logout_other_devices` kills other tokens but keeps the current), `DELETE /auth/account` (wrong/missing password, success anonymises + status 0, token dies, login fails, availability frees the email), public page `/delete-account` 200.
- Findings: college sign-up also requires `university_id`; `resend_seconds` = 30; a student whose campus is pending can still log in (matches the website); `features.events/gallery/books/blog` are false and `social_login` is [] in config (flags to honour in the app).
- Still not in the API (65 routes): social login, devices/notifications, events, gallery, books, cart, blog, pages/contact/country, home.
- Next mobile modules unlocked: sign-up wizard, Security screen (change password + delete account), config gate (version/maintenance/support/payments key).

### 2026-11-23 — Bug: quiz progress bar filled only the first segment
- Root cause: `SegmentedProgress.value` is measured in *segments* (0..count) but the quiz header (and the My-contests level bar) passed a 0..1 fraction, so five bars never filled beyond the first. Fixed: quiz uses `quizProgressValue(index, answered)` (all earlier questions done + current when answered; all 5 fill after Q5), level bar uses `doneCount`; both animate. Verified on the phone (Q1 answered -> bar 1; Q3 -> 2 bars; Q5 answered -> 5/5 full) and in `test/progress_test.dart`. Result date is now formatted ("26 Dec 2026").

### 2026-11-23 — Bug: "Read more" blanked the contest page
- Root cause (reproduced in a widget test): the About card used `OverflowBox(maxHeight: infinity)` inside a `ConstrainedBox(maxHeight: infinity)` when expanded -> "RenderConstrainedOverflowBox was given an infinite size", so the page rendered nothing and stopped scrolling. Replaced with `ExpandableBlock` (contest_blocks.dart): measures the real content height, collapses only when long (>290 px), no unbounded layout, keeps the block in view after "Show less". Regression tests: `test/expandable_test.dart`.
- Wrote `docs/mobile-app/11-BACKEND-P2-API-SPEC.md` (deep P2 spec) for the web dev; waiting for their modules.

### 2026-11-23 — Backend P0/P1 integrated
- Verified the web dev changes against the live local API (dropped my local `card_image` workaround and re-pended Demo College / school to prove the fixes). Replaced the temporary web-page scraping with API fields: `contest_extras.dart` (promo video, FAQs, info/award sections, partners with roles, ceremony, winners gallery, related/featured/discover). New UI blocks (`contest_blocks.dart`): related/featured strips, website feed, rich level cards (questions, attempts, instructions), "Ready to begin?" start sheet, winners gallery, ceremony card. Journey rows use `contest_uuid` (no list scan) and submitted levels open their result via `attempt_uuid`. Quiz player: audio passages (listen-limit aware, signed URL via audioplayers). Level states from API.
- Tests: `test/api_contract_test.dart` (fixtures captured from the real API) + live checks (A.63, pending college/school update, listen error path).

### 2026-11-23 — On-device test pass (adb screenshots)
- Drove the release app on the Galaxy phone against local Laragon: Home, contest detail (+video player), quiz start/answer/leave, My contests, Profile all OK. Fixed from it: status-bar icon contrast (global dark overlay, light on dark screens), hero play button overlapping chips, Home next-action icon + tap (opens the contest), registered contests show "Joined", contest uuid lookup by slug (paged list), Resume vs Start label.

### 2026-11-23 — Audit round 3 (student login)
- Added: Explore filters (audience, fee, sort) with active-filter count; tappable reading materials in My contests (opens PDF); certificate verify-by-code (public API); Help & legal section in Profile (support, privacy, terms, refund, about, app version); submission reference download; "session expired" notice; contest-list filters wired to the paged list/cache.
- Verified school-track profile + masters cascades against the API (works; pending-school validation bug is the same backend issue as pending college).
- Still blocked on backend: see `docs/mobile-app/10-BACKEND-API-REQUESTS.md`.

### 2026-11-23 — Contest detail redesign
- Replaced the long text page with: collapsing banner hero (title, chips, play button), fact cards (fee, levels, register by, results), pinned tab chips (Overview / Levels / Results / Awards / FAQ), card sections, expandable About, key-date timeline, in-app YouTube player, partners, related contests, richer `HtmlLite` (headings, tappable links).

### 2026-11-23 — UI polish
- Home scroll fix (SliverFillRemaining + GridView intrinsic bug). Profile redesigned: navy hero (avatar with completion ring, role chip, campus line, quick stats), "finish profile" nudge, segmented Account/Campus/Personal card, Edit/Sign out row. Bottom nav is now a floating pill bar (active tab expands with label).
- Local data: Demo College (id 675) was `approval_status=0`, so `PUT /profile` failed with "selected college id is invalid" (backend rule rejects unapproved colleges even when unchanged) -> approved locally. Backend gap: should allow the student current college like degree/major.

### 2026-11-23 — Web parity pass (audit -> implement)
- Audited web student portal vs app (see 2b). Built: Home journeys/avatar/best score, My contests, Certificates (PDF download via authed file helper `core/files.dart`), full Profile + Edit + avatar, Register/Pay flow, Quiz player + results/leaderboard/winners, brochure/essay/reading downloads, upload-entry panel, forgot/reset password. 5-tab shell: Home, Explore, My contests, Certificates, Profile.
- Live-tested against local API: profile get/update, masters cascades, register, quiz start/answer/resume/submit, result/leaderboard/winners shapes.

### 2026-11-23 — Mascot redesign
- Studied the owl in `learning-process-video.mp4` (frames via ffmpeg-static); replaced the teal blob Pip with the owl: egg body + head dome, cream belly with feather scallops, orange-ring glasses with tracking pupils, orange beak (opens), graduation cap + swinging tassel, leaf wings (wave, cheer, cover eyes), floating "?" when thinking, ^ ^ happy eyes, worried lids when sad. Same `PipController`/moods API, so no screen code changed.

### 2026-11-23 — P1 student shell + real API
- Imported `ptgl_db` into Laragon MySQL; created web `.env` (owner-approved); `artisan serve` on :8000; verified `/api/v1` health/login.
- Added foundation (`core/config|network|storage|util|providers|ui`), auth (login + OTP), session restore, `AppGate`/`AppShell`, Home dashboard, Contests list/detail, Profile.
- Fixed a bug found by test: failing shared GET leaked an unhandled async error (`whenComplete` returned the failing future).
- Tests: 6 passing (`widget_test`, `data_test`, `api_client_test`). Live check against local API OK (login → dashboard → contests → detail → cache).
- Release APK built (51.9 MB, debug-signed). Build fix: Kotlin incremental cache crashed because pub-cache (C:) and project (J:) are on different drives -> `kotlin.incremental=false` in `android/gradle.properties`. Android: INTERNET permission + cleartext added.

### Earlier (2026-11-20…22)
- Splash, onboarding, sign-in UI, Pip mascot (3 iterations), three release APKs.

### 2026-11-24 — Test contests seeded in local DB (ptgl_db), API flows verified
- Port 8000 was taken by another project (eye_care). PTglobal now runs on **:8001**; phone tunnel must be `adb reverse tcp:8000 tcp:8001` (app still uses 127.0.0.1:8000).
- Seeded: contest 2 School Science Olympiad (2 levels, mcq/msq/true_false/fill_blank/match/numeric/short_answer/ordering + paragraph passage), 3 College Brain Challenge (7 q), 4 Essay (both), 5 Painting (school). School category id 2 (grades 8-11). Rubrics for 4/5.
- API verified: register, start, answer (all 8 types), submit, result unpublished -> published (14/16; short_answer is manual-marked = 0), L2 unlocks after L1 pass, essay PDF + painting PNG upload (limit 100 KB, 2 pages), upload result state.
- Declared: contests 2, 4, 5 results published (results_published_at set); contest 3 and 1 left unpublished. Winners endpoint returns empty boards for upload contests even with is_winner=1 (needs jury scores?).
- Phone offline (wireless debugging off) so UI run on device is pending.
- **Bug fixed (match / fill-blank / text answers not saving):** server sends `response: []` for unanswered questions; `asMap()` returned an unmodifiable `const {}` so writing the answer threw and nothing was saved (button stayed SKIP). `asMap` now returns a fresh mutable map. Test: `test/quiz_answer_test.dart` (23 tests pass). Verified on phone: match answer -> button NEXT, bar fills, Saved.
- **Essay/upload contest tested on phone (demo1):** register -> Your entry panel -> Choose file (system picker) -> upload OK -> status "Submitted" -> View my file (download + Open with) -> results declared -> Results tab (Leaderboard/Winners) OK. Fixes: CTA said "CONFIRMED · NOT REQUIRED" -> now "You are registered" for upload contests; raw "evaluated" status prettified; My contests hides "0/0 levels" bar for upload; Winners hides empty "—" time. Client + server both reject files > 100 KB.
- **Seed lesson:** upload winners/standings come from `jury_evaluations` (status submitted) on submissions with status `submitted`, NOT from `contest_submissions.is_winner`. Seeded a jury score (27/30) for contests 4 and 5. Earlier "winners empty" note was a seeding mistake, not a backend bug.
- **Known gap:** detail screen shows cached results state until reopened (Results tab said "will be published" right after declaring). Consider refresh on tab open.
- **Local env change (2026-11-24):** Windows service MySQL84 now grabs :3306 (needs password) so Laragon MySQL could not start. Laragon MySQL runs on **:3307** (`mysqld --defaults-file=...\my.ini --port=3307 --mysqlx-port=33070`), API runs with env `DB_PORT=3307` on **:8001** (web `.env` untouched). Phone tunnel `adb reverse tcp:8000 tcp:8001`.
- **Demo contests for manual filling (college, no registrations):** 6 Logic & Aptitude (quiz, 2 levels, all 8 types + more), 7 Reading Comprehension (quiz + paragraph passage), 8 Campus Voices Essay, 9 Campus Canvas Painting, 10 Digital Art Showdown (art). Rubrics for 8-10. All free, open till 31 Dec 2026, max 3 attempts on quizzes.
- 2026-11-24 (later): PC restart -> Laragon MySQL back on :3306 (no password); API :8001 restarted without DB_PORT override; phone reconnected (adb reverse 8000->8001). health 200 does not prove DB is up, test login.
- **Bug (user report): "submitted a whole contest, back to contest, looks unsaved".** DB showed both attempts were submitted (answers saved). Cause: for contests with retakes (max_attempts > 1) the API keeps level state `is-open`, so the detail page still said "START LEVEL 1" with no trace of the submitted attempt. Fix: LevelCard shows "Your last attempt was submitted. N retake(s) left." + "View last result"; CTA says "Retake Level 1 · attempt 3 of 3". Verified on phone (contest 7).
- **Bug fixed: button text overflowing the button.** `ChunkyButton` label is now Flexible (max 2 lines, smaller font for long labels, 14 px side padding); test `test/button_test.dart`. Also: when every level is failed with attempts used up the CTA says "All attempts used" instead of the misleading "Next level locked".
- **Certificates parity (web shows pending cards):** API filters them out (ProfileService ~l.196) -> request C3 added to docs/mobile-app/10-BACKEND-API-REQUESTS.md. App ready: CertItem.available + pending card ('Available after results are published.'). Needs web dev change to appear.
- **Bug (user): "tap lower part of My-contests card -> Submitted! although I never filled anything".** Reproduced via API: leaving a quiz keeps the server timer running; when it expires the attempt stays `in_progress` (dashboard still says Resume) and is auto-submitted lazily on the next start -> app jumped straight to "Submitted!" with no explanation; level rows with a submitted attempt open the result on tap with no hint. Fixes: ResultScreen shows an orange "timer ran out -> submitted automatically" banner (explicit flag from quiz start, or time taken >= level duration); level rows show "View submission ›"; leave dialog warns about auto-submit. Backend suggestion C4 (close expired attempts / expose expires_at) added to docs/10.
- Lesson: never use perl -pi with a non-ASCII char in a replacement without -CSD (double-encoded the '·' in journey_card.dart; fixed + verified no 'Â' left in lib).
- **New demo contests (college, fresh, unregistered) + thumbnails (2026-11-25):** 11 General Knowledge Blitz (10 q, 10 min, 3 attempts), 12 Tech Quest (L1 5 q mixed, L2 passage + short answer), 13 Mental Maths Sprint (6 numeric, 5 min, ONE attempt -> good for timer/auto-submit test), 14 Short Story (essay), 15 Poster Design (art), 16 Watercolour (painting). Contests 2-10 also got thumbnails (existing files `storage/app/public/contests/banners/*.jpg`).
- **Local env:** web repo has no `public/storage` symlink (gitignored), so /storage/* 403'd. Instead of touching the web repo, the API is now served by `php -S 127.0.0.1:8001 -t <web>/public J:PTglobalptglobal_app	oolocal_router.php` (router serves /storage from storage/app/public, else Laravel; `PHP_CLI_SERVER_WORKERS=4`). Router file: `C:\Users\jeelp\AppData\Local\Temp\claude\...\scratchpad\router.php` (copy kept in `ptglobal_app/tool/local_router.php`).
- **Contest images + partners seeded (2026-11-25):** web has TWO image fields: `banner_image` (card thumbnail) and `details_banner_image` (detail hero), plus 3 partner logos (`organiser_logo`, `supported_by_logo`, `collaboration_logo`, each with a name). Seeded (all reuse files already in web storage): contest 11 = thumbnail + DIFFERENT wide Ukraine hero + 3 logos; 12 = thumbnail + different hero (png) + organiser/supporter logos; 13 = thumbnail only, partner names without logos (fallback test); 14/15/16 = organiser logo only. API verified: `banner_url`, `details_banner_url`, `partners[].logo_url` all resolve (HTTP 200 from /storage). On-phone visual check pending (phone screen was locked; do not tap blindly - an earlier blind tap landed in Samsung Wallet).
- **Detail banner fix (user: "detailed banner ok nathi"):** the wide (3:1) `details_banner_image` was drawn with BoxFit.cover at 38% opacity inside a 270 dp hero under dark gradient + star field, so the trophy/clipboard were cropped and dim. Now when the contest has a dedicated details banner (`ContestDetail.hasDetailsBanner`), the hero is the artwork shown whole (3:1, full opacity, light top scrim for the back button) and the chips/title/organiser sit in a navy block right under it (`_ArtBanner`, `_HeroInfo`, `_HeroText`). Without a details banner the old atmospheric hero is kept. Verified on phone with contest 11 (banner + 3 partner logos: PT GLOBAL EDU, Embassy of Ukraine, SKILLLINC all render).
- **Results declared (2026-11-25) for demo1's completed contests:** 1, 3, 6, 7, 9, 11 now have results_published_at set (4 was already). 9 (painting upload) got a jury score (26/30) so Winners shows. Contest 10 (art, no entry) left unpublished. Remember: quiz certificates for passed levels unlock when results are published.
- **Hidden developer screen (API base URL at runtime) — done 2026-11-25.** `lib/dev/` (config, 7-tap trigger, screen). Open: 7 taps on the sign-in owl or on the Profile > Help version text. Paste ngrok/LAN URL (auto https + /api/v1), Test connection (`/health`), Save (signs out, restarts at splash), Reset. Persisted in SharedPreferences. Gated by `--dart-define=DEV_TOOLS` (default true now; **production builds must use `DEV_TOOLS=false`** — verified the dev strings are absent from a prod libapp.so). Docs: `docs/mobile-app/12-DEVELOPER-TOOLS.md`. Tests: `test/dev_config_test.dart` (33 total pass). **Release checklist item: build with DEV_TOOLS=false + prod API_BASE_URL.**
- Production build command (remember): flutter build appbundle --release --dart-define=API_BASE_URL=https://<prod>/api/v1 --dart-define=DEV_TOOLS=false

### 2026-11-28 — Student API gap check (analysis only, web at e1e3c259, unchanged since 23 Nov)
Goal from owner: live contest exam starts 16 Dec; external logins first, admin last (recommendation given: student + exam readiness first; awaiting decision).
Open student items for the web dev: (1) guest throttles are per IP (`throttle:20,1` on /auth, 60/min masters) — a campus behind one IP could be blocked on exam day; (2) C4 expired attempts; (3) no `needs_onboarding` flag (web forces `Student::needsContestOnboarding()` via middleware, API does not); (4) no API for web `/account/verify-otp/email` (fix wrong email at OTP step); (5) C3 pending certificates; conditional: Google/Facebook login, payment webhook (paid contests only), contact form.
- Developer request list written: `docs/mobile-app/13-DEVELOPER-REQUESTS-EXAM.md` (Hinglish). **C4 corrected:** web already schedules `contests:close-expired-attempts` every minute; only the server cron is required (no scheduler runs locally).
- **App icon + Pip pull-to-refresh (2026-11-28), verified on phone.** Icon rendered from the real Pip painter (`tool/icon/generate_icons_test.dart`: adaptive fg/bg/monochrome, legacy, iOS set, Play Store 512 in `tool/icon/out/`); native launch screen now brand navy. `lib/core/pip_refresh.dart` (package `custom_refresh_indicator`) replaces RefreshIndicator on Home, Explore, My contests, Certificates, Profile: pull / "Let go!" / loading / "All fresh!" / "Could not update". Tests `test/pip_refresh_test.dart` (35 pass). Doc: `docs/mobile-app/14-ICON-AND-PULL-REFRESH.md`.
- Open (seen on Home): cards say "Start Level 1" although all levels are passed (next_actions text) — to check.
- **Fixed (app side): 'Start Level 1' on passed contests.** Server (StudentPortalService) treats a passed level with retakes left as startable. App now: all-passed contests are removed from next-action cards and show 'All levels passed'; failed-with-retries says 'Retry Level 1' / 'Retry available'. Test test/next_action_test.dart (37 pass). Web dashboard has the same server wording (optional fix for dev).

### 2026-11-28 — App now uses the BETA server by default
- `Env.buildApiBase` = `https://beta.ptglobaledu.com/api/v1` (plain `flutter run --release`, no dart-define, no local server/adb reverse needed). A saved Developer-screen override is dropped automatically when the build default changes. "Beta server" preset added. 39 tests pass.
- Beta checked (read-only): health 200, app/config ok, `APP_DEBUG` off (clean 404), `social_login: []`, `sign_up: true`.
- Beta issues for the developer: `masters/countries` currency_symbol is literally "?" (encoding); `app/config` payments mode "live" but razorpay_key is a test key (`rzp_test_...`).
- App bug seen: onboarding "School / College" cards overlap Pip's speech bubble on this phone (to fix).
- Local seed data (contests 2-16) exists only on the PC, not on beta.

### 2026-11-30 — Deep testing on beta + fixes
Full report: `docs/mobile-app/15-TEST-REPORT-2026-11-30.md`. Fixed 9 app bugs (3 critical: lost answers on slow/offline network, unconfirmed payment). New: `features/contests/data/payment_guard.dart`; tests `paid_flow`, `exam_player`, `layout_sweep` + others (69 pass). Beta blockers for admin: live level has 0 questions/no duration; material + brochure files missing; no paid contest to test. Account on beta is the owner's own: nothing was written to it.

### 2026-11-30 — Local test environment (owner started Laragon; phone on a LOCAL build)
- MySQL :3306, web at `f4305e0a`. Applied 12 pending migrations after a full backup `J:\PTglobal\db-backups\ptgl_db-before-betaversion-20261130-1021.sql` (no web code touched).
- API `127.0.0.1:8001` (router `tool/local_router.php`) + `artisan schedule:work` + `artisan queue:work` (mails/OTP go to `storage/logs/laravel.log`).
- Phone build: `--dart-define=API_BASE_URL=http://127.0.0.1:8000/api/v1` + `adb reverse tcp:8000 tcp:8001`. Code default stays beta. Logged in as demo1.

### 2026-11-30 — Local end-to-end testing, 4 more app fixes
- Fixed: ordering question showed "answered" but saved nothing until dragged (now drag or "Keep this order"; remembered per attempt in prefs). Differs from web, which still saves nothing.
- Fixed: choosing an upload file submitted it at once (entry cannot be replaced); now asks first.
- Fixed: Forgot password sent an EMPTY email when the email was typed on that screen.
- Fixed: "Create account" showed only a toast; now opens the web sign-up page.
- Phone tests (`integration_test/`, local server only): exam with all question types + network loss; forgot password -> sign in -> edit profile. 74 widget/unit tests pass.
- Phone test builds REPLACE the installed app (slow, stuck on splash if opened by hand): reinstall `--release` afterwards.
- Verified by API: sign-up (school, college), server timer expiry, result + certificate, paid (bypass), uploads, avatar, change password, delete account. Local settings changed for tests were restored.
- Backend findings for the web developer: doc 13 section F (SMTP rejected, college students cannot pay, 100 KB upload limit).
- Not tested on the phone: timer expiry and resume (widget tests only), "Keep this order", upload confirm, paid checkout, certificate download.
- Before Play Store: package id `com.example.ptglobal_app`, release signing, `DEV_TOOLS=false`, in-app account deletion, production API URL, onboarding cards overlap Pip, no git repository.

### 2026-11-30 — Plan to 16 Dec (no code)
Plan: `docs/mobile-app/17-PLAN-TO-16-DEC.md`; developer list: `16-ASK-WEB-DEVELOPER.md` (replaces 13). Web changes now allowed after the owner approves; no migrations; never push. Biggest risk: Play Store account type and testing period.

### 2026-11-30 — Web APIs added (owner approved; web branch `mobile-api-16dec`, 5 local commits, NOT pushed)
- Rate limiters separated, `needs_onboarding`, pending certificates with `available`, `POST auth/otp/update-email`, `POST contact` + `support.contact_subjects`. No migrations. Full web test suite 143/143 (test DB `ptglobal_testing`, created locally). Backup: `db-backups/ptgl_db-before-api-work-20261130.sql`.
- App still to use: `needs_onboarding`, update-email, contact. Google login waits for package name + SHA-1.

### 2026-11-30 — Social login APIs (web branch `mobile-api-16dec`, not pushed)
`POST auth/social/{google|facebook}`, register with `social_provider`+`social_token`, app config lists enabled providers + public ids. Web suite 152/152. App side not built; needs final package name, SHA-1, Android OAuth client. Facebook is off in settings.

### 2026-11-30 — App side of the new APIs (phase 1)
- New: Profile > Account & security (change password, delete account); force update / maintenance screens from `/app/config` (checked at start only); "finish your profile" gate (`needs_onboarding`, campus fields then required in Edit profile); "Wrong email? Change it" on the OTP screen; certificates show "after results" (server now sends them).
- Fixed: onboarding overflowed on small phones with large text; OTP boxes cut off on 320dp screens.
- Tests: 81 widget/unit pass. Phone (local server, web branch): finish profile -> change password -> delete account; full exam with network loss. Release build reinstalled.
- Not on phone: update/maintenance screens, OTP email change (widget tests only).
- Server dependency: needs web branch `mobile-api-16dec` deployed; on the old server these parts stay hidden or show an error, the rest works.
- Backup before changes: `db-backups/ptglobal_app-before-account-screens-20261130.tar.gz`.
- Left: app sign-up, Google button (needs package id + SHA-1), signing + package id, production URL, contact form in app, onboarding cards overlap Pip, git.

### 2026-11-30 — App phase 2: in-app sign-up, Google button, contact form
- New: `features/auth/sign_up_screen.dart` (school/college, website fields, "not in list" typing), OTP then signed in; "Continue with Google" (`google_sign_in` ^7.2, shown only when `/app/config` lists google; new person goes to sign-up with no password/OTP); Profile > Contact support is now a form (`POST contact`). Picker moved to `profile/picker_sheet.dart`.
- Tests: 89 widget/unit pass. Google needs an Android OAuth client (dev doc 16 section G) — not tested with a real Google account. Facebook not built (off on server).
- Phone (local server): new college sign-up -> emailed code -> app -> contact form -> delete account: PASS. Release build installed after it; the phone was locked, so the first screen of this build was not checked. Exam e2e not re-run after the sign-in screen change. Google button not tapped on the phone.

### 2026-12-01 — Web parity check
Certificates match the web (pending note, download, verify). Added: Home "Recent scores" (dashboard.bars), gender "Prefer not to say". 91 tests pass; release build installed (screen not checked). Still missing in app: passport (no API), events (API exists), assessments, cart, gallery, books, blog.

### 2026-12-01 — Bug hunt after the owner's report (not yet installed on the phone)
- Google did nothing: log showed `[16] Account reauth failed` (no Android OAuth client). App swallowed it; now says so under the button. Google button added to sign-up too (as web).
- Sign-up dead end with a typed board/college/degree: now uses the web's "common" lists.
- Related-contest cards overflowed with large fonts (all 16 contests). Default SVG avatar no longer decoded.
- New: `tool/live_sweep_test.dart` (all screens from captured local data), `test/screen_sizes_test.dart`.
- Web bug found (not fixed): typing a NEW university exhausts server memory (doc 16 section H).
- 2026-12-01 10:00: release build with the above fixes installed on the phone (wireless adb 192.168.0.194, reverse set); first screens checked. Owner is testing manually.

### 2026-12-01 — Certificates
Card redesigned (award badge, contest once, level/date, View certificate + Download PDF). New in-app `certificates/certificate_screen.dart` replaces the web "View/Verify" page (GET /certificates/{uuid}; no API change). 111 tests pass. NOT installed on the phone yet: the owner is testing the 10:00 build.
- 2026-12-01: release build with the certificate redesign installed on the phone.

### 2026-12-01 — Profile redesign
Profile tab: centred header with full campus name + Edit; tappable numbers; "Finish your profile" card with progress; details open on tap; Settings / About groups; Sign out apart. Edit profile: section cards, Save always visible. Fixed: opening details crashed with animations off. 112 tests + all-contest sweep pass. Research: Mobbin (Duolingo, Shop, Opal, Yuka).
- 2026-12-01: phone now runs a BETA build (no dart-define). Owner will push web branch `mobile-api-16dec` to beta and have the dev merge it; until then beta lacks the new endpoints (contact/update-email/social 404).
- 2026-12-01 11:19: owner committed (0d716155) and pushed the web API changes to origin/beta (identical to mobile-api-16dec plus one test certificate folder). Beta not yet deployed (contact 404). Phone has the beta release build.

### 2026-12-01 — School vs college check (no code changed)
- Local API: both test students log in; profile and dashboard load; contest join rules correct for school / college / both (wrong track is blocked with the web's message). Listing shows all contests to every student, same as the website. No new phone test or exam run.
- App differs from the web profile form (not fixed, waiting for owner): (1) edit-profile School list is filtered by board, web is not; (2) Degree level has no "common list" fallback when a college returns none.
- Beta dropdown data (GET only): 33 India boards, 5 with mediums, 1 with grades (CBSE); 0 approved schools; some PG/DIP degrees have no majors. For the web dev / admin.
- 2026-12-01 fix (both differences above, matching the web): edit-profile School list is unfiltered (board filter kept only while finishing sign-up); Degree level falls back to the common list when the college lists none. New `test/edit_profile_lists_test.dart`. Not yet installed on the phone.
- 2026-12-01 fix 2: edit-profile Medium offers every medium (as the web profile form) and Class is listed by board only; changing board no longer clears Medium. While finishing sign-up the web sign-up rules stay (board's mediums, class by board + medium), with the common list if that is empty. 117 tests pass, analyze clean. Not yet installed on the phone.
- 2026-12-01 14:58: release APK for beta built with all fixes above, for testing on another device: J:\PTglobal\apk\ptglobaledu-beta-2026-12-01.apk (debug-signed, DEV_TOOLS on; not a Play Store build).
- 2026-12-01: client dropped the 16 Dec limit; there is now no fixed go-live date (docs/mobile-app/17-PLAN-TO-16-DEC.md is out of date on timing).

### 2026-12-01 — What is left for the student login (checked against web 0d716155, no code changed)
- Gaps inside existing features: (1) upload contests (essay/art/painting): "Leaderboard" button errors (API 422 not_quiz_leaderboard); (2) upload contests: own jury result (`submission.result`: marks, percent, rank, certificate) is not shown; (3) video/audio question media opens outside the app (web plays inline).
- Not in the app: Events (API ready), Passport, Assessments + health report, Art gallery, Books, Cart, Blog/Educator Speaks (all need new web APIs); Country profiles, Kalakriti (info pages).
- Not verified/blocked: Google login (Android OAuth client), full phone run on beta for both tracks, paid payment with real gateway.

### 2026-12-01 — Parity step A (owner approved building the missing APIs + screens)
- Web (local, uncommitted, on `main`; no migration): `GET contests/{uuid}/leaderboard` returns jury standings for upload contests (was 422), like the website. `ResultApiService`, test in `SubmissionTest`; Submission + Result tests 14/14.
- App: standings screen for upload contests; own jury result + certificate under the entry (`submissions/own_result.dart`); question video/audio play inside the exam (`quiz/question_media.dart`). Analyze clean, tests pass. Not on the phone yet; video playback not checked on a device.
- Beta needs the web change pushed + deployed, otherwise the Leaderboard button still errors there.
- 2026-12-01 15:40 phone check (SM-G781B): upload standings, winners, own result (no-score case), video/YouTube/audio players all work. Found and fixed 3 UI bugs: "LEADERBOARD" broke mid-word (buttons now stacked); switching contest tabs hid the tab content above the screen; status-bar icons invisible on app-bar screens (theme `appBarTheme`). 121 tests pass. Phone and `J:\PTglobal\apk\ptglobaledu-beta-2026-12-01.apk` now have the beta release with these fixes (app data cleared, signed out). Not checked: scored own-result with certificate on device, video fullscreen button.

### 2026-12-01 — Parity B: Events
- App: `features/events/` (list, detail with the web's button states, free/paid join reusing the payment safety net, certificate download, related events); Events card on Home. `test/events_test.dart`; 130 tests pass, analyze clean.
- Web (local, uncommitted): event registration payload adds `has_certificate`; EventTest 3/3.
- Local ptgl_db: two demo events (slugs demo-free-online-meet, demo-paid-science-workshop). Local payment mode is `live`, so a paid join creates a real gateway order with whatever keys are configured: check they are TEST keys before trying.
- Not yet checked on the phone. Beta has no events yet. Gap: Stripe checkout not supported in the app.

### 2026-12-01 — Parity C + D: Passport, Assessments (user: build all remaining, then test on a LOCAL build)
- Web (local, uncommitted, no migration): `GET passport` (PassportController); assessments API (`AssessmentController`, `Api/AssessmentApiService`: list/filters, detail, start/resume, answer, submit, result with academic health, health.pdf, reading file). PassportTest 2/2, AssessmentTest 4/4.
- App: Profile -> Passport; Home -> Assessments (`features/assessments/`), same quiz player with an assessment repository (sends time_spent as the web does). Tests: passport_test, assessments_test.
- Not ported: public health-report verify page (opened from the PDF's QR in a browser, as on the web).

### 2026-12-01 — Parity E: Art Gallery
- Web (local, uncommitted): `Api/V1/GalleryController` (list/filters, detail with view count, like, share, inquiry); contest `results_gallery` adds `in_gallery`. GalleryTest 3/3.
- App: Home -> Art Exhibition (`features/gallery/`), native share sheet (new package share_plus), contest winning-artwork cards open the piece. gallery_test 2/2.

### 2026-12-01 — Parity F: Cart
- Web (local, uncommitted): `Api/V1/CartController` over the web's CartService/CartCheckoutService. CartTest 2/2.
- App: Home -> Cart (cart, billing, payment, done), "Add to cart" under Register on a contest (shown when the student can register; the web also shows it for ineligible contests, which then turn red in the cart). `ApiClient.patch` added. cart_test 3/3.
- As on the web, a live-gateway cart order is left pending; each contest is paid from its own page.

### 2026-12-01 — Parity G: Books
- Web (local, uncommitted): `Api/V1/BookController` (list/categories, detail, pay, file for readers only). BookTest 2/2.
- App: Home -> Books, in-app PDF reader (new package pdfx; private cache copy deleted on close). books_test 3/3. Reader itself not yet tried on a phone.
- WEB BUG: a live (non-sandbox) book payment can never be confirmed (no verify/webhook for book_purchase). The app therefore never opens the gateway for books.
- BEFORE PLAY STORE: e-books are digital goods; Google normally requires Play Billing for selling them in-app. Decide first.

### 2026-12-01 — Parity H + I: Blog, info pages
- Web (local, uncommitted): `Api/V1/BlogController` (published list with search, article + related). BlogTest 1/1. Story submission is educator-only on the web, so not in the student app.
- App: Home -> Educator Speaks (`features/blog/`); Profile -> About adds Country profiles and Kalakriti (open the website). 141 app tests pass, analyze clean.

### 2026-12-01 17:00 — Local end-to-end check of all parity features (phone SM-G781B on a LOCAL build)
- Web: full suite 167/167 (before the last CartController message change; CartTest re-run 2/2). App: 141 tests, analyze clean.
- Real local server: every new endpoint answered (passport, assessment start->result->health.pdf->certificate, gallery, cart, books incl. PDF, blog, events).
- Phone: opened all six new sections; free event registration; assessment taken to result/health; PDF reader; add to cart -> billing -> free checkout; artwork like toggle; passport.
- Fixed from the phone check: six big home cards -> compact grid under the stats; billing required-field check + readable server field names; "in your cart" message no longer stays forever.
- Not checked on the phone: paid event / paid contest via cart with a real gateway (local mode is live), health PDF open, certificate download, event certificate, blog article, inquiry send, college account for the new sections.
- Local ptgl_db now has demo data (events, assessment "Demo Class Assessment", 2 books, 2 blog posts, 3 exhibited artworks). Phone has the local build (works only while adb reverse is up).

### 2026-12-01 — Redesign step 1: Explore (approved mockup: claude.ai/artifact/MQALHZgQH6hduuJjs5oBAx)
- New `features/explore/` (ExploreTab + Poster): search + cart, featured contest, contests for the student, then Events / Assessments / Art / Books / Educator Speaks; empty or failing sections are hidden. The full contest list with search and filters is `AllContestsScreen`. Home grid removed. Books without a cover now send `cover: null` and get a drawn cover.
- explore_test 2/2; 143 tests passed before the last polish. On the phone (local build).
- Next: redesign Event, Assessment result, Book, Gallery, Article, Cart screens as in the mockup, after owner feedback.
- 2026-12-02: local server was restarted from the wrong folder (router needs `public/` as cwd), so the phone got PHP warnings with HTTP 200. Fixed; added `tool/start_local.ps1` (starts server + scheduler + queue, checks the JSON body, sets adb reverse).
- 2026-12-02: after a server restart the app kept failing (dead pooled connections each ate one request; app settings that failed at start stayed empty until reopen). Fixed in `core/network/api_client.dart` (idle connections dropped after 4 s; sign-in, asking for a code, forgot password and GETs retried on a fresh connection up to 3 times; payments and other POSTs never repeated) and `core/app_config.dart` (empty settings are asked for again after 15 s). `test/stale_connection_test.dart`; 147 tests pass. Installed on the phone (local build).

### 2026-12-02 — Test list for the end
- `docs/mobile-app/19-FINAL-TEST-LIST.md`: everything still to test once the work is done (beta, payments in test mode, college account, PDFs, exam edge cases, big data, connection, release checks). Run it when the owner says.

### 2026-12-02 — Redesign step 2: screens opened from Explore (Mobbin + web research)
- Shared kit `features/explore/kit.dart`: `Paged` (infinite scroll, filter reset, stale answers dropped) + `PagedFooter`, `HeroScaffold` (picture folds away, rounded sheet, pinned bar), `ChipStrip` (one sideways row, any number of categories), `InfoGrid`, `ReadMore`, `Pill`, `SectionTitle`, round back/action buttons. `Poster` got `fit` and `printTitle`.
- Events: Upcoming / Past tabs (server `when`), search (`q`), big card for the soonest, month headings, rows with date badge + status (Full, Closed, "n left", Ended). Detail: hero, 2x2 info grid, About (Read more), highlights, who should attend, more events, sticky Register button (logic unchanged). Explore rail now asks `when=upcoming`.
- Art: dark gallery wall (masonry, 2/3 columns), type chips + Winners, Hero transition; artwork page: full picture (contain), tap to zoom, Like/Share side by side, buying form in a white card.
- Books: 3-column cover grid (2 on small, up to 5 on tablets), category chips, drawn cover with title; detail: blurred cover backdrop, price/category pills, Read more, sticky Read / Pay button, "More in this category" rail. Still no gateway for books.
- Educator Speaks: search, big featured story, rows with thumbnail; article: hero, author row, callout box, pull quote, tags, author card, "Keep reading".
- Tests: 150 pass (new `paged_test`, events Upcoming/Past/month test; gallery/books/events anchors updated). `flutter analyze` clean.
- Phone (local build): checked Events list + detail, Art list + artwork, Books list + detail. Not yet looked at on the phone: Educator Speaks list/article, artwork picture after the `contain` fix, cover titles on book detail (built after the install). Needs a new install.

### 2026-12-02 — Study: other roles + codebase audit (no code changed)
- Web study + app audit written in `docs/mobile-app/20-ROLES-AND-ARCHITECTURE-PLAN.md`: who does what on web, duplicate-code numbers (toast x9, error block x24, pagination x20, Map models x170), target structure (core / shared / features by capability, one app), phases 0-4 (0 = foundation refactor, 1 educator, 2 campus admin, 3 jury, 4 rest). Waiting for the owner's 4 answers before touching code.

### 2026-12-02 — Phase 0 start + small UX fixes (owner feedback)
- Add to cart now shows "In your cart · View cart" (shared `cart_state.dart`, also feeds the Explore badge), with a spinner/double-tap guard while adding.
- Resend code for the OTP screen and Forgot password (`core/resend_code.dart`: server-given wait, 429 handled, offline text, spam hint); Forgot password also has "Wrong email? Change it" and keyboard "done". Server needs no change (it already returns `resend_seconds` and a 429 cooldown).
- Shared `core/feedback.dart` (`showToast`, `asApiError`, `AsyncView`) replaces 9 toast copies and 6 load/error blocks; tooltips on back/close/clear buttons. Tests: `resend_code_test`, `cart_state_test`; 155 pass.
- Remaining Phase 0 list is in `docs/mobile-app/20-ROLES-AND-ARCHITECTURE-PLAN.md` section 6. Not installed on the phone yet.

### 2026-12-02 — Phase 0, round 2
- Shared `PtgField` in 7 forms, `Paged` moved to core (+ Assessments uses it), typed models for gallery / books / blog, `core` no longer imports `features` (session models moved to `core/session`), one `payThroughGateway` for contest + event payments, "In cart" chip on contest cards, big files split with `part` files (contest detail 1644 -> 363 lines), stricter lints (all clean), `Ptg.room` colour token. 162 tests pass, analyze clean. Left: typed cart/passport/assessments, folder normalisation, Semantics, web `/me` permissions. Not installed on the phone yet.

### 2026-12-02 — Phase 0 complete
- Typed models for passport, assessments (incl. health report), cart, certificates; Explore rails typed; `Pressable` is one labelled button for screen readers.
- Web (approved additive change, no migration): `UserResource` returns `is_educator`, `is_jury`, `permissions`, `campus` for non-students; test added to `tests/Feature/Api/V1/AuthTest.php`. For the push list: `app/Http/Resources/Api/V1/UserResource.php` + that test. Web `tests/Feature/Api` 104 pass.
- App: `AuthUser.can()/isStaff/isEducator/isJury/schoolIds/collegeIds`. 169 tests pass, analyze clean. Folder rule written in doc 20. Next: phase 1 (needs the owner's answers on Parent / first role / Super Admin).

### 2026-12-02 — Phase 1: role-aware app + Educator (Teacher / Professor / Principal / HOD / Staff)
- `AppGate` picks the app from the signed-in person: student -> student app (unchanged), parent -> "coming soon" notice (web has no parent portal), everyone else -> `StaffShell` (Home, Explore, Stories for educators only, Profile). Teacher login no longer lands in the student screens.
- New `features/staff/`: Home (role + school/college, shortcuts, staff certificates), Profile (photo, details, "I teach" classes, edit name/phone, password/delete via the shared Account screen, contact, help, sign out), Stories tab -> `WriteStoryScreen` (title, category, short line, story min 50 chars, cover photo; goes for review as on the website).
- Staff see Explore without cart/assessments; contest and event pages end in a note ("for students") instead of Register/Add to cart (web does the same). `isStudentProvider`, `BottomNote`; cart info is empty for staff.
- Shared bits: `FloatingNav` (both shells), `ProfileHeader` + `confirmSignOut` (moved out of the student profile), `ApiClient.upload` takes extra fields and an optional file.
- Web (additive, no migration): `GET/PUT /staff/profile` (`StaffController`, `StaffProfileService`, also used by the admin My Profile page), `POST /blog/submit` (educators only, `BlogSubmissionService` shared with the website form). Tests: `tests/Feature/Api/V1/StaffTest.php` (7); full web suite 175 pass.
- App: 178 tests (new `staff_test` 9), analyze clean.
- Local test accounts (password `Test@12345`): `e2e.teacher1@example.test` (Teacher, school 1), `e2e.principal1@example.test` (Principal, school 1), `e2e.professor1@example.test` (Professor, college 172). Local art gallery now has 14 pictures.
- Not in this phase (web has no such page): "my submitted stories" list, staff editing their teaching classes (needs the master lists; website My Profile has it), changing email (re-verify on the website).
- Web push list (new, owner pushes): `app/Http/Controllers/Api/V1/{StaffController,BlogController}.php`, `app/Services/{StaffProfileService,BlogSubmissionService}.php`, `app/Http/Controllers/Admin/MyProfileController.php`, `app/Http/Controllers/Website/ContentPageController.php`, `routes/api.php`, `tests/Feature/Api/V1/StaffTest.php`. Do not include any `storage/app/public/certificates/*` folders.

### 2026-12-02 — Staff test accounts filled with data; one more web gap fixed
- Found: the API's `/dashboard` never returned staff certificates (the website's profile does merge them). Fixed in `ProfileService::dashboard` (same query as the website); test added to `StaffTest` (8 tests).
- Local data for the staff logins (password `Test@12345`): Teacher (school: Shree Swaminarayan public school, classes 6-8, English, Mathematics) has a photo and 1 staff certificate; Principal (same school) has a photo and 1 certificate; Professor (now college 174, approved, semesters 5-6) has a photo and 1 certificate. Three live Educator Speaks stories by them (with cover pictures) and one waiting for review (visible in admin). App shows classes as "Class 6".

### 2026-12-02 — Staff parity with the web (owner compared web and app side by side)
- Finding: on the web a staff login opens the **admin console**, whose menu depends only on permissions (`@can(...)`); the app only had the website portal part. Written down in `docs/mobile-app/21-STAFF-WEB-PARITY.md` (menu -> permission -> app status).
- Done now: staff Home shows the web dashboard for roles with `dashboard.view` (`GET /staff/dashboard` -> same `DashboardService`; cards + today lists), nothing for roles without it. Web test added (`StaffTest`, 9). App test (staff_test, 10).
- Next (Phase 2): Students, Staff, Campus profile, Contests view, Blog moderation, each shown only when the permission is there.
- Local data: role permissions set like the seeder (Teacher, Staff, Principal), Professor role is now a college role under College Admin.

### 2026-12-02 — Staff app = web Admin (Office) only; plan written
- Owner's goal clarified: the app must mirror the website's **/admin** per role (not /my/profile). Removed from the staff app: Explore, Stories (Educator Speaks), website certificates. Staff app now = Dashboard + Profile; modules come one by one.
- Study: 542 admin routes, 275 permissions, role + per-user allow/deny overrides (`/me` permissions now include overrides, test added). All routes classified in `docs/mobile-app/22-ADMIN-ROUTE-MAP.csv`; `tool/admin_route_check.py` flags new web routes.
- Plan: `docs/mobile-app/22-ADMIN-APP-PLAN.md` (foundation, then Students, Staff, Campus roles, Campus profile, Schools/Colleges, Contests, Jury, Questions, Blog, Events/Books/Assessments, Content, Masters, Roles/Settings, Super Admin last). Owner: Super Admin/Developer app login last; masters/roles/settings "like the web", at the end.
- App tests 176 pass, web Api suite green for Staff/Auth tests. Not installed on the phone yet.

### 2026-12-02 — Foundation + Students module, slice 1 (web: APIs only)
- Owner's rule: in the web project change **only APIs**. I had edited three web pages' code (admin StudentController, admin MyProfileController, website ContentPageController) and `bootstrap/app.php`; all four were reverted with `git checkout`. The API services now live under `app/Services/Api/` (`StudentAdminService`, `StaffProfileService`, `BlogSubmissionService`) and duplicate a little web logic on purpose; parity is protected by a test that compares the app's counts with the website's own `/admin/students/counts`.
- Web (API only): `Api/V1/Console/{ConsoleController,StudentController}` + routes `/api/v1/console/students` (list with tabs/filters/search/counts, profile, approve, reject, set password, bulk OTP verify). Policy + scope as the website (`StudentPolicy`); 403 in the API envelope. `/me` permissions now = exactly what the website's gate says yes to. Tests: `StudentConsoleTest` (10), `StaffTest` (11).
- **Web finding (for the web dev, not changed):** a per-user DENY override has no effect on a permission the role grants (`Gate::after` result is ignored by Laravel's `??=`); ALLOW overrides do work. The app follows the gate.
- Leftover scratch file to delete by hand: `tests/Feature/Api/V1/Console/TmpOverrideProbeTest.php` (skipped test; my delete was blocked).
- App: staff shell = Dashboard, **Manage** (module tiles by permission, `console_modules.dart` registry), Profile. Students module: list (tabs with counts, track/OTP filters, search, infinite scroll, multi-select OTP verify), profile page with the web's sections, Approve/Reject (reason), Set password, Verify OTP, each only if the server says `can`. Bug caught by test and fixed (text box used after dialog closed). 184 app tests, analyze clean.
- Route map: Students 9 routes done, 4 todo (store, update, destroy, import). Local data: Principal now has student.add/edit; 7 new students (pending/approved/rejected) for the Principal's school and college 174.
- Next: Students add/edit/import, then Staff.
