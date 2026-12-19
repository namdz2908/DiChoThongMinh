import 'package:flutter/material.dart';

import '../meal_suggestions_cubit.dart';

class SuggestionErrorPanel extends StatelessWidget {
  const SuggestionErrorPanel({
    super.key,
    required this.failure,
    required this.onRetry,
  });
  final SuggestionFailure failure;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      children: [
        Text(
          failure.message,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        TextButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh),
          label: const Text('Tải lại gợi ý'),
        ),
      ],
    ),
  );
}

class SuggestionWarnings extends StatelessWidget {
  const SuggestionWarnings({super.key, required this.messages});
  final List<String> messages;
  @override
  Widget build(BuildContext context) => messages.isEmpty
      ? const SizedBox.shrink()
      : Card(
          color: Theme.of(context).colorScheme.errorContainer,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Lưu ý về kết quả',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                for (final message in messages)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(message),
                  ),
              ],
            ),
          ),
        );
}

class SuggestionPolicyPanel extends StatelessWidget {
  const SuggestionPolicyPanel({super.key, required this.meal});
  final bool meal;
  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Xem trước — không thay đổi dữ liệu'),
          const Text(
            'Thực phẩm và đơn vị phải trùng khớp; không tự quy đổi đơn vị.',
          ),
          Text(
            meal
                ? 'Bỏ qua lô đã hết hạn; ưu tiên nguyên liệu sắp hết hạn trong 3 ngày. Chưa áp dụng bộ lọc ăn kiêng hoặc dị ứng.'
                : 'Chỉ tính bữa ăn đang lên kế hoạch. Tồn kho được phân bổ theo ngày bữa ăn; lô phải còn hạn đến ngày sử dụng.',
          ),
          const Text(
            'Định lượng được máy chủ làm tròn đến 3 chữ số thập phân. Kết quả không giữ chỗ nguyên liệu trong tủ.',
          ),
        ],
      ),
    ),
  );
}
