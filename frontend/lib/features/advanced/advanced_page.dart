import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'advanced_cubit.dart';
import 'advanced_models.dart';
import 'advanced_repository.dart';

class AdvancedPage extends StatelessWidget {
  const AdvancedPage({
    super.key,
    this.initialTabIndex = 0,
    this.shoppingListId,
    this.budgetAmount,
  });

  final int initialTabIndex;
  final String? shoppingListId;
  final String? budgetAmount;

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    initialIndex: initialTabIndex,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Tính năng thông minh'),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Ngân sách'),
            Tab(text: 'Ăn kiêng'),
            Tab(text: 'Quét mã'),
          ],
        ),
      ),
      body: TabBarView(
        children: [
          _BudgetTab(
            shoppingListId: shoppingListId,
            budgetAmount: budgetAmount,
          ),
          const _MealSuggestionTab(),
          const _BarcodeTab(),
        ],
      ),
    ),
  );
}

class _BudgetTab extends StatefulWidget {
  const _BudgetTab({this.shoppingListId, this.budgetAmount});

  final String? shoppingListId;
  final String? budgetAmount;

  @override
  State<_BudgetTab> createState() => _BudgetTabState();
}

class _BudgetTabState extends State<_BudgetTab> {
  String? _selectedListId;
  List<AdvancedShoppingListOption> _lists = const [];
  bool _loaded = false;
  late final _budgetController = TextEditingController(
    text: widget.budgetAmount ?? '',
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    _selectedListId = widget.shoppingListId;
    context
        .read<AdvancedRepository>()
        .getSelectableShoppingLists()
        .then((lists) {
          if (!mounted) return;
          setState(() {
            _lists = lists;
            if (_selectedListId != null &&
                lists.any((list) => list.id == _selectedListId)) {
              return;
            }
            _selectedListId = lists.isEmpty ? null : lists.first.id;
          });
        })
        .catchError((_) {
          if (mounted) setState(() => _lists = const []);
        });
  }

  @override
  void dispose() {
    _budgetController.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<AdvancedCubit, AdvancedState>(
    builder: (context, state) => ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        const _FeatureIntro(
          icon: Icons.savings_outlined,
          title: 'Chi tiêu hợp lý hơn',
          description: 'Xem trước những mặt hàng trong danh sách có thể mua trong ngân sách. Kết quả không tự thay đổi danh sách.',
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _selectedListId,
          decoration: const InputDecoration(labelText: 'Danh sách mua sắm'),
          items: _lists
              .map(
                (list) =>
                    DropdownMenuItem(value: list.id, child: Text(list.name)),
              )
              .toList(),
          onChanged: (value) => setState(() => _selectedListId = value),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _budgetController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Ngân sách bạn có (VND)',
            prefixIcon: Icon(Icons.payments_outlined),
          ),
          onChanged: (_) => setState(() {}),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: state.isLoading
              ? null
              : _selectedListId == null || _budgetController.text.trim().isEmpty
              ? null
              : () => context.read<AdvancedCubit>().previewBudget(
                  shoppingListId: _selectedListId!,
                  budgetAmount: _budgetController.text.trim(),
                ),
          child: const Text('Tính phương án phù hợp'),
        ),
        if (_selectedListId == null || _budgetController.text.trim().isEmpty)
          const Padding(
            padding: EdgeInsets.only(top: 8),
            child: Text('Chọn danh sách và ngân sách để xem phương án.'),
          ),
        if (state.error != null) ...[
          const SizedBox(height: 12),
          Text(
            state.error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        if (state.budgetPreview != null) ...[
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Chi phí ước tính',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${state.budgetPreview!.estimatedCost} ${state.budgetPreview!.currency}',
                    style: Theme.of(context).textTheme.headlineSmall
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text('Ngân sách còn lại: ${state.budgetPreview!.remaining}'),
                ],
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Có thể mua (${state.budgetPreview!.included.length})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          ...state.budgetPreview!.included.map(
            (item) => ListTile(
              leading: const Icon(Icons.check_circle, color: Color(0xFF16845B)),
              title: Text(item.foodName),
              subtitle: Text('${item.quantity} ${item.unitName}'),
              trailing: Text(item.estimatedCost),
            ),
          ),
          if (state.budgetPreview!.excluded.isNotEmpty)
            Text(
              'Chưa thể đưa vào giỏ (${state.budgetPreview!.excluded.length})',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ...state.budgetPreview!.excluded.map(
            (item) => ListTile(
              leading: const Icon(Icons.remove_circle_outline),
              title: Text(item.foodName),
              subtitle: Text(
                item.reason == 'NO_PRICE'
                    ? 'Chưa có dữ liệu giá'
                    : 'Vượt ngân sách còn lại',
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _MealSuggestionTab extends StatefulWidget {
  const _MealSuggestionTab();

  @override
  State<_MealSuggestionTab> createState() => _MealSuggestionTabState();
}

class _MealSuggestionTabState extends State<_MealSuggestionTab> {
  final _servingsController = TextEditingController();
  List<AdvancedOption> _dietaryTags = const [];
  List<AdvancedOption> _allergens = const [];
  final Set<String> _selectedTagIds = {};
  final Set<String> _selectedAllergenIds = {};
  bool _loaded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_loaded) return;
    _loaded = true;
    final repository = context.read<AdvancedRepository>();
    Future.wait([repository.getDietaryTags(), repository.getAllergens()])
        .then((values) {
          if (!mounted) return;
          setState(() {
            _dietaryTags = values[0];
            _allergens = values[1];
          });
        });
  }

  @override
  void dispose() {
    _servingsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      BlocBuilder<AdvancedCubit, AdvancedState>(
        builder: (context, state) => ListView(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            const _FeatureIntro(
              icon: Icons.eco_outlined,
              title: 'Chọn món hợp với bạn',
              description: 'Lọc công thức theo chế độ ăn và thành phần cần tránh. Để trống bộ lọc để dùng tùy chọn đã lưu nếu tài khoản có thiết lập.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _servingsController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Số khẩu phần',
                prefixIcon: Icon(Icons.people_outline),
              ),
            ),
            const SizedBox(height: 12),
            const Text('Chế độ ăn'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _dietaryTags
                  .map(
                    (option) => FilterChip(
                      label: Text(option.localizedName),
                      selected: _selectedTagIds.contains(option.id),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          _selectedTagIds.add(option.id);
                        } else {
                          _selectedTagIds.remove(option.id);
                        }
                      }),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            const Text('Dị ứng cần tránh'),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: _allergens
                  .map(
                    (option) => FilterChip(
                      label: Text(option.localizedName),
                      selected: _selectedAllergenIds.contains(option.id),
                      onSelected: (selected) => setState(() {
                        if (selected) {
                          _selectedAllergenIds.add(option.id);
                        } else {
                          _selectedAllergenIds.remove(option.id);
                        }
                      }),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
            FilledButton(
              onPressed: state.isLoading
                  ? null
                  : () => context.read<AdvancedCubit>().previewMeals(
                      servings: _servingsController.text,
                      dietaryTagIds: _selectedTagIds.isEmpty
                          ? null
                          : _selectedTagIds.toList(),
                      allergenIds: _selectedAllergenIds.isEmpty
                          ? null
                          : _selectedAllergenIds.toList(),
                    ),
              child: const Text('Tìm món phù hợp'),
            ),
            if (state.error != null) ...[
              const SizedBox(height: 12),
              Text(
                state.error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            if (state.mealPreview != null) ...[
              const SizedBox(height: 16),
              Text(
                'Công thức phù hợp: ${state.mealPreview!.matchedRecipeCount}',
                style: Theme.of(context).textTheme.titleMedium,
              ),
              ...state.mealPreview!.suggestions.map(
                (item) => ListTile(
                  leading: Icon(
                    item.canCookNow
                        ? Icons.restaurant
                        : Icons.inventory_2_outlined,
                  ),
                  title: Text(item.recipeName),
                  subtitle: Text('Bao phủ ${item.coveragePercent}%'),
                ),
              ),
            ],
          ],
        ),
      );
}

class _BarcodeTab extends StatefulWidget {
  const _BarcodeTab();

  @override
  State<_BarcodeTab> createState() => _BarcodeTabState();
}

class _BarcodeTabState extends State<_BarcodeTab> {
  final _barcodeController = TextEditingController();
  bool _hasScanned = false;

  @override
  void dispose() {
    _barcodeController.dispose();
    super.dispose();
  }

  void _lookup(String barcode) {
    final value = barcode.trim();
    if (value.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng quét hoặc nhập mã vạch.')),
      );
      return;
    }
    _hasScanned = true;
    _barcodeController.text = value;
    context.read<AdvancedCubit>().lookupBarcode(value);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<AdvancedCubit, AdvancedState>(
    builder: (context, state) => ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
      children: [
        const _FeatureIntro(
          icon: Icons.qr_code_scanner,
          title: 'Quét mã trên bao bì',
          description: 'Camera nhận diện mã vạch để tra cứu thực phẩm đóng gói trong danh mục.',
        ),
        const SizedBox(height: 12),
        if (!kIsWeb)
          SizedBox(
            height: 250,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: MobileScanner(
                onDetect: (capture) {
                  if (_hasScanned || state.isLoading) return;
                  for (final barcode in capture.barcodes) {
                    final value = barcode.rawValue;
                    if (value != null && value.isNotEmpty) {
                      _lookup(value);
                      break;
                    }
                  }
                },
              ),
            ),
          ),
        if (!kIsWeb) const SizedBox(height: 12),
        TextField(
          controller: _barcodeController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Mã vạch',
            prefixIcon: Icon(Icons.qr_code_2),
          ),
        ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: state.isLoading
              ? null
              : () => _lookup(_barcodeController.text.trim()),
          icon: const Icon(Icons.search),
          label: const Text('Tra cứu thực phẩm'),
        ),
        if (_hasScanned)
          TextButton.icon(
            onPressed: () {
              setState(() {
                _hasScanned = false;
                _barcodeController.clear();
              });
              context.read<AdvancedCubit>().clearBarcodeProduct();
            },
            icon: const Icon(Icons.refresh),
            label: const Text('Quét mã khác'),
          ),
        if (state.error != null) ...[
          const SizedBox(height: 12),
          Text(
            state.error!,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ],
        if (state.barcodeProduct != null) ...[
          const SizedBox(height: 16),
          Card(
            child: ListTile(
              leading: const Icon(Icons.qr_code_2),
              title: Text(state.barcodeProduct!.foodName),
              subtitle: Text(
                '${state.barcodeProduct!.brand ?? 'Không rõ thương hiệu'} • ${state.barcodeProduct!.barcode}',
              ),
            ),
          ),
        ],
      ],
    ),
  );
}

class _FeatureIntro extends StatelessWidget {
  const _FeatureIntro({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(
            backgroundColor: Theme.of(context).colorScheme.primaryContainer,
            child: Icon(icon, color: Theme.of(context).colorScheme.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 4),
                Text(description),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
