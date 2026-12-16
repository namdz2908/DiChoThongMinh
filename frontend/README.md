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
