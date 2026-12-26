# Công thức

Triển khai theo `frontend-guidelines.md` và `frontend-implementation-plan.md`,
đối chiếu `backend/src/recipes/{recipes.controller.ts,recipes.service.ts,dto/recipe.dto.ts}`.
Module độc lập, không thay `main.dart`, app shell, `core/` hay dependencies.

## Chức năng

- `RecipesPage`: tìm theo tên, lọc tất cả / GROUP / COMMON, phân trang,
  loading/empty/error, kéo để tải lại và nút thử lại. Đổi nhóm/người dùng/quyền
  tạo loader mới, bỏ bộ lọc và dữ liệu nhóm cũ.
- `RecipeDetailPage`: thông tin, khẩu phần, nguyên liệu theo thứ tự và hướng dẫn
  dạng văn bản. Xác nhận xóa; thông báo khi công thức đang được meal plan sử dụng.
- `RecipeFormPage`: tạo/sửa tên, mô tả, khẩu phần, hướng dẫn và nguyên liệu;
  thêm/sửa/bỏ/sắp xếp nguyên liệu. Backend cho phép danh sách nguyên liệu rỗng.
- Dùng lại `showCatalogFoodPicker`, `UnitInputField`, `UnitMeasure` và
  `PageResult<T>`. Không tạo API client, auth hay danh mục riêng.
- Mỗi food chỉ xuất hiện một lần, kể cả khi chọn đơn vị khác. Đơn vị tự nhập
  được lưu riêng trên nguyên liệu, không tạo đơn vị catalog chung. Food picker chỉ
  chọn thực phẩm active; GROUP truyền groupId để thấy common + thực phẩm nhóm,
  COMMON không truyền groupId để chỉ thấy thực phẩm toàn cục.
- Số lượng là chuỗi thập phân dương, tối đa 9 số nguyên / 3 số lẻ; khẩu phần
  tùy chọn, tối đa 6 số nguyên / 2 số lẻ, khớp Decimal của Prisma. So sánh chính
  xác bằng BigInt, không đổi sang double, không tự đổi đơn vị hoặc nhân khẩu phần.

## Tích hợp cho chủ app shell

Export chung: `features/recipes/recipes.dart`.

Kế hoạch bữa ăn tái sử dụng `showRecipePicker(context)` (được export chung):
bộ chọn trả `Recipe?`, dùng lại RecipesCubit/Repository với tìm kiếm, phạm vi,
phân trang và tải lại; không có mutation. Cần RecipesRepository phía trên
Navigator. Test bổ sung tại `test/features/recipes/recipe_picker_test.dart`.

Đặt các repository ở phía trên Navigator bằng **ApiClient dùng chung** và
Catalog repository đã có. Không tạo provider Catalog thứ hai nếu đã đăng ký.

```dart
RepositoryProvider<RecipesRepository>(
  create: (_) => ApiRecipesRepository(apiClient),
  child: app,
)

// Mục Thêm → Công thức. Thông tin nhóm lấy từ state dùng chung.
RecipesPage(
  access: currentGroup == null ? null : RecipeAccess(
    groupId: currentGroup.id,
    userId: currentUser.id,
  ),
  onOpenGroups: openGroups,
)
```

`RecipeAccess.isSystemAdmin` mặc định false. Chỉ truyền true từ trạng thái Admin
đã được xác minh trong luồng Admin; không suy luận từ Leader, creator, JWT tự
decode hoặc gọi Admin API khi mở app thường. Member được tạo/sửa/xóa mọi recipe
thuộc nhóm hiện tại, không yêu cầu Leader hay cùng người tạo. COMMON chỉ cho
System Admin ghi. Cả UI và ActionsCubit chặn quyền; Backend vẫn quyết định cuối.
Backend hiện yêu cầu người dùng có nhóm gia đình kể cả khi đọc COMMON hoặc là
System Admin; `access: null` hiển thị hướng dẫn tham gia nhóm và không gọi API.

Khi logout/đổi nhóm, app shell cần gỡ các route chi tiết/form đang mở và dựng
lại subtree theo phiên hiện tại, tương tự các module Tủ lạnh/Mua sắm. Recipe
route nhận access cố định cho phiên mở route, không tự gọi Groups API.

Form trả `Recipe?` khi lưu; detail trả `true` khi xóa. List tự mở detail cho
recipe vừa tạo và tải lại trang 1 khi quay về. Detail tải lại sau form hoặc hộp
thoại xóa kể cả khi hủy/thất bại, tránh tiếp tục dùng bản cũ sau thay đổi quyền.

## Hợp đồng và bảo toàn dữ liệu

- GET `/recipes`: `page`, `pageSize`, `search?`, `scope?`; response
  `{data, meta: {page, pageSize, total}}`. Không dùng `meta.limit` của Catalog.
- GET/POST/PATCH `/recipes/:id` hoặc `/recipes`: response Recipe trực tiếp;
  DELETE yêu cầu `{deleted: true}`. Không gửi groupId/createdByUserId từ client.
- Response không có scope; model suy ra từ groupId (null là COMMON) và yêu cầu
  key này tồn tại. Food lồng trong ingredients là bản ghi phẳng của BE, không
  giả định có category/defaultUnit như CatalogFood.
- Scope không thay đổi sau tạo. Khi tạo COMMON, phải bỏ/thay mọi food riêng
  của nhóm trước khi đổi phạm vi.
- PATCH chỉ gửi trường thay đổi. Nullable field phân biệt bỏ qua và xóa bằng
  null; ingredients bỏ qua giữ nguyên, `[]` xóa hết. Chỉ gửi lại ingredients
  khi nội dung/thứ tự thay đổi, gán sortOrder theo vị trí mới. Sửa metadata của
  recipe có food inactive vẫn được; nếu thay ingredients phải bỏ/thay các food
  không còn hợp lệ. Đổi cách viết `1.250` thành `1.25` không tạo lại nguyên liệu.
- Hướng dẫn HTML cũ luôn được giữ nguyên khi chỉ sửa trường khác. Hướng dẫn
  được chiếu sang plain text, bỏ attributes, URL và các block script/style/
  iframe/...; không dùng WebView, không thực thi HTML hoặc tải ảnh. Khi người
  dùng sửa hướng dẫn, escape văn bản và lưu `<p>...<br>...</p>`. Nút xóa hướng
  dẫn cho phép gửi null ngay cả với HTML không có nội dung hiển thị.
- Không sửa imageStoragePath, không upload ảnh, không triển khai dietary/allergen
  trong MVP. Preview gợi ý món ăn để bước Kế hoạch bữa ăn.
- Cubit đọc bỏ kết quả request cũ và bỏ cập nhật sau dispose; refresh cùng bộ
  lọc giữ dữ liệu trong khi tải/lỗi, đổi bộ lọc xóa dữ liệu trước. Mutation khóa
  submit, giữ draft khi lỗi, không retry tự động. 401 qua refresh dùng chung,
  403/404/409 và lỗi dùng trong meal plan có thông báo. Không có mock fallback.
- Backend chưa có optimistic lock cho Recipe; không giả định gửi updatedAt
  có thể ngăn hai thành viên sửa đồng thời. Tải lại sau thao tác và không tự
  gửi lại mutation lỗi; cần đối chiếu khi nhiều người cùng biên tập.

## Kiểm tra

```powershell
# Dart/Flutter SDK nằm ngoài PATH ở máy hiện tại; có thể dùng đường dẫn đầy đủ.
dart analyze
flutter test --no-pub
.\tool\test_chrome.ps1 -TestPaths test
```

Test tại `test/features/recipes/`: parser/DTO thập phân, quyền Member/Admin,
race/dispose, request qua shared Dio/JWT, không retry mutation, giữ nguyên
HTML/ingredients, Catalog picker, thứ tự/xóa nguyên liệu, xác nhận xóa, lỗi
meal plan và hộp thoại 320×568 với bàn phím. Test sử dụng repository/HTTP
adapter giả lập; chưa thay thế kiểm tra tài khoản thật với API/DB.

Lần bàn giao CRUD ngày 19/12/2026: `dart analyze` sạch; formatter không còn thay đổi;
146/146 test Flutter và 146/146 test Chrome đạt, gồm 44 test Công thức mới.
Build web release của entry hiện tại cũng thành công (entry vẫn là Admin;
Recipes được biên dịch/chạy qua Chrome widget tests, chưa gắn route app shell).
