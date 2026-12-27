import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../core/api_client.dart';
import '../features/admin/admin_cubit.dart';
import '../features/admin/admin_models.dart';
import '../features/admin/admin_repository.dart';
import '../features/advanced/advanced_page.dart';
import '../features/auth/auth_cubit.dart';
import '../features/auth/auth_repository.dart';
import '../features/catalog/catalog.dart';

class AdminShell extends StatefulWidget {
  const AdminShell({super.key, required this.admin});

  final AuthenticatedUser? admin;

  @override
  State<AdminShell> createState() => _AdminShellState();
}

class _AdminShellState extends State<AdminShell> {
  Timer? _searchTimer;

  @override
  void dispose() {
    _searchTimer?.cancel();
    super.dispose();
  }

  void _selectSection(AdminSection section, {bool closeDrawer = false}) {
    _searchTimer?.cancel();
    context.read<AdminCubit>().load(section);
    if (closeDrawer && Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  void _search(String value, AdminSection section) {
    _searchTimer?.cancel();
    _searchTimer = Timer(
      const Duration(milliseconds: 350),
      () => context.read<AdminCubit>().load(section, search: value),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final isWide = constraints.maxWidth >= 980;
      final state = context.watch<AdminCubit>().state;
      final selected = state.section;
      return Scaffold(
        appBar: isWide
            ? null
            : AppBar(
                title: const Text('Quản trị hệ thống'),
                backgroundColor: Colors.white,
              ),
        drawer: isWide
            ? null
            : Drawer(
                child: SafeArea(
                  child: _SideNavigation(
                    selected: selected,
                    onSelected: (section) =>
                        _selectSection(section, closeDrawer: true),
                    admin: widget.admin,
                  ),
                ),
              ),
        body: Row(
          children: [
            if (isWide)
              SizedBox(
                width: 252,
                child: _SideNavigation(
                  selected: selected,
                  onSelected: _selectSection,
                  admin: widget.admin,
                ),
              ),
            Expanded(
              child: Column(
                children: [
                  if (isWide) _TopBar(admin: widget.admin, onLogout: _logout),
                  Expanded(
                    child: _PageContent(
                      section: selected,
                      state: state,
                      onRefresh: () => context.read<AdminCubit>().load(
                        selected,
                        search: state.search,
                      ),
                      onSearch: (value) => _search(value, selected),
                      onPageChanged: (page) => context.read<AdminCubit>().load(
                        selected,
                        search: state.search,
                        page: page,
                      ),
                      onCreate: _create,
                      onNavigate: _selectSection,
                      onEditCategory: _editCategory,
                      onDeleteCategory: _deleteCategory,
                      onEditFood: _editFood,
                      onDeleteFood: _deleteFood,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        bottomNavigationBar: isWide
            ? null
            : SafeArea(
                top: false,
                child: _MobileAccountBar(
                  admin: widget.admin,
                  onLogout: _logout,
                ),
              ),
      );
    },
  );

  Future<void> _logout() async {
    await context.read<AuthCubit>().logout();
  }

  Future<void> _create(AdminSection section) async {
    switch (section) {
      case AdminSection.categories:
        await _showCategoryDialog();
        break;
      case AdminSection.foods:
        await _showFoodDialog();
        break;
      case AdminSection.overview:
      case AdminSection.users:
        break;
    }
  }

  Future<void> _editCategory(FoodCategory category) =>
      _showCategoryDialog(category: category);

  Future<void> _deleteCategory(FoodCategory category) async {
    final confirmed = await _confirmDelete(
      context,
      title: 'Xóa danh mục?',
      message:
          'Danh mục “${category.name}” sẽ bị xóa nếu không còn được sử dụng.',
    );
    if (confirmed == true && mounted) {
      await context.read<AdminCubit>().deleteCategory(category.id);
    }
  }

  Future<void> _editFood(FoodItem food) => _showFoodDialog(food: food);

  Future<void> _deleteFood(FoodItem food) async {
    final confirmed = await _confirmDelete(
      context,
      title: 'Xóa thực phẩm?',
      message: 'Bạn có chắc muốn xóa “${food.name}”?',
    );
    if (confirmed == true && mounted) {
      await context.read<AdminCubit>().deleteFood(food.id);
    }
  }

  Future<void> _showCategoryDialog({FoodCategory? category}) async {
    final controller = TextEditingController(text: category?.name ?? '');
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(category == null ? 'Thêm danh mục' : 'Sửa danh mục'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: controller,
              autofocus: true,
              maxLength: 80,
              decoration: const InputDecoration(labelText: 'Tên danh mục'),
            ),
            BlocBuilder<AdminCubit, AdminState>(
              builder: (context, state) => state.error == null
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        state.error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Hủy'),
          ),
          FilledButton(
            onPressed: () async {
              final name = controller.text.trim();
              if (name.isEmpty) return;
              final cubit = context.read<AdminCubit>();
              final navigator = Navigator.of(dialogContext);
              final saved = await cubit.saveCategory(
                id: category?.id,
                name: name,
              );
              if (!mounted || !navigator.mounted) return;
              if (saved) navigator.pop();
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
    controller.dispose();
  }

  Future<void> _showFoodDialog({FoodItem? food}) async {
    final repository = context.read<AdminRepository>();
    late final List<FoodCategory> categories;
    try {
      categories = (await repository.getCategories(limit: 100)).items;
    } on ApiException catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
      return;
    } on FormatException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Máy chủ trả về dữ liệu không đúng định dạng.'),
          ),
        );
      }
      return;
    }
    if (!mounted) return;
    if (categories.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Cần có ít nhất một danh mục trước khi thêm thực phẩm.',
          ),
        ),
      );
      return;
    }

    final nameController = TextEditingController(text: food?.name ?? '');
    var isActive = food?.isActive ?? true;
    var categoryId = categories.any((item) => item.id == food?.categoryId)
        ? food!.categoryId
        : categories.first.id;
    var unit = food?.defaultUnit;
    var unitError = false;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text(food == null ? 'Thêm thực phẩm' : 'Sửa thực phẩm'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextField(
                  controller: nameController,
                  autofocus: true,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: 'Tên thực phẩm'),
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  initialValue: categoryId,
                  decoration: const InputDecoration(labelText: 'Danh mục'),
                  items: categories
                      .map(
                        (item) => DropdownMenuItem(
                          value: item.id,
                          child: Text(item.name),
                        ),
                      )
                      .toList(),
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => categoryId = value);
                    }
                  },
                ),
                const SizedBox(height: 12),
                UnitInputField(
                  value: unit,
                  onChanged: (value) => setDialogState(() {
                    unit = value;
                    unitError = false;
                  }),
                ),
                if (unitError)
                  Text(
                    'Nhập đơn vị đo hoặc chọn trong danh sách.',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                if (food != null)
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Đang kinh doanh'),
                    value: isActive,
                    onChanged: (value) =>
                        setDialogState(() => isActive = value),
                  ),
                BlocBuilder<AdminCubit, AdminState>(
                  builder: (context, state) => state.error == null
                      ? const SizedBox.shrink()
                      : Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Text(
                            state.error!,
                            style: TextStyle(
                              color: Theme.of(context).colorScheme.error,
                            ),
                          ),
                        ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) return;
                if (unit == null) {
                  setDialogState(() => unitError = true);
                  return;
                }
                final cubit = context.read<AdminCubit>();
                final navigator = Navigator.of(dialogContext);
                final saved = await cubit.saveFood(
                  id: food?.id,
                  name: name,
                  categoryId: categoryId,
                  unitId: unit!.id,
                  customUnit: unit!.customUnit,
                  isActive: food == null ? null : isActive,
                );
                if (!mounted || !navigator.mounted) return;
                if (saved) navigator.pop();
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    nameController.dispose();
  }
}

class _SideNavigation extends StatelessWidget {
  const _SideNavigation({
    required this.selected,
    required this.onSelected,
    required this.admin,
  });

  final AdminSection selected;
  final ValueChanged<AdminSection> onSelected;
  final AuthenticatedUser? admin;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      color: Colors.white,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 24, 18, 30),
            child: Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: Icon(
                    Icons.shopping_basket_outlined,
                    color: theme.colorScheme.primary,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Đi Chợ',
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Text(
                        'SMART GROCERY',
                        style: theme.textTheme.labelSmall?.copyWith(
                          letterSpacing: 1.2,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Text(
              'TỔNG QUAN',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(height: 8),
          _NavItem(
            section: AdminSection.overview,
            selected: selected,
            icon: Icons.grid_view_rounded,
            label: 'Tổng quan',
            onTap: onSelected,
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 22, 18, 8),
            child: Text(
              'QUẢN LÝ',
              style: theme.textTheme.labelSmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
                letterSpacing: 1.1,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          _NavItem(
            section: AdminSection.users,
            selected: selected,
            icon: Icons.people_outline_rounded,
            label: 'Tài khoản',
            onTap: onSelected,
          ),
          _NavItem(
            section: AdminSection.categories,
            selected: selected,
            icon: Icons.category_outlined,
            label: 'Danh mục thực phẩm',
            onTap: onSelected,
          ),
          _NavItem(
            section: AdminSection.foods,
            selected: selected,
            icon: Icons.inventory_2_outlined,
            label: 'Thực phẩm dùng chung',
            onTap: onSelected,
          ),
          const Spacer(),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 19,
                  backgroundColor: theme.colorScheme.primary.withValues(
                    alpha: 0.12,
                  ),
                  child: Text(
                    _initials(admin?.email ?? ''),
                    style: TextStyle(
                      color: theme.colorScheme.primary,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        admin?.email ?? 'Quản trị viên',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        'System Admin',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NavItem extends StatelessWidget {
  const _NavItem({
    required this.section,
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final AdminSection section;
  final AdminSection selected;
  final IconData icon;
  final String label;
  final ValueChanged<AdminSection> onTap;

  @override
  Widget build(BuildContext context) {
    final active = selected == section;
    final color = active
        ? Theme.of(context).colorScheme.primary
        : Theme.of(context).colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
      child: ListTile(
        selected: active,
        selectedTileColor: color.withValues(alpha: 0.09),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        leading: Icon(icon, color: color, size: 21),
        title: Text(
          label,
          style: TextStyle(
            color: active ? color : null,
            fontWeight: active ? FontWeight.w700 : FontWeight.w500,
          ),
        ),
        onTap: () => onTap(section),
        dense: true,
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.admin, required this.onLogout});

  final AuthenticatedUser? admin;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) => Container(
    height: 72,
    padding: const EdgeInsets.symmetric(horizontal: 28),
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(bottom: BorderSide(color: Color(0xFFE7ECE9))),
    ),
    child: Row(
      children: [
        const Spacer(),
        const Icon(Icons.verified_user_outlined, size: 19),
        const SizedBox(width: 8),
        Text(
          admin?.email ?? 'Quản trị viên',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: 'Tính năng nâng cao',
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const AdvancedPage())),
          icon: const Icon(Icons.auto_awesome_outlined),
        ),
        IconButton(
          tooltip: 'Đăng xuất',
          onPressed: onLogout,
          icon: const Icon(Icons.logout_rounded),
        ),
      ],
    ),
  );
}

class _MobileAccountBar extends StatelessWidget {
  const _MobileAccountBar({required this.admin, required this.onLogout});

  final AuthenticatedUser? admin;
  final VoidCallback onLogout;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(18, 8, 18, 8),
    color: Colors.white,
    child: Row(
      children: [
        CircleAvatar(radius: 17, child: Text(_initials(admin?.email ?? ''))),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            admin?.email ?? 'Quản trị viên',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        IconButton(
          tooltip: 'Tính năng nâng cao',
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => const AdvancedPage())),
          icon: const Icon(Icons.auto_awesome_outlined),
        ),
        IconButton(
          tooltip: 'Đăng xuất',
          onPressed: onLogout,
          icon: const Icon(Icons.logout_rounded),
        ),
      ],
    ),
  );
}

class _PageContent extends StatelessWidget {
  const _PageContent({
    required this.section,
    required this.state,
    required this.onRefresh,
    required this.onSearch,
    required this.onPageChanged,
    required this.onCreate,
    required this.onNavigate,
    required this.onEditCategory,
    required this.onDeleteCategory,
    required this.onEditFood,
    required this.onDeleteFood,
  });

  final AdminSection section;
  final AdminState state;
  final VoidCallback onRefresh;
  final ValueChanged<String> onSearch;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<AdminSection> onCreate;
  final ValueChanged<AdminSection> onNavigate;
  final ValueChanged<FoodCategory> onEditCategory;
  final ValueChanged<FoodCategory> onDeleteCategory;
  final ValueChanged<FoodItem> onEditFood;
  final ValueChanged<FoodItem> onDeleteFood;

  @override
  Widget build(BuildContext context) {
    final title = switch (section) {
      AdminSection.overview => 'Tổng quan',
      AdminSection.users => 'Quản lý tài khoản',
      AdminSection.categories => 'Danh mục thực phẩm',
      AdminSection.foods => 'Thực phẩm dùng chung',
    };
    final subtitle = switch (section) {
      AdminSection.overview => 'Theo dõi và quản lý hệ thống Đi Chợ Thông Minh',
      AdminSection.users => 'Quản lý trạng thái và quyền quản trị tài khoản',
      AdminSection.categories => 'Quản lý các nhóm thực phẩm trong hệ thống',
      AdminSection.foods => 'Quản lý danh sách thực phẩm và đơn vị mặc định',
    };
    return RefreshIndicator(
      onRefresh: () async => onRefresh(),
      child: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.headlineSmall
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              if (section == AdminSection.categories ||
                  section == AdminSection.foods)
                FilledButton.icon(
                  onPressed: () => onCreate(section),
                  icon: const Icon(Icons.add, size: 19),
                  label: Text(
                    section == AdminSection.foods
                        ? 'Thêm thực phẩm'
                        : 'Thêm danh mục',
                  ),
                ),
            ],
          ),
          const SizedBox(height: 22),
          if (state.error != null) ...[
            _InlineError(message: state.error!, onRetry: onRefresh),
            const SizedBox(height: 16),
          ],
          if (state.isLoading) const LinearProgressIndicator(minHeight: 2),
          if (section == AdminSection.overview)
            _Overview(stats: state.stats, onSelect: onNavigate)
          else
            _ListPanel(
              section: section,
              state: state,
              onSearch: onSearch,
              onPageChanged: onPageChanged,
              onEditCategory: onEditCategory,
              onDeleteCategory: onDeleteCategory,
              onEditFood: onEditFood,
              onDeleteFood: onDeleteFood,
            ),
        ],
      ),
    );
  }
}

class _Overview extends StatelessWidget {
  const _Overview({required this.stats, required this.onSelect});

  final DashboardStats? stats;
  final ValueChanged<AdminSection> onSelect;

  @override
  Widget build(BuildContext context) {
    final items = <_StatData>[
      _StatData(
        title: 'Tổng tài khoản',
        value: stats?.users,
        icon: Icons.people_outline_rounded,
        color: const Color(0xFF2878C8),
      ),
      _StatData(
        title: 'Tài khoản hoạt động',
        value: stats?.activeUsers,
        icon: Icons.person_outline_rounded,
        color: const Color(0xFF16845B),
      ),
      _StatData(
        title: 'Danh mục',
        value: stats?.categories,
        icon: Icons.category_outlined,
        color: const Color(0xFF9464C4),
      ),
      _StatData(
        title: 'Thực phẩm',
        value: stats?.foods,
        icon: Icons.inventory_2_outlined,
        color: const Color(0xFFE28B36),
      ),
    ];
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = constraints.maxWidth >= 1050
            ? 4
            : constraints.maxWidth >= 650
            ? 2
            : 1;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                mainAxisSpacing: 14,
                crossAxisSpacing: 14,
                mainAxisExtent: 142,
              ),
              itemCount: items.length,
              itemBuilder: (context, index) => _StatCard(data: items[index]),
            ),
            const SizedBox(height: 22),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Truy cập nhanh',
                      style: Theme.of(context).textTheme.titleMedium
                          ?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => onSelect(AdminSection.users),
                          icon: const Icon(Icons.people_outline),
                          label: const Text('Quản lý tài khoản'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => onSelect(AdminSection.categories),
                          icon: const Icon(Icons.category_outlined),
                          label: const Text('Danh mục thực phẩm'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => onSelect(AdminSection.foods),
                          icon: const Icon(Icons.inventory_2_outlined),
                          label: const Text('Thực phẩm dùng chung'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            if (stats != null)
              Text(
                '${stats!.units} đơn vị đo lường trong hệ thống',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _StatData {
  const _StatData({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
  });

  final String title;
  final int? value;
  final IconData icon;
  final Color color;
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.data});

  final _StatData data;

  @override
  Widget build(BuildContext context) => Card(
    child: Padding(
      padding: const EdgeInsets.all(18),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: data.color.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(data.icon, color: data.color),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  data.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  data.value?.toString() ?? '—',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _ListPanel extends StatelessWidget {
  const _ListPanel({
    required this.section,
    required this.state,
    required this.onSearch,
    required this.onPageChanged,
    required this.onEditCategory,
    required this.onDeleteCategory,
    required this.onEditFood,
    required this.onDeleteFood,
  });

  final AdminSection section;
  final AdminState state;
  final ValueChanged<String> onSearch;
  final ValueChanged<int> onPageChanged;
  final ValueChanged<FoodCategory> onEditCategory;
  final ValueChanged<FoodCategory> onDeleteCategory;
  final ValueChanged<FoodItem> onEditFood;
  final ValueChanged<FoodItem> onDeleteFood;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final compact = constraints.maxWidth < 650;
      final heading = Text(
        section == AdminSection.users
            ? 'Tài khoản (${state.total})'
            : section == AdminSection.categories
            ? 'Danh sách danh mục (${state.total})'
            : 'Danh sách thực phẩm (${state.total})',
        style: Theme.of(context).textTheme.titleMedium
            ?.copyWith(fontWeight: FontWeight.w700),
      );
      final search = TextField(
        key: ValueKey('${section.name}:${state.search}'),
        onChanged: onSearch,
        decoration: InputDecoration(
          hintText: 'Tìm kiếm...',
          prefixIcon: const Icon(Icons.search, size: 20),
          isDense: true,
          contentPadding: const EdgeInsets.symmetric(vertical: 10),
          suffixIcon: state.search.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Xóa tìm kiếm',
                  onPressed: () => onSearch(''),
                  icon: const Icon(Icons.close, size: 18),
                ),
        ),
      );
      return Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: compact
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [heading, const SizedBox(height: 12), search],
                    )
                  : Row(
                      children: [
                        Expanded(child: heading),
                        SizedBox(width: 280, child: search),
                      ],
                    ),
            ),
            const Divider(height: 1),
            if (section == AdminSection.users)
              _UsersTable(users: state.users)
            else if (section == AdminSection.categories)
              _CategoriesTable(
                categories: state.categories,
                onEdit: onEditCategory,
                onDelete: onDeleteCategory,
              )
            else
              _FoodsTable(
                foods: state.foods,
                onEdit: onEditFood,
                onDelete: onDeleteFood,
              ),
            if (state.total > adminPageSize)
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(
                      '${(state.page - 1) * adminPageSize + 1}–${state.page * adminPageSize > state.total ? state.total : state.page * adminPageSize} / ${state.total}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    IconButton(
                      tooltip: 'Trang trước',
                      onPressed: state.page > 1
                          ? () => onPageChanged(state.page - 1)
                          : null,
                      icon: const Icon(Icons.chevron_left),
                    ),
                    Text(
                      '${state.page} / ${(state.total + adminPageSize - 1) ~/ adminPageSize}',
                    ),
                    IconButton(
                      tooltip: 'Trang tiếp',
                      onPressed: state.page * adminPageSize < state.total
                          ? () => onPageChanged(state.page + 1)
                          : null,
                      icon: const Icon(Icons.chevron_right),
                    ),
                  ],
                ),
              ),
          ],
        ),
      );
    },
  );
}

class _UsersTable extends StatelessWidget {
  const _UsersTable({required this.users});

  final List<AdminUser> users;

  @override
  Widget build(BuildContext context) {
    if (users.isEmpty) {
      return const _EmptyList(label: 'Không tìm thấy tài khoản.');
    }
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Tài khoản')),
          DataColumn(label: Text('Trạng thái')),
          DataColumn(label: Text('Quyền hệ thống')),
          DataColumn(label: Text('Thao tác')),
        ],
        rows: users
            .map(
              (user) => DataRow(
                cells: [
                  DataCell(
                    SizedBox(
                      width: 250,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.fullName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            user.email,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                  ),
                  DataCell(
                    _StatusBadge(
                      label: user.isActive ? 'Đang hoạt động' : 'Đã khóa',
                      active: user.isActive,
                    ),
                  ),
                  DataCell(
                    Switch.adaptive(
                      value: user.isSystemAdmin,
                      onChanged: user.isActive && user.emailVerifiedAt != null
                          ? (value) => context
                                .read<AdminCubit>()
                                .updateSystemRole(user, value)
                          : null,
                    ),
                  ),
                  DataCell(
                    user.groupRoles.any(
                          (role) => role == 'MEMBER' || role == 'LEADER',
                        )
                        ? const SizedBox.shrink()
                        : TextButton(
                            onPressed: () => context
                                .read<AdminCubit>()
                                .updateUserStatus(user, !user.isActive),
                            child: Text(
                              user.isActive ? 'Vô hiệu hóa' : 'Kích hoạt',
                            ),
                          ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }
}

class _CategoriesTable extends StatelessWidget {
  const _CategoriesTable({
    required this.categories,
    required this.onEdit,
    required this.onDelete,
  });

  final List<FoodCategory> categories;
  final ValueChanged<FoodCategory> onEdit;
  final ValueChanged<FoodCategory> onDelete;

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const _EmptyList(label: 'Chưa có danh mục.');
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Tên danh mục')),
          DataColumn(label: Text('Mô tả')),
          DataColumn(label: Text('Thao tác')),
        ],
        rows: categories
            .map(
              (category) => DataRow(
                cells: [
                  DataCell(
                    SizedBox(
                      width: 260,
                      child: Text(
                        category.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  DataCell(
                    SizedBox(
                      width: 300,
                      child: Text(
                        category.description ?? '—',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  DataCell(
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Chỉnh sửa',
                          onPressed: () => onEdit(category),
                          icon: const Icon(Icons.edit_outlined, size: 19),
                        ),
                        IconButton(
                          tooltip: 'Xóa',
                          onPressed: () => onDelete(category),
                          icon: const Icon(Icons.delete_outline, size: 19),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }
}

class _FoodsTable extends StatelessWidget {
  const _FoodsTable({
    required this.foods,
    required this.onEdit,
    required this.onDelete,
  });

  final List<FoodItem> foods;
  final ValueChanged<FoodItem> onEdit;
  final ValueChanged<FoodItem> onDelete;

  @override
  Widget build(BuildContext context) {
    if (foods.isEmpty) return const _EmptyList(label: 'Chưa có thực phẩm.');
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        columns: const [
          DataColumn(label: Text('Tên thực phẩm')),
          DataColumn(label: Text('Danh mục')),
          DataColumn(label: Text('Đơn vị')),
          DataColumn(label: Text('Trạng thái')),
          DataColumn(label: Text('Thao tác')),
        ],
        rows: foods
            .map(
              (food) => DataRow(
                cells: [
                  DataCell(
                    SizedBox(
                      width: 230,
                      child: Text(
                        food.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ),
                  DataCell(Text(food.categoryName)),
                  DataCell(Text(food.unitName)),
                  DataCell(
                    _StatusBadge(
                      label: food.isActive ? 'Đang bán' : 'Ngừng bán',
                      active: food.isActive,
                    ),
                  ),
                  DataCell(
                    Row(
                      children: [
                        IconButton(
                          tooltip: 'Chỉnh sửa',
                          onPressed: () => onEdit(food),
                          icon: const Icon(Icons.edit_outlined, size: 19),
                        ),
                        IconButton(
                          tooltip: 'Xóa',
                          onPressed: () => onDelete(food),
                          icon: const Icon(Icons.delete_outline, size: 19),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            )
            .toList(),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.label, required this.active});

  final String label;
  final bool active;

  @override
  Widget build(BuildContext context) {
    final color = active ? const Color(0xFF16845B) : const Color(0xFF737D78);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _EmptyList extends StatelessWidget {
  const _EmptyList({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 50, horizontal: 20),
    child: Column(
      children: [
        Icon(
          Icons.inbox_outlined,
          size: 36,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
        const SizedBox(height: 10),
        Text(label, style: Theme.of(context).textTheme.bodyMedium),
      ],
    ),
  );
}

class _InlineError extends StatelessWidget {
  const _InlineError({required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.errorContainer,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      children: [
        Expanded(
          child: Text(
            message,
            style: TextStyle(
              color: Theme.of(context).colorScheme.onErrorContainer,
            ),
          ),
        ),
        TextButton(onPressed: onRetry, child: const Text('Thử lại')),
      ],
    ),
  );
}

Future<bool?> _confirmDelete(
  BuildContext context, {
  required String title,
  required String message,
}) => showDialog<bool>(
  context: context,
  builder: (context) => AlertDialog(
    title: Text(title),
    content: Text(message),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Hủy'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Xóa'),
      ),
    ],
  ),
);

String _initials(String email) {
  if (email.isEmpty) return 'A';
  return email.trim().characters.first.toUpperCase();
}
