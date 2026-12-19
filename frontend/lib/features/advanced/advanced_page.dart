import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import 'advanced_cubit.dart';

class AdvancedPage extends StatelessWidget {
  const AdvancedPage({super.key});

  @override
  Widget build(BuildContext context) => DefaultTabController(
    length: 3,
    child: Scaffold(
      appBar: AppBar(
        title: const Text('Tính năng nâng cao'),
        bottom: const TabBar(
          tabs: [
            Tab(text: 'Ngân sách'),
            Tab(text: 'Gợi ý bữa ăn'),
            Tab(text: 'Quét barcode'),
          ],
        ),
      ),
      body: const TabBarView(
        children: [_BudgetTab(), _MealSuggestionTab(), _BarcodeTab()],
      ),
    ),
  );
}

class _BudgetTab extends StatefulWidget {
  const _BudgetTab();

  @override
  State<_BudgetTab> createState() => _BudgetTabState();
}

class _BudgetTabState extends State<_BudgetTab> {
  final _listController = TextEditingController();
  final _budgetController = TextEditingController();

  @override
  void dispose() {
    _listController.dispose();
    _budgetController.dispose();
    super.dispose();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<AdvancedCubit, AdvancedState>(
    builder: (context, state) => ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _listController,
          decoration: const InputDecoration(labelText: 'Shopping list ID'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _budgetController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Ngân sách (VND)'),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: state.isLoading
              ? null
              : () => context.read<AdvancedCubit>().previewBudget(
                  shoppingListId: _listController.text.trim(),
                  budgetAmount: _budgetController.text.trim(),
                ),
          child: const Text('Xem trước tối ưu ngân sách'),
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
          Text(
            'Ước tính: ${state.budgetPreview!.estimatedCost} ${state.budgetPreview!.currency}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Text('Còn lại: ${state.budgetPreview!.remaining}'),
          ...state.budgetPreview!.included.map(
            (item) => ListTile(
              leading: const Icon(Icons.check_circle_outline),
              title: Text(item.foodName),
              subtitle: Text('${item.quantity} ${item.unitName}'),
              trailing: Text(item.estimatedCost),
            ),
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
  final _tagController = TextEditingController();
  final _allergenController = TextEditingController();

  @override
  void dispose() {
    _servingsController.dispose();
    _tagController.dispose();
    _allergenController.dispose();
    super.dispose();
  }

  List<String>? _ids(TextEditingController controller) {
    final value = controller.text
        .split(',')
        .map((item) => item.trim())
        .where((item) => item.isNotEmpty)
        .toList();
    return value.isEmpty ? null : value;
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<AdvancedCubit, AdvancedState>(
    builder: (context, state) => ListView(
      padding: const EdgeInsets.all(16),
      children: [
        TextField(
          controller: _servingsController,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Số khẩu phần'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _tagController,
          decoration: const InputDecoration(
            labelText: 'Dietary tag ID, ngăn cách bằng dấu phẩy',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _allergenController,
          decoration: const InputDecoration(
            labelText: 'Allergen ID cần tránh, ngăn cách bằng dấu phẩy',
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: state.isLoading
              ? null
              : () => context.read<AdvancedCubit>().previewMeals(
                  servings: _servingsController.text,
                  dietaryTagIds: _ids(_tagController),
                  allergenIds: _ids(_allergenController),
                ),
          child: const Text('Gợi ý món phù hợp'),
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
          Text('Công thức phù hợp: ${state.mealPreview!.matchedRecipeCount}'),
          ...state.mealPreview!.suggestions.map(
            (item) => ListTile(
              leading: Icon(
                item.canCookNow ? Icons.restaurant : Icons.inventory_2_outlined,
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

  @override
  void dispose() {
    _barcodeController.dispose();
    super.dispose();
  }

  void _lookup(String barcode) {
    _barcodeController.text = barcode;
    context.read<AdvancedCubit>().lookupBarcode(barcode);
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<AdvancedCubit, AdvancedState>(
    builder: (context, state) => ListView(
      padding: const EdgeInsets.all(16),
      children: [
        if (!kIsWeb)
          SizedBox(
            height: 220,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: MobileScanner(
                onDetect: (capture) {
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
          decoration: const InputDecoration(labelText: 'Barcode'),
        ),
        const SizedBox(height: 12),
        FilledButton(
          onPressed: state.isLoading
              ? null
              : () => _lookup(_barcodeController.text.trim()),
          child: const Text('Tra cứu sản phẩm'),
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
