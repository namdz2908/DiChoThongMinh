# Thông báo

Triển khai mục 7 trong `frontend-implementation-plan.md` theo quy ước của
`frontend-guidelines.md`. Contract đối chiếu `notifications.controller.ts`,
`notifications.service.ts` và `dto/notification.dto.ts` trong Backend.
Thay đổi giới hạn trong feature/test; không sửa main, app shell, core, Backend
hoặc dependency manifests.

## Chức năng và phạm vi

- `NotificationsPage`: lịch sử gửi thông báo của tài khoản đăng nhập, lọc theo
  trạng thái gửi và mã loại, phân trang, loading/empty/error/retry, kéo tải lại.
- `PENDING` = Chờ gửi, `SENT` = Đã gửi, `FAILED` = Gửi thất bại. Đây là trạng
  thái **gửi**, không phải đọc/chưa đọc; không có badge đếm chưa đọc giả lập.
- Các loại thường gặp có nhãn Nhắc hạn thực phẩm và Phân công mua sắm. Có ô
  nhập mã loại để hỗ trợ loại mới; notificationType là chuỗi, không phải enum.
  Giữ nguyên hoa/thường theo DTO, chỉ trim; ô trống nghĩa là bỏ lọc loại.
  Dữ liệu TEST_PUSH đã nhận có thể xem như lịch sử, không có thao tác gửi thử.
- Bấm một thông báo để xem toàn bộ nội dung đã tải trong hộp thoại cuộn được.
  Không gọi detail API không tồn tại, không gửi read receipt hay sửa trạng thái.
  Nội dung hiển thị dạng văn bản/SelectableText, không chạy HTML, mở URL hay
  tải ảnh từ body. Title/body trống có placeholder UI nhưng model giữ payload.
- Timestamp được kiểm tra ISO có timezone và lịch hợp lệ, chuyển theo múi giờ
  thiết bị để hiển thị giờ/ngày. Không cắt chuỗi thành date-only hoặc suy luận
  sentAt khi API trả null, kể cả nếu status là SENT.
- Không có POST `/notifications/test`, trigger jobs, mark-as-read, delete,
  đăng ký FCM hoặc endpoint Devices trong repository/UI production.
  FCM là phần sau MVP khi nhóm cung cấp Firebase config/platform.

## Tích hợp cho Hoàng / chủ app shell

Import `features/notifications/notifications.dart`. Đăng ký repository phía
trên Navigator bằng **ApiClient dùng chung**:

```dart
RepositoryProvider<NotificationsRepository>(
  create: (_) => ApiNotificationsRepository(apiClient),
  child: app,
)

// Mục Thêm → Thông báo, truyền identity từ state Auth dùng chung.
NotificationsPage(
  userId: currentUser?.id,
  onOpenLogin: openLogin,
)
```

`userId` chỉ là khóa reset giao diện/cache theo tài khoản, **không gửi để chỉ
định người nhận**. Backend lấy userId từ JWT. Khi userId null/rỗng, trang hiển
thị yêu cầu đăng nhập và không gọi repository. Notifications chỉ yêu cầu JWT,
không yêu cầu người dùng có nhóm, không gọi Groups/Admin API và không lọc theo
groupId hiện tại; lịch sử từ nhóm cũ và record groupId null vẫn được giữ.

Khi đổi userId, subtree/Cubit/draft được tạo lại và response tài khoản cũ bị bỏ.
Như các module trước, app shell phải gỡ cả các route/hộp thoại còn mở khi
logout/đổi tài khoản để nội dung phiên cũ không còn ở trên Navigator.
`initialQuery` tùy chọn để đặt bộ lọc/trang ban đầu; mặc định page 1, pageSize 20.

## Hợp đồng và tái sử dụng

- Widget → NotificationsCubit → NotificationsRepository → shared ApiClient/Dio.
  Dùng lại `PageResult<T>` và JSON object boundary từ Catalog, cùng mẫu Cubit
  immutable và xử lý race của các feature đã làm; không tạo Dio/auth riêng.
- Chỉ GET `/notifications` với `page`, `pageSize`, `status?`, `notificationType?`.
  Không gửi userId/groupId/role, không tự suy luận quyền từ token ở feature.
- Response `{data,meta:{page,pageSize,total}}`, parse về
  `PageResult<NotificationRecord>`. Không dùng meta.limit/totalPages của Catalog.
  Repository kiểm tra page/pageSize phản hồi khớp request.
- Item gồm id, groupId nullable, notificationType, title, body, status,
  sentAt nullable, createdAt. API list không cung cấp providerMessageId,
  errorMessage, entity target hoặc payload deep link; không đoán lý do gửi lỗi
  hoặc tự chuyển trang mua sắm/tủ lạnh từ nội dung/groupId.
- Status không nhận diện, trường sai kiểu, timestamp thiếu timezone/lịch sai,
  hoặc meta sai gây lỗi định dạng, không thay bằng record mặc định hoặc list
  rỗng. Loại mới dạng chuỗi vẫn hiển thị rõ mã loại thay vì đổi sang loại cũ.
- Bộ lọc thay đổi chỉ là draft đến khi bấm Lọc thông báo; áp dụng/bỏ lọc về
  trang 1. Tải lại/pull refresh dùng query đã áp dụng, không gửi draft chưa lọc.
  Query so sánh theo giá trị đã trim để cùng bộ lọc có thể giữ dữ liệu khi refresh.
- Cùng query refresh lỗi/đang tải giữ snapshot cũ và gắn nhãn chưa cập nhật;
  đổi filter/page xóa dữ liệu trước. Request id và isClosed ngăn response cũ
  ghi đè state hoặc cập nhật sau dispose. Không tự polling/retry vòng lặp.
- Repository đổi DioException sang ApiException chung. Cubit phân nhóm
  validation, 401, 403, 404, 409, server, network, JSON sai và unknown bằng thông
  báo tiếng Việt; không hiện raw message/token/UUID trong lỗi. 401 refresh một
  lần theo client chung; 403 không tự retry. Nút thử lại chỉ đọc danh sách.
- Thứ tự giữ nguyên Backend (createdAt/id giảm dần), không giả định dữ liệu
  realtime hoặc có cursor snapshot. Có thể tải lại thủ công để nhận dữ liệu mới.

## Kiểm thử và giới hạn

38 test mới tại `test/features/notifications/`: parser/query/date/timezone,
nullable/unknown types, trạng thái gửi, pagination, shared JWT, GET-only route,
HTTP/network lỗi, race/dispose, reset tài khoản, draft/applied filters, mở nội
dung không phát sinh request và layout 320×568 / 1024×768 có bàn phím.

```powershell
dart analyze
flutter test --no-pub
.\tool\test_chrome.ps1 -TestPaths test
flutter build web --release --no-pub
```

Repository giả và HTTP adapter chỉ có trong test; không có mock fallback trong
production. Chưa nghiệm thu với tài khoản/API/DB thật hoặc thiết bị mobile.
Entry hiện tại vẫn là Admin; chủ app shell cần nối mục Thêm và provider trên.

Kết quả xác minh: formatter 11 file không còn thay đổi, `dart analyze` sạch,
**296/296 test Flutter và 296/296 test Chrome đạt**, gồm 38 test Thông báo mới.
Build web release của entry hiện tại thành công; module Thông báo đã được
biên dịch/chạy trên Web qua Chrome widget tests.
