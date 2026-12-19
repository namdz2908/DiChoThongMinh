# Tự chạy thử và commit theo feature

Áp dụng cho working tree hiện tại trên nhánh `feature/fe-grocery-meal-flows`.
Chưa có file nào được stage hoặc commit trong lúc chuẩn bị hướng dẫn.

## 1. Mở PowerShell và khai báo công cụ

```powershell
$repo = 'D:\20261\phát triển ứng dụng đa nền tảng\2. Projects\smart-grocery'
$sdk = 'C:\Users\LENOVO\flutter'
$dart = Join-Path $sdk 'bin\cache\dart-sdk\bin\dart.exe'
$flutterTools = Join-Path $sdk 'bin\cache\flutter_tools.snapshot'
$env:FLUTTER_ROOT = $sdk
$env:Path = "D:\node;$env:Path"
function flutter { & $dart $flutterTools @args }
Set-Location -LiteralPath $repo
git status --short --branch
```

Function `flutter` chỉ có tác dụng trong cửa sổ PowerShell đang mở; gọi SDK
đã cài trên máy này, không sửa SDK hay PATH hệ thống. Nhánh hiện theo dõi
`origin/main`; khi push nhánh riêng, dùng tên nhánh rõ ràng ở bước cuối.

## 2. Chạy test Frontend

```powershell
Set-Location -LiteralPath "$repo\frontend"
flutter pub get
& $dart analyze
flutter test --no-pub --reporter expanded
```

Kết quả tham chiếu của lần kiểm tra trước: analyzer không lỗi và **296 test
passed**. Có thể chạy riêng feature, ví dụ:

```powershell
flutter test --no-pub test/features/fridge
flutter test --no-pub test/features/shopping
flutter test --no-pub test/features/recipes
flutter test --no-pub test/features/meal_plans
flutter test --no-pub test/features/notifications
```

Hai phần Gợi ý có test ở cả `meal_plans` và `shopping`. Các test mặc định
dùng fixture; để kiểm tra API/DB thật, tiếp tục bước 3.

Chrome trên Windows cần script đã sửa tương thích SDK:

```powershell
.\tool\test_chrome.ps1 -FlutterRoot $sdk -TestPaths test
```

Nếu PowerShell chặn thực thi script tải về, có thể cho phép **riêng file đã
kiểm tra** bằng `Unblock-File -LiteralPath .\tool\test_chrome.ps1`, rồi chạy lại.
Script này dành cho SDK hiện tại; nếu nâng SDK và script báo nguồn đã đổi,
cần đối chiếu lại compatibility patch.

## 3. Chạy API/DB thật

Máy hiện có PostgreSQL 18 và OpenSSL của Git. Không cần mở Backend/PostgreSQL
service bằng tay. Chạy lần lượt; không mở hai runner cùng lúc:

```powershell
Set-Location -LiteralPath "$repo\backend"
npm.cmd ci --no-audit --no-fund
node tool/run-live-modules.cjs
npm.cmd test -- --runInBand
```

Runner tự tạo PostgreSQL riêng, migrate/generate/build, chạy đăng ký/xác minh/
đăng nhập bằng email TLS nội bộ, rồi chạy repository Flutter và kiểm tra DB.
Thấy **18 tests passed**, **DB checks passed** và **7/7 PASS** là thành công.
Backend unit test có kết quả tham chiếu **22 suites / 99 tests passed**.

Không dùng Supabase trong `.env`, không gửi email hay push ra ngoài. Test
data/log được giữ trong `.tmp/live-api/`, dịch vụ kiểm thử tắt khi kết thúc.
Xem báo cáo lượt mới nhất:

```powershell
$latestRun = Get-ChildItem .tmp\live-api -Directory |
  Sort-Object Name -Descending | Select-Object -First 1
Get-Content (Join-Path $latestRun.FullName 'result.json')
Get-Content (Join-Path $latestRun.FullName 'flutter-live.log') -Tail 30
```

Nếu thất bại, không commit với mô tả rằng test đã đạt. Xem file log tương ứng
ở chính thư mục lượt chạy đó; `result.json` chỉ được tạo khi toàn bộ luồng đạt.

## 4. Xem UI thủ công

`frontend/lib/main.dart` hiện khởi động **AdminApp**. Chạy `flutter run` chưa
hiển thị tab Catalog/Tủ lạnh/Mua sắm/Công thức/Kế hoạch/Thông báo. Phần AppShell,
Auth và Groups chung cần được tích hợp theo hướng dẫn provider/route trong
`frontend/lib/features/<feature>/README.md`; chủ phần tích hợp là Hoàng theo
hai tài liệu phân công.

Sau khi AppShell được tích hợp, chạy Backend dev có đầy đủ cấu hình rồi dùng:

```powershell
Set-Location -LiteralPath "$repo\frontend"
flutter run -d web-server --web-port 5173 --dart-define=API_BASE_URL=http://localhost:3000/it4788/
```

Backend phải cho phép origin `http://localhost:5173`. Dùng tài khoản đã xác
minh email, đang hoạt động và có nhóm; Member/Leader cần được thử riêng.
Runner ở bước 3 tự tắt Backend/DB sau test nên không phải server cho UI này.

Checklist khi đã có AppShell:

- Catalog: tìm kiếm/lọc/chọn thực phẩm và đơn vị trên form.
- Tủ lạnh: thêm lô `1.125`, sửa/xóa ghi chú, tiêu thụ `0.125`, xem lịch sử;
  thử vượt tồn và quyền xóa của Member/Leader.
- Mua sắm: tạo danh sách, thêm hàng, giao người mua bằng Leader; đánh dấu mua,
  đổi về chưa mua, hoàn thành và thử sửa danh sách đã kết thúc.
- Công thức: thêm nguyên liệu từ Catalog, sửa ghi chú giữ nguyên nguyên liệu;
  Member không sửa công thức COMMON.
- Kế hoạch: tạo từ công thức và món trực tiếp; hoàn thành trừ tồn đúng một lần;
  thiếu nguyên liệu không trừ dở dang.
- Gợi ý: xem theo khẩu phần/khoảng ngày, tồn và danh sách không tự thay đổi.
- Thông báo: đúng người nhận, lọc/phân trang; SENT/FAILED là trạng thái gửi.


# Commit và push

Chạy tại thư mục `smart-grocery` trên nhánh `feature/fe-grocery-meal-flows`.
Các lệnh dưới đây dùng file đang có trong working tree. Xem `git diff --cached`
trước mỗi commit và chỉ chạy nhóm tiếp theo khi commit trước đã thành công.

```powershell
git status --short --branch
git diff --cached --name-only
```

Nếu index đang trống, stage lần lượt như sau. Mỗi khối tạo một commit.

```powershell
git add -- frontend/pubspec.yaml frontend/pubspec.lock frontend/tool/test_chrome.ps1
git diff --cached --stat
git commit -m "chore(frontend): fix Chrome test runner on Windows"
```

```powershell
git add -- frontend/lib/features/catalog frontend/test/features/catalog
git diff --cached --stat
git commit -m "feat(catalog): add catalog pages and pickers"
```

```powershell
git add -- frontend/lib/features/fridge frontend/test/features/fridge
git diff --cached --stat
git commit -m "feat(fridge): add inventory management and history"
```

```powershell
git add -- frontend/lib/features/recipes frontend/test/features/recipes
git diff --cached --stat
git commit -m "feat(recipes): add recipe management and picker"
```

Mua sắm, Kế hoạch và hai trang Gợi ý có import qua lại. Nhóm chúng trong
một commit để từng commit vẫn build được.

```powershell
git add -- frontend/lib/features/shopping frontend/lib/features/meal_plans frontend/test/features/shopping frontend/test/features/meal_plans
git diff --cached --stat
git commit -m "feat(meal-flows): add shopping, meal plans and suggestions"
```

```powershell
git add -- frontend/lib/features/notifications frontend/test/features/notifications
git diff --cached --stat
git commit -m "feat(notifications): add notification history"
```

```powershell
git add -- backend/nest-cli.json backend/package.json backend/package-lock.json
git diff --cached --stat
git commit -m "fix(backend): repair build assets and test setup"
```

```powershell
git add -- backend/src/shopping/shopping.service.ts backend/src/shopping/shopping.service.spec.ts
git diff --cached --stat
git commit -m "fix(shopping): prevent false update conflicts"
```

```powershell
git add -- backend/tool/run-live-modules.cjs backend/docs/live-api-verification.md frontend/tool/live_api frontend/README.md docs/self-test-and-feature-commits.md
git diff --cached --stat
git commit -m "test(integration): add live API and database verification"
```

Kiểm tra các commit và trạng thái, sau đó đẩy nhánh lên GitLab.

```powershell
git status --short --branch
git log --oneline -10
git push -u origin feature/fe-grocery-meal-flows
```

Nếu push bị từ chối vì nhánh remote đã có thay đổi, chạy `git fetch origin`
và xem `git log --oneline --left-right HEAD...origin/feature/fe-grocery-meal-flows`.
Không dùng `--force` khi chưa kiểm tra lịch sử. Sau khi push, mở GitLab để
tạo Merge Request từ `feature/fe-grocery-meal-flows` vào `main`.
