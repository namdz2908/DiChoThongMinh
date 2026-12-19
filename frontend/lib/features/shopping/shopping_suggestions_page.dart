import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../meal_plans/meal_plan_models.dart';
import '../meal_plans/meal_suggestions_cubit.dart';
import '../meal_plans/widgets/suggestions_widgets.dart';
import 'shopping_models.dart';
import 'shopping_suggestions_cubit.dart';
import 'shopping_suggestions_models.dart';
import 'shopping_suggestions_repository.dart';

class ShoppingSuggestionsPage extends StatelessWidget {
  const ShoppingSuggestionsPage({
    super.key,
    required this.membership,
    this.onOpenGroups,
    this.initialQuery,
  });
  final ShoppingMembership? membership;
  final VoidCallback? onOpenGroups;
  final ShoppingSuggestionsQuery? initialQuery;
  @override
  Widget build(BuildContext context) {
    final member = membership;
    if (member == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Gợi ý mua sắm')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Bạn cần tham gia hoặc tạo nhóm gia đình để xem gợi ý mua sắm.',
                ),
                if (onOpenGroups != null)
                  FilledButton(
                    onPressed: onOpenGroups,
                    child: const Text('Mở nhóm gia đình'),
                  ),
              ],
            ),
          ),
        ),
      );
    }
    return _ShoppingSuggestionsScreen(
      key: ValueKey('${member.groupId}:${member.userId}'),
      initialQuery:
          initialQuery ?? ShoppingSuggestionsQuery.thisWeek(DateTime.now()),
    );
  }
}

class _ShoppingSuggestionsScreen extends StatefulWidget {
  const _ShoppingSuggestionsScreen({super.key, required this.initialQuery});
  final ShoppingSuggestionsQuery initialQuery;
  @override
  State<_ShoppingSuggestionsScreen> createState() =>
      _ShoppingSuggestionsScreenState();
}

class _ShoppingSuggestionsScreenState
    extends State<_ShoppingSuggestionsScreen> {
  final _form = GlobalKey<FormState>();
  late final ShoppingSuggestionsCubit _cubit;
  late final _from = TextEditingController(text: widget.initialQuery.from);
  late final _to = TextEditingController(text: widget.initialQuery.to);
  @override
  void initState() {
    super.initState();
    _cubit = ShoppingSuggestionsCubit(
      context.read<ShoppingSuggestionsRepository>(),
      query: widget.initialQuery,
    )..load();
  }

  @override
  void dispose() {
    _cubit.close();
    _from.dispose();
    _to.dispose();
    super.dispose();
  }

  ShoppingSuggestionsQuery _draft() =>
      ShoppingSuggestionsQuery(from: _from.text.trim(), to: _to.text.trim());
  void _submit() {
    if (_form.currentState!.validate()) _cubit.load(query: _draft());
  }

  Future<void> _range() async {
    final query = _draft();
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1),
      lastDate: DateTime(9999, 12, 31),
      initialDateRange:
          mealValidDate(query.from) &&
              mealValidDate(query.to) &&
              query.from.compareTo(query.to) <= 0
          ? DateTimeRange(
              start: DateTime.parse(query.from),
              end: DateTime.parse(query.to),
            )
          : null,
      helpText: 'Khoảng ngày gợi ý mua sắm',
      cancelText: 'Hủy',
      saveText: 'Chọn',
    );
    if (!mounted || range == null) return;
    setState(() {
      _from.text = mealDateText(range.start);
      _to.text = mealDateText(range.end);
    });
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<ShoppingSuggestionsCubit, ShoppingSuggestionsState>(
    bloc: _cubit,
    builder: (context, state) {
      final loading = state.status == SuggestionsStatus.loading;
      final preview = state.data;
      final dirty = _draft() != state.query;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Gợi ý mua sắm'),
          actions: [
            IconButton(
              tooltip: 'Tải lại gợi ý',
              onPressed: loading ? null : () => _cubit.load(),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () => _cubit.load(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 850),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          TextFormField(
                            controller: _from,
                            decoration: const InputDecoration(
                              labelText: 'Từ ngày',
                              hintText: 'YYYY-MM-DD',
                            ),
                            validator: (value) =>
                                mealValidDate(value?.trim() ?? '')
                                ? null
                                : 'Nhập ngày hợp lệ theo YYYY-MM-DD.',
                            onChanged: (_) => setState(() {}),
                          ),
                          TextFormField(
                            controller: _to,
                            decoration: const InputDecoration(
                              labelText: 'Đến ngày',
                              hintText: 'YYYY-MM-DD',
                            ),
                            validator: (value) {
                              final text = value?.trim() ?? '';
                              if (!mealValidDate(text)) {
                                return 'Nhập ngày hợp lệ theo YYYY-MM-DD.';
                              }
                              if (mealValidDate(_from.text.trim()) &&
                                  _from.text.trim().compareTo(text) > 0) {
                                return 'Ngày kết thúc phải từ ngày bắt đầu trở đi.';
                              }
                              return null;
                            },
                            onChanged: (_) => setState(() {}),
                          ),
                          OutlinedButton.icon(
                            onPressed: _range,
                            icon: const Icon(Icons.date_range),
                            label: const Text('Chọn khoảng ngày'),
                          ),
                          FilledButton(
                            onPressed: loading ? null : _submit,
                            child: const Text('Xem gợi ý mua sắm'),
                          ),
                        ],
                      ),
                    ),
                    const SuggestionPolicyPanel(meal: false),
                    if (loading) const LinearProgressIndicator(),
                    if (state.failure != null)
                      SuggestionErrorPanel(
                        failure: state.failure!,
                        onRetry: () => _cubit.load(),
                      ),
                    if (preview != null) ...[
                      Text(
                        'Khoảng ngày đã áp dụng: ${preview.period.from} → ${preview.period.to}',
                      ),
                      if (dirty)
                        const Text(
                          'Khoảng ngày đã thay đổi; kết quả bên dưới vẫn theo yêu cầu trước. Nhấn Xem gợi ý để cập nhật.',
                        ),
                      if (loading || state.failure != null)
                        const Text(
                          'Đang hiển thị kết quả xem trước cũ, chưa được cập nhật.',
                        ),
                      SuggestionWarnings(
                        messages: preview.warnings
                            .map(shoppingSuggestionWarning)
                            .toList(),
                      ),
                      if (preview.warnings.isNotEmpty)
                        const Text(
                          'Kết quả có thể chưa đầy đủ vì một phần nguyên liệu chưa được tính.',
                        ),
                      if (preview.suggestions.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(20),
                          child: Text(
                            'Không có gợi ý mua sắm cho khoảng ngày này. Kết quả chỉ xét bữa ăn đang lên kế hoạch.',
                          ),
                        ),
                      for (final item in preview.suggestions)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  '${item.foodName} (${item.unit})',
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                Text(
                                  'Tổng cần: ${item.requiredAmount} ${item.unit}',
                                ),
                                Text(
                                  'Từ tồn kho đã phân bổ: ${item.availableUsed} ${item.unit}',
                                ),
                                Text(
                                  'Cần mua thêm (làm tròn): ${item.missing} ${item.unit}',
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    },
  );
}
