import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../recipes/recipes.dart';
import 'meal_plan_models.dart';
import 'meal_suggestions_cubit.dart';
import 'meal_suggestions_models.dart';
import 'meal_suggestions_repository.dart';
import 'widgets/meal_plan_widgets.dart';
import 'widgets/suggestions_widgets.dart';

class MealSuggestionsPage extends StatelessWidget {
  const MealSuggestionsPage({
    super.key,
    required this.access,
    this.onOpenGroups,
    this.initialQuery = const MealSuggestionsQuery(),
  });
  final MealPlanAccess? access;
  final VoidCallback? onOpenGroups;
  final MealSuggestionsQuery initialQuery;
  @override
  Widget build(BuildContext context) {
    final member = access;
    if (member == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Gợi ý món ăn')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'Bạn cần tham gia hoặc tạo nhóm gia đình để xem gợi ý món ăn.',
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
    return _MealSuggestionsScreen(
      key: ValueKey('${member.groupId}:${member.userId}'),
      access: member,
      initialQuery: initialQuery,
    );
  }
}

class _MealSuggestionsScreen extends StatefulWidget {
  const _MealSuggestionsScreen({
    super.key,
    required this.access,
    required this.initialQuery,
  });
  final MealPlanAccess access;
  final MealSuggestionsQuery initialQuery;
  @override
  State<_MealSuggestionsScreen> createState() => _MealSuggestionsScreenState();
}

class _MealSuggestionsScreenState extends State<_MealSuggestionsScreen> {
  final _form = GlobalKey<FormState>();
  late final MealSuggestionsCubit _cubit;
  late final _servings = TextEditingController(
    text: widget.initialQuery.servings,
  );
  late final _max = TextEditingController(
    text: widget.initialQuery.maxResults.toString(),
  );
  @override
  void initState() {
    super.initState();
    _cubit = MealSuggestionsCubit(
      context.read<MealSuggestionsRepository>(),
      query: widget.initialQuery,
    )..load();
  }

  @override
  void dispose() {
    _cubit.close();
    _servings.dispose();
    _max.dispose();
    super.dispose();
  }

  MealSuggestionsQuery? _draft() {
    final max = int.tryParse(_max.text.trim());
    if (max == null ||
        max < 1 ||
        max > 50 ||
        validateSuggestionServings(_servings.text) != null) {
      return null;
    }
    return MealSuggestionsQuery(
      maxResults: max,
      servings: mealEmptyToNull(_servings.text),
    );
  }

  void _submit() {
    if (_form.currentState!.validate()) _cubit.load(query: _draft()!);
  }

  Future<void> _recipe(String id) async {
    await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => RecipeDetailPage(
          id: id,
          access: RecipeAccess(
            groupId: widget.access.groupId,
            userId: widget.access.userId,
          ),
        ),
      ),
    );
    if (mounted) await _cubit.load();
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<MealSuggestionsCubit, MealSuggestionsState>(
    bloc: _cubit,
    builder: (context, state) {
      final loading = state.status == SuggestionsStatus.loading;
      final preview = state.data;
      final dirty = _draft() != state.query;
      return Scaffold(
        appBar: AppBar(
          title: const Text('Gợi ý món ăn'),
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
                            controller: _servings,
                            decoration: const InputDecoration(
                              labelText: 'Khẩu phần gợi ý (tùy chọn)',
                              helperText:
                                  'Để trống để dùng lượng nguyên liệu gốc.',
                            ),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            validator: validateSuggestionServings,
                            onChanged: (_) => setState(() {}),
                          ),
                          TextFormField(
                            controller: _max,
                            decoration: const InputDecoration(
                              labelText: 'Số món tối đa (1–50)',
                            ),
                            keyboardType: TextInputType.number,
                            validator: (value) {
                              final number = int.tryParse(value?.trim() ?? '');
                              return number != null &&
                                      number >= 1 &&
                                      number <= 50
                                  ? null
                                  : 'Nhập số nguyên từ 1 đến 50.';
                            },
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 12),
                          FilledButton(
                            onPressed: loading ? null : _submit,
                            child: const Text('Xem gợi ý món ăn'),
                          ),
                        ],
                      ),
                    ),
                    const SuggestionPolicyPanel(meal: true),
                    if (loading) const LinearProgressIndicator(),
                    if (state.failure != null)
                      SuggestionErrorPanel(
                        failure: state.failure!,
                        onRetry: () => _cubit.load(),
                      ),
                    if (preview != null) ...[
                      Text(
                        'Yêu cầu đã áp dụng: ${state.query.servings == null ? 'lượng nguyên liệu gốc' : '${state.query.servings} khẩu phần'} · tối đa ${state.query.maxResults} món.',
                      ),
                      if (dirty)
                        const Text(
                          'Thông số đã thay đổi; kết quả bên dưới vẫn theo yêu cầu trước. Nhấn Xem gợi ý để cập nhật.',
                        ),
                      if (loading || state.failure != null)
                        const Text(
                          'Đang hiển thị kết quả xem trước cũ, chưa được cập nhật.',
                        ),
                      if (preview.suggestions.isEmpty)
                        const Padding(
                          padding: EdgeInsets.all(20),
                          child: Text('Chưa có công thức phù hợp để gợi ý.'),
                        ),
                      for (final item in preview.suggestions)
                        Card(
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  item.recipeName,
                                  style: Theme.of(context).textTheme.titleLarge,
                                ),
                                Text(recipeScopeLabel(item.scope)),
                                Text(
                                  item.canCookNow
                                      ? 'Đủ nguyên liệu theo xem trước'
                                      : 'Còn thiếu nguyên liệu',
                                ),
                                Text(
                                  'Đáp ứng nguyên liệu: ${item.coveragePercent.toStringAsFixed(1)}%',
                                ),
                                if (item.expiringSoonScore > 0)
                                  const Text(
                                    'Có nguyên liệu sắp hết hạn được ưu tiên',
                                  ),
                                SuggestionWarnings(
                                  messages: item.warnings
                                      .map(mealSuggestionWarning)
                                      .toList(),
                                ),
                                ExpansionTile(
                                  title: const Text('Chi tiết nguyên liệu'),
                                  children: [
                                    for (final ingredient in item.ingredients)
                                      ListTile(
                                        title: Text(
                                          '${ingredient.foodName} (${ingredient.unit})',
                                        ),
                                        subtitle: Text(
                                          'Cần: ${ingredient.requiredAmount}\nTrong tủ: ${ingredient.available}\nThiếu: ${ingredient.missing}',
                                        ),
                                      ),
                                  ],
                                ),
                                TextButton(
                                  onPressed: loading || state.failure != null
                                      ? null
                                      : () => _recipe(item.recipeId),
                                  child: const Text('Xem công thức'),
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
