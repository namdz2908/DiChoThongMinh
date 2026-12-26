# Kế hoạch triển khai Frontend cho 2 thành viên

Tài liệu này là gói bàn giao thống nhất cho phần Frontend. Hai thành viên có
thể bắt đầu song song theo phạm vi bên dưới mà không cần tự chọn lại cấu trúc,
model/state, cách xử lý lỗi hoặc API. Quy tắc kỹ thuật chi tiết nằm trong
[frontend-guidelines.md](./frontend-guidelines.md).

## 1. Mục tiêu và trạng thái hiện tại

- Frontend dùng Flutter; app người dùng chạy mobile, Admin console chạy
  responsive web.
- Dùng một Flutter codebase với hai route entry: `/` cho app người dùng và
  `/admin` cho Admin console. Cả hai dùng chung Auth/API client, nhưng quyền
  System Admin chỉ được kiểm tra khi mở route `/admin`.
- Admin UI, đăng nhập Admin, API client, lưu token và các model/repository
  Admin đã có bản đầu tiên trong `frontend/lib/`. Người 1 hoàn thiện/tái sử
  dụng phần nền tảng này; không làm lại Admin từ đầu.
- Backend có API cho Auth, Users, Groups, Catalog, Fridge, Shopping, Recipes,
  Meal Plans, Notifications và Devices. API prefix là `/it4788`.
- Ngoài MVP cốt lõi: nhận diện thực phẩm bằng AI từ ảnh, upload avatar/ảnh công
  thức và đổi đơn vị đo tự động. MVP nâng cao hiện hỗ trợ quét barcode vào dữ liệu
  `packaged_products`, preview tối ưu ngân sách và lọc công thức theo dietary
  tag/allergen.

### Luồng và màn hình MVP

- **Mobile:** bottom navigation cố định gồm `Tổng quan`, `Tủ lạnh`, `Mua sắm`,
  `Bữa ăn`, `Thêm`. Mục `Thêm` mở `Công thức`, `Thông báo`, `Nhóm`, `Tài khoản`.
- **Tablet:** chuyển bottom navigation sang `NavigationRail` khi bề rộng cho
  phép; không đổi thứ tự hoặc chức năng mục.
- **Auth:** khởi động/khôi phục phiên → đăng nhập hoặc đăng ký → xác minh email
  → vào app. Login/verify có trạng thái loading, lỗi và gửi lại theo giới hạn
  API; không tự làm resend API chưa xác nhận.
- **Tổng quan:** tóm tắt tủ lạnh, thực phẩm sắp hết hạn, danh sách mua sắm gần
  nhất và kế hoạch bữa ăn hôm nay; mọi dữ liệu lấy từ API hiện có.
- **Nhóm:** người chưa có nhóm thấy trạng thái chưa tham gia và có thể tạo
  nhóm. Không tạo luồng “tham gia bằng mã/link” vì BE hiện không có API đó.
- **Admin:** là console responsive web riêng, sidebar desktop/drawer mobile;
  không đưa quyền quản trị vào bottom navigation app thường. Admin vẫn có thể
  dùng app người dùng qua route `/`.
- **Mọi list/detail/form:** có loading, empty, error/retry và success; form có
  xác nhận trước thao tác xóa, hoàn tất bữa ăn, xóa thành viên hoặc
  vô hiệu hóa tài khoản.

## 2. Phân công và quyền sở hữu file

### Hoàng — App nền tảng, tài khoản, nhóm và Admin

**Sở hữu**

- `frontend/lib/app/`
- `frontend/lib/core/`
- `frontend/lib/features/auth/`
- `frontend/lib/features/users/`
- `frontend/lib/features/groups/`
- `frontend/lib/features/admin/`
- `frontend/lib/main.dart`
- `frontend/test/` cho shared core, auth, users, groups và admin.

**Nhiệm vụ**

1. Hoàn thiện app shell, điều hướng, theme và đăng ký dependencies dùng chung.
2. Hoàn thiện API client, refresh token, secure storage và mapping lỗi theo
   `frontend-guidelines.md`.
3. Luồng login, registration, verify email, restore session và logout.
   Không bật resend-code UI như luồng hoàn chỉnh cho tới khi BE xác nhận
   `POST /user/send-verification-code` hoạt động.
4. Hồ sơ người dùng: xem/cập nhật username, đổi mật khẩu và xác nhận trước
   khi vô hiệu hóa tài khoản.
5. Nhóm gia đình: tạo nhóm, xem thành viên, mời bằng username, chuyển vai trò,
   xóa thành viên. Chỉ `LEADER` thấy các thao tác quản trị; `MEMBER` chỉ xem.
   Cung cấp trạng thái membership dùng chung gồm `groupId`, `groupName`,
   `currentUserRole` (`LEADER`/`MEMBER`) để Người 2 dùng; không tự đọc token
   hoặc gọi API nhóm riêng trong từng feature.
6. Hoàn thiện Admin console hiện có: kiểm tra đăng nhập System Admin, dashboard,
   danh sách/khóa tài khoản, cấp/hạ quyền Admin, CRUD danh mục/thực phẩm dùng
   chung. Không tạo API/data giả để làm dashboard.
   Login thành công của user thường không được coi là thất bại chỉ vì họ không
   gọi được API Admin; kiểm tra System Admin riêng ở route `/admin`. Login
   response không có cờ quyền, dùng API Admin để xác minh khi vào route đó.
7. Test session refresh/401/403, validation, quyền Leader và Admin cuối cùng.

### Tính — Catalog và nghiệp vụ mua sắm/bữa ăn

**Sở hữu**

- `frontend/lib/features/catalog/`
- `frontend/lib/features/fridge/`
- `frontend/lib/features/shopping/`
- `frontend/lib/features/recipes/`
- `frontend/lib/features/meal_plans/`
- `frontend/lib/features/notifications/`
- Test trong từng feature; không sửa `main.dart`, `core/`, app shell hoặc
  dependency manifests ngoài phần đã được Người 1 thống nhất.

**Nhiệm vụ**

1. Catalog dùng chung để chọn thực phẩm, danh mục và đơn vị trong các form;
   người dùng thường chỉ đọc dữ liệu global, không có CRUD catalog global.
2. Tủ lạnh: danh sách/lọc, thêm một hoặc nhiều thực phẩm, sửa số lượng/hạn
   dùng/vị trí, tiêu thụ/bỏ thực phẩm, tổng quan, sắp hết hạn và lịch sử tồn
   kho.
3. Danh sách mua sắm: xem/tạo/sửa/xóa danh sách, quản lý mặt hàng, trạng thái,
   ngân sách hiển thị và ngày dự kiến. Phân công người mua/chuyển assignee chỉ
   Leader; thành viên khác vẫn dùng danh sách theo quyền API.
4. Công thức: xem/tìm kiếm công thức common và group, tạo/sửa/xóa công thức
   group cùng nguyên liệu. Tạo/sửa/xóa công thức common chỉ dành cho System
   Admin.
5. Kế hoạch bữa ăn: xem theo khoảng ngày, tạo/sửa kế hoạch, chọn món trực tiếp
   hoặc công thức, hoàn tất/hủy. Khi hoàn tất, hiển thị xác nhận vì BE có thể
   trừ nguyên liệu trong tủ.
6. Gắn preview `shopping-suggestions` và `meal-suggestions` vào màn hình phù
   hợp nếu phần CRUD MVP đã ổn định; kết quả preview không được tự động ghi
   danh sách hoặc thay đổi tồn kho.
7. Thông báo: chỉ làm danh sách/lọc thông báo đã có. Không thêm nút “đánh dấu
   đã đọc” vì hiện chưa có API mutation cho thao tác đó. `POST /notifications/test`
   và các route trigger job chỉ dùng cho kiểm thử/admin/dev, không xuất hiện
   trong UI người dùng production.
8. Đăng ký FCM device token là phạm vi sau MVP, chỉ thực hiện khi Firebase
   config/platform được nhóm cung cấp. API hiện chấp nhận `IOS` và `ANDROID`,
   không có platform Web.

## 3. Quy tắc phối hợp

- Cả hai dùng chung các quyết định trong
  [frontend-guidelines.md](./frontend-guidelines.md): typed model, Cubit/state,
  API client, error mapping, pagination và date/decimal handling.
- Người 1 là owner của shared files; Người 2 chỉ import/reuse API client,
  TokenStorage và widget/theme chung qua interface đã có.
- Mỗi feature có Repository riêng; không gọi Dio từ Widget/Cubit. Không tạo
  fake success/fallback khi API lỗi.
- Người 2 lấy `currentUserRole` từ trạng thái nhóm do Người 1 cung cấp để hiển
  thị/khóa thao tác Leader; backend vẫn kiểm tra quyền cuối cùng.
- Hai người có thể code cùng lúc sau khi pull base branch và tạo branch riêng:
  `feature/fe-platform-auth-groups` và
  `feature/fe-grocery-meal-flows`.
- Không commit vào `main`. PR nhỏ theo feature; Người 1 merge/nối app shell,
  Người 2 giữ thay đổi trong feature folders để giảm conflict.
- Nếu phát hiện endpoint/DTO không khớp tài liệu, dừng phần tích hợp endpoint
  đó và ghi rõ discrepancy trong PR; không tự đổi backend contract.

## 4. API contract hiện có

Mọi đường dẫn dưới đây được ghép sau `/it4788`. Các route được ghi “JWT” yêu
cầu `Authorization: Bearer <accessToken>`.

### Auth, người dùng và nhóm

Source contract: [auth controller/DTO](../backend/src/auth/auth.controller.ts),
[auth DTO](../backend/src/auth/dto/auth.dto.ts),
[users controller/DTO](../backend/src/users/users.controller.ts),
[profile DTO](../backend/src/users/dto/update-profile.dto.ts),
[groups controller](../backend/src/groups/groups.controller.ts),
[group DTOs](../backend/src/groups/dto/group-member.dto.ts).

| Nhóm | Route | Request / hành vi |
|---|---|---|
| Auth | `POST /user` | `{email, password, name}`; password 8–72 ký tự, name 4–29 ký tự |
| Auth | `POST /user/login` | `{email, password}`; trả access/refresh token và user |
| Auth | `POST /user/verify-email` | `{email, code}`; code đúng 6 chữ số |
| Auth | `POST /user/refresh-token`, `/user/logout` | `{refreshToken}`; refresh xoay vòng cặp token |
| Auth | `POST /user/send-verification-code` | Có route nhưng chưa được xác nhận hoạt động; không phụ thuộc để hoàn tất MVP |
| Users (JWT) | `GET /user`, `PUT /user` | Xem hồ sơ; PUT chỉ nhận `{username}` (tối đa 30 ký tự) |
| Users (JWT) | `POST /user/change-password` | `{oldPassword, newPassword}` |
| Users (JWT) | `DELETE /user` | Vô hiệu hóa mềm tài khoản; yêu cầu xác nhận trên UI |
| Groups (JWT) | `POST /user/group`, `GET /user/group` | Tạo nhóm `{name}`; xem nhóm/thành viên hiện tại |
| Groups (JWT, Leader) | `POST /user/group/add`, `DELETE /user/group` | `{username}`; thêm/xóa thành viên |
| Groups (JWT, Leader) | `PATCH /user/group/role` | `{username, role}`; role `LEADER` hoặc `MEMBER` |

Một user có thể thuộc nhiều group. Khi thực hiện API nghiệp vụ, client gửi
`x-group-id` để chọn group; nếu thiếu trong khi user thuộc nhiều group, backend
trả lỗi yêu cầu cung cấp `groupId`. Không dùng groupId từ client để vượt qua
membership; backend vẫn kiểm tra user thực sự thuộc group đó.

### Admin và Catalog

Source contract: [Admin controller](../backend/src/admin/admin-users.controller.ts),
[Catalog DTO](../backend/src/catalog/dto/catalog.dto.ts),
[category controller](../backend/src/category/category.controller.ts),
[food controller](../backend/src/food/food.controller.ts),
[unit controller](../backend/src/unit/unit.controller.ts).

| Nhóm | Route | Request / hành vi |
|---|---|---|
| Admin (System Admin) | `GET /admin/users` | Query `page`, `limit`, `search`, `isActive`, `isSystemAdmin` |
| Admin (System Admin) | `GET /admin/users/:userId` | Chi tiết user |
| Admin (System Admin) | `PATCH /admin/users/:userId/status` | `{isActive: boolean}` |
| Admin (System Admin) | `PATCH /admin/users/:userId/system-role` | `{isSystemAdmin: boolean}` |
| Catalog (JWT) | `GET /categories`, `GET /foods`, `GET /units` | List/search; phân trang `page` + `limit` |
| Catalog (JWT) | CRUD `/categories`, `/foods`, `/units` | Global catalog write yêu cầu System Admin; group category/food tuân theo quyền group |
| Catalog (JWT) | `GET /foods/barcode/:barcode` | Tra cứu sản phẩm đóng gói theo barcode và trả food/unit/brand |

Category: `name` bắt buộc, tối đa 80; `description` tùy chọn. Food: `name`,
`categoryId`, `defaultUnitId` bắt buộc khi tạo; `description` tùy chọn.
Update Food hỗ trợ `isActive`. Unit: `name` và `abbreviation`.

### Tủ lạnh và lịch sử tồn kho (JWT, group member)

Source contract: [fridge controller](../backend/src/fridge/fridge.controller.ts),
[inventory events controller](../backend/src/fridge/inventory-events.controller.ts),
[fridge DTOs](../backend/src/fridge/dto/fridge.dto.ts).

| Route | Request / hành vi |
|---|---|
| `GET /fridge-items` | Query `page`, `pageSize`, `foodId`, `categoryId`, `search`, `storageLocation`, `status`, `expiringWithinDays`, `includeEmpty`, `sortBy`, `sortOrder` |
| `GET /fridge-items/:id`, `/summary`, `/expiring?days=n` | Chi tiết, tổng hợp tồn và lô sắp hết hạn |
| `POST /fridge-items` | `{foodId, unitId?, customUnit?, quantity}`; phải có đúng một trong `unitId`/`customUnit`; quantity là chuỗi decimal; expiry tùy chọn `YYYY-MM-DD` |
| `POST /fridge-items/bulk` | `{items: [...]}`; 1–100 item theo schema create |
| `PATCH /fridge-items/:id` | Sửa đơn vị/quantity/expiry/storageLocation/note; gửi `expiryDate: null` để xóa hạn |
| `POST /fridge-items/:id/consume` | `{quantity, note?}`; lượng dương, tối đa 3 chữ số thập phân |
| `POST /fridge-items/:id/discard` | `{quantity?, note?}`; bỏ quantity hoặc cả lô |
| `POST /fridge-items/consume-by-food` | `{foodId, unitId? hoặc customUnit?, quantity, note?}` |
| `DELETE /fridge-items/:id` | Xóa lô |
| `GET /inventory-events`, `/inventory-events/stats` | Lịch sử/phân tích; query ngày và bộ lọc theo DTO |

Expiry status: `EXPIRED`, `EXPIRING`, `FRESH`, `NO_EXPIRY`. Mặc định list chỉ
trả lô còn quantity; đơn vị nhập tay được lưu riêng trên lô và không quy đổi ngầm.

### Mua sắm (JWT, group member; assignment yêu cầu Leader)

Source contract: [shopping controller](../backend/src/shopping/shopping.controller.ts),
[shopping DTOs](../backend/src/shopping/dto/shopping.dto.ts).

| Route | Request / hành vi |
|---|---|
| `GET /shopping-lists` | Query `page`, `pageSize`, `status`, `from`, `to`; list trả `{data, meta}` |
| `POST /shopping-lists` | `{name, plannedDate, note?, budgetAmount?, currency?, assignedToUserId?, items?}` |
| `GET /shopping-lists/:id`, `PATCH /shopping-lists/:id`, `DELETE /shopping-lists/:id` | Chi tiết/đổi/xóa; sửa list chỉ khi `OPEN` |
| `PATCH /shopping-lists/:id/assignee` | `{assignedToUserId: UUID hoặc null}`; chỉ Leader |
| `PATCH /shopping-lists/:id/status` | `{status: OPEN | COMPLETED | ARCHIVED}` |
| `POST /shopping-lists/:id/items` | Item cần `foodId`, đúng một trong `unitId`/`customUnit`, `quantityPlanned`; có thể có price/note/product |
| `PATCH/DELETE /shopping-lists/:id/items/:itemId` | Sửa/xóa item; status item `PENDING`, `PURCHASED`, `CANCELLED` |
| `POST /shopping-lists/:id/budget-preview` | `{budgetAmount, currency?}`; preview chi phí, mặt hàng có thể mua và mặt hàng vượt ngân sách hoặc chưa có giá |

Khi tạo list có `assignedToUserId`, caller phải là Leader. Currency mặc định
`VND`. Flutter chỉ hiển thị thao tác tạo list cho Leader theo chính sách UX;
backend hiện vẫn cho phép mọi thành viên nhóm gọi trực tiếp `POST
/shopping-lists`, nên đây chưa phải ràng buộc phân quyền ở server. Preview ngân
sách được gọi từ UI và chỉ trả kết quả xem trước, không tự sửa danh sách.

### Công thức và kế hoạch bữa ăn (JWT, group member)

Source contract: [recipes controller](../backend/src/recipes/recipes.controller.ts),
[recipe DTOs](../backend/src/recipes/dto/recipe.dto.ts),
[meal plans controller](../backend/src/meal-plans/meal-plans.controller.ts),
[meal plan DTOs](../backend/src/meal-plans/dto/meal-plan.dto.ts).

| Nhóm | Route | Request / hành vi |
|---|---|---|
| Recipes | CRUD `/recipes`, `/recipes/:id` | List query `page`, `pageSize`, `scope`, `search`; ingredient cần `{foodId, unitId? hoặc customUnit?, quantity}` |
| Recipes | `scope: GROUP | COMMON` | Group recipe cho group; tạo/sửa/xóa `COMMON` yêu cầu System Admin |
| Meal plans | `POST/GET /meal-plans`, `GET/PATCH /meal-plans/:id` | Ngày `YYYY-MM-DD`; list cần `from`, `to`; period `BREAKFAST`, `LUNCH`, `DINNER` |
| Meal plans | `PATCH /meal-plans/:id/status` | `PLANNED` → `COMPLETED` hoặc `CANCELLED`; hoàn tất có thể trừ tồn kho |
| Meal plans | `POST /meal-suggestions/preview` | `{maxResults?, servings?, dietaryTagIds?, allergenIds?}`; gợi ý từ recipe/tồn kho; có thể dùng preferences/avoidances đã lưu |
| Shopping preview | `POST /shopping-suggestions/preview` | `{from, to}`; tính lượng thiếu từ meal plan và tồn; preview-only, cần user xác nhận mới tạo/cập nhật list |

Meal item phải chứa đúng một trong `foodId` hoặc `recipeId`. Item chọn food bắt
buộc quantity và đúng một trong `unitId`/`customUnit`; item recipe có thể có
servings. Đơn vị tự nhập lưu riêng trên bản ghi, không tạo Unit dùng chung hoặc
tự quy đổi. Không dùng suggestion preview như một mutation.

### Notifications và Devices

Source contract: [notifications controller](../backend/src/notifications/notifications.controller.ts),
[notification DTOs](../backend/src/notifications/dto/notification.dto.ts),
[devices controller](../backend/src/devices/devices.controller.ts),
[device DTOs](../backend/src/devices/dto/device.dto.ts).

| Nhóm | Route | Request / hành vi |
|---|---|---|
| Notifications (JWT) | `GET /notifications` | Query `page`, `pageSize`, `status`, `notificationType`; trả list theo user |
| Notifications | Không có route mark-as-read | Không xây thao tác đọc/chưa đọc cho tới khi BE có API |
| Internal/test | `POST /notifications/test`, `/trigger-expiry-check`, `/trigger-pending-delivery` | Không đưa vào UI production; trigger route chỉ admin ở production |
| Devices (JWT) | `POST/GET/DELETE /devices` | Đăng ký/list/hủy FCM token; platform chỉ `IOS` hoặc `ANDROID` |

## 5. Contract JSON dùng chung

- API prefix `/it4788`; mọi route nghiệp vụ yêu cầu JWT trừ auth public.
- List Catalog/Admin query `page`/`limit`, các list domain query `page`/`pageSize`.
  Mỗi nhóm data source phải parse đúng `meta` tương ứng và chuẩn hóa thành
  `PageResult<T>`.
- Backend trả JSON trực tiếp; không tự bọc `{data: ...}` thêm lần nữa. List
  có thể trả `{data, meta}`, còn detail/mutation thường trả object trực tiếp.
- Query/body names giữ nguyên camelCase theo DTO. Query boolean gửi chuỗi
  `"true"`/`"false"` nếu request được serialize thành URL.
- Date-only gửi `YYYY-MM-DD`; timestamp parse theo ISO 8601. Không đổi ngày
  date-only qua local timezone.
- Decimal quantity/price gửi dưới dạng string. Quantity Fridge hỗ trợ tối đa
  3 chữ số thập phân; không làm phép tính tài chính bằng `double`.
- Error body NestJS thường có `statusCode`, `message` (string hoặc string[]),
  `error`. Xem chuẩn mapping ở `frontend-guidelines.md`.

## 6. Mốc tích hợp và nghiệm thu

### Mốc A — nền tảng dùng được

- Login/session restore/logout; API client và lỗi chuẩn hóa; route sau đăng
  nhập; kiểm thử mobile/web.
- Người 2 có thể hoàn thiện UI feature độc lập, chỉ import core public API.

### Mốc B — nghiệp vụ chính

- Tối thiểu: hồ sơ/nhóm, catalog read, fridge CRUD/consume/discard, shopping
  list/item, recipe read/write group, meal plan CRUD/status.
- Kiểm tra thao tác Leader, Member và System Admin bằng các tài khoản/fixture
  test khác quyền; không dựa duy nhất vào việc ẩn nút.

### Mốc C — hoàn thiện và demo

- Notifications list và các preview endpoint đã có; xác nhận preview không tự
  ghi dữ liệu.
- Mỗi feature có loading, empty, failure/retry, validation và success.
- `flutter analyze`, `flutter test`, `flutter build web --release`; smoke test
  app mobile trên thiết bị/emulator khả dụng.
- Xác nhận CORS cho `http://localhost:5173` (Admin Web) và URL mobile/dev
  tương ứng; không commit `.env`, token, FCM token hoặc dữ liệu cá nhân.

## 7. Điều kiện bàn giao

- PR chỉ chứa phạm vi feature được giao; không stage tài liệu/file local khác.
- Test tập trung cho model parsing, state transitions và hành vi quyền quan
  trọng.
- PR mô tả endpoint sử dụng, trạng thái/error đã kiểm tra và giới hạn còn lại.
- Nếu API hoặc quyền BE đổi, cập nhật tài liệu contract cùng PR; nếu API chưa
  đáp ứng thì đánh dấu blocked, không bù bằng dữ liệu giả ở production.
