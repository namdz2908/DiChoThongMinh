# Kế hoạch bữa ăn

Triển khai theo `frontend-guidelines.md` và `frontend-implementation-plan.md`,
đối chiếu `backend/src/meal-plans/` (controller, DTO, service và inventory service).
Module sở hữu trong `features/meal_plans/`; không sửa app shell, main, core hay
dependency manifests.

## Màn hình và hành vi

- `MealPlansPage`: khoảng ngày bắt buộc, mặc định tuần hiện tại; chọn khoảng
  ngày, lọc trạng thái, phân trang, loading/empty/error, tải lại. Đổi nhóm hoặc
  người dùng dựng loader và bộ lọc mới.
- `MealPlanFormPage`: ngày, bữa sáng/trưa/tối, ghi chú; thêm/sửa/bỏ/sắp xếp món
  từ thực phẩm hoặc công thức. Backend cho phép kế hoạch không có món và cho
  phép cùng food/recipe xuất hiện ở nhiều dòng; không đặt giới hạn giả ở FE.
- Thực phẩm: dùng `showCatalogFoodPicker` với groupId của state dùng chung và
  `UnitInputField`; chọn food active, quantity dương theo đơn vị catalog hoặc
  đơn vị tự nhập riêng trên món.
- Công thức: dùng `showRecipePicker` mới, tái sử dụng `RecipesRepository`,
  `RecipesCubit`, `RecipeQuery`, `Recipe`, tìm/lọc GROUP/COMMON/phân trang có sẵn.
  Bộ chọn chỉ đọc và trả Recipe, không ghi hoặc tạo bản sao công thức. Detail
  bữa ăn mở lại `RecipeDetailPage` có sẵn; khi quay về tải lại kế hoạch.
- Món công thức có khẩu phần tùy chọn. Để trống dùng lượng nguyên liệu gốc;
  nhập khẩu phần yêu cầu công thức có khẩu phần gốc. Không tính lượng bằng
  double hoặc tự đổi đơn vị; BE tính nguyên liệu khi hoàn tất. Công thức là
  tham chiếu sống: sửa công thức sẽ ảnh hưởng lần hoàn tất kế hoạch về sau.
- `MealPlanDetailPage`: xem trạng thái và món; chỉ PLANNED được sửa/hoàn tất/hủy.
  Mọi thành viên nhóm đều được thao tác, không yêu cầu Leader hay cùng creator.
  Hoàn tất và hủy đều có xác nhận; COMPLETED/CANCELLED không mở lại được.
- Hoàn tất gọi đúng status endpoint và có thể trừ tồn kho còn dùng được,
  khớp food và đúng đơn vị catalog/custom. Không tự sửa số lượng tủ lạnh trong UI. Backend chưa có
  DELETE meal plan nên không xây thao tác xóa kế hoạch.

## Tích hợp cho chủ app shell

Import public API: `features/meal_plans/meal_plans.dart`.
Đăng ký repository bằng **ApiClient dùng chung**, ở phía trên Navigator:

```dart
RepositoryProvider<MealPlansRepository>(
  create: (_) => ApiMealPlansRepository(apiClient),
  child: app,
)

// Tab Bữa ăn, dùng membership từ luồng nhóm chung của Hoàng.
MealPlansPage(
  access: member == null ? null : MealPlanAccess(
    groupId: member.groupId,
    userId: currentUser.id,
  ),
  onOpenGroups: openGroups,
  onInventoryChanged: reloadFridgeAndOverview,
)
```

Giữ `CatalogRepository` và `RecipesRepository` đã đăng ký ở cùng phạm vi phía
trên Navigator; không tạo Dio, auth, Admin check hoặc Groups request riêng.
`access: null` hiển thị hướng dẫn tạo/tham gia nhóm, không gọi API.
Khi logout/đổi nhóm, app shell cần gỡ cả các route form/detail đang mở và dựng
lại subtree theo phiên mới (access của mỗi route được chốt lúc mở).

`onInventoryChanged` là callback **vô hiệu hóa cache và đọc lại** tủ lạnh/tổng
quan. Nó được gọi sau một lần xác nhận gửi COMPLETED, kể cả timeout/lỗi vì
server có thể đã trừ tồn kho trước khi mất kết nối; không được dùng callback
này để gửi mutation. Không gọi khi người dùng bỏ xác nhận hoặc khi hủy bữa ăn.
Chi tiết tự GET lại kế hoạch sau mọi lần đóng form/hộp thoại hoặc gửi status,
kể cả khi thất bại; danh sách tải lại trang 1 khi quay về. Form trả `MealPlan?`
từ server; khi tạo thành công, list mở detail tương ứng trước khi tải lại list.

## Hợp đồng dữ liệu và lỗi

- List GET `/meal-plans`: `from`, `to` bắt buộc, `status?`, `page`, `pageSize`.
  Parse `{data,meta:{page,pageSize,total}}` về `PageResult<MealPlan>` của Catalog.
- POST `/meal-plans`, GET/PATCH `/meal-plans/:id`: object MealPlan trực tiếp.
  PATCH `/meal-plans/:id/status`: `{status:"COMPLETED"|"CANCELLED"}`. Repository
  kiểm tra response status/id đúng request, không giả nhận thành công.
- Ngày giữ `YYYY-MM-DD`, chấp nhận response Prisma UTC midnight và không đổi
  timezone. Tuần mặc định lấy trường ngày địa phương, tính lịch bằng UTC để
  không lệch ngày khi có DST. Không gửi groupId/createdByUserId từ client.
- Mỗi item phải có đúng một `foodId` hoặc `recipeId`. Food cần quantity string
  dương và đúng một `unitId`/`customUnit`, không gửi servings. Recipe chỉ gửi
  servings tùy chọn, không quantity/đơn vị. Quantity tối đa 9 chữ số nguyên + 3 số lẻ; servings 6 + 2,
  khớp Decimal trong DB. Dùng lại helper decimal và raw food model của Recipes,
  UnitMeasure; quan hệ Recipe dùng nguyên model/parser của feature Công thức.
- PATCH chỉ gửi trường thay đổi. Note bỏ qua giữ nguyên, null xóa. Items bỏ
  qua giữ nguyên, [] xóa hết. Khi thay nội dung/thứ tự món mới gửi lại cả list
  với sortOrder mới; so sánh decimal bằng BigInt nên `1.250` → `1.25` không tạo
  lại các dòng. Sửa ngày/ghi chú không làm mất food inactive hoặc recipe cũ.
  Khi thay items phải bỏ/thay food inactive, food/recipe không còn thuộc nhóm.
- Cubit bỏ response cũ và response sau dispose; refresh cùng query giữ dữ
  liệu, đổi query xóa kết quả cũ. Khóa submit và giữ draft khi lỗi.
- Không retry tự động create/update/status. 401 qua refresh client chung;
  403/404/409/5xx/network và JSON sai có lỗi typed và thông báo tiếng Việt.
  Lỗi thiếu tồn kho không lộ UUID nội bộ. Không có fixture fallback production.
- 409 trùng ngày/bữa: giữ draft để chọn ngày/bữa khác hoặc quay lại mở kế hoạch
  sẵn có. 409 do sửa đồng thời: khóa Lưu, yêu cầu quay về đọc lại trạng thái.
  Completion lỗi/timeout luôn GET lại trạng thái trước thao tác tiếp theo;
  nếu GET lỗi thì khóa nút thay đổi cho tới khi tải lại được. Không tự gửi lại
  lệnh trừ nguyên liệu, kể cả khi message BE có từ “retry”.

Backend chưa nhận revision/updatedAt trong PATCH. Transaction kiểm tra trạng
thái và có thể báo xung đột đồng thời, nhưng không bảo đảm phát hiện mọi lần
lưu từ một form cũ sau khi người khác đã sửa xong. FE chỉ gửi trường thay đổi
và tải lại sau thao tác; không giả định có optimistic lock chưa được API hỗ trợ.

## Kiểm tra và phạm vi tiếp theo

Tests ở `test/features/meal_plans/` và
`test/features/recipes/recipe_picker_test.dart`: parser/DTO, ngày/decimal,
quyền thành viên, trạng thái kết thúc, stale request/dispose, shared Dio/JWT,
omitted/null/empty PATCH, chọn Catalog/Recipes, xung đột, xác nhận và timeout
completion, callback đọc lại kho, layout 320×568 / 1024×768 với bàn phím.

```powershell
dart analyze
flutter test --no-pub
.\tool\test_chrome.ps1 -TestPaths test
flutter build web --release --no-pub
```

Fixture và HTTP adapter giả chỉ dùng trong test. Chưa kiểm thử tài khoản thật
với API/DB hoặc thiết bị mobile; app shell hiện tại vẫn là entry Admin.
Các preview `meal-suggestions` / `shopping-suggestions` đã được triển khai
theo mục 6; nút Gợi ý món ăn có trong MealPlansPage. Xem
[SUGGESTIONS.md](./SUGGESTIONS.md) để đăng ký hai provider mới và kiểm tra
phạm vi chỉ xem trước, không tự ghi danh sách mua sắm hoặc thay đổi tồn kho.

Lần bàn giao CRUD: formatter 19 file không còn thay đổi, `dart analyze` sạch,
209/209 test Flutter và 209/209 test Chrome đạt (58 test Meal Plans + 5 test
Recipe picker mới). Build web release của entry hiện tại thành công; module
Meal Plans được biên dịch/chạy qua Chrome widget tests và chờ ghép app shell.
