# Gợi ý món ăn và gợi ý mua sắm

Triển khai mục 6 của `frontend-implementation-plan.md` theo quy ước trong
`frontend-guidelines.md`. Contract được đối chiếu với DTO, controller và hai
service trong `backend/src/meal-plans/`. Không sửa Backend, main, app shell,
core hoặc dependency manifests.

## Màn hình và tái sử dụng

- `MealPlansPage` có nút **Gợi ý món ăn**, mở `MealSuggestionsPage`.
  Nhập khẩu phần tùy chọn, số kết quả 1–50; hiển thị thứ tự xếp hạng của BE,
  GROUP/COMMON, tỷ lệ đáp ứng nguyên liệu, trạng thái đủ/thiếu và từng nguyên
  liệu cần/trong tủ/thiếu. Không tự sắp xếp hoặc tính lại tỷ lệ, lượng thiếu.
- Nút **Xem công thức** dùng `RecipeDetailPage` đã có, theo quyền của feature
  Công thức. Chỉ việc mở/quay lại không ghi dữ liệu; nếu người dùng chủ động
  sửa/xóa tại màn hình Công thức thì đó là thao tác tường minh của luồng ấy.
  Khi quay về, preview tải lại để phản ánh công thức/tồn kho hiện tại.
- `ShoppingPage` có nút **Gợi ý mua sắm**, mở `ShoppingSuggestionsPage`.
  Khoảng ngày mặc định tuần hiện tại hoặc lấy từ bộ lọc ngày đang chọn của
  ShoppingPage. Có nhập ngày và date-range picker; chỉ bấm Xem gợi ý mới áp
  dụng thay đổi. Kết quả xét các bữa ăn PLANNED trong khoảng này, không tính
  dựa trên trạng thái danh sách mua sắm đang lọc ở trang trước.
- Hiển thị riêng tổng cần, tồn kho **được phân bổ cho kế hoạch** (`availableUsed`)
  và thiếu. Đây không phải tổng tồn kho hiện có; không đổi tên thành “Trong tủ”.
  Dòng cùng thực phẩm nhưng khác unitId vẫn giữ riêng, không tự quy đổi.
- Dùng Catalog JSON boundary, model/scope và detail của Recipes, date-only và
  tuần lịch của Meal Plans, membership của Shopping. Không gọi Catalog để tra
  lại từng tên/unit vì response preview đã cung cấp dữ liệu này.
- Dùng một Cubit đọc chung `SuggestionsLoader<T,Q>` cho hai preview: request id
  chống response cũ, bỏ cập nhật sau dispose, cùng query giữ dữ liệu khi refresh,
  đổi query xóa kết quả trước. Mỗi feature vẫn có repository/cubit/UI riêng.
- Mọi thành viên có nhóm được xem, không yêu cầu Leader/System Admin. Chưa có
  nhóm hiển thị hướng dẫn và không gọi API. Key groupId/userId reset loader và
  draft khi đổi phiên/nhóm; app shell vẫn phải gỡ các route cũ khi logout/đổi nhóm.

## Đăng ký dependencies cho chủ app shell

Giữ các provider Catalog/Recipes/MealPlans/Shopping đang có phía trên Navigator.
Thêm hai repository mới với **ApiClient dùng chung**:

```dart
MultiRepositoryProvider(
  providers: [
    RepositoryProvider<MealSuggestionsRepository>(
      create: (_) => ApiMealSuggestionsRepository(apiClient),
    ),
    RepositoryProvider<ShoppingSuggestionsRepository>(
      create: (_) => ApiShoppingSuggestionsRepository(apiClient),
    ),
  ],
  child: app,
)
```

Public API export qua `features/meal_plans/meal_plans.dart` và
`features/shopping/shopping.dart`. Không khởi tạo Dio hoặc gọi Groups API riêng.
Để mở trực tiếp:

```dart
MealSuggestionsPage(access: mealPlanAccess)
ShoppingSuggestionsPage(membership: shoppingMembership)
```

`access`/`membership` nullable, lấy từ state nhóm dùng chung; có `onOpenGroups`
tùy chọn. Hai trang có `initialQuery` cho caller đặt điều kiện khởi đầu; thay
đổi điều kiện trong trang phải bấm Xem gợi ý. Tải lại/pull refresh dùng **query
đã áp dụng**, giữ draft chưa gửi và ghi rõ kết quả đang thuộc yêu cầu cũ.

## Hợp đồng và giới hạn

- POST `/meal-suggestions/preview`: `{maxResults, servings?}`. Khẩu phần là
  chuỗi dương, cho phép độ chính xác mà DTO preview hỗ trợ; không ép giới hạn
  Decimal(8,2) của bản ghi Meal Plan vào API tính xem trước. Dùng chính chuỗi
  request để ghi điều kiện đã áp dụng; `requestedServings` phản hồi được BE làm
  tròn 2 số lẻ nên có thể khác cách viết request hoặc bằng `0.00` khi rất nhỏ.
- POST `/shopping-suggestions/preview`: `{from,to}` dạng `YYYY-MM-DD`.
  Repository kiểm tra `period` phản hồi khớp request trước khi hiển thị.
- Đây là POST **đọc xem trước**, không có wrapper data/meta hoặc phân trang.
  Lỗi Dio được chuyển qua ApiException chung; 401 refresh theo client chung,
  403 không retry; validation/conflict/server/network/JSON sai có trạng thái
  lỗi và nút tải lại. Không có fixture fallback hoặc retry tự động.
- Quantity phản hồi là chuỗi không âm, tối đa 3 số lẻ, giữ nguyên. Cho phép tổng
  lớn hơn giới hạn từng dòng trong DB. Các số có thể làm tròn về 0 hoặc không
  thỏa đẳng thức cộng/trừ sau làm tròn riêng từng trường; không dùng double
  hoặc BigInt để tính lại thiếu/đủ. coveragePercent/expiringSoonScore là số
  thống kê đúng kiểu BE, kiểm tra hữu hạn và phạm vi phù hợp; score có thể >1.
- Meal preview bỏ lô đã hết hạn và ưu tiên nguyên liệu sắp hết hạn trong 3 ngày;
  matching bằng foodId và lựa chọn đơn vị chính xác (`unitId` hoặc
  `customUnit`). Không áp dụng dietary/allergen trong MVP.
  Không có khẩu phần gốc: BE trả lượng chưa scale kèm warning; UI giữ nguyên
  các lượng và hiển thị cảnh báo, không giả điều chỉnh theo khẩu phần yêu cầu.
- Shopping preview phân bổ lô còn hạn đến ngày từng bữa ăn, chỉ trả dòng thiếu.
  Món/công thức không đủ thông tin có thể bị bỏ qua. Warnings luôn hiển thị,
  kể cả suggestions rỗng; có cảnh báo thì nhắc kết quả có thể chưa đầy đủ,
  không kết luận cả nhóm đã đủ nguyên liệu.
- Cảnh báo được dịch theo ý nghĩa. Warning không nhận diện vẫn hiện thông báo
  cần kiểm tra, không đưa UUID nội bộ hoặc raw server error vào UI.
- Policy phản hồi được parse/kiểm tra theo các chuỗi contract hiện tại. Nếu BE
  đổi policy (kể cả wording), cần rà soát và cập nhật parser + fixture; không
  tiếp tục hiển thị một chính sách cũ dưới kết quả có semantics mới.
- Preview là ảnh chụp dữ liệu lúc đọc, không giữ chỗ/tiêu thụ kho. **Không có
  thao tác tạo/cập nhật list, thêm item, tạo/hoàn tất bữa ăn hoặc trừ tồn kho**
  trong luồng gợi ý. Cần một luồng áp dụng/xác nhận riêng nếu muốn ghi từ gợi ý
  về sau; không tự chuyển lượng tổng hợp vào DTO từng dòng có giới hạn DB.

## Kiểm tra

49 test mới tại `test/features/meal_plans/suggestions_*`,
`meal_suggestions_widgets_test.dart` và
`test/features/shopping/shopping_suggestions_widgets_test.dart`:
schema/query/JWT, không tự gọi mutation, policy thay đổi, tổng lớn và làm tròn,
cảnh báo khi rỗng, request race/dispose, điều kiện draft/applied, mở lại Recipe,
navigation từ trang cũ và layout 320×568 / 1024×768 có bàn phím.

```powershell
dart analyze
flutter test --no-pub
.\tool\test_chrome.ps1 -TestPaths test
flutter build web --release --no-pub
```

Test dùng fake repository/HTTP adapter riêng, không ghi API/DB thật. Chưa
nghiệm thu bằng tài khoản thật hoặc thiết bị mobile; entry hiện tại vẫn là
Admin, chủ app shell cần đăng ký hai provider mới để ghép vào app người dùng.

Kết quả xác minh: formatter 47 file không còn thay đổi; `dart analyze` sạch;
**258/258 test Flutter và 258/258 test Chrome đạt**, gồm 49 test gợi ý mới.
Build web release của entry hiện tại thành công; hai màn hình gợi ý đã được
biên dịch và kiểm tra trên Web qua Chrome widget tests.
