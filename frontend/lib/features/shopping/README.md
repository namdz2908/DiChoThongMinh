# Mua sắm — Frontend của Tính

Module theo `frontend-guidelines.md` và `frontend-implementation-plan.md`, dùng
luồng Widget → Cubit → ShoppingRepository → ApiClient/Dio chung → Backend.
Không tạo Dio/TokenStorage riêng; fixture chỉ nằm trong test.

## Phạm vi

- `ShoppingPage`: list phân trang, lọc trạng thái và khoảng ngày dự kiến;
  chưa có nhóm thì hiện hướng dẫn, không gọi API.
- `ShoppingListFormPage`: tạo/sửa tên, ngày dự kiến, ngân sách, currency, ghi
  chú. Leader có thể phân công người mua khi tạo hoặc đổi phân công từ form sửa
  danh sách đang mở. Tạo thành công mở chi tiết từ ID server để người dùng thêm
  mặt hàng.
- `ShoppingDetailPage`: danh sách mặt hàng, ngân sách và người mua; thêm/sửa/
  xóa mặt hàng, phân công/gỡ người mua, hoàn tất/lưu trữ/xóa danh sách.
- `ShoppingItemFormPage`: dùng Catalog food picker và trường đơn vị chọn từ
  danh mục hoặc nhập riêng cho mặt hàng; chọn mặc định theo thực phẩm,
  quantity/price dự kiến, trạng thái, quantity/price thực tế, ghi chú.
- Mọi luồng có loading/empty/failure/retry/success phù hợp, giữ form khi lỗi,
  khóa gửi lặp và loại kết quả request cũ/completion sau dispose.

## Tích hợp app shell — Hoàng

Giữ phần thay đổi trong feature và test tương ứng; không sửa `main.dart`,
`app/`, `core/`, Auth hoặc dependency manifests trong lượt triển khai Mua sắm.
Đăng ký cạnh Catalog, dùng **chính ApiClient đang được app tạo một lần**:

```dart
import 'package:di_cho_thong_minh/features/catalog/catalog.dart';
import 'package:di_cho_thong_minh/features/shopping/shopping.dart';

// Các provider bổ sung trong MultiRepositoryProvider hiện có:
RepositoryProvider<CatalogRepository>(create: (_) => ApiCatalogRepository(api)),
RepositoryProvider<ShoppingRepository>(create: (_) => ApiShoppingRepository(api)),
```

Gắn vào tab Mua sắm dưới các provider trên:

```dart
ShoppingPage(
  membership: ShoppingMembership(
    groupId: currentGroupId,
    userId: currentUserId,
    isLeader: currentUserRole == 'LEADER',
    members: membersFromGroupsState,
  ),
)
```

`membersFromGroupsState` là `List<ShoppingMember>` được map từ trạng thái nhóm
chung: `ShoppingMember(userId: user.id, displayName: user.fullName)`. Owner
Groups cung cấp dữ liệu/role này; Shopping không tự đọc JWT hoặc gọi API nhóm.
Nếu chưa tải thành viên, có thể truyền list rỗng; UI không bịa người mua, vẫn
giữ ID phân công hiện có và cho Leader gỡ phân công. Cần cập nhật state nhóm
để chọn một thành viên chưa có trong snapshot.

Chỉ tạo membership khi trạng thái nhóm đã tải thành công. Với user chưa có
nhóm, truyền `membership: null` và tùy chọn `onOpenGroups` của app shell.
Nhóm/user/role đổi sẽ thay Cubit của page; app shell hủy các route form/detail
đang mở khi session/membership đổi. Luồng hết phiên đăng nhập thuộc owner Auth.

## Quyền và trạng thái

| Thao tác | Member | Leader | Điều kiện |
|---|---|---|---|
| Xem/tạo danh sách | Có | Có | Đã có nhóm |
| Sửa/xóa danh sách, quản lý mặt hàng | Có | Có | List `OPEN` |
| Chọn/chuyển/gỡ người mua | Không | Có | List `OPEN`, người mua thuộc nhóm |
| Hoàn tất | Có | Có | List `OPEN`, không còn item `PENDING` |
| Lưu trữ | Có | Có | List `OPEN` hoặc `COMPLETED` |

Đây là quyền của Shopping API; quyền xóa không áp dụng điều kiện creator của
Fridge. Backend luôn kiểm tra quyền cuối cùng, FE vẫn xử lý 403 khi role cũ.

Chuyển list: `OPEN → COMPLETED/ARCHIVED`, `COMPLETED → ARCHIVED`; không có mở
lại. Nội dung list đã đóng chỉ đọc. Trước xóa/hoàn tất/lưu trữ có xác nhận.
Hoàn tất list không tự nhập thực phẩm vào tủ lạnh.

Item: `PENDING/PURCHASED/CANCELLED` trong list đang mở. `PURCHASED` cần lượng
thực tế dương; lượng thực tế có thể lớn hơn lượng dự kiến. Chuyển từ `PURCHASED`
sang `PENDING/CANCELLED` phải xác nhận xóa thông tin mua thực tế; request chỉ
gửi trạng thái và field người dùng thay đổi, Backend xóa quantity/price thực tế.

## Contract dữ liệu

- Prefix `/it4788`, JWT qua client chung. Không gửi groupId cho Shopping;
  **chỉ Catalog picker nhận groupId** để đọc thực phẩm của nhóm.
- GET list query `page`, `pageSize`, `status`, `from`, `to`. Không thêm search
  hoặc lọc assignee chưa có API. List `{data, meta}` được chuẩn hóa về
  `PageResult<T>` của Catalog với `items/page/pageSize/total`; không dùng parser
  `meta.limit` của Catalog/Admin cho Shopping.
- Detail/mutation trả object trực tiếp. Item dùng `food` dạng include phẳng,
  không có `category/defaultUnit` nested như CatalogFood; dùng ShoppingFood
  typed và UnitMeasure.
- Ngày giữ `YYYY-MM-DD`, kể cả khi Prisma serialize UTC midnight. Timestamp
  parse thành DateTime; không chuyển ngày nghiệp vụ qua timezone.
- Quantity là String decimal tối đa 9 chữ số nguyên/3 số thập phân; tiền tối
  đa 10 chữ số nguyên/2 số thập phân, khớp DB Decimal(12,3)/(12,2). So sánh
  chính xác bằng BigInt. Không dùng double hay tự chuyển đổi tiền/đơn vị.
- Đơn vị catalog gửi `unitId`; đơn vị nhập tay gửi `customUnit`, được lưu riêng
  trên mặt hàng và không bổ sung vào danh mục toàn cục.
- Ngân sách và đơn giá hiển thị đúng dữ liệu, không tính tối ưu ngân sách hoặc
  tổng giả khi các item còn thiếu giá. Budget/price có thể bằng 0 hoặc null.
- Metadata PATCH không gửi `items` vì Backend sẽ thay toàn bộ mặt hàng nếu có
  field này. Phân công dùng route riêng; gỡ phân công gửi `assignedToUserId:null`.
- `ShoppingChange.unchanged()` bỏ field; `.set(null)` xóa field nullable như
  budget/note/price. Giá trị rỗng không được tự biến thành số 0.
- Không có product picker trong Catalog hiện tại. Giữ liên kết đóng gói của
  item khi sửa bình thường; đổi food sẽ gửi `productId:null` và thông báo rõ.
- 409 giữ form và yêu cầu quay lại/tải lại; không tự retry mutation. Khi trở
  về từ form/dialog, detail/list lấy lại dữ liệu server, kể cả form đã gặp lỗi.
- JSON sai shape/enum/decimal là lỗi hiển thị rõ, không fallback dữ liệu giả.

Endpoint sử dụng:

```text
GET/POST /shopping-lists
GET/PATCH/DELETE /shopping-lists/:id
PATCH /shopping-lists/:id/assignee
PATCH /shopping-lists/:id/status
POST /shopping-lists/:id/items
PATCH/DELETE /shopping-lists/:id/items/:itemId
```

Source cuối cùng: `backend/src/shopping/shopping.controller.ts`, DTO/service
cùng module, `backend/src/common/domain/group-domain.service.ts` và Prisma.
Preview gợi ý mua sắm sẽ nối cùng luồng kế hoạch bữa ăn sau CRUD MVP; module
này chưa tự gọi preview để tạo list hoặc thay đổi tồn kho.

## Kiểm tra

Từ `frontend/`:

```powershell
dart format --output=none --set-exit-if-changed lib/features/shopping test/features/shopping
flutter analyze
flutter test
.\tool\test_chrome.ps1 -TestPaths test/features/shopping
.\tool\test_chrome.ps1 -TestPaths test
flutter build web --release
```

Test gồm parse, nullable PATCH, decimal/date, auth/route/query, quyền phân công,
race/dispose, gửi lặp, Catalog picker, CRUD, trạng thái, 409 và mobile/tablet với
bàn phím. API trong test dùng adapter/fixture, không thay cho nghiệm thu DB thật.

Lần bàn giao CRUD ngày 19/12/2026: formatter/analyzer đạt, **102/102 test thông thường
và 102/102 test Chrome đạt** (41 Mua sắm, 38 Tủ lạnh, 20 Catalog, 3 Admin).
Build Web release đạt. Test Chrome dùng `tool/test_chrome.ps1 -TestPaths test`.

Entrypoint production hiện vẫn là Admin. Mua sắm được biên dịch/kiểm tra qua
widget tests, chờ owner app shell đăng ký provider/tab và cấp state nhóm như
trên. Chưa nghiệm thu với API/DB thật hoặc thiết bị mobile.

## Gợi ý mua sắm

ShoppingPage đã có nút mở ShoppingSuggestionsPage, mặc định tuần hiện tại hoặc
khoảng ngày đang lọc. Cần đăng ký ShoppingSuggestionsRepository với ApiClient
chung phía trên Navigator. Kết quả chỉ xem trước, hiển thị tổng cần, tồn được
phân bổ và lượng thiếu theo kế hoạch; không tự tạo danh sách/thêm mặt hàng.
Xem [hướng dẫn gợi ý](../meal_plans/SUGGESTIONS.md) cho DI, contract, cảnh báo
và kết quả kiểm thử chung với Gợi ý món ăn.
