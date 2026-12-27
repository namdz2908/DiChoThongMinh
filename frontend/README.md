# Đi Chợ Thông Minh

Flutter app cho người dùng trên mobile/tablet và Admin console responsive
trên web. Route `/` dành cho app người dùng; route `/admin` kiểm tra quyền
System Admin riêng. Đăng nhập user thường không bị coi là thất bại
chỉ vì tài khoản không có quyền Admin.

## Run locally

Start the backend, then run the frontend from this directory:

```powershell
flutter pub get
flutter run -d web-server --web-port 5173 --dart-define=API_BASE_URL=http://localhost:3000/it4788/
```

If `API_BASE_URL` is omitted, the frontend uses the deployed Render backend
at `https://smartgrocery-be.onrender.com/it4788/`. Pass `--dart-define` to
override it for local or another deployed backend.

The backend must allow `http://localhost:5173` in its CORS configuration.
Mở `http://localhost:5173/` cho app người dùng. Mở route `/admin` cho
Admin console và đăng nhập bằng tài khoản System Admin đang hoạt động,
đã xác minh email. User thường vẫn giữ phiên đăng nhập khi bị từ
chối truy cập `/admin`.

For a deployed frontend, pass the reachable backend URL (including `/it4788/`)
as `API_BASE_URL` at build time:

```powershell
flutter build web --release --dart-define=API_BASE_URL=https://api.example.com/it4788/
```

Do not put credentials, tokens, or private environment values in
`--dart-define`; the API base URL is public client configuration.

## Build Android APKs that can reach the backend

Android builds include the Internet permission. When `API_BASE_URL` is omitted,
the frontend uses the deployed Render backend. For a different backend, build
with its reachable HTTPS URL:

```powershell
flutter build apk --release --dart-define=API_BASE_URL=https://api.example.com/it4788/
```

For the Android emulator, the host computer is reachable at `10.0.2.2`, so a
local development build can use
`http://10.0.2.2:3000/it4788/`. For a physical phone, use a backend URL
reachable from the phone (and HTTPS for release builds). The backend must be
running and listen on an address accessible from the device; its health check
is `GET /it4788/health`. Rebuild the APK after changing `API_BASE_URL`.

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
