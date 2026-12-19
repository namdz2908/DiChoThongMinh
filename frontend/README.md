# Đi Chợ Thông Minh — Admin

Flutter Web dashboard for system administrators. The app uses the backend
authentication, admin-user, category, food, and unit APIs; it does not include
production mock data.

## Run locally

Start the backend, then run the frontend from this directory:

```powershell
flutter pub get
flutter run -d web-server --web-port 5173 --dart-define=API_BASE_URL=http://localhost:3000/it4788/
```

The backend must allow `http://localhost:5173` in its CORS configuration.
Sign in with an active, email-verified System Admin account. A regular user is
denied access by the backend and cannot use the admin screens.

For a deployed frontend, pass the reachable backend URL (including `/it4788/`)
as `API_BASE_URL` at build time:

```powershell
flutter build web --release --dart-define=API_BASE_URL=https://api.example.com/it4788/
```

Do not put credentials, tokens, or private environment values in
`--dart-define`; the API base URL is public client configuration.

## Sample catalog data

The backend seed adds missing sample units, categories, and foods; it does not
create a System Admin account. Run it only against a development/test database.
In Windows PowerShell, run from `backend/`:

```powershell
npm.cmd run db:seed
```

## Verify

```powershell
flutter analyze
flutter test
```

For Chrome tests on Windows with Flutter 3.47.6, run from `frontend/`:

```powershell
flutter pub get
.\tool\test_chrome.ps1                    # Fridge tests
.\tool\test_chrome.ps1 -TestPaths test    # All frontend tests
```

The Chrome runner needs the `test` dev dependency. This SDK also turns URL
paths into Windows paths in its CanvasKit handler and test selector, causing
404s and tests to stall before starting. The script builds a cached copy of
`flutter_tools` with URL paths preserved, and uses an ASCII junction to this
checkout. It leaves the installed SDK and the generated project package config
unchanged. The temporary junction is retained for native-asset hooks and reuse.

The script finds Flutter on PATH, via `FLUTTER_ROOT`, or in `$env:USERPROFILE\flutter`.
For another SDK/Chrome location, pass `-FlutterRoot` and `-ChromeExecutable`.
The compatibility patch checks its expected SDK source before applying; review
it when upgrading Flutter. Flutter's ordinary native test command stays `flutter test`.

## Real API/database verification

From `backend/`, run `node tool/run-live-modules.cjs` after installing the
Backend/Frontend dependencies. This Windows runner starts its own PostgreSQL
database and the actual Nest app, registers/verifies test accounts through a
local TLS email receiver, then runs 18 Flutter repository integration scenarios.
It also checks database invariants and confirms both preview APIs do not write
to business tables. It does not use the Supabase URL in the existing `.env`.

The native live suite is under `tool/live_api/`, separate from the ordinary
unit/widget/Chrome suite. See [results, fixes and prerequisites](../backend/docs/live-api-verification.md).
