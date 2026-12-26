# Catalog — phần Frontend của Tính

Catalog chỉ đọc dành cho app người dùng, dựa trên `GET /categories`,
`GET /foods`, `GET /units`. Không có CRUD dữ liệu global hoặc dữ liệu giả
fallback. Dữ liệu test chỉ nằm trong `frontend/test/features/catalog/`.

## Thành phần

- `CatalogCategory`, `CatalogFood`, `CatalogUnit`, `UnitMeasure`: immutable,
  parse JSON tại Repository boundary; Food giữ đơn vị mặc định dạng catalog
  hoặc custom riêng của Food.
- `CatalogRepository` là contract; `ApiCatalogRepository` nhận **ApiClient đang
  dùng chung trong app**, giữ nguyên interceptor refresh token/secure storage.
- `PageResult<T>` chuẩn hóa `data/meta.limit` thành `items/pageSize`, giữ page
  và total. Hiện nằm trong feature vì core chưa công bố model phân trang chung.
  Không import model Admin sang nghiệp vụ; owner core có thể thống nhất sau.
- `CatalogCubit<T>` xử lý loading/success/empty/failure, giữ dữ liệu khi refresh,
  retry và loại kết quả request cũ. Không gọi Dio trong Cubit/Widget.
- `CatalogPage`: ba tab, tìm kiếm có debounce, phân trang, lọc thực phẩm theo
  danh mục, kéo để tải lại. Thực phẩm được query `isActive=true`.
- Danh sách thực phẩm và bộ chọn tải ảnh đại diện từ API ảnh có signed URL;
  ảnh thiếu hoặc không tải được hiển thị biểu tượng thay thế.
- `showCatalogFoodPicker`, `showCatalogCategoryPicker`, `showCatalogUnitPicker`:
  modal có tìm kiếm/phân trang; trả model tương ứng hoặc null khi đóng.
- `UnitInputField`: cho phép nhập tên đơn vị trực tiếp hoặc chọn đơn vị trong
  danh mục. Đơn vị tự nhập được lưu trên bản ghi sở hữu, không tạo Unit dùng
  chung. Không tự quy đổi số lượng khi đổi đơn vị.

## Ghép vào app shell — Hoàng

Không thay đổi `main.dart`, `app/`, `core/`, Auth hoặc dependency manifests
trong phần bàn giao Catalog. App hiện chỉ khởi động Admin; owner app shell cần
ghép Catalog vào luồng người dùng sau khi tách kiểm tra quyền `/admin`.

Import public API:

```dart
import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
```

Đăng ký thêm vào MultiRepositoryProvider hiện có, dùng chính biến `api` đã
được tạo một lần trong `main.dart`:

```dart
RepositoryProvider<CatalogRepository>(
  create: (_) => ApiCatalogRepository(api),
),
```

Hiển thị `CatalogPage(groupId: currentGroupId)` dưới provider. `currentGroupId`
lấy từ trạng thái membership dùng chung, không đọc JWT hoặc gọi API nhóm riêng
trong Catalog. Khi đổi nhóm, cập nhật tham số page hoặc đóng/mở lại picker để
không giữ dữ liệu nhóm cũ.

Tại form của Fridge/Shopping/Recipes, có thể gọi:

```dart
final food = await showCatalogFoodPicker(context, groupId: currentGroupId);
if (!context.mounted || food == null) return;
// Food.defaultUnit có thể là UnitMeasure catalog hoặc nhập riêng.
```

Mọi picker cần cùng RepositoryProvider ở phía trên widget gọi. Tên, ID và đơn
vị trả về là dữ liệu API thật. Việc chọn đơn vị không thực hiện quy đổi quantity.

## Contract cần ghi rõ

Source cuối cùng: `backend/src/catalog/dto/catalog.dto.ts`,
`backend/src/catalog/catalog-access.service.ts` và service Category/Food/Unit.

Khác câu tổng quát trong frontend-guidelines: **Catalog có nhận `groupId`**.
Không gửi thì chỉ đọc global Category/Food; gửi groupId của membership thì đọc
global + catalog nhóm đó. Backend xác thực membership. Unit luôn global, không
gửi groupId/categoryId. Repository không tự đoán nhóm hoặc lấy nhóm từ token.
Không sửa backend contract để bỏ tham số này.

List dùng `page`, `limit` (1–100), `search` (tối đa 120), `sortBy=name`,
`sortOrder=asc`; Food thêm `categoryId` tùy chọn và `isActive=true`.
Response: `{data: [...], meta: {page, limit, total, totalPages}}`.
Sai shape là lỗi rõ ràng, không thay bằng list rỗng. `403` không retry tự động;
`401` do client chung xử lý refresh tối đa một lần. Điều hướng đăng nhập lại
thuộc owner session/app shell.

## Kiểm tra

Chạy từ `frontend/`:

```powershell
dart format --output=none --set-exit-if-changed lib/features/catalog test/features/catalog
flutter analyze
flutter test
flutter build web --release
```

Test gồm model/pagination, query và auth header của API client dùng chung,
API failure, request race/dispose, scope nhóm, tìm kiếm/lọc và picker/retry.
HTTP trong test dùng adapter giả lập; chưa thay thế nghiệm thu Backend/DB thật.

Kết quả ngày 18/12/2026: formatter đạt, analyzer không có vấn đề, toàn bộ 23
test Frontend đạt (20 test Catalog và 3 test Admin), build Web release đạt.
Đã kiểm tra bộ chọn ở kích thước 320×568 và 1024×768 khi bàn phím mở/API lỗi.
SDK Flutter trên máy gặp lỗi Unicode ở analyzer/font-subsetting với đường dẫn
workspace tiếng Việt; chạy qua directory junction có đường dẫn không dấu tới
cùng checkout đã giải quyết lỗi công cụ này.

Build release vẫn dùng entrypoint Admin hiện có. Catalog được biên dịch/kiểm
tra qua widget tests; bước còn lại để chạy trong app người dùng là owner app
shell đăng ký Repository/route như trên và nghiệm thu với API thật.
