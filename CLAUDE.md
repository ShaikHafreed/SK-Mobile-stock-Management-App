# SR Mobiles Stock Manager — Master Context

## What this project is
Full-stack stock management app for a mobile accessories shop (SR Mobiles,
branded in-app; underlying project/package identifiers still say "sk mobiles"
— see note under Key Config Values).
Owner manages inventory, billing, barcode scanning, Excel exports, and WhatsApp
bill sharing from an Android phone. Built over multiple days with AI assistance.

## Tech Stack
- Frontend: Flutter (Dart) — Android app, tested on Samsung SM-S908E
- Backend: Python Flask REST API (app factory pattern, blueprints)
- Database: Supabase PostgreSQL (project: gbqbepopvpkjozyrivwz)
- Storage: Supabase Storage, public bucket `sk-mobiles-images`
- Auth: Flask JWT + X-API-Key middleware; Firebase Auth in app
  (username/password via backend, Google Sign-In, Phone OTP)
- Tunneling: ngrok (https://smudgy-imminent-hankie.ngrok-free.dev)
- State management: flutter_riverpod (StateNotifierProvider)
- Routing: go_router with auth redirect

## Project Location
c:\Users\shaik\OneDrive\Documents\GitHub\SK-Mobile-stock-Management-App\
├── backend/          → Flask API
│   ├── app/__init__.py       (app factory + API key middleware + ngrok headers)
│   ├── app/models/           (user, category, product, temper_glass, activity_log)
│   ├── app/routes/           (auth, products, categories, temper_glass, excel, logs, search)
│   ├── app/utils/            (auth_helpers, excel_generator, storage_helper, image_upload)
│   ├── config.py, run.py, seed.py, .env (NOT in git), .env.example
└── sk_mobiles/       → Flutter app
    └── lib/
        ├── main.dart
        ├── core/constants/app_constants.dart   (baseUrl, apiKey, storage keys)
        ├── core/network/api_client.dart        (Dio + JWT + API key + ngrok header)
        ├── core/providers/theme_provider.dart  (AppThemeMode enum lives HERE only)
        ├── core/router/app_router.dart
        ├── core/theme/app_theme.dart
        ├── core/utils/image_upload_helper.dart
        ├── core/utils/whatsapp_share.dart
        ├── features/auth|dashboard|products|temper_glass|search|excel|logs|barcode|billing|profile/
        └── models/ (user_model, product_model, category_model, temper_box_model)

## Key Config Values
- **Live backend (2026-07-07): https://backend-three-murex-79.vercel.app/api**
  — deployed on Vercel (project spin-x/backend), this is what the app
  points to by default now (AppConstants.baseUrl = liveUrl). Local IP
  and ngrok URLs are kept in app_constants.dart as fallbacks only.
- **Custom domain (2026-07-09): https://stock.hafreedshaik.online/api**
  — same backend, proxied via Vercel custom domain on hafreedshaik.online
  (DNS on Hostinger). Health check confirmed working at both this URL and
  the raw *.vercel.app URL above.
- Local API (fallback): http://192.168.31.229:5000/api (check ipconfig if IP changed;
  this machine has flaky routing when USB-tethered to a phone — see below)
- API key header: X-API-Key: sk-mobiles-api-key-2024-hafreed
- ngrok header required: ngrok-skip-browser-warning: true
- App logins: admin/admin123 (admin), staff/staff123 (staff)
- Firebase project: sk-mobiles (sk-mobiles-c5608), package com.skmobiles.sk_mobiles
- google-services.json at sk_mobiles/android/app/
- **Branding renamed "SK Mobiles" → "SR Mobiles" (2026-07-07)**, but only in
  user-visible text (app display name, login/dashboard/billing/profile
  screens, WhatsApp bill header, Excel filenames, API health message). Left
  unchanged on purpose: the Android package name (com.skmobiles.sk_mobiles —
  renaming this creates an entirely new app in Firebase's eyes, breaking the
  just-fixed Google Sign-In/Phone OTP SHA-1 registration), Firebase project ID
  (sk-mobiles-c5608 — fixed at creation, can't be renamed), Supabase project
  name and storage bucket (sk-mobiles-images — renaming would break every
  existing image_url already stored in the DB), the Flutter/Dart package name
  (sk_mobiles — touches every import in lib/), the GitHub repo name, and the
  local folder path (SK-Mobile-stock-Management-App — Vercel's project link,
  the venv, and PATH env vars all reference this exact path). If a full
  rebrand including these is ever wanted, treat it as its own project.
- Supabase DB password is in backend/.env — never commit .env
- **Supabase DB connections must use the connection pooler, not the direct
  host.** `db.<ref>.supabase.co` only resolves to an IPv6 address — no
  IPv4 — so it fails from IPv4-only environments (Vercel/Lambda has no
  outbound IPv6 at all; this dev machine also failed over USB phone
  tethering, which has spotty IPv6 passthrough). Use
  `aws-1-ap-south-1.pooler.supabase.com` (NOTE: aws-1, not aws-0 — this
  project's tenant only exists on the aws-1 pooler cluster, confirmed by
  testing; aws-0 returns "tenant/user ... not found"), port 5432 (session
  mode, safest for SQLAlchemy) or 6543 (transaction mode), user
  `postgres.gbqbepopvpkjozyrivwz`.

## Run Commands (3 terminals) — for local dev only, not required for the app to work
1. cd backend && venv\Scripts\python.exe run.py   (venv created 2026-07-05 on this machine; requirements.txt now includes `supabase` 2.31.0 (needed for the new sb_secret_ key format), no longer `cloudinary`)
2. ngrok http 5000   (only if you need to test against local instead of the live Vercel backend)
3. cd sk_mobiles && flutter run   (Flutter SDK installed 2026-07-06 on this machine at C:\Users\shaik\flutter; Android SDK at C:\Users\shaik\Android, JDK at C:\Users\shaik\jdk-17 — all via user PATH/JAVA_HOME/ANDROID_HOME env vars)

## Redeploying the backend to Vercel
cd backend && npx vercel deploy --prod --yes
Env vars are already set on the Vercel project (spin-x/backend) — only
re-run `vercel env add/rm` if a credential changes. `vercel logs <url> --json`
for full tracebacks (the client response never shows tracebacks since
ProductionConfig has DEBUG=False).

## Features DONE
Login (glassmorphism UI, Remember Me, Google Sign-In, Phone OTP UI),
Dashboard (stats, quick actions, categories grid, low stock alerts),
Products CRUD with camera/gallery image upload, Temper Glass box manager,
Global search (debounced, filter chips), Excel export to Downloads folder
with Open button, Activity logs, Barcode scanner (mobile_scanner, torch),
Billing with GST 18% + bill preview, WhatsApp bill share (wa.me deep link),
Profile page (live stats, theme switcher, quick links), Dark/Light/System theme.
Sales Book stage 1 (branch feat/daily-sales-book): daily Sales, PhonePe, Profit
entries in new `daily_sales` table, Total = Sales + PhonePe + Profit, shop month
runs 11th to 10th of next month (backend/app/utils/shop_period.py, tests in
backend/tests, run `python -m unittest discover tests` from backend/). API
/api/sales (period, periods, POST, PUT, DELETE admin-only). App screen /sales,
reached from the dashboard Sales Book card and the ⋮ menu. Before the live app
can use it: run `python seed.py` once (db.create_all makes daily_sales), redeploy
backend, rebuild APK.
Expenses stage 2 (branch feat/shop-expenses): new `shop_expenses` table (date,
category, description, amount, notes). Categories are fixed keys in
backend/app/models/expense.py EXPENSE_CATEGORIES and must match `_categories`
in sk_mobiles/lib/features/expenses/screens/expenses_screen.dart. API
/api/expenses (period, periods, descriptions, categories, POST, PUT, DELETE
admin-only); Spent = sum of expenses dated in the 11th-to-10th month. App
screen /expenses, from the dashboard Expenses card and the ⋮ menu. Needs
`python seed.py` once to create the table, then backend redeploy + APK rebuild.
Shop Summary stage 3 (branch feat/shop-summary): GET /api/summary/ combines
daily_sales and shop_expenses per 11th-to-10th month (build_summary in
backend/app/utils/shop_period.py, tested): each month's Total (Sales + PhonePe
+ Profit), Spent and Left; overall totals and final amount = Total - all Spent.
No new table. App screen /summary, from the dashboard Shop Summary card and ⋮
menu. Needs backend redeploy + APK rebuild.
Shop records Excel stage 4 (branch feat/shop-records-export-import):
GET /api/summary/export (xlsx: Summary, Sales, Expenses sheets) behind the
download icon on the Shop Summary screen; POST /api/summary/import (admin,
form field "file", ?dry_run=true) and backend/import_shop_records.py
(`python import_shop_records.py file.xlsx --dry-run`, then without
--dry-run) load Sales (Date, Sales, PhonePe, Profit, Notes) and Expenses
(Date, Type, Paid to, Amount, Notes) sheets; existing days / identical
expenses are skipped, never overwritten. Logic in
backend/app/utils/shop_records_io.py (tested) and shop_records_db.py.

## Play Store Readiness (2026-07-09) — prepped, submission deferred by user
- Release keystore generated at C:\Users\shaik\keystores\sr_mobiles_release.jks
  (alias sr_mobiles_upload; NOT in repo, NOT gitignored-relevant since it's
  outside the repo folder entirely — back this up somewhere safe, losing it
  means losing the ability to publish updates under the same app identity).
- sk_mobiles/android/key.properties (gitignored, local-only) points Gradle at
  it; build.gradle.kts signingConfigs falls back to the debug key if
  key.properties is absent, so a fresh clone still builds fine.
- Release SHA-1 (8E:1E:36:1D:C7:9E:71:19:51:C4:A1:11:58:95:1A:9B:92:DD:B0:92)
  registered in Firebase console; google-services.json updated accordingly —
  Google Sign-In/Phone OTP confirmed to work against release-signed builds.
- Privacy policy page live at /privacy on the backend (required for Play
  Console's Data Safety section).
- Signed release App Bundle built and verified fresh (not a stale Gradle
  cache reuse — confirmed via a clean rebuild) at
  sk_mobiles/build/app/outputs/bundle/release/app-release.aab.
- Signed release APK also built (for direct sideload testing, not Play
  Store) at sk_mobiles/build/app/outputs/flutter-apk/app-release.apk.
- User explicitly deferred the actual Play Console account/listing/
  submission step to do themselves later — do not proceed to that
  unprompted.

## KNOWN OPEN ISSUES
1. Firebase Phone OTP error 17006 (region block). Test number +918341554694
   code 123456 should be configured in Firebase console. Real SMS needs Blaze plan.
2. Kotlin Gradle Plugin deprecation warning from mobile_scanner (not blocking).
3. **URGENT (as of 2026-07-05): rotate the Supabase Postgres DB password.**
   It was hardcoded in plaintext in `backend/config.py` (tracked in git,
   commits ad2f14e and 3169f4a) in this PUBLIC repo since Day 2. Code is fixed
   to read DATABASE_URL / DB_* from `backend/.env` (gitignored) instead, but
   the actual password is still compromised until reset in the Supabase
   dashboard (Project Settings → Database → Reset database password). After
   rotating, update `backend/.env` locally with the new password.
4. RLS was enabled (2026-07-05) on all 8 public Supabase tables with no
   policies — deny-all for anon/authenticated roles via PostgREST. Backend
   connects as the `postgres` table-owner role so it bypasses RLS and is
   unaffected; verified backend still runs and `/api/auth/login` +
   `/api/products/` work end-to-end after the change.

(Product image thumbnail "No Image" issue — verified against the live DB:
`Product.to_dict()` correctly returns `image_url`, and older products have
valid Supabase Storage URLs. Current "No Image" products (27, 28) simply
never had a photo uploaded — no upload activity-log entry exists for them.
Treat as resolved; it's expected behavior, not a bug.)

## NEXT FEATURES (roadmap)
- Push notifications for low stock (flutter_local_notifications)
- Play Console submission (listing, screenshots, Data Safety form) — user
  will do this themselves when ready; app is fully prepped (see above)
- Sales history / bill records saved in DB (new bills table + routes)
- Dashboard sales analytics (charts)
- Multi-user roles enforcement (admin vs staff permissions in UI)
- Backup/restore, PDF bill export

## MY WORKING RULES (follow strictly)
1. ALWAYS give complete full code files with exact file path — never snippets,
   never "replace this part". I paste whole files.
2. After EVERY working change, commit and push:
   cd "c:\Users\shaik\OneDrive\Documents\GitHub\SK-Mobile-stock-Management-App"
   git add .
   git commit -m "type: short description of change"
   git push origin main
   Repo: https://github.com/ShaikHafreed/SK-Mobile-stock-Management-App.git
   Branch: main. Use conventional commits (feat:, fix:, refactor:, docs:).
   NEVER commit backend/.env (already in .gitignore; history was scrubbed
   with git-filter-repo once — do not reintroduce secrets).
3. Riverpod provider declarations must be single-line
   (multi-line StateNotifierProvider declarations broke the parser before).
4. AppThemeMode enum exists ONLY in core/providers/theme_provider.dart.
5. ListTile inside colored Container needs Material wrapper.
6. Fixed-height containers with dynamic children cause overflow — prefer
   SingleChildScrollView or dynamic AnimatedContainer heights.
7. Android 11+ needs <queries> in AndroidManifest for url_launcher/open_file.
8. Image uploads need X-API-Key + Authorization + ngrok-skip-browser-warning
   headers (see image_upload_helper.dart).
9. At end of each session: give git commit commands + a LinkedIn post
   (under 3000 chars) summarizing the day's work, challenges, solutions, learnings.
10. Explain errors briefly, then fix. Prioritize working code over discussion.

## USE MCPs, SKILLS & AGENT TOOLS (work smart, not manual)

### MCP servers — set these up and USE them
1. Supabase MCP (top priority — our DB lives there):
   claude mcp add supabase -- npx -y @supabase/mcp-server-supabase@latest --project-ref=gbqbepopvpkjozyrivwz
   Use it to: inspect tables, run SQL, check why image_url is null,
   verify migrations, debug data issues — instead of asking me to
   open the Supabase dashboard and paste results.

2. GitHub MCP:
   claude mcp add github -- npx -y @modelcontextprotocol/server-github
   Use it to: create issues for bugs we find, manage the repo,
   check commit history. Repo: ShaikHafreed/SK-Mobile-stock-Management-App

3. Filesystem access: you already have it — read files yourself
   before editing. NEVER ask me to paste file contents; open them.

### Skills — create and reuse
- Create project skills in .claude/skills/ for repeated workflows:
  - flutter-fix: run `flutter analyze`, fix all errors, run
    `flutter build apk --debug`, repeat until clean.
  - api-test: hit backend endpoints with curl (include X-API-Key +
    Authorization headers) and verify JSON shape before touching Flutter code.
  - session-end: git add/commit/push + generate LinkedIn post (<3000 chars)
    + update CLAUDE.md "Features DONE" and "OPEN ISSUES" sections.
- Use subagents for parallel work: one agent fixes backend route while
  another fixes the Flutter model — then integrate.

### Agentic workflow rules
1. VERIFY BEFORE CODING: when a bug spans backend + frontend, first curl the
   API / query Supabase MCP to see the actual response — never guess which
   side is broken.
2. RUN, DON'T ASK: execute flutter analyze, flutter run, python run.py,
   pytest yourself. Read the errors yourself. Iterate until it works.
   Only ask when a physical-device screenshot or a decision is needed.
3. AUTO-COMMIT: after each verified fix → conventional commit → push.
4. PLAN MODE for big features (sales history, push notifications):
   present plan first, wait for OK, then implement end to end.
5. UPDATE THIS FILE: whenever a feature is done or an issue is fixed,
   edit CLAUDE.md so context never goes stale.
