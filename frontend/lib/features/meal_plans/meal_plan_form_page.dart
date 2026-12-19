import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'meal_plan_cubit.dart';
import 'meal_plan_models.dart';
import 'meal_plan_repository.dart';
import 'widgets/meal_plan_item_dialog.dart';
import 'widgets/meal_plan_widgets.dart';

class MealPlanFormPage extends StatefulWidget {
  const MealPlanFormPage({
    super.key,
    required this.access,
    this.initial,
    this.initialDate,
  });
  final MealPlanAccess access;
  final MealPlan? initial;
  final String? initialDate;
  @override
  State<MealPlanFormPage> createState() => _MealPlanFormPageState();
}

class _MealPlanFormPageState extends State<MealPlanFormPage> {
  final _form = GlobalKey<FormState>();
  final _scroll = ScrollController();
  late final MealPlanActionsCubit _actions;
  late final _date = TextEditingController(
    text:
        widget.initial?.plannedDate ??
        widget.initialDate ??
        mealDateText(DateTime.now()),
  );
  late final _note = TextEditingController(text: widget.initial?.note);
  late MealPeriod _period = widget.initial?.mealPeriod ?? MealPeriod.BREAKFAST;
  late final _originalItems =
      widget.initial?.items.map((item) => item.draft).toList() ??
      <MealPlanItemDraft>[];
  late final _items = List<MealPlanItemDraft>.of(_originalItems);
  String? _localError;
  @override
  void initState() {
    super.initState();
    _actions = MealPlanActionsCubit(
      context.read<MealPlansRepository>(),
      access: widget.access,
    );
  }

  @override
  void dispose() {
    _actions.close();
    _scroll.dispose();
    _date.dispose();
    _note.dispose();
    super.dispose();
  }

  void _report(String message) {
    setState(() => _localError = message);
    _scrollToError();
  }

  void _scrollToError() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _scroll.hasClients) {
        _scroll.animateTo(
          0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _item(bool recipe, [int? index]) async {
    final result = await showMealPlanItemDialog(
      context,
      access: widget.access,
      recipe: recipe,
      initial: index == null ? null : _items[index],
    );
    if (!mounted || result == null) return;
    setState(() {
      if (index == null) {
        _items.add(result);
      } else {
        _items[index] = result;
      }
      _localError = null;
    });
  }

  void _move(int from, int to) => setState(() {
    final item = _items.removeAt(from);
    _items.insert(to, item);
  });
  Future<void> _save() async {
    if (_actions.state.isSubmitting ||
        _actions.state.failure?.requiresReload == true ||
        !_form.currentState!.validate()) {
      return;
    }
    final initial = widget.initial;
    final changedItems = !sameMealItems(_originalItems, _items);
    if ((initial == null || changedItems) &&
        _items.any(
          (item) =>
              !mealFoodAvailable(item, widget.access.groupId) ||
              (item.recipe?.groupId != null &&
                  item.recipe!.groupId != widget.access.groupId),
        )) {
      _report(
        'Thay hoặc bỏ món có thực phẩm/công thức không còn khả dụng cho nhóm.',
      );
      return;
    }
    final inputs = [
      for (var i = 0; i < _items.length; i++) _items[i].toInput(i),
    ];
    setState(() => _localError = null);
    bool saved;
    if (initial == null) {
      saved = await _actions.create(
        CreateMealPlan(
          plannedDate: _date.text.trim(),
          mealPeriod: _period,
          note: mealEmptyToNull(_note.text),
          items: inputs,
        ),
      );
    } else {
      final patch = UpdateMealPlan(
        plannedDate: _date.text.trim() == initial.plannedDate
            ? null
            : _date.text.trim(),
        mealPeriod: _period == initial.mealPeriod ? null : _period,
        note: _note.text == (initial.note ?? '')
            ? const MealPlanChange.unchanged()
            : MealPlanChange.set(mealEmptyToNull(_note.text)),
        items: changedItems ? inputs : null,
      );
      if (patch.plannedDate == null &&
          patch.mealPeriod == null &&
          !patch.note.changed &&
          patch.items == null) {
        Navigator.pop(context);
        return;
      }
      saved = await _actions.update(initial, patch);
    }
    if (!mounted) return;
    if (saved) {
      Navigator.pop(context, _actions.state.savedPlan);
    } else if (_actions.state.failure != null) {
      _scrollToError();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.initial != null && !widget.access.canChange(widget.initial!)) {
      return Scaffold(
        appBar: AppBar(title: const Text('Kế hoạch bữa ăn')),
        body: const Center(
          child: Text(
            'Chỉ kế hoạch đang lên kế hoạch của nhóm hiện tại mới được sửa.',
          ),
        ),
      );
    }
    return BlocBuilder<MealPlanActionsCubit, MealActionState>(
      bloc: _actions,
      builder: (context, state) {
        final busy = state.isSubmitting;
        return PopScope(
          canPop: !busy,
          child: Scaffold(
            appBar: AppBar(
              title: Text(
                widget.initial == null
                    ? 'Tạo kế hoạch bữa ăn'
                    : 'Sửa kế hoạch bữa ăn',
              ),
            ),
            body: SafeArea(
              child: SingleChildScrollView(
                controller: _scroll,
                padding: const EdgeInsets.all(16),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 720),
                    child: Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (busy) const LinearProgressIndicator(),
                          if (state.failure != null)
                            MealErrorPanel(failure: state.failure!),
                          if (state.failure?.requiresReload == true)
                            OutlinedButton(
                              onPressed: busy
                                  ? null
                                  : () => Navigator.pop(context),
                              child: const Text('Quay lại để tải dữ liệu mới'),
                            ),
                          if (_localError != null)
                            Text(
                              _localError!,
                              style: TextStyle(
                                color: Theme.of(context).colorScheme.error,
                              ),
                            ),
                          MealDateField(
                            controller: _date,
                            enabled: !busy,
                            onChanged: () {},
                          ),
                          DropdownButtonFormField<MealPeriod>(
                            initialValue: _period,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Bữa ăn',
                            ),
                            items: MealPeriod.values
                                .map(
                                  (period) => DropdownMenuItem(
                                    value: period,
                                    child: Text(mealPeriodLabel(period)),
                                  ),
                                )
                                .toList(),
                            onChanged: busy
                                ? null
                                : (period) {
                                    if (period != null) {
                                      setState(() => _period = period);
                                    }
                                  },
                          ),
                          TextFormField(
                            controller: _note,
                            enabled: !busy,
                            decoration: const InputDecoration(
                              labelText: 'Ghi chú kế hoạch',
                            ),
                            maxLength: 2000,
                            minLines: 2,
                            maxLines: 4,
                            validator: (value) =>
                                (value?.trim().length ?? 0) > 2000
                                ? 'Tối đa 2000 ký tự.'
                                : null,
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              'Các món',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          if (_items.isEmpty)
                            const Text('Chưa có món trong kế hoạch.'),
                          for (var i = 0; i < _items.length; i++)
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(8),
                                child: Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    Text(_items[i].name),
                                    Text(mealItemAmount(_items[i])),
                                    if (_items[i].food?.isActive == false)
                                      const Text('Thực phẩm đã ngừng sử dụng'),
                                    if (_items[i].note != null)
                                      Text(_items[i].note!),
                                    Wrap(
                                      children: [
                                        TextButton(
                                          onPressed: busy
                                              ? null
                                              : () => _item(
                                                  _items[i].recipe != null,
                                                  i,
                                                ),
                                          child: const Text('Sửa món'),
                                        ),
                                        IconButton(
                                          tooltip: 'Đưa lên',
                                          onPressed: busy || i == 0
                                              ? null
                                              : () => _move(i, i - 1),
                                          icon: const Icon(Icons.arrow_upward),
                                        ),
                                        IconButton(
                                          tooltip: 'Đưa xuống',
                                          onPressed:
                                              busy || i == _items.length - 1
                                              ? null
                                              : () => _move(i, i + 1),
                                          icon: const Icon(
                                            Icons.arrow_downward,
                                          ),
                                        ),
                                        IconButton(
                                          tooltip: 'Bỏ món',
                                          onPressed: busy
                                              ? null
                                              : () => setState(
                                                  () => _items.removeAt(i),
                                                ),
                                          icon: const Icon(
                                            Icons.delete_outline,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          Wrap(
                            spacing: 8,
                            children: [
                              OutlinedButton.icon(
                                onPressed: busy ? null : () => _item(false),
                                icon: const Icon(Icons.add),
                                label: const Text('Thêm thực phẩm'),
                              ),
                              OutlinedButton.icon(
                                onPressed: busy ? null : () => _item(true),
                                icon: const Icon(Icons.menu_book),
                                label: const Text('Thêm công thức'),
                              ),
                            ],
                          ),
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              'Lượng nguyên liệu của món từ công thức được tính theo công thức hiện tại khi hoàn tất bữa ăn.',
                            ),
                          ),
                          FilledButton(
                            onPressed:
                                busy || state.failure?.requiresReload == true
                                ? null
                                : _save,
                            child: Text(busy ? 'Đang lưu...' : 'Lưu kế hoạch'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
