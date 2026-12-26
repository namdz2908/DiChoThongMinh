# Quy ước phát triển Frontend

Tài liệu này thống nhất cách tổ chức và tích hợp Frontend Flutter cho dự án
“Đi chợ tiện lợi”. Đây là quy ước đề xuất để các thành viên triển khai độc lập
nhưng vẫn ghép nối được. API bên dưới được đối chiếu với Backend hiện có; các
endpoint ghi rõ “chưa hoàn thiện” không được coi là sẵn sàng cho tích hợp thật.

## 1. Nguyên tắc chung

- Flutter UI không gọi HTTP trực tiếp. Luồng dữ liệu:

  ```text
  Widget/Screen → BLoC → Repository → Dio/API client → Backend
  ```

- Mỗi feature sở hữu UI, BLoC, repository contract và data implementation của
  chính feature đó. Không truy cập database hay gọi API từ Widget.
- Dùng một cấu hình Dio chung; các feature không tự tạo Dio riêng.
- Dữ liệu từ API phải được parse/kiểm tra qua model DTO. Không truyền
  `Map<String, dynamic>` xuyên suốt toàn bộ UI.
- Không commit token, mật khẩu, URL môi trường riêng tư hoặc dữ liệu cá nhân.
- API hiện trả JSON trực tiếp; không giả định luôn có wrapper dạng
  `{ "data": ... }`.

## 2. Cấu trúc thư mục Flutter

Đề xuất tổ chức theo feature, tách phần dùng chung:

```text
lib/
  app/
    app.dart
    router.dart
    dependency_injection.dart
  core/
    network/
      dio_client.dart
      auth_interceptor.dart
      api_exception.dart
    storage/
      token_storage.dart
    error/
      error_message_mapper.dart
    theme/
    widgets/
  features/
    auth/
      data/
        datasources/auth_remote_data_source.dart
        models/
        repositories/auth_repository_impl.dart
      domain/
        entities/
        repositories/auth_repository.dart
      presentation/
        bloc/
        pages/
        widgets/
    groups/
      data/
      domain/
      presentation/
    users/
      data/
      domain/
      presentation/
    shopping/
    fridge/
    meals/
```

Giữ một feature gọn nếu chưa cần đủ ba tầng `data/domain/presentation`; không
tạo abstraction chỉ để nhân bản cấu trúc. Nhưng khi feature có API và nhiều
luồng nghiệp vụ, cần tách UI khỏi truy cập dữ liệu.

## 3. Quy ước BLoC và Repository

### BLoC

- Mỗi màn hình/luồng nghiệp vụ có BLoC hoặc Cubit phù hợp; tránh một BLoC toàn
  ứng dụng chứa logic của nhiều feature.
- Event mô tả ý định người dùng, ví dụ `LoginSubmitted`,
  `MembersRequested`, `MemberAdded`.
- State biểu diễn trạng thái UI, ví dụ `initial`, `loading`, `loaded`,
  `empty`, `failure`; giữ dữ liệu đã tải khi refresh nếu UX cần.
- BLoC điều phối nghiệp vụ và gọi Repository; không chứa widget, Dio request,
  SQL hay xử lý token trực tiếp.
- Với thao tác async, cần ngăn kết quả cũ ghi đè dữ liệu mới khi người dùng
  chuyển màn hình hoặc gửi nhiều yêu cầu liên tiếp.

### Repository

- Khai báo contract gần domain, ví dụ `AuthRepository` hoặc
  `GroupsRepository`; implementation ở `data/repositories`.
- Repository chịu trách nhiệm gọi data source, chuyển DTO thành entity nếu có,
  và trả lỗi đã chuẩn hóa. Không phụ thuộc vào Widget.
- Remote data source dùng Dio và chịu trách nhiệm serialize request/parse
  response. Không đưa `DioException` thô lên UI.
- Mỗi hành động trả kết quả rõ ràng hoặc lỗi có kiểu; tránh trả `null`, danh
  sách rỗng hay dữ liệu giả để che lỗi.
- Đăng ký Repository và BLoC qua dependency injection dùng chung; không tự
  khởi tạo các dependency trong từng màn hình.

## 4. Dio, phiên đăng nhập và lưu trữ

- Cấu hình `baseUrl` theo môi trường, ghép với prefix backend `it4788`.
  Ví dụ local: `http://<host>:3000/it4788/`. Android emulator thường cần địa
  chỉ host dành riêng của emulator thay vì `localhost`.
- Dùng `Content-Type: application/json` cho request JSON.
- Interceptor gắn `Authorization: Bearer <accessToken>` cho endpoint yêu cầu
  đăng nhập; không gắn token vào API công khai.
- Lưu access token và refresh token trong secure storage của hệ điều hành
  (ví dụ `flutter_secure_storage`); không lưu mật khẩu hoặc token trong
  SharedPreferences.
- Khi API protected trả `401`, chỉ thực hiện một refresh tại một thời điểm:
  gửi refresh token tới `POST /user/refresh-token`, lưu cặp token mới và retry
  request ban đầu tối đa một lần. Không để interceptor tự refresh request
  refresh-token; nếu refresh thất bại thì xóa token và đưa người dùng về đăng
  nhập.
- Backend hiện trả access token hết hạn theo cấu hình, và khi đổi mật khẩu sẽ
  thu hồi refresh token. Không giả định access token hiện tại bị vô hiệu ngay
  sau đổi mật khẩu.
- Khi logout, gọi API logout nếu có refresh token, sau đó xóa token local dù
  request logout gặp lỗi mạng; báo lỗi nếu người dùng cần biết server chưa xác
  nhận logout.
- Không log header Authorization, token, mật khẩu hoặc payload nhạy cảm trong
  interceptor.

## 5. Quy ước xử lý lỗi và trạng thái UI

Backend NestJS dùng HTTP status và thông thường có response lỗi dạng:

```json
{
  "statusCode": 400,
  "message": ["email không đúng định dạng"],
  "error": "Bad Request"
}
```

`message` có thể là chuỗi hoặc danh sách chuỗi. Client cần xử lý cả hai dạng,
đồng thời chịu được response không phải JSON.

| Tình huống | Cách xử lý ở UI |
|---|---|
| Đang tải | Hiện progress/skeleton; khóa thao tác gửi lặp nếu phù hợp |
| Thành công | Cập nhật state từ dữ liệu server; hiển thị thông báo ngắn khi cần |
| Danh sách rỗng | Hiện empty state và hành động phù hợp |
| `400` | Hiển thị lỗi validation hoặc thông báo nghiệp vụ từ `message` |
| `401` | Thử refresh access token một lần; nếu không thành công thì đăng nhập lại |
| `403` | Báo tài khoản/role không có quyền; không tự retry |
| `404` | Báo dữ liệu không tồn tại hoặc đã bị xóa |
| `409` | Báo xung đột, ví dụ username đã dùng hoặc người dùng đã ở nhóm khác |
| `5xx` | Thông báo lỗi máy chủ, cho phép thử lại khi hợp lý |
| Không có response | Báo lỗi kết nối/timeout; giữ nguyên dữ liệu người dùng nhập |

Chuẩn hóa lỗi ở tầng network thành loại lỗi nội bộ (validation, unauthorized,
forbidden, not found, conflict, server, network/timeout, unknown). Không hiển
thị stack trace, câu lỗi kỹ thuật hoặc thông tin nhạy cảm cho người dùng. Không
bắt lỗi chung rồi biến thành thành công hoặc danh sách rỗng.

## 6. API contract hiện có

Các URL dưới đây đã bao gồm global prefix `/it4788`. JSON request dùng tên
field chính xác như bảng. Tất cả route nhóm và hồ sơ bên dưới yêu cầu
`Authorization: Bearer <accessToken>`.

### Auth

| Method | Path | Auth | Request body | Ghi chú |
|---|---|---|---|---|
| `POST` | `/user` | Không | `{ "email": "...", "password": "...", "name": "..." }` | Đăng ký; backend chuẩn hóa email, tài khoản chờ xác minh |
| `POST` | `/user/login` | Không | `{ "email": "...", "password": "..." }` | Trả `accessToken`, `refreshToken`, `tokenType`, `user` |
| `POST` | `/user/refresh-token` | Không | `{ "refreshToken": "..." }` | Xoay vòng refresh token; lưu token mới |
| `POST` | `/user/logout` | Không | `{ "refreshToken": "..." }` | Thu hồi refresh token |
| `POST` | `/user/verify-email` | Không | `{ "email": "...", "code": "123456" }` | Mã xác minh gồm 6 chữ số |
| `POST` | `/user/send-verification-code` | Không | `{ "email": "..." }` | **Chưa hoàn thiện trong backend hiện tại**; cần xác nhận trước khi tích hợp |

Ví dụ response login:

```json
{
  "accessToken": "<access-token>",
  "refreshToken": "<refresh-token>",
  "tokenType": "Bearer",
  "user": {
    "id": "<uuid>",
    "email": "user@example.com",
    "fullName": "Tên người dùng"
  }
}
```

### Hồ sơ người dùng

| Method | Path | Request body | Ghi chú |
|---|---|---|---|
| `GET` | `/user` | Không | Trả hồ sơ hiện tại |
| `PUT` | `/user` | `{ "username": "..." }` | Hiện chỉ cập nhật username; upload avatar chưa triển khai |
| `POST` | `/user/change-password` | `{ "oldPassword": "...", "newPassword": "..." }` | Mật khẩu mới 8–72 ký tự |
| `DELETE` | `/user` | Không | Vô hiệu hóa mềm tài khoản, không xóa dữ liệu vật lý |

Hồ sơ hiện trả các trường như `id`, `email`, `username`, `fullName`, `gender`,
`preferredLanguage`, `timezone`, `avatarStoragePath`, `emailVerifiedAt`,
`createdAt`, `updatedAt`. Không giả định mọi giá trị tùy chọn đều khác `null`.

### Nhóm gia đình

| Method | Path | Request body | Ghi chú |
|---|---|---|---|
| `POST` | `/user/group` | `{ "name": "Gia đình" }` | Tạo nhóm; người tạo là `LEADER`; một tài khoản có thể thuộc nhiều nhóm |
| `GET` | `/user/group/groups` | Không | Trả danh sách nhóm mà tài khoản đang tham gia |
| `GET` | `/user/group` | Header/query `x-group-id` hoặc `groupId` tùy endpoint | Trả thông tin một nhóm được chọn |
| `POST` | `/user/group/add` | `{ "username": "..." }` | Chỉ trưởng nhóm; tài khoản mục tiêu phải chưa thuộc nhóm |
| `DELETE` | `/user/group` | `{ "username": "..." }` | Chỉ trưởng nhóm; không tự xóa trưởng nhóm hiện tại |
| `PATCH` | `/user/group/role` | `{ "username": "...", "role": "LEADER" }` | Chỉ trưởng nhóm; `role` là `LEADER` hoặc `MEMBER` |

Vai trò trong response là enum chữ hoa `LEADER` hoặc `MEMBER`. Thành viên có
các trường user công khai như `id`, `username`, `fullName`,
`avatarStoragePath`, cùng `role` và `joinedAt` tùy endpoint. Không gửi
`userId` hay `groupId` để chỉ định nhóm mục tiêu: backend xác định nhóm qua
người dùng trong access token.

## 7. API contract cho các feature

Backend hiện đã có API cho Catalog, Fridge, Shopping, Recipes, Meal Plans,
Notifications và Devices. Danh sách route, request fields, quyền và phạm vi
được chốt để triển khai được ghi trong
[frontend-implementation-plan.md](./frontend-implementation-plan.md). DTO và
controller backend được liên kết tại từng feature trong tài liệu đó; khi có
khác biệt, source DTO/controller của backend là contract cuối cùng.

Không dùng fake repository để giả vờ API đã tích hợp. Fixture chỉ được bật trong
test hoặc cấu hình development riêng, không dùng làm dữ liệu fallback khi
request production lỗi.

## 8. Quy trình làm việc và hoàn tất feature

1. Làm theo phân công và contract đã chốt trong
   [frontend-implementation-plan.md](./frontend-implementation-plan.md); không
   tự sửa shared contract trong lúc code nếu chưa báo người còn lại.
2. Có thể làm UI song song bằng fixture chỉ trong test/dev; giữ nguyên
   Repository contract khi chuyển sang API thật.
3. Kiểm tra validation, quyền, mạng chập chờn, đăng nhập hết hạn và thao tác
   gửi lặp.
4. Trước khi bàn giao: chạy formatter/analyzer/test phù hợp; kiểm tra không có
   token hoặc dữ liệu bí mật trong log; cập nhật tài liệu nếu contract thay đổi.

## 9. Checklist Pull Request

- [ ] UI chỉ giao tiếp với BLoC/Cubit; BLoC chỉ gọi Repository.
- [ ] Dio dùng cấu hình/interceptor chung; token nằm trong secure storage.
- [ ] Có xử lý loading, empty, error và thành công.
- [ ] Parse response theo contract, không giả định wrapper không tồn tại.
- [ ] Có test cho logic nghiệp vụ và lỗi quan trọng.
- [ ] Không commit secret, token, dữ liệu thật hoặc dữ liệu mock production.
- [ ] API chưa có được đánh dấu rõ, không được thay bằng success giả.

## 10. Quy ước triển khai đã thống nhất

### Cấu trúc và tên file

- Giữ tổ chức theo feature; feature nhỏ có thể dùng cấu trúc phẳng:

  ```text
  lib/
    app/
    core/
    features/<feature>/
      <feature>_models.dart
      <feature>_repository.dart
      <feature>_cubit.dart
      <feature>_state.dart (chỉ tách khi state dài/phức tạp)
      <feature>_page.dart
      widgets/
  ```

- Mỗi feature sở hữu model, Repository, Cubit/State và UI của chính nó. Widget
  không gọi Dio; feature không tạo Dio riêng.
- Dùng `Cubit` cho CRUD/trạng thái màn hình thông thường. Chỉ dùng `Bloc` khi
  cần xử lý event/concurrency phức tạp. Không thêm code generation hoặc thư
  viện state mới cho MVP.
- Model là class Dart immutable có constructor và `fromJson`; thêm `toJson` khi
  cần serialize request. Đặt tên model theo domain (`FridgeItem`,
  `ShoppingList`, `Recipe`, `MealPlan`) và tách request/response model chỉ khi
  shape khác nhau đáng kể.
- Parse và validate JSON tại data/Repository boundary. Không truyền
  `Map<String, dynamic>` qua Cubit hoặc Widget. Dữ liệu API sai shape phải báo
  `FormatException`/`ApiException`, không thay bằng giá trị mặc định giả.

### Kiểu dữ liệu và JSON

- UUID dùng `String`; timestamp dùng `DateTime`; ngày nghiệp vụ dạng
  `YYYY-MM-DD` giữ thành date-only value/string, không tự đổi timezone.
- Tiền và quantity decimal giữ dạng `String` ở DTO/model để không mất độ chính
  xác qua `double`. Parse để hiển thị/tính toán bằng helper decimal nếu cần;
  không tự đổi đơn vị đo.
- Enum giữ nguyên giá trị API chữ hoa (ví dụ `LEADER`, `OPEN`, `PLANNED`). Giá
  trị enum không nhận diện phải được báo lỗi/ghi nhận rõ, không âm thầm đổi
  sang enum mặc định.
- Phân biệt field bị bỏ qua, `null` và giá trị rỗng. Với PATCH, chỉ gửi field
  người dùng thay đổi; chỉ gửi `null` khi API quy định `null` nghĩa là xóa.
- API list của Catalog/Admin dùng query `page`, `limit` và `meta.page`,
  `meta.limit`, `meta.total`, `meta.totalPages`. API Fridge/Shopping/Recipes/
  Meal Plans/Notifications dùng `page`, `pageSize` và `meta.page`,
  `meta.pageSize`, `meta.total`. Data layer chuẩn hóa về một `PageResult<T>`
  dùng `items`, `page`, `pageSize`, `total`; UI không phụ thuộc tên meta BE.

### State và thao tác bất đồng bộ

- Mỗi feature dùng immutable state gồm tối thiểu `status`, dữ liệu, filter/page
  cần giữ, và `failure` tùy chọn. Status chuẩn: `initial`, `loading`,
  `success`, `empty`, `failure`; form có thêm `isSubmitting`.
- Không phát state `success` khi request lỗi hoặc không có dữ liệu. `empty` là
  kết quả API thành công với danh sách rỗng.
- Khi refresh, giữ dữ liệu cũ nếu UX cần, đồng thời biểu diễn đang tải. Khi
  đổi filter/search/page hoặc chuyển feature, request cũ không được ghi đè
  kết quả mới; dùng request id/cancel token hoặc cơ chế tương đương.
- Sau mutation thành công, cập nhật từ response hoặc tải lại resource liên
  quan; không chỉ sửa local state nếu kết quả server có thể khác.
- Khóa submit lặp trong lúc gửi; giữ dữ liệu form khi validation/network error.

### Xử lý lỗi

- Repository chuyển `DioException` thành `ApiException` hiện có hoặc một lỗi
  typed tương đương; Cubit không xử lý Dio trực tiếp.
- Chuẩn hóa theo nhóm: validation (`400`), unauthorized (`401`), forbidden
  (`403`), not found (`404`), conflict (`409`), server (`5xx`), network/timeout
  và response không hợp lệ.
- Với body lỗi NestJS, `message` có thể là chuỗi hoặc danh sách chuỗi. Hiển
  thị thông báo phù hợp với người dùng; không hiển thị stack trace, token,
  payload nhạy cảm hoặc raw Dio exception.
- `401` thử refresh đúng một lần qua client chung; refresh lỗi thì xóa session
  và đưa về login. `403` không retry; hiển thị lỗi quyền và giữ trạng thái
  hợp lệ. `409` yêu cầu tải lại/giải quyết dữ liệu, không tự retry mutation.
- Lỗi mạng/server phải cho phép retry rõ ràng. Không bắt lỗi rộng rồi trả
  success, list rỗng hoặc dữ liệu giả. Lỗi không dự kiến phải được log an toàn
  trong debug và vẫn hiển thị thông báo lỗi chung.

### Điều hướng và giao diện

- `MaterialApp`/route definitions tập trung trong `lib/app`; dùng Navigator
  Flutter có sẵn cho MVP, không thêm router package.
- Auth flow và nhóm màn hình sau đăng nhập được quản lý tập trung; logout,
  token hết hạn và tài khoản mất quyền phải đưa về đúng màn hình.
- Dùng Material 3 và theme chung; không tự đặt màu/spacing riêng giữa feature
  nếu đã có token tương ứng. Layout phải hoạt động trên mobile và tablet;
  Admin console hỗ trợ desktop web.
- Dùng phong cách “Đi chợ tiện lợi”: nền xanh rất nhạt, xanh lá đậm cho hành
  động chính, thẻ trắng bo tròn, và màu kem ấm cho cảnh báo hạn dùng. Các màn
  hình thành viên dùng cùng theme/token; không tạo bảng màu riêng theo feature.
- Text người dùng hiển thị dùng tiếng Việt; tên field/API giữ nguyên theo BE.

### API và quyền

- Base URL nhận qua `--dart-define=API_BASE_URL`, mặc định local như README;
  URL production không hard-code vào source.
- Tất cả dữ liệu gia đình được backend suy ra từ access token; không tự gửi
  `groupId` để truy cập nhóm. Backend là nguồn quyết định quyền cuối cùng.
- FE chỉ ẩn/khóa thao tác không được phép để hỗ trợ UX; vẫn phải hiển thị và
  xử lý `403` do BE trả về.
- Không đưa endpoint test/trigger nội bộ của Notifications vào UI production.
- Chi tiết endpoint, quyền và tính năng hoãn nằm trong
  [frontend-implementation-plan.md](./frontend-implementation-plan.md).
