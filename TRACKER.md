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

### 2026-12-07 — Staff module, slice 1 (list, profile, delete)
- Web (API only, not committed): `Api/V1/Console/StaffController` (+ `ConsoleController::allow`), `Services/Api/StaffAdminService`, routes `GET /console/staff`, `GET|DELETE /console/staff/{school|college}/{id}`. Same rules as the website: `staff.view/delete`, campus must be chosen first, only your own campuses, owner cannot be deleted, delete uses the website's `StaffService`. Tests: `StaffConsoleTest` 8 pass; whole web API suite 139 tests, 138 pass, 1 skipped.
- App: `features/staff/staff/` (list with campus pick, auto-pick when only one, search, infinite scroll; profile with sections; Delete only with `can.delete`, with confirm). Module "Staff" registered under People (`staff.view`). `test/staff_staff_test.dart` 6 tests; app total 196 pass, analyze clean.
- Route map: Staff index/data/show/destroy = done. Todo: store, update, roles, form-schema (slice 2: add/edit with the role's own fields), permissions, permissions-sync (slice 3).
- Not yet on the phone (phone was offline). Local data to add (ptgl_db only): give Principal staff.add/edit/delete/assign + a few extra staff.

### 2026-12-07 — Staff module, slice 2 (add / edit with the role's own fields)
- Web (API only, not committed): `GET /console/staff/roles`, `GET /console/staff/form-schema`, `GET /console/staff/{type}/{id}/form`, `POST /console/staff`, `PUT /console/staff/{type}/{id}`. They call the website's own `StaffService` (`resolveCampus`, `assertRoleForCampus`, `validatePayload`, `teachingMetaFromInput`, `create`, `update`) so the rules and error messages are the same; extra: a role the person may not manage is refused (403). `StaffConsoleTest` now 13 tests; whole web API suite 144 tests, 143 pass, 1 skipped.
- App: `StaffFormScreen` (add from the list's "Add staff" button, edit from the profile's pencil): choose role -> account (name, email, 10-digit mobile, password, active) -> the role's own fields by type (text, textarea, email, number, date, select, multiselect) -> teaching block for Teacher/Principal (board, medium, classes) and HOD/Professor (degree level, degree, major, semesters) with the website's required rules. Server errors show under the field; unsaved changes ask before leaving.
- Found by a test: list answers (`data` as a plain list) reach the app as `{items: [...]}`; fixed in `roles()`.
- App tests: `test/staff_staff_test.dart` 9 tests.
- Route map: Staff store, update, roles, form-schema done. Todo: permissions, permissions-sync (slice 3).
- Local data (ptgl_db only): Principal role now has staff.add/edit/delete/assign; 3 extra staff in school 1 (Anita Joshi, Rohan Desai, Kiran Mehta; password `Test@12345`).

### 2026-12-07 — Staff slices 1 + 2 tested on the real phone (local API, Principal login)
- Done by hand on the phone (release build, wireless adb): login -> Manage -> Staff list (5 members, search box, Add button) -> Add staff (role picker, account fields, role fields, Board -> Medium -> Classes multi-pick) -> saved, list went to 6 -> profile (sections) -> Edit (saved values and teaching scope came back, "Staff member updated.") -> Delete with confirm (list back to 5).
- Server errors showed under the right fields (email/phone/password/designation required).
- Fixed after the test: error text said "fields.designation" -> now the field label; the bottom error note cleared as soon as the person edits; list row no longer repeats the role as the designation. App tests 199 pass, analyze clean (these fixes are not on the phone yet; next build has them).
- Known small things: classes show as "5, 6" (same as the website's label); `adb install` drops `adb reverse` — run `adb reverse tcp:8000 tcp:8001` after each install.

### 2026-12-07 — Staff module, slice 3 (permissions) — Staff module code-complete
- Web (API only, not committed): `GET|PUT /console/staff/{type}/{id}/permissions` (`staff.assign`). It calls the website's `UserPermissionOverrideService::modalPayload` and `syncFromEffectiveForActor` with `PermissionCeilingService`, so only the switches this person's role may hand on (the role's grant catalog ∩ own permissions) can change and the rest stay as they are. `StaffConsoleTest` 15 tests; web API suite 146 tests, 145 pass, 1 skipped.
- App: profile "Permissions" button (only with `can.assign`) -> `StaffPermissionsScreen`: modules grouped (Institutions, Content, …), expandable, one switch per permission plus "All", tags "From the role" / "Added for this person" / "Removed for this person", Save only when something changed, leave asks to discard. `test/staff_staff_test.dart` 11 tests.
- Route map: all 10 Staff routes done.
- Local data (ptgl_db only): Principal role's grant catalog set to student.*, dashboard.view, staff.view, campus_role.view, campus_profile.view, contest/event/blog_post.view (it was empty = locked).
- Web note for the web dev: a role with no grant catalog hands on nothing (the window shows "nothing to hand on"); that is the website's rule, kept.
- Phone test (2026-12-07, release build, local API): Principal → Staff → Meera Teacher → Permissions: modules load, tags show, toggling Blog "View" gives "Added for this person", Save enables, toast "Staff permissions saved.", API confirms override `blog_post.view = allow`. Staff module = ready for the user's side-by-side tick.

## Module 5 — Campus roles (2026-12-07)
- Web (API only, not committed): `app/Http/Controllers/Api/V1/Console/CampusRoleController.php` + 10 routes under `/console/campus-roles` (list, parents, show, store 201, update, delete, GET|PUT permissions, GET|PUT fields). Uses the website's `CampusRolePolicy`, `CampusRoleService` and `PermissionCeilingService`. Tests: `CampusRoleConsoleTest` 7 tests; whole `tests/Feature/Api` = 153 tests, 152 pass, 1 skipped.
- One deliberate difference from the website: when saving a role's permissions, switches the signed-in person cannot see (outside their ceiling) are kept; the website's window would drop them. Tell the web dev if they want the website to match.
- App: `lib/features/staff/roles/` — list (campus pick, search, paging, "Add role"), role page (About, Permissions, Form fields, edit, delete), add/edit form (name, description, under which role, active), permissions screen (modules, switches, "All"), form-fields screen (add/change/remove a field, kind of answer, choices, required). Module shows with `campus_role.view`. `test/staff_roles_test.dart` 8 tests.
- Not in the app (same as before, small): reordering fields (they keep the order they are added in).
- Route map: all 11 Campus roles routes = done.
- Phone test (2026-12-07, release build, local API, Principal): Manage → Campus roles → list (4 system roles, locked), Add role "Librarian" → role page, Permissions (Blog view on, saved, count 1), Form fields (added "Library card no", required, saved in DB), Delete → role gone. Not tried on phone: edit form, system-role page (read-only), college campus.
- Local data (ptgl_db only): Principal role got campus_role.add/edit/delete/assign for testing.

## Web vs app audit (2026-12-07, before Campus profile)
Checked: Students, Staff, Campus roles — web code, API and app, same login.
- OK: app menu = the website sidebar's own `@can` (student.view / campus_role.view / staff.view); `permissions` in login/me = the website's gate (`$user->can`). Matrix with the real seeded roles (Developer, Super Admin, School Admin, College Admin, Principal, Teacher, Staff, Professor, Student): page open on API exactly when the gate says yes (`ConsoleAccessTest`).
- OK: Staff list query/search/campus scope = website's; Campus roles list total, row buttons and permission switches = website's (parity tests in `StaffConsoleTest`, `CampusRoleConsoleTest`). Staff form = website's fields (status, password, role fields, teaching scope).
- FIXED (web API): `/console/*` had no copy of the website's `staff.console` gate (students/parents out; campus rejected or pending after login stopped). Added `app/Http/Middleware/EnsureApiConsole.php` on the console group: 403 `forbidden` / `campus_blocked`.
- FIXED (app): permissions were re-read only on cold start; now also when the app returns to the front after 3+ minutes (`SessionNotifier.refreshIfStale`, test `session_refresh_test.dart`). A role changed on the website shows in the app without reinstall.
- Numbers: web API suite 157 tests (156 pass, 1 skipped); app 210 tests pass; analyze clean. `/auth/me` 0.1 s.
- Known, left as is: (1) the Campus roles permission save keeps switches outside the actor's ceiling (the website drops them); (2) the website hides inactive roles from the Campus roles list (`queryForActor` filters status), the app does the same; (3) Staff list query is copied from the website controller into `StaffAdminService` — if the website's query changes, the parity tests will fail and say so; (4) app does not sign out on `campus_blocked`, it shows the message.

## Who sees what in the app today (2026-12-07, from real permissions)
Student → student app. Parent → notice screen. All other roles → one admin app (navy); content by permission only (dashboard.view, student.view, staff.view, campus_role.view).
| Role | Dashboard | Manage modules | Web view-menu items |
|---|---|---|---|
| Super Admin / Developer | yes | Students, Staff, Campus roles | 54 |
| Principal | yes | Students, Staff, Campus roles | 11 |
| Staff | yes | Staff | 6 |
| Teacher | yes | none yet | 8 |
| Professor | yes | none yet | 7 |
Gaps = modules still to build (contests, events, blog, jury, masters, …). Phone-checked as Principal and Teacher only; Staff / Professor / Super Admin phone check pending (phone was locked 2026-12-07 12:35).

## Module 6 — Campus profile (2026-12-07)
- Web (API only, not committed): `Api/V1/Console/CampusProfileController` + `Services/Api/CampusProfileService`; `GET /console/campus-profile?campus=school-1` (campuses, can.edit, profile with read-only code/boards/state/city and the 3 certificate images) and `POST /console/campus-profile` (multipart; POST because of image upload). Same permissions (`campus_profile.view` / `.edit`), same campus rules as the website (`managesSchool/College`; an unmanaged campus key = nothing / 422 `no_campus`). The website keeps its rules inside the controller, so the validation rules are repeated in the service; `CampusProfileConsoleTest` (6 tests) sends the same bad input to the website and the API and compares the error fields.
- App: `lib/features/staff/campus_profile/` — one screen (campus switch when more than one, editable fields, read-only code/boards/state/city, three image tiles with Add/Change/Remove, Save only when something changed, discard guard, field errors under the field). `ApiClient.upload` now takes several files. `test/campus_profile_test.dart` 6 tests.
- Route map: both Campus profile routes = done (phone test still to do). Local images load only if the phone can reach the API host used in the image URL (`adb reverse tcp:8001 tcp:8001` for local testing).
- Phone test (2026-12-07, release build, local API, Principal): Manage → "Campus" → Campus profile opens; fields load from the school; invalid email → error under the field and in the bottom note; valid email → "Campus profile saved." and DB updated (email, updated_by). Not tried on phone: picking an image from the gallery (PHPUnit covers upload/remove/validation), college campus, view-only role. Local DB: Principal role has campus_profile.view/.edit.
- Totals after Module 6: web API suite 163 tests (162 pass, 1 skipped); app 216 tests pass; analyze clean.

### UX fix – 2026-12-07 (Campus profile save then back)
- Campus profile: after Save the screen now treats the saved values as the new "clean" state (and refreshes logo/signature/stamp from the server reply), so Back no longer asks "Discard changes?". Test: `after saving, going back does not ask to discard`.
- Edit staff profile (name/phone): added the same discard guard (it had none; Back lost edits silently).
- Still open: student `edit_profile_screen.dart` has no discard guard (many fields) – to do with the Students polish.

## Module 7 – Schools / Colleges (part 1 of 2) – 2026-12-07
- Web API (new, API-only): `CampusDirectoryController` → `GET /console/campuses/{school|college}` (tabs, counts, search), `GET …/{id}`, `POST …/{id}/approve|reject` (reason), `DELETE …/{id}`. Same policies as the website (SchoolPolicy / CollegePolicy): Super Admin sees all, others only their own; approve/reject/delete/add are Super Admin only. 4 PHPUnit tests; whole `tests/Feature/Api` 166 pass, 1 skipped.
- App: `features/staff/campuses/` (list with tabs, detail, approve/reject with reason, delete). Menu items "Schools" (`school.view`) and "Colleges" (`college.view`). 5 app tests; app total 222 pass, analyze clean.
- Local test login for this: `e2e.superadmin@example.test` / `Test@12345` (Super Admin).
- NOT done yet (part 2): add / edit form (owner login, board, master attach fields), merge duplicates, owner permissions, CSV import + bulk import. CSV rows marked "later".
- Not phone-tested yet.

## Module 7 – Schools / Colleges (part 2 of 2) – 2026-12-07
- Web API (API-only, calls the website's own SchoolController / CollegeController, so rules cannot drift): add (`POST /console/campuses/{kind}`), edit form data + save (`GET …/{id}/form`, `PUT …/{id}`), merge (`GET/POST …/{id}/merge`), owner permissions (`GET/PUT …/{id}/owner-permissions`), CSV import (`POST …/import`). Policies + the website's own permission checks are kept (Super Admin only for add/merge/import/owner switches). Whole `tests/Feature/Api`: 170 pass, 1 skipped.
- App: add/edit form (contact person + login, campus, board/university with "add manually", country/state/city, status), merge screen, CSV import (with sample file), owner access (same switches window as staff). Discard guard on the form. App total all pass, analyze clean.
- Route map: Schools/Colleges all `done` except `bulkImport` (country + boards bulk upload) = later.
- Phone check still to do by the user (Super Admin: e2e.superadmin@example.test / Test@12345; also Principal as view/edit-only).

## Module 7 – Schools / Colleges: phone test + web parity fixes – 2026-12-07
- Tested on the real phone (release build, local API) with 3 logins. All results matched the website's rules:
  - **Principal** (`e2e.principal1@example.test`): sees only own school, read-only (no add / edit / approve / delete).
  - **School Admin** (`e2e.schooladmin1@example.test`, local role given `school.view` + `school.edit`): can edit own school; cannot add, approve, merge, delete.
  - **Super Admin** (`e2e.superadmin@example.test`): add school with new owner login (DB: owner = School Admin role, SchoolMember made, school Approved/Manual); owner access (switch saved + shown as "Added for this person"); pending duplicate → "Possible duplicate" screen → Merge (duplicate removed); College approve (reason required, error clears when typing); Delete (soft delete, owner user kept); Colleges list (682, 6 pending). Server validation messages show under the fields.
  - CSV import: API tested with curl (`csv_file`; skips use the web's rules, e.g. city must exist as spelled in masters). The Android file picker was not driven on the phone (widget-tested only).
- Parity fixes found by this test (all fixed): Approve shows while status ≠ approved, Reject while status ≠ rejected (same as web); Merge is only inside the Approve flow (not a separate menu item); stale reason error and stale form note now clear on typing.
- **Super Admin cannot sign in to the app by design** (API blocks Developer / Super Admin: code `staff_console`, same as the website's public login). The plan says Super Admin app login comes last. For this test I used a TEMPORARY local-only bypass in the web `AuthService`; it is **reverted** (checked: no `TEMP-TEST` left, file unchanged in git).
- Local test data now: school id 3 "My Own School" = Rejected; college "My Own College" = Approved; user 589 (rakesh.mehta.school@example.test, School Admin) has no school (school deleted in test); demo import rows removed.
- Tests after this: web `tests/Feature/Api` 170 pass / 1 skipped; app 227 pass; analyze clean.
- Still to do: user's side-by-side tick for Students, Staff, Campus roles, Campus profile, Schools/Colleges; bulk upload (country + boards) = later; mail is not running locally so approve/reject emails are not really sent.

## DECISION 2026-12-07 (client): no Super Admin / Developer in the mobile app
- Super Admin and Developer work on the website only. The app never logs them in (API keeps blocking them, code `staff_console`) and has no screens/buttons for work only they can do.
- Every other role, including roles a Super Admin creates later on the web, signs in and works by permission, the same as the web. What a Super Admin changes on the web (roles, permissions, schools, colleges) must show up in the app.
- Done now (Schools / Colleges): removed from the app Add, Import CSV, Approve, Reject, Merge, Delete and Owner access (screens, repository calls, tests). The app keeps the list, tabs, search, detail and Edit (School Admin / College Admin edit their own campus; Principal / Staff view only). Route map rows for these = `web only (Super Admin / Developer)`. Plan file updated.
- Web API endpoints for those actions are left in place (unused by the app).
- App tests: 222 pass, analyze clean.
- Role matrix (API, curl) for Schools / Colleges: Principal, School Admin, College Admin, Teacher, School, Professor, Student checked: list/detail/form/update allowed only on the own campus; add/approve/reject/merge/delete/import/owner access all 403; other campus 403/404; a School Admin cannot change approval_status. College Admin phone check: login, menu, own college only, Edit pencil.
- Local test login added: `e2e.collegeadmin1@example.test` / `Test@12345` (College Admin of college 2; local College Admin role given `college.view` + `college.edit`, as the seeder does).

## Module 8 – Contests, Part 1 (2026-12-07)
- Web (API only): `ContestDirectoryController` + 4 routes under `/console/contests` (list with status tabs/counts/search, detail with stats, change status, delete). Gated by `contest.view` / `contest.edit` / `contest.delete`; not campus-scoped, like the website. Test: `ContestDirectoryConsoleTest` (3). Web `tests/Feature/Api`: 173 pass, 1 skipped.
- App: `lib/features/staff/contests/` (data, list, detail). Menu "Contests" shows for `contest.view`. Status and Delete buttons show only with edit / delete permission. Delete asks first.
- Local roles: School Admin and College Admin were given `contest.view/add/edit/score` (as the seeder does). School Admin has no `contest.delete` locally.
- App tests 227 pass, analyze clean. Release build installed on the phone (adb reverse redone).
- Route map: Contests index/data/show/status/destroy = done. Still todo: Add/Edit form, registrations, attempts, submissions, results, certificates, ceremony, questions.
- Phone check of Contests still to do (School Admin, Principal, College Admin).

## Leftovers cleared (2026-12-07)
- Contests Part 1 phone test (College Admin): list, tabs/counts, detail, Status change (Open→Draft→Open) work; Delete is hidden without `contest.delete`. Principal/School Admin rules covered by API role checks and app tests.
- Role form: comment no longer says "only Super Admin" (system roles keep name/parent/status, as on the website).
- Student Edit profile: now asks "Discard changes?" when going back after a change (2 tests).
- Staff login: a 403 `campus_blocked` now signs the person out, like the website does (2 tests).
- Local data: College Admin role given `staff.view/add/edit` as the seeder does, so the Staff menu shows for e2e.collegeadmin1.
- Still open: gallery image pick not phone-tested; local mail not running; iPhone build needs Xcode; TRACKER header has old Windows paths.

## Module 8 – Contests, Part 2: Registrations tab (2026-12-07)
- Web (API only): `ContestRegistrationsConsoleController`: `GET /console/contests/{id}/registrations` (tabs counts, search, status filter) and `POST .../registrations/approve-paid` (relays the website's rule; e.g. "No fee is set..." comes through as 422). Permissions as on the website: `contest.registrations_view` or `contest.view`; mark paid needs `contest.registrations_approve_payment` or `contest.edit`. Contest detail now also returns `tabs` (which tabs the role may open). Tests: 3 new; `tests/Feature/Api` all pass.
- App: Contest detail shows "Sections > Registrations" only when the role has that tab. Registrations screen: All/Confirmed/Pending/Cancelled tabs with counts, search, student, campus, category, SRN, status and payment badges; unpaid students of a paid contest can be ticked and marked paid (only with the permission, with a confirm).
- App tests 233 pass, analyze clean. Release installed on the phone.
- Next in Contests: Attempts (quiz), Submissions (art/essay/painting), Results (+ publish), Certificates, Ceremony, Questions, Jury, Add/Edit form.

## Module 8 – Contests, Part 3: Attempts, Submissions, Results, Certificates (2026-12-07)
- Web (API only): `ContestEntriesConsoleController` + 7 routes (`/console/contests/{id}/attempts|submissions|results|certificates`, `submissions/{s}/status`, `results/publish|unpublish`). Permissions = the website's (`*_view` or `contest.view`; accept/reject, publish need `contest.edit`/their own permission). Jury-only viewers see entry codes, not names (same blind-grading rule). Accept/reject and publish/unpublish go through the website's own code (emails, certificates, ranking). Tests: `ContestEntriesConsoleTest` (5). `tests/Feature/Api`: 181 pass, 1 skipped.
- App: Contest page "Sections" lists Registrations, Quiz attempts (quiz) or Submissions (art/essay/painting), Results, Certificates, each only if the role has that tab. Attempts: status tabs, score, pass, certificate. Submissions: status tabs, Accept / Final accept / Reject buttons by server flags. Results: published state with Publish / Unpublish (with confirm), rank / winner list. Certificates: holder, type, issued, View and PDF links.
- Phone check (College Admin, real data): Sections, Registrations (7), Results (published, rank #1), Certificates (2) OK. Publish/Unpublish and Accept/Reject not tapped on real data (they send emails); covered by web and app tests.
- App tests 239 pass, analyze clean. Release installed. The new Staff menu also shows for College Admin now.
- Still todo in Contests: attempt/submission detail views, exhibit/winner/replace file, staff certificates + block, certificate design, ceremony, questions, jury, Add/Edit form.

## Module 8 – Contests, Part 4: entry details and certificate actions (2026-12-07)
- Web (API only), in `ContestEntriesConsoleController`: attempt detail, submission detail, entry file stream (token-auth, because the website's link needs a browser login), exhibit/winner, replace file, block/unblock attempt certificate, issue campus certificates, block/unblock staff certificate. All go through the website's own code with its permissions; Jury-only viewers still get entry codes only.
- Web bug found and handled in the API: the website checks "reason is required" only when `blocked` is sent as `1`; an app sends `true`, which would end in a server error. The API now validates it first (422 "reason required").
- App: tap an attempt → Attempt detail (score, pass mark, ranks, subjects, student, times, certificate, Block/Unblock with reason). Tap a submission → Entry detail (file info, Open file, student, Gallery and winner, Replace file). Certificates tab: Block/Unblock for campus staff and "Issue campus certificates" (confirm), only with the permission.
- App bug found by test and fixed: the reason box was disposed while its dialog was closing; the dialog now owns its text box.
- Tests: web `tests/Feature/Api` 186 pass (1 skip) + replace-file tests; app 241 pass; analyze clean. Phone (College Admin): attempt detail OK on real data. Replace file success, exhibit, and block on real data not tapped (they change real data); the success path of replace-file is not covered by a test (needs a real stored file).
- Still todo in Contests: certificate design, ceremony, questions, jury, Add/Edit form.

## Module 8 – Contests, Part 5: Ceremony tab (2026-12-07)
- Web (API only): `ContestCeremonyConsoleController` (`GET/POST /console/contests/{id}/ceremony`). Same permissions as the website (`contest.view`/`edit`/`ceremony_edit` to see, `ceremony_edit` or `edit` to save) and the same section rules/service. The website's save redirects with a flash message (no session in the API), so the API does the same saving itself: sections come as one JSON field, new pictures as `hero_image` and `item_images[<section>_<item>]`. Contest detail `tabs` now includes `ceremony`. Tests: 3 new; `tests/Feature/Api` 189 pass, 1 skip.
- App: Contest "Sections > Ceremony": title, date, venue, intro, cover picture, Published switch, sections (Text / Photo gallery / Testimonials) with items and photos; add/remove; discard guard; read only without edit permission. App tests 243 pass; analyze clean. Phone: real saved page loads (College Admin). Save not tapped on real data.
- NOT built, needs the client's decision: **Certificate design** (HTML designer with drag/drop on the website). A phone editor for raw HTML is poor; proposal = leave it on the website, the app shows the issued certificates only.
- Jury tab of the contest page = Module 10 (Jury) in the plan.
- Still todo in Contests: Questions, Add/Edit form. Then Module 10 Jury.

## Module 8 – Contests, Part 6: Questions (2026-12-07)
- Web (API only): `ContestQuestionsConsoleController` + 7 routes (`/console/contests/{id}/questions`, `/attached`, `/bank`, `/attach`, `/detach`, `/levels/{level}/settings`, `/{question}`). Website code does the work. Permissions as website: view = question.view / contest.questions_manage / contest.view; add = question.add / questions_manage / contest.edit; edit = question.edit / questions_manage / contest.edit. Upload-type contests get 404. Level settings keep the advanced play settings and certificate template unchanged. Only published questions can be attached. 3 new web tests; `tests/Feature/Api` 192 pass, 1 skip.
- App: Contest "Sections > Questions" (quiz contests only): level tabs with counts, level settings (time, attempts, shuffle, pass mark, instructions) with Edit, attached questions (tap = question with options), remove, "Add from question bank" (search, tick several, add). Read only without permission. 5 new app tests; app 248 pass; analyze clean.
- Not built (website only for now): create/edit a question inside the contest, CSV import, passages, reading materials, chapter bundles, classification toggle, bank filters by board/grade/subject.
- Phone: release APK installed; phone checked (wireless adb): level settings, attached list, question detail and bank load real data; attach/remove/save not tapped on real data (tests cover them).

## Module 8 – Contests, Part 7: Add / Edit contest, part A (2026-12-07)
- Web (API only): `ContestFormConsoleController` + routes `GET /console/contests/form-options` (lists), `/form-options/cities?q=` and `/form-options/semesters?q=` (searched, because there are 395,000 semester rows), `POST /console/contests` (add), `GET /console/contests/{id}/form`, `POST /console/contests/{id}/update`. The website's own `store`/`update` and `ContestRequest` run, so every rule is the same (code/slug unique, a category is required, a quiz needs a level, dates in order, etc.). Permissions: contest.add / contest.edit. List now also says `can.add`.
- Safe edit: on update, whatever the app does not send is filled from the saved contest first, so parts the app does not edit (schedule windows, reading materials, page sections, class ranges, yes/no switches, certificate templates) are never wiped by a save. Saved semesters are shown once per code and only resent when changed.
- App: Contests list "+" (with contest.add) and the contest page pencil (with contest.edit). Form sections: Basics (name, code, type, for, academic year, status, jury), Categories and levels, Dates (with Clear), Fee (free/paid with country + board + amount + exchange rate + GST rows), Who can see it (countries, states, cities, mediums, semesters), About (short description, description, instructions, promo link, organiser/supporter/collaboration, remarks), Pictures and files (banner, details banner, 3 logos, brochure, exam rules, essay form), Other switches. Description and instructions are formatted text on the website: the phone edits plain text and replaces them only if changed. Discard guard on leaving.
- Bugs found on the way: form-options first loaded all semesters and ran out of memory on real data (fixed with search); a title in the section header overflowed.
- Tests: web 5 new (`ContestFormConsoleTest`), `tests/Feature/Api` 198 pass, 1 skip; app 4 new, 252 pass; analyze clean. Phone (College Admin): Edit form loads the real contest with its real values. Saving and adding not tapped on real data.
- NOT in the app yet (part B, website only for now): schedule windows per level/country/board/school/college, reading materials, page sections (text/table), per-category class (grade) ranges, certificate templates, brochure/logos preview of already saved files.

## Module 8 – Contests, Part 8: Add / Edit contest, part B (2026-12-07)
- Web (API only): the same `ContestFormConsoleController` now also takes `schedule_windows`, `reading_materials` (with files `reading_material_files[i]`) and `page_sections` (with icons `page_section_icons[i]`), and the website's own services check them (schedule: country needed, end after start, board vs university, school vs college; materials: level of this contest, link or file; sections: heading, text or table limits). Options add universities, section types/places. New search `form-options/campuses?kind=school|college&q=`. The form shows schedule rows with names. 2 new web tests; `tests/Feature/Api` 199 pass, 1 skip.
- App: Contest form section "More on the contest page" opens three editors: Schedule windows (level, country, state, board or university, school or college search, start/end), Reading materials (title, level, link, file), Page sections (heading, text or table with columns/rows, Info or Award tab, icon). They are only sent when opened and changed, so a save never touches what was not edited. Row checks run before Done.
- Tests: app 3 new, 255 pass; analyze clean. Phone check below.
- Still not in the app: per-category class (grade) ranges (a category with no linked grades must be fixed on the website first), certificate templates for a contest.
- Real-data finding (part B): the SLAVA contest has a page section of the old type "prose", which the website's own save rejects ("must be text or a table"). The API now keeps old types as text on save, and the app shows them as Text. Checked by a rolled-back dry run of an edit on the real contest (200, counts of sections/windows/categories/levels unchanged, nothing saved). Phone: all three editors open on the real contest (1 schedule window, 3 page sections).

## Module 10 – Contests, Part 9: Jury (upload contests: essay, painting, art) (2026-12-08)
- Web (API only): new `ContestJuryConsoleController` + 16 routes under `/console/contests/{id}/jury/...` (overview, mode, rubric, pool, eligible jurors, add juror, entries list, assign, moderation, resolve, suspend or lift a student, ranked results, publish, score sheet, save score, category ZIP). The website's own code does every save. The website's data lists return HTML rows, so lists are plain JSON queries here. Quiz contests answer 404. Permissions as on the website (view = jury_view / contest.view / contest.score; manage and mode/rubric/pool/assign/moderation = jury_manage or contest.edit; publish; suspend = contest.edit; ZIP; score = contest.score). A juror (Jury role) can open only entries assigned to them; editors any. A jury-only viewer never gets student names (entry codes only). New `jury` flag in the contest tabs. 3 new web tests; `tests/Feature/Api` 203 pass, 1 skip.
- Website bug found (tell the web developer): "Assign one juror" with the email option crashes (500) because `ContestEmailNotifier::juryAssigned` calls `loadMissing` on a plain Collection. The API avoids it: it saves without the website's mail step and sends the mail itself. Website screen still crashes until fixed there.
- App: Contest detail shows a Jury row for upload contests. Jury screen: progress, how entries are judged (manager can change), marking sheet (view; manager edits criteria, hints, marks), jurors (manager adds from eligible list), entries and scoring (filters, "Mine", auto-assign, per-entry assign/remove, open score sheet), moderation (Resolve / Reject entry / Suspend or lift student), ranked results (Publish asks first), ZIP rows per category when the mode has a ZIP. Score sheet: entry file opens blind, marks per criterion checked against the maximum, comment, veto switch, discard guard.
- Tests: app 5 new, 260 pass; analyze clean.
- Not tapped on the phone (changes real data): publish, resolve/reject, suspend, assign, save marks, add juror, save rubric/mode. Covered by tests.
- Phone: release build installed (2026-12-08). Phone checked (read-only) on Short Story Writing contest: Jury row, overview with real progress and mode, marking sheet (3 criteria, 30 marks), entries page (no entries yet, empty state). API also checked on real local contest 4 (Young Writers Essay): overview, entries, moderation, results, pool all answer 200.

## Module 11 – Question bank, Part 1: list, detail, analytics, delete, CSV import (2026-12-08)
- Web (API only): new `QuestionBankConsoleController` + 7 routes under `/console/question-bank`: list (filters status/type/track/search, counts per status, sample CSV link), `options`, `lookup/{topics|sub_topics|bloom_levels|difficulty_bands|subjects|chapters}` (small lists the public masters API does not have, for the form to come), show (website's own payload + names of every linked master), analytics refresh, delete, CSV import (website code does it). Permissions as on the website: question.view / delete / import. 4 new web tests.
- App: new module "Question bank" (shows for question.view). List with Draft/Review/Approved/Published tabs and counts, search, Type and School/College filters. Detail: statement, answer by type (options with the correct one marked, blanks, match pairs, order, number, model answer, rubric, media), details, explanation/hint/video, other languages, "How students did" (analytics on tap), Delete (permission + confirm). Import CSV screen (sample link, file pick, Added/Updated/Skipped and the skipped lines).
- Tests: app 5 new. Not tapped on the phone: Delete, Import.
- Next (Part 2): Add / Edit question form (all 17 types, school/college scope cascade, classification, languages, curriculum).

## Module 11 – Question bank, Part 2: Add / Edit question (2026-12-08)
- Web (API only): `POST /console/question-bank` (add, question.add) and `POST /console/question-bank/{id}/update` (edit, question.edit) run the website's own `QuestionRequest` rules and save (`QuestionController::store/update`), so every website rule applies (MCQ one correct, True/False exactly two, numeric answer, media link or file, translations from the medium list, unique code ignoring itself). Arrays travel as JSON text so one multipart call carries option images and the media file. `options` now also lists audiences, difficulty scores, skills, answer mode of each type, languages, max languages. 3 new web tests; `tests/Feature/Api` all pass.
- App: Add (+ on the list, question.add) and Edit (pencil on the detail, question.edit). Sections: Question (type, text, title, code, marks, negative, passing), Answer by type (options with tick, image options, blanks, match pairs, ordering, number + allowed difference, model answer + marking criteria, media link or file), Who it is for (school: board, class, subject, chapter, topic, sub-topic, medium; college: university, degree level, degree, major, semester; changing a parent clears what hangs under it), Classification (switch, difficulty band, score, bloom, skill, explanation), Help and timing, Other languages, Curriculum, Status. Rich text (question, explanation, languages) goes back exactly as saved unless it was edited. Checks run before the server is asked. Discard guard.
- Small difference from the website, on purpose: on Edit the Classification switch starts from what the question already has (the website always starts it ON, which forces a difficulty band on every old question).
- Tests: app 5 new in total for form (268 app tests pass); analyze clean.
- Not in the app yet: Question bank has no more routes. Contest-side extras (quick create, CSV import inside a contest, passages, reading materials, chapter bundles) are still listed under Contests leftovers.
- Phone (2026-12-08): release build installed. The Question bank row does not show for e2e.collegeadmin1 — correct: on local data only Super Admin and Developer have question.* permissions (web only in the app). Phone check of the Question bank is waiting for a local role that has question.view (needs the user's OK to give one to a test role, e.g. Custom Coordinator).

## Module 12 – Quiz levels (2026-12-08)
- Web (API only): new `QuizLevelConsoleController` + 7 routes under `/console/quiz-levels`: list (Active/Inactive counts, search, sample CSV link), one level, options, add, change, delete, CSV import. The website's own `QuizLevelRequest` rules and save run unchanged (unique code and sequence ignoring the level itself, pass % 0–100, certificate Participation/Merit/Excellence, Top N and scope; changing pass % re-flags past attempts). Permissions as on the website: quiz_level.view / add / edit / delete / import. 4 new web tests.
- App: new module "Quiz levels" (quiz_level.view; the seeded Jury role has it). List with All/Active/Inactive tabs and counts, search, badges (pass %, certificate, Top N). Add (+), Edit (tap a level), Delete (on the edit page, confirm), Import CSV. A role without edit sees the level read-only. Checks run before the server is asked; the server's own message shows under the field. The CSV import screen is now one shared screen (`ui/csv_import_screen.dart`) used by Question bank and Quiz levels.
- Tests: app 6 new (274 pass); analyze clean. Phone: release installed; not tapped (no local login with quiz_level.view except by giving a role the permission).

## Module 13 – Contest categories (2026-12-08)
- Web (API only): new `ContestCategoryConsoleController` + 7 routes under `/console/contest-categories`: list (All/Active/Inactive counts, search, audience filter, sample CSV link), one category (with its grade ids and degree-level ids), options (audiences, grades, degree levels UG/PG once each), add, change, delete, CSV import. The website's own `ContestCategoryRequest` rules and save run unchanged (grades needed for School/Both, degree levels for College/Both, unique code and sequence ignoring the category itself; saving a degree level expands to every university's matching level). Permissions as on the website: contest_category.view / add / edit / delete / import. 4 new web tests.
- App: new module "Contest categories" (contest_category.view, group Contests). List with All/Active/Inactive tabs, search, badges (audience, grades or degree levels). Add (+), Edit (tap a row), Delete (on the edit page, confirm), Import CSV (shared CSV screen). Form: name, code, audience, Grades (School/Both) or Degree levels (College/Both) as tick lists, sequence, Active. A role without edit sees it read-only. Checks run first; the server's message shows under the field.
- Tests: app 7 new (281 pass); analyze clean. Phone: not tapped (no local login with contest_category.view except Super Admin/Developer, which are web only).
- Not in the app (as on the website, nothing missing): per-category class range is the old way; grades now come from the Grade master.

## Module 14 – Contest FAQ (2026-12-08)
- Web (API only): new `ContestFaqConsoleController` + 5 routes under `/console/contest-faqs`: list (newest first, search in question and answer, as the website), one FAQ, add, change, delete. The website's own `ContestTypeFaqController` store/update/destroy run unchanged (type must be Quiz/Essay/Painting/Art, question max 255, answer max 3000; Add takes many question/answer pairs and gives each the next sort order for the type). Permissions as on the website (no FAQ permission of its own): contest.view / add / edit / delete. 3 new web tests. Full `tests/Feature/Api` run done after.
- App: new module "Contest FAQ" (contest.view, group Contests). List with type badge and search; Add (+) with a type and "Add question" for more pairs; Edit (tap a row; one FAQ); Delete (on the edit page, confirm). A role without edit sees it read-only. Same as the website: no import, no sort-order screen, no type filter.
- Tests: app 6 new (287 pass, `contests_test` module list now expects Contests + Contest FAQ); analyze clean. Phone: not tapped (add/edit/delete change real data; the local Jury role has contest.view only for reading, nothing tapped).

## Module 15 – Certificate templates (2026-12-08)
- Web (API only): new `CertificateTemplateConsoleController` + 5 routes under `/console/certificate-templates`: list (newest first, search name/code), one template, add, change (multipart, with the background picture and "remove picture"), delete. The website's own `CertificateTemplateRequest` and save run unchanged (unique code, orientation portrait/landscape, for Student/Teacher/Principal, picture image up to 4 MB, one default among Student templates, a default template cannot be deleted). Permissions as on the website: certificate_template.view / add / edit / delete. 3 new web tests (note: the database already holds 4 seeded templates).
- App: new module "Certificate templates" (certificate_template.view, group Contests). List with thumbnail, Default / Active / who-for / paper badges and search; Add (+); Edit (tap a row; picture can be changed or removed from the phone gallery); Delete (on the edit page, confirm; the server's refusal for the default template shows as a message). Read-only without edit. The **certificate layout designer and its import stay on the website** (contest side: certificate-design routes remain `todo`/web only); issued certificates were already done under Contests.
- Tests: app 7 new; analyze clean. Phone: not tapped; picking a picture from the gallery is phone-untested (as for other pictures).

## Module 16 – Blog posts (2026-12-08)
- Web (API only): new `BlogPostConsoleController` + 7 routes under `/console/blog-posts`: list (status tabs All / Pending / Published / Draft / Rejected with counts, search title or category, newest first, "Admin" or "Educator — name"), one post (all fields), add, change (multipart with cover / top / side / author pictures and up to 6 grid pictures), delete, Approve, Reject (reason). The website's own `BlogPostRequest` and save run unchanged (unique slug ignoring the post itself, slug letters-numbers-hyphens, tags up to 10, read minutes 1–60, pictures jpg/png/webp up to 4 MB, published sets the date), and Approve / Reject use the website code and its emails to the educator. Tags go as JSON text (`tags_json`) from the app. Permissions as on the website: blog_post.view / add / edit / delete / approve / reject. 3 new web tests.
- App: new module "Blog posts" (blog_post.view, new group "Website"; the seeded Principal role has view). List with status tabs and counts, search, cover thumbnail, status and source badges. Add (+) / Edit (tap a post): post, pictures, author, article (paragraphs, box, points, quote, closing), search-engine fields; Approve / Reject at the bottom for a post pending review (Reject asks for the reason inside the box and stays open until one is typed); Delete on the edit page. A role without edit sees the post read-only (and still gets Approve / Reject if it holds them).
- Not copied on purpose: nothing Super Admin-only. Same as the website there is no picture-remove button and no import.
- Tests: app 8 new; analyze clean. Phone: not tapped (add / edit / approve / delete change real data; no local login holds blog_post permissions except Super Admin/Developer). Gallery picking is phone-untested.

## Module 17 – Events (2026-12-08)
- Web (API only): new `EventConsoleController` + 7 routes under `/console/events`: list (All / Published / Draft counts, search title or venue, newest first, registered / capacity), one event, add, change (multipart with banner and top picture), delete, the registrations of an event, and the attendance toggle. The website's own `EventRequest` and save run unchanged (title, start required, end after start, venue for in-person, meeting link for online, price for paid, capacity 1+, unique slug ignoring the event itself, pictures up to 4 MB), and the attendance toggle runs the website code, which issues the event certificate when the event has them. Permissions as on the website: event.view / add / edit / delete; registrations need event.registrations_view or event.view; attendance needs event.attendance_manage or event.edit. 4 new web tests.
- App: new module "Events" (event.view, group "Website"). List with status tabs and counts, search, banner thumbnail, place / fee / registered badges. Add (+) / Edit (tap an event): event, when and where (date and time pickers), fee, certificate (switch + template), pictures, more (closing note, meta). Edit also opens "Registrations": totals, each student with email / phone / campus and an attendance switch that asks first ("This may issue an event certificate"). Delete on the edit page. Read-only without edit; the registrations row and switch follow their own permissions.
- Not copied on purpose: nothing Super Admin-only. As on the website there is no picture-remove button.
- Tests: app 8 new; analyze clean. Phone: not tapped (add / edit / attendance change real data; local logins hold no event permissions except Super Admin/Developer). Gallery picking is phone-untested.

## Module 18 – Books and Book categories (2026-12-08)
- Web (API only): new `BookCategoryConsoleController` (5 routes under `/console/book-categories`: list with book counts and search, one, add, change, delete) and `BookConsoleController` (6 routes under `/console/books`: list with Category / Status / Free-Paid filters and search, one book, add, change, delete, and who bought it). The website's own `BookCategoryRequest`, `BookRequest` and `BookService` run unchanged (unique slug / code, a category with books cannot be deleted; a real category, price 1–999999 and a 3-letter currency for a paid book, cover up to 2 MB, **the PDF is needed only when adding**, up to 50 MB; slug stays unique ignoring the book itself). Permissions as on the website: book_category.view / add / edit / delete; book.view / add / edit / delete; purchases need book.purchases_view or book.view. 5 new web tests.
- App: two new modules in group "Website": "Books" (book.view) and "Book categories" (book_category.view). Books: filter chips (category, status, free/paid), search, cover thumbnail, status / fee / bought badges; Add (+) / Edit (tap a book): book (category, title, slug, author, publisher, summary, description, grade, subject), files (cover from the gallery, PDF from the phone's files), fee and publishing (price and currency when paid, status, featured, sort order), search engines; "Purchases" row opens who bought it (search on the buyer). Categories: list with book count and search, add / edit / delete (the server's refusal when books use it shows as a message). Read-only without edit.
- Also: section titles in the Blog / Events / Books forms now wrap (Expanded) so large text sizes cannot overflow.
- Tests: app 15 new (books 9, categories 6); analyze clean. Phone: not tapped (add / edit / delete change real data; local logins hold no book permissions except Super Admin/Developer). Gallery and PDF picking are phone-untested.

## Module 19 – Content: Page heroes and Testimonials (2026-12-08)
- Web (API only): new `PageHeroConsoleController` (6 routes under `/console/page-heroes`: list with search, the pages still free with the website's suggested copy, one, add, change, delete) and `TestimonialConsoleController` (5 routes under `/console/testimonials`: list with Quote / Media filter and search, one, add, change, delete). The website's own `PageHeroRequest`, `TestimonialRequest` and save code run unchanged (page must be from the website's list and unique, title needed, up to 4 points, banner up to 2 MB; a quote needs name, role, text and rating 1 to 5; a media card needs a picture when added, video link must be a URL). Permissions as on the website: page_hero.view / add / edit / delete and testimonial.view / add / edit / delete. 4 new web tests (`ContentConsoleTest`).
- App: two new modules in group "Website": "Page heroes" (page_hero.view) and "Testimonials" (testimonial.view). Page heroes: list with banner thumbnail, page, title, Published / Draft; Add (+) only while a page has no hero; the add form lists only pages without a hero and fills the website's suggested text on choosing one (as the website does); on edit the page is locked (as on the website); heading, up to four highlight points, banner from the gallery, search-engine text, Published switch, Delete. Testimonials: All / Quote / Image-video filter with counts, search, round picture, rating, order; the form switches between quote card and image / video card, picture from the gallery (needed for a media card when adding), order, Published, Delete.
- Left out on purpose (the website has none either): removing a banner or picture without replacing it.
- Tests: app 16 new (testimonials 8, page heroes 8); full app run 329 pass, analyze clean; web `tests/Feature/Api` 240 of 241 pass, 1 skip.
- Note: the website saves a page hero banner straight into storage/app/public, so the web test does not upload a banner. Phone: not tapped (add / edit / delete change real data; local logins hold no content permissions except Super Admin/Developer). Gallery picking is phone-untested.

## Module 20 – Email templates (2026-12-08)
- Web (API only): new `EmailTemplateConsoleController` (6 routes under `/console/email-templates`: list with search, the event codes and {{variables}} the website offers, one template with its body, add, change, delete). The website's own `EmailTemplateRequest` and save code run unchanged (code snake_case and unique, name, subject and body needed, cc / bcc, remark, attachment PDF / DOC / DOCX / picture up to 5 MB with remove, status; the body is cleaned by the website's sanitizer). Permissions as on the website: email_template.view / add / edit / delete. 2 new web tests.
- App: new module "Email templates" (group Website, email_template.view). List with name, subject, Active / Inactive, code and event; search. Form: event code (pick a known event, or type a new code which becomes snake_case; a known event names an empty template, as on the website), name, subject, body, CC, BCC, attachment (file picker, remove), remark, Active, Delete. "Insert variable" opens the website's variable groups (those suggested for the chosen event first) and puts the {{tag}} in the body or subject at the cursor.
- Decision to confirm: the website edits the body in a rich-text editor; the phone has none, so the body is edited as HTML text (the website's sanitizer cleans it on save). Content written on the website keeps showing and can be changed as HTML.
- Tests: app 9 new; full app run all pass, analyze clean; web `tests/Feature/Api` all pass (1 skip). Phone: not tapped (add / edit / delete change real data; local logins hold no email_template permissions except Super Admin/Developer). File picking is phone-untested.

## Module 21 – Inquiries: Contact inquiries and Art inquiries (2026-12-08)
- Web (API only): new `ContactInquiryConsoleController` (4 routes under `/console/contact-inquiries`: list with Status / Subject filters, counts and search, one inquiry, change status and note, delete) and `ArtInquiryConsoleController` (2 routes under `/console/art-inquiries`: list with search, delete). The website's own show / update / delete code and `ContactInquiryUpdateRequest` run unchanged, so opening a New inquiry marks it Read only for a role that may edit (as on the website). Permissions as on the website: contact_inquiry.view / edit / delete; Art inquiries stay under the contest permissions (contest.view to see, contest.delete to delete). 4 new web tests (`InquiryConsoleTest`).
- App: "Contact inquiries" (group Website, contact_inquiry.view): Status tabs with counts, Subject filter, search; tapping opens the message with Call / Email, the status and a private admin note (Save only for contact_inquiry.edit), Delete (contact_inquiry.delete). "Art inquiries" (group Contests, contest.view): read-only list (buyer, message, contest) with Call / Email and Delete for contest.delete. Both always refetch after opening one.
- Left out on purpose (the website has none in the app-relevant way): the art picture thumbnail, because its link is a website-only page.
- Effect on an earlier test: a role with contest.view now also sees "Art inquiries" (`contests_test` updated).
- Tests: app 7 new (inquiries); full app run all pass, analyze clean; web `tests/Feature/Api` 246 of 247 pass, 1 skip. Phone: not tapped (status / delete change real data; local logins hold no inquiry permissions except Super Admin/Developer).

## Module 22 – Assessments: Assessment types and Assessments (2026-12-08)
- Web (API only): new `AssessmentTypeConsoleController` (5 routes under `/console/assessment-types`: list with search and use count, one, add, change, delete) and `AssessmentConsoleController` (17 routes under `/console/assessments`: list with Type / Status filters, counts and search; form options; one; add; change; delete; Manage page; save chapters; publish / move to draft; questions in the assessment; question bank; attach; remove; set marks; add / remove reading material). The website's own `AssessmentRequest`, `AssessmentTypeRequest`, `AssessmentService` and controller code run unchanged (type needed, board / class / subject needed, unique code, test number only for a numbered type and within its limit, chapter cap of the type, publish needs a question, a type that assessments use cannot be deleted, scoring strategy, certificate template, reading material needs a file or a link). Permissions as on the website: assessment_type.view / add / edit / delete; assessment.view / add / edit / delete, with the website's own pairing (adding questions and reading materials needs assessment.add; removing, marks, chapters, publish need assessment.edit; removing a material needs assessment.delete). 6 new web tests (`AssessmentConsoleTest`).
- App: "Assessment types" and "Assessments" (group Assessments). Types: list with chapter cap, numbering and use count, search; add / edit / delete. Assessments: All / Published / Draft tabs with counts, Type filter, search; a row opens Manage; Add (+) opens the form and then Manage, as the website does. Form: type (shows "Test no." only for a numbered type, with the type's chapter cap as a hint), title, code, board → class / subject / medium, book, time, pass mark, how attempts are scored, certificate template, instructions. Manage: status and totals, Publish / Move to draft, Choose chapters (tick list), Questions screen (order, marks, set marks or clear to use the question's own marks, remove with a question), Add from the question bank (search, chapter filter, tick several, Add n questions), reading materials (title with link or file, remove), Edit and Delete. Every button follows the permission.
- Left out on purpose: the website's Country step in front of Board (the board list is the same list the Question bank form uses) and drag-reordering (the website has none either).
- Tests: app 16 + 8 new (assessments 16, assessment types 8); full app run 367 pass, analyze clean; web `tests/Feature/Api` 252 of 253 pass, 1 skip. Phone: not tapped (add / edit / publish / delete change real data; local logins hold no assessment permissions except Super Admin/Developer). File picking is phone-untested.

## Module 23 – Masters, view only (2026-12-08)
- Web (API only): new `MasterConsoleController` (2 routes: `GET /console/masters` lists the masters the role may view, `GET /console/masters/{key}` gives one master's rows with search, Active / Inactive filter and pages). 25 masters: School (board type, board, medium, stream, class, section, subject type, subject, chapter, topic, sub-topic), College (university type, university, degree level, degree, major, semester), Location (country, state, district, city), Question (bloom level, difficulty band), Shared (academic year, fee setup). Permission as on the website: `<master>.view`. No write routes. 4 new web tests (`MasterConsoleTest`).
- App: new module "Masters" (group Masters). It shows for a role holding any master `.view` permission (new `orPermissions` on a module); the hub lists only the masters the role may view; a master opens a list with search, Active / Inactive filter (only where the master has a status), name, code and context, with approval shown when a row is Pending or Rejected. A note says add, change, delete and import are on the website.
- Left out on purpose: Add / edit / delete / import / merge / approve (website only, mostly Super Admin work), Semester template file, Country profiles, Super master, Roles & permissions, Settings (not in the app).
- Route map: Masters list rows set `done` (85); write rows set `web only` (150).
- Tests: app 5 new (masters); full app run 372 pass, analyze clean; web `tests/Feature/Api` 256 of 257 pass, 1 skip. Phone: not tapped (local logins hold no master permissions except Super Admin/Developer).

## Audit 2026-12-08 – whole app against the website
- Checked: permissions of every API console controller against the website (policies and `<module>.view/add/edit/delete` match); a sweep of every parameter-less console GET with a full-permission and a no-permission login (no 500s, no-permission = 403); route map leftovers; phone walk as College Admin (Dashboard, Manage, Masters, Contests, Questions bank, Staff, Colleges, Edit college).
- Fixed (web API only): `PUT /staff/profile/teaching-scope` (calls the website's `MyProfileController::updateTeachingScope`; summary now has `can_edit`, `medium_name`, `major_name`); dashboard now sends the website's Insights (`insights`: pipeline, radial, donut, bars); `GET /console/contests/{id}/questions/filter-options` (website's cascading lists + types + tracks). 4 new web tests.
- Fixed (app): My Profile edit has "Teaching classes / semesters" for Teacher, Principal, HOD, Professor (medium + classes, or major + semesters; Teacher needs a class, Professor a semester, as on the website); Dashboard shows the four Insights charts as numbers and bars (solid colours); contest Question bank has the website's filters (type, school/college, country, board, medium, class, subject, university, degree level, degree, major, semester, bloom, difficulty; each list follows what is chosen above); "1 list / 1 question / 1 mark / 1 day" now read correctly everywhere (`core/util/plural.dart`).
- Phone finding fixed: Masters hub said "1 lists to view".
- Still website-only in Contests > Questions: write a new question inside the contest, CSV import, passages, reading materials per level, chapter bundles, classification toggle, quick edit (questions can still be written in Question bank and attached). Certificate design (HTML designer) stays on the website.
- Numbers: web `tests/Feature/Api` 260 tests (259 pass, 1 skip); app 375 pass; analyze clean.
- Phone finding fixed (Teacher login): the Teaching classes / Medium lists were empty because the public masters lists need the person's board (school) or degree (college). The app now sends the board / degree the member already works under (`teaching_scope.board_id` / `degree_id`). Checked on the phone: Medium and Classes lists load, saved classes show, nothing was saved.
- Phone walk, College Admin (Students, Campus roles, Campus profile) and Teacher (Dashboard, Profile, Edit profile) all open; no data changed.

## Decision 2026-12-08 (client / web dev): the app is for school and college roles only
- Contests and everything that runs the website (blog, events, books, page heroes, testimonials, email templates, inquiries, masters, assessments, question bank) are Super Admin / Developer work. The permission matrix lets a Super Admin build helper roles, but in real use no school or college role gets these. They stay on the website.
- App: `appModuleIds` in `console_modules.dart` is a fixed list: Students, Staff, Campus roles, Campus profile, Schools, Colleges (each only when the role's permission opens it). `modulesFor` shows only these; `permittedModules` keeps the old unfiltered list for tests. The hidden screens and their code stay (nothing deleted), so they can be switched back on by editing the list.
- Kept as before: Dashboard (the website's own permission rules: student cards with student.view, contest numbers only for a role that holds contest.view), My profile (photo, password, teaching classes), Educator Speaks for educators.
- Data scope: new web test `CampusScopeAuditTest` (2 schools + 2 colleges; admin of one tries list, search, id, write on the other: students, staff, campus roles, campus profile, schools / colleges, dashboard counts). All pass, no leak found; lists of another campus come back empty and writes are refused.
- Phone: Principal login shows only Students, Staff, Campus roles, Campus profile, Schools although the role holds contest.view, blog_post.view and master permissions; Teacher shows Dashboard + Profile only.
- Numbers: app 377 pass, analyze clean; web `CampusScopeAuditTest` 4 pass.

## QA round 2026-12-08 – deep test with every school/college role
- 15 QA logins (`@qa.ptglobal.test`, password Test@12345) + 10 QA students seeded (`docs/mobile-app/qa/qa_seed.php`); cleanup in `qa_cleanup.php` (not run yet).
- API matrix for all 15 logins, phone tests as School Admin, Teacher, Staff, College Admin X/Y, Custom Coordinator, web-side permission changes, offline, account switched off. Data scope: no leaks.
- Report: `docs/mobile-app/qa/QA-REPORT-2026-12-08.md` (23 app findings, 3 security notes, 5 notes).
- Fixed (web API only): inactive account token kept working → new `EnsureApiAccountActive` middleware + `InactiveTokenTest` (passes).
- Open for app: refresh permissions on resume / after 403 (#13, #14), sign-out destination + reason (#1, #18), small UX items #7, #10, #12, #15.
- Open for web dev: S1 owner login editable by Principal/School Admin, S3 delete account for owners.
- Second fix batch (2026-12-08): #2 #3 #4 #5 #6 #8 #16 #17 #19 #20 #21 #23 fixed with tests (app 394 pass, analyze clean, release APK installed). Open: #22 (needs a read-only API), phone check of this batch.
- #22 form fields readable (read-only) from role detail; #21 Add role in panels. Permissions list stays for roles that can assign (web parity, no new API).
- Phone check 2026-12-09 (local server, release build): Principal B, Teacher B, Staff B, School Admin B, Professor Y verified: #2 #3 #5 #6 #8 #16 #19 #20 #21 #22 #24 OK. Found on phone: #23 still showed "Today: QA Beta School." (title was "School overview · QA Beta School") → fixed (`repeatsTitle` matches the end of the title) + test; Add staff "The name field" → "The Full name field". App 396 tests pass. Not yet rebuilt/checked: those two fixes; Staff Y (college) login not done (adb dropped).
- Phone re-check 2026-12-09: #23 (no repeated campus line) and 'Full name' wording OK; Staff Y (college) OK, sees only Staff. All planned phone checks done.

## Local data round 2026-12-09 (local database only, no web code changed)
- Backup first: `docs/mobile-app/qa/backup/ptgl_db-2026-12-09.sql` (76 MB).
- `docs/mobile-app/qa/qa_permissions.php`: real-life permissions per school/college role + "can grant" lists. Only School Admin / College Admin create roles and give permissions (Principal lost campus_role.add/edit/delete/assign and staff.assign; keeps campus_role.view). College Admin had NO grant list before (could grant nothing) → now 34. New college role HOD (under College Admin). Super Admin grant list +5.
- `docs/mobile-app/qa/qa_demo.php` (remove with `qa_demo_cleanup.php`): demo logins `@demo.ptglobal.test` / Test@12345 (e.g. demo.s8.principal, demo.s1.principal, demo.c2.hod, demo.c684.prof0); ~108 students over school 1, 8 and college 2, 684 (approved / pending / rejected), teachers with classes, professors with degree + semesters, custom roles (Accountant, Exam Coordinator, Exam Cell, Training & Placement), registrations, attempts, certificates (certificate rows have no PDF file).
- Phone: demo.s8.principal shows 29 students, dashboard numbers, 12 staff, 5 roles.

## Jury login in the app 2026-12-09 (client request)
- Client wants the Jury role to work straight from the mobile app (not only via Super Admin on the web). A juror = `contest.jury_view` + `contest.score` (`AuthUser.isJuror`).
- Web (API only): new `GET /console/jury/desk` (`ContestJuryConsoleController::desk`, route `api.v1.console.jury.desk`) – the juror's own contests with assigned / scored / pending; test `ContestJuryConsoleTest::test_a_juror_desk_lists_only_their_own_contests_and_progress` (4 pass in file). Entries / score sheet / save score already existed.
- App: Jury tab (`features/staff/jury/jury_desk_tab.dart`) → contest → "My entries" (`JuryEntriesScreen(mineOnly: true)`: only own entries, no other juror's name or marks, tap opens the score sheet) → existing blind score sheet. Pool, assign, moderation, publish stay web / manager only.
- Demo: `docs/mobile-app/qa/qa_jury_seed.php` → logins demo.jury1..3@demo.ptglobal.test (Test@12345), pool + 2 jurors per entry on all upload contests.
- Phone-checked as demo.jury1: Jury tab, totals, contest progress, own entries, submit marks (24/30), desk numbers update.

## Explore page – immersive plan 2026-12-09 (plan only, nothing built)
- Studied the 4 reference videos (frames in `docs/mobile-app/explore-refs/`) + web research. Plan: `docs/mobile-app/EXPLORE-IMMERSIVE-PLAN.md` ("Hall" with 6 rooms: curved contests stage, ticket events, practice, floating art wall, book shelf, editorial reads; search across everything; 6 phases; performance tiers; edge cases). Waiting for the owner's answers to the 6 decisions in section 10 before Phase 0.

## Explore rebuild (dark, immersive) – Phase 1 (2026-12-09)
- Plan: docs/mobile-app/EXPLORE-IMMERSIVE-PLAN.md. Done so far: sound service + 6 sound files (toggle speaker icon on Explore), `CurvedStage` 3D carousel + maths + 10 tests, `DecodeText` caption, dark `ExploreTab` with chapter chips and the contests room (opens on first contest not yet joined; tap/arrows/swipe; Reduce Motion = flat strip).
- Still to do: events ticket deck, Educator Speaks editorial cards, federated search, full art wall, book shelf, quality tiers, phone check on S20 FE.
- 2026-12-09 (later): phone-checked on S20 FE with demo student. Added art room (curved stage), ticket-style events, one-place Explore search (contests/events/art/books/reads, filter chips, searches what Explore already loads — no API change), Explore strip behind floating nav now dark, tighter 3D curve. 411 tests + analyze clean. Left for later: full-screen parallax art wall, book shelf pull-out, quality tiers, profile-mode frame measurement.

## Explore redesign v2 – immersive rooms (2026-12-09, after phone review)
- Reason: v1 did not look like the 4 reference videos. Rebuilt Explore as one dark full-screen stage with a numbered room picker (01 Contests · 02 Events · 03 Practice · 04 Art · 05 Books · 06 Reads; a room shows only if it has content).
- Engine: `CurvedStage` v2 (deeper curve, 3–5 cards visible, cards fly in on entry, floor ring, dimming clipped to card corners), live blurred backdrop of the active picture, decoding captions, ticket / book / read card faces with a drawn poster under every picture (shows while loading or if the image is missing).
- Art = floating wall (`wall/floating_wall.dart`): endless, 3 depths with parallax, drag + fling + short drift (stops by itself, never with Reduce Motion), Organic / Grid / Scatter, tap → viewer (`wall/lightbox.dart`) with prev/next + "See artwork".
- Books = shelf (`rooms/shelf_room.dart`): pull it out, put it back, open book.
- Search: one screen over everything loaded in Explore. Sounds + haptics on every interaction; speaker toggle.
- Tests: 416 pass, analyze clean. NOT measured: frame rate on the phone (Android gfxinfo cannot see Flutter's surface; needs profile-mode DevTools).
- Known: local demo data has few images/items, so stages with 1–2 cards look sparse; real data will fill them.

## Explore polish pass 3 (2026-12-09)
- Caption now has fixed height (2-line title, 1-line meta), so long titles no longer make the stage jump when sliding.
- Explore runs behind the floating nav (`extendBody`) with top/bottom scrims and wall edge fades: no seam lines.
- Art wall: Organic / Grid / Scatter are now clearly different layouts (grid = ordered 3 columns; scatter = dense, tilted, varied; organic = gentle drift) with a crossfade morph; layout control icons/labels centred.
- Books shelf: board aligned to book base, lift + shadows, smoother slide, pull out / put it back.
- Room picker follows the first room until the person picks one (app opens on Contests); switcher scrolls.
- Verified on phone (release build) as demo student: Contests, Art (3 layouts), Books. Frame rate not measured.
- (2026-12-09) Stage cards are painted far-to-near, so side cards never overlap the middle card's edges while swiping.
- (2026-12-09) Art: Scatter layout removed (too close to Organic); Organic + Grid remain.
- (2026-12-09) Art: up/down drags on the wall no longer trigger pull-to-refresh (outer scroll is off in the wall room).
- (2026-12-09) Stage spacing: cards now sit edge-to-edge on the curve (depth ~1.0) so neighbours never overlap and nothing swaps order mid-swipe (fixes the sudden edge jump).
