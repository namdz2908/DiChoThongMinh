import 'package:flutter/material.dart';

import '../meal_plan_cubit.dart';
import '../meal_plan_models.dart';

class MealErrorPanel extends StatelessWidget {
  const MealErrorPanel({super.key, required this.failure, this.onRetry});
  final MealFailure failure;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      children: [
        Text(
          failure.message,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        if (onRetry != null)
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Tải lại'),
          ),
      ],
    ),
  );
}

String? mealEmptyToNull(String text) =>
    text.trim().isEmpty ? null : text.trim();
String mealItemAmount(MealPlanItemDraft item) => item.food != null
    ? '${item.quantity} ${item.unit!.abbreviation}'
    : item.servings == null
    ? 'Theo lượng nguyên liệu gốc của công thức'
    : '${item.servings} khẩu phần';
bool mealFoodAvailable(MealPlanItemDraft item, String groupId) =>
    item.food == null ||
    (item.food!.isActive &&
        (item.food!.groupId == null || item.food!.groupId == groupId));

class MealDateField extends StatelessWidget {
  const MealDateField({
    super.key,
    required this.controller,
    required this.onChanged,
    this.enabled = true,
  });
  final TextEditingController controller;
  final VoidCallback onChanged;
  final bool enabled;
  Future<void> _pick(BuildContext context) async {
    final date = await showDatePicker(
      context: context,
      initialDate: mealValidDate(controller.text)
          ? DateTime.parse(controller.text)
          : DateTime.now(),
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
      helpText: 'Chọn ngày bữa ăn',
      cancelText: 'Hủy',
      confirmText: 'Chọn',
    );
    if (context.mounted && date != null) {
      controller.text = mealDateText(date);
      onChanged();
    }
  }

  @override
  Widget build(BuildContext context) => TextFormField(
    controller: controller,
    enabled: enabled,
    decoration: InputDecoration(
      labelText: 'Ngày dự kiến',
      hintText: 'YYYY-MM-DD',
      suffixIcon: IconButton(
        tooltip: 'Chọn ngày',
        onPressed: enabled ? () => _pick(context) : null,
        icon: const Icon(Icons.calendar_month),
      ),
    ),
    onChanged: (_) => onChanged(),
    validator: (value) => mealValidDate(value?.trim() ?? '')
        ? null
        : 'Nhập ngày hợp lệ theo YYYY-MM-DD.',
  );
}
