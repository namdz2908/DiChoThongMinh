# Tủ lạnh — Frontend của Tính

Module theo `frontend-guidelines.md` và `frontend-implementation-plan.md`.
Luồng Widget → Cubit → FridgeRepository → ApiClient/Dio chung → Backend.
Không tạo Dio/TokenStorage riêng và không dùng dữ liệu giả khi API lỗi.

## Phạm vi đã triển khai

- `FridgePage`: danh sách có phân trang, debounce tìm kiếm, lọc danh mục qua
  Catalog picker, trạng thái hạn dùng, vị trí, ngưỡng 0–60 ngày, lô đã hết và
  thứ tự hạn dùng/ngày thêm.
- `FridgeItemFormPage`: thêm một lô, sửa đơn vị/số lượng/hạn dùng/vị trí/ghi
  chú. Chọn đơn vị mặc định theo thực phẩm, chọn trong danh mục hoặc nhập đơn
  vị riêng cho lô. Đổi đơn vị không quy đổi quantity.
- `FridgeBulkPage`: tạo phiếu 1–100 lô, chỉ gọi API bulk sau khi người dùng gửi
  toàn bộ phiếu; giữ các lô đã nhập khi lỗi.
- `FridgeDetailPage`: tải chi tiết từ server, sửa, consume, discard một phần
  hoặc cả lô, xác nhận xóa, 20 sự kiện gần nhất và mở lịch sử phân trang của lô.
- `FridgeOverviewPage`: tồn theo (food, unit selection), cảnh báo gồm cả lô đã hết hạn và
  sắp hết hạn; tiêu thụ theo món qua `consume-by-food` (FEFO do Backend xử lý).
- `FridgeHistoryPage`: lọc khoảng ngày, thực phẩm, loại sự kiện, phân trang;
  thống kê **số sự kiện toàn nhóm trong khoảng ngày** qua API stats riêng.
  Thống kê chỉ nhận from/to, không giả vờ áp dụng food/event/lot filter.

## Tích hợp vào app shell — Hoàng

Phần UI không thay đổi `main.dart`, `app/`, `core/` hoặc Auth. Dev dependency
`test` và script `tool/test_chrome.ps1` phục vụ kiểm tra Chrome trên Windows.
Đăng ký Repository cạnh Catalog, dùng đúng biến `api` của app hiện có:

```dart
import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/fridge/fridge.dart';

// Bổ sung vào MultiRepositoryProvider của ứng dụng:
RepositoryProvider<CatalogRepository>(create: (_) => ApiCatalogRepository(api)),
RepositoryProvider<FridgeRepository>(create: (_) => ApiFridgeRepository(api)),
```

Đưa `FridgePage` vào tab Tủ lạnh của app người dùng, dưới hai provider trên.
Tham số `membership` lấy từ trạng thái nhóm dùng chung (không tự đọc JWT hay
gọi API Groups trong feature):

```dart
FridgePage(
  membership: FridgeMembership(
    groupId: currentGroupId,
    userId: currentUserId,
    isLeader: currentUserRole == 'LEADER',
  ),
)
```

Chỉ tạo `FridgeMembership` khi trạng thái nhóm đã tải thành công. Nếu user chưa
có nhóm, truyền `membership: null`; có thể truyền `onOpenGroups` từ app shell.
Trạng thái này hiện hướng dẫn tạo/tham gia nhóm, không gọi API tủ lạnh.

Khi nhóm/user/role đổi, page thay Cubit để loại kết quả cũ. App shell phải hủy
các route form/detail đang mở khi session hoặc membership đổi; không giữ route
với snapshot nhóm cũ. Logout/refresh token thất bại và điều hướng login thuộc
owner session chung. Route Admin vẫn độc lập với luồng người dùng.

## Quyền và contract

- Tất cả API Fridge/Inventory suy ra group từ JWT; không gửi groupId trong
  body/query. **Chỉ Catalog picker nhận groupId** để đọc catalog của gia đình.
- Thành viên được thêm/sửa/consume/discard. Xóa lô chỉ hiện cho người tạo hoặc
  Leader; vẫn xử lý 403 từ Backend khi quyền thay đổi.
- Qty giữ `String`, so sánh chính xác bằng BigInt thousandths (kể cả Web), tối
  đa 9 chữ số nguyên/3 chữ số thập phân. Create/consume/discard > 0, update ≥ 0.
- Hạn dùng là date-only `YYYY-MM-DD`. Prisma trả ISO UTC midnight được đọc
  thành phần ngày, không chuyển timezone. Timestamp lịch sử dùng DateTime.
- PATCH chỉ gửi field thay đổi. `FridgeChange.set(null)` xóa hạn/vị trí/ghi
  chú; `FridgeChange.unchanged()` bỏ field. Food/unit của lô không đổi qua PATCH.
- Pagination Fridge dùng `pageSize`, normalize về `PageResult<T>` của Catalog;
  không nhầm với query `limit` và parser của Catalog/Admin.
- Stats Backend hiện cộng quantity theo food/event mà không phân tách unit.
  FE chỉ hiển thị eventCount, không cộng các lượng khác đơn vị hoặc gắn nhầm
  đơn vị mặc định. Tổng quan tủ lạnh dùng summary theo (food, unit) đúng API.
- Lịch sử của lô đã xóa có thể không còn unit/actor; UI ghi rõ unit không còn,
  không tự lấy defaultUnit để gán cho quantityDelta.
- Trước discard và delete có xác nhận. Khóa submit trong lúc gửi; lỗi giữ
  form. 409 không tự retry, hướng dẫn đóng form/hộp thoại và tải lại tồn kho.
- Mutation thành công được xác nhận bằng response server; detail/list/overview
  được tải lại khi trở về. Request cũ hoặc completion sau dispose không ghi đè.

Source contract: `backend/src/fridge/`,
`backend/src/common/dto/pagination.dto.ts` và `backend/prisma/schema.prisma`.
Các endpoint đã sử dụng:

```text
GET/POST /fridge-items
GET/PATCH/DELETE /fridge-items/:id
POST /fridge-items/bulk
POST /fridge-items/:id/consume
POST /fridge-items/:id/discard
POST /fridge-items/consume-by-food
GET /fridge-items/summary
GET /fridge-items/expiring
GET /inventory-events
GET /inventory-events/stats
```

## Kiểm tra và giới hạn

Từ `frontend/`:

```powershell
dart format --output=none --set-exit-if-changed lib/features/fridge test/features/fridge
flutter analyze
flutter test
.\tool\test_chrome.ps1
flutter build web --release
```

Test dùng fixture và HTTP adapter chỉ trong `test/features/fridge/`: parse
decimal/date/enum, omit vs null của PATCH, query/route/auth/error, race/dispose,
submit lặp, Catalog picker, bulk, consume/discard, quyền và màn hình nhỏ/tablet.
Đây không thay thế nghiệm thu Backend/PostgreSQL thật với Leader/Member/creator.

App entrypoint hiện vẫn là Admin. Các màn hình Tủ lạnh được biên dịch và kiểm
tra qua widget tests, chờ owner app shell đăng ký như trên. Trên Windows, nếu
SDK lỗi Unicode ở analyzer/font subsetting với đường dẫn tiếng Việt, chạy
qua directory junction không dấu tới cùng checkout như khi kiểm tra Catalog.

Trình chạy Chrome của Flutter 3.47.6 trên Windows đổi URL sang dấu `\`, khiến
CanvasKit trả 404 và selector tên test không khớp. `tool/test_chrome.ps1` tạo
bản sao runner đã sửa trong `.dart_tool`, bảo toàn URL và dùng junction không
dấu; xem [hướng dẫn kiểm tra](../../../README.md). Package `test` được khai báo
trong dev dependency để runner nạp đủ tài nguyên trình duyệt.

Khi thoát form sửa (kể cả sau lỗi 409), chi tiết tự tải lại để tránh tiếp tục
thao tác trên tồn kho cũ. Có test hồi quy cho trường hợp thành viên khác cập
nhật tồn kho trong lúc form đang mở.

Hộp thoại tiêu thụ/bỏ cho tiêu đề và nội dung cuộn cùng nhau để giữ nút đóng/
xác nhận bấm được khi bàn phím mở trên màn hình nhỏ, kể cả Flutter Web.

Kết quả ngày 19/12/2026: **61/61 test thông thường và 61/61 test Chrome đạt**
(38 Tủ lạnh, 20 Catalog, 3 Admin); analyzer/formatter đạt, build Web release
đạt. Lượt Chrome chạy bằng đúng `tool/test_chrome.ps1 -TestPaths test` với
dependency được giải qua pub, không chỉnh thủ công package config.

Chưa nghiệm thu với API/DB thật hoặc thiết bị mobile.
