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
