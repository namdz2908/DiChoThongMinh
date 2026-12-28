import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/theme/app_theme.dart';
import 'notification_cubit.dart';
import 'notification_models.dart';
import 'notification_repository.dart';
import 'widgets/notification_widgets.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({
    super.key,
    required this.userId,
    this.onOpenLogin,
    this.initialQuery = const NotificationQuery(
      status: NotificationDeliveryStatus.SENT,
    ),
  });

  /// Shared authenticated identity, used to reset UI. Never sent as a query target.
  final String? userId;
  final VoidCallback? onOpenLogin;
  final NotificationQuery initialQuery;
  @override
  Widget build(BuildContext context) {
    final id = userId;
    if (id == null || id.trim().isEmpty) {
      return Scaffold(
        appBar: AppBar(title: const Text('Thông báo')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const CircleAvatar(
                  radius: 30,
                  backgroundColor: AppColors.leaf,
                  foregroundColor: AppColors.forest,
                  child: Icon(Icons.notifications_none_rounded, size: 28),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Đăng nhập để xem thông báo của bạn.',
                  textAlign: TextAlign.center,
                ),
                if (onOpenLogin != null) ...[
                  const SizedBox(height: 16),
                  FilledButton(
                    style: FilledButton.styleFrom(shape: const StadiumBorder()),
                    onPressed: onOpenLogin,
                    child: const Text('Đăng nhập'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
    }
    return _NotificationsScreen(key: ValueKey(id), initialQuery: initialQuery);
  }
}

class _NotificationsScreen extends StatefulWidget {
  const _NotificationsScreen({super.key, required this.initialQuery});
  final NotificationQuery initialQuery;
  @override
  State<_NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<_NotificationsScreen> {
  final _form = GlobalKey<FormState>();
  late final NotificationsCubit _cubit;
  late final _type = TextEditingController(
    text: widget.initialQuery.typeFilter,
  );
  late NotificationDeliveryStatus? _status = widget.initialQuery.status;
  @override
  void initState() {
    super.initState();
    _cubit = NotificationsCubit(
      context.read<NotificationsRepository>(),
      query: widget.initialQuery,
    )..load();
  }

  @override
  void dispose() {
    _cubit.close();
    _type.dispose();
    super.dispose();
  }

  NotificationQuery _draft() => NotificationQuery(
    pageSize: _cubit.state.query.pageSize,
    status: _status,
    notificationType: _type.text,
  );
  void _filter() {
    if (_form.currentState!.validate()) _cubit.load(query: _draft());
  }

  void _clear() {
    setState(() {
      _status = NotificationDeliveryStatus.SENT;
      _type.clear();
    });
    _form.currentState!.validate();
    _cubit.load(
      query: NotificationQuery(
        pageSize: _cubit.state.query.pageSize,
        status: NotificationDeliveryStatus.SENT,
      ),
    );
  }

  InputDecoration _editorialInputDecoration({
    required String labelText,
    required IconData icon,
    String? hintText,
  }) {
    const underline = UnderlineInputBorder(
      borderSide: BorderSide(color: AppColors.border, width: 1.2),
    );
    return InputDecoration(
      labelText: labelText,
      hintText: hintText,
      filled: false,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      prefixIcon: Icon(icon, size: 20, color: AppColors.forest),
      prefixIconConstraints: const BoxConstraints(minWidth: 36, minHeight: 36),
      labelStyle: const TextStyle(
        color: AppColors.muted,
        fontSize: 13,
        fontWeight: FontWeight.w600,
      ),
      floatingLabelStyle: const TextStyle(
        color: AppColors.forest,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
      hintStyle: TextStyle(
        color: AppColors.muted.withValues(alpha: 0.72),
        fontSize: 14,
      ),
      contentPadding: const EdgeInsets.fromLTRB(0, 10, 0, 12),
      border: underline,
      enabledBorder: underline,
      focusedBorder: const UnderlineInputBorder(
        borderSide: BorderSide(color: AppColors.forest, width: 1.8),
      ),
    );
  }

  Widget _quickTypePill({
    required String label,
    required String code,
    required IconData icon,
  }) {
    final selected = _type.text.trim() == code;
    return ActionChip(
      avatar: Icon(
        icon,
        size: 16,
        color: selected ? Colors.white : AppColors.forest,
      ),
      label: Text(
        label,
        style: TextStyle(
          color: selected ? Colors.white : AppColors.ink,
          fontSize: 13,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        ),
      ),
      backgroundColor: selected ? AppColors.forest : Colors.white,
      side: BorderSide(color: selected ? AppColors.forest : AppColors.border),
      shape: const StadiumBorder(),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
      onPressed: () => setState(() => _type.text = code),
    );
  }

  @override
  Widget build(
    BuildContext context,
  ) => BlocBuilder<NotificationsCubit, NotificationsState>(
    bloc: _cubit,
    builder: (context, state) {
      final loading = state.status == NotificationsStatus.loading;
      final data = state.data;
      final items = data?.items ?? const <NotificationRecord>[];
      final draft = _draft();
      final dirty =
          draft.status != state.query.status ||
          draft.typeFilter != state.query.typeFilter;
      final theme = Theme.of(context);
      return Scaffold(
        appBar: AppBar(
          title: const Text('Thông báo'),
          actions: [
            IconButton(
              tooltip: 'Tải lại thông báo',
              onPressed: loading ? null : () => _cubit.load(),
              icon: const Icon(Icons.refresh),
            ),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: () => _cubit.load(),
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Thông báo đã nhận',
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: AppColors.ink,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Các thông báo gửi tới tài khoản của bạn. Mở một thông báo để đánh dấu đã đọc.',
                      style: theme.textTheme.bodyMedium?.copyWith(
                        color: AppColors.muted,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 22),
                    Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DropdownButtonFormField<NotificationDeliveryStatus>(
                            key: ValueKey(_status),
                            initialValue: _status,
                            isExpanded: true,
                            icon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: AppColors.muted,
                            ),
                            decoration: _editorialInputDecoration(
                              labelText: 'Trạng thái gửi',
                              icon: Icons.mark_email_read_outlined,
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('Tất cả trạng thái gửi'),
                              ),
                              ...NotificationDeliveryStatus.values.map(
                                (status) => DropdownMenuItem(
                                  value: status,
                                  child: Text(notificationStatusLabel(status)),
                                ),
                              ),
                            ],
                            onChanged: (status) =>
                                setState(() => _status = status),
                          ),
                          const SizedBox(height: 20),
                          TextFormField(
                            controller: _type,
                            decoration: _editorialInputDecoration(
                              labelText: 'Mã loại thông báo (tùy chọn)',
                              hintText: 'VD: FRIDGE_EXPIRY_DIGEST',
                              icon: Icons.tag_rounded,
                            ),
                            maxLength: 60,
                            validator: (value) =>
                                (value?.trim().length ?? 0) > 60
                                ? 'Mã loại tối đa 60 ký tự.'
                                : null,
                            onChanged: (_) => setState(() {}),
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'Chọn nhanh loại thông báo',
                            style: theme.textTheme.labelMedium?.copyWith(
                              color: AppColors.muted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              _quickTypePill(
                                label: 'Nhắc hạn thực phẩm',
                                code: 'FRIDGE_EXPIRY_DIGEST',
                                icon: Icons.eco_outlined,
                              ),
                              _quickTypePill(
                                label: 'Phân công mua sắm',
                                code: 'SHOPPING_LIST_ASSIGNED',
                                icon: Icons.shopping_bag_outlined,
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          Wrap(
                            spacing: 12,
                            runSpacing: 10,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              FilledButton.icon(
                                style: FilledButton.styleFrom(
                                  shape: const StadiumBorder(),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 22,
                                    vertical: 12,
                                  ),
                                ),
                                onPressed: loading ? null : _filter,
                                icon: const Icon(Icons.tune_rounded, size: 18),
                                label: const Text('Lọc thông báo'),
                              ),
                              TextButton(
                                style: TextButton.styleFrom(
                                  shape: const StadiumBorder(),
                                  foregroundColor: AppColors.forest,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 12,
                                  ),
                                ),
                                onPressed: loading ? null : _clear,
                                child: const Text('Bỏ bộ lọc'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (dirty) ...[
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                        decoration: const BoxDecoration(
                          border: Border(
                            left: BorderSide(
                              color: AppColors.amberInk,
                              width: 3,
                            ),
                          ),
                        ),
                        child: Text(
                          'Bộ lọc đã thay đổi. Nhấn Lọc thông báo để cập nhật.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.amberInk,
                            fontWeight: FontWeight.w600,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                    const Divider(height: 1),
                    const SizedBox(height: 16),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Padding(
                          padding: EdgeInsets.only(top: 2),
                          child: Icon(
                            Icons.filter_list_rounded,
                            size: 16,
                            color: AppColors.muted,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Đang xem: ${state.query.status == null ? 'tất cả trạng thái gửi' : notificationStatusLabel(state.query.status!)} · ${state.query.typeFilter == null ? 'tất cả loại' : notificationTypeLabel(state.query.typeFilter!)}',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: AppColors.muted,
                              fontWeight: FontWeight.w500,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (loading) ...[
                      const SizedBox(height: 12),
                      const LinearProgressIndicator(),
                    ],
                    if (state.failure != null) ...[
                      const SizedBox(height: 12),
                      NotificationErrorPanel(
                        failure: state.failure!,
                        onRetry: () => _cubit.load(),
                      ),
                    ],
                    if (data != null && (loading || state.failure != null)) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
                        decoration: const BoxDecoration(
                          border: Border(
                            left: BorderSide(color: AppColors.muted, width: 3),
                          ),
                        ),
                        child: Text(
                          'Đang hiển thị dữ liệu cũ, chưa được cập nhật.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: AppColors.muted,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                    if (state.status == NotificationsStatus.empty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 40,
                        ),
                        child: Column(
                          children: [
                            const CircleAvatar(
                              radius: 30,
                              backgroundColor: AppColors.leaf,
                              foregroundColor: AppColors.forest,
                              child: Icon(
                                Icons.notifications_off_outlined,
                                size: 28,
                              ),
                            ),
                            const SizedBox(height: 16),
                            Text(
                              'Chưa có thông báo phù hợp.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              'Thử đổi bộ lọc hoặc kiểm tra lại sau khi có nhắc hạn thực phẩm mới.',
                              textAlign: TextAlign.center,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.muted,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (items.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const Divider(height: 1, indent: 56),
                        _NotificationFeedItem(
                          notification: items[i],
                          onTap: () async {
                            if (!items[i].isRead &&
                                items[i].status ==
                                    NotificationDeliveryStatus.SENT) {
                              await _cubit.markAsRead(items[i].id);
                            }
                            if (context.mounted) {
                              await showNotificationContent(context, items[i]);
                            }
                          },
                        ),
                      ],
                    ],
                    const SizedBox(height: 20),
                    const Divider(height: 1),
                    const SizedBox(height: 14),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Trang trước',
                          style: IconButton.styleFrom(
                            shape: const CircleBorder(),
                          ),
                          onPressed: loading || state.query.page <= 1
                              ? null
                              : () => _cubit.goToPage(state.query.page - 1),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 8,
                            ),
                            decoration: const ShapeDecoration(
                              color: Colors.white,
                              shape: StadiumBorder(
                                side: BorderSide(color: AppColors.border),
                              ),
                            ),
                            child: Text(
                              'Trang ${state.query.page}${data == null ? '' : ' · ${data.total} thông báo'}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: AppColors.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton(
                          tooltip: 'Trang sau',
                          style: IconButton.styleFrom(
                            shape: const CircleBorder(),
                          ),
                          onPressed: loading || data?.hasNextPage != true
                              ? null
                              : () => _cubit.goToPage(state.query.page + 1),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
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

class _NotificationFeedItem extends StatelessWidget {
  const _NotificationFeedItem({
    required this.notification,
    required this.onTap,
  });

  final NotificationRecord notification;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final (avatarBg, avatarFg, statusIcon) = switch (notification.status) {
      NotificationDeliveryStatus.PENDING => (
        AppColors.amber,
        AppColors.amberInk,
        Icons.schedule,
      ),
      NotificationDeliveryStatus.SENT => (
        AppColors.leaf,
        AppColors.forest,
        Icons.send_outlined,
      ),
      NotificationDeliveryStatus.FAILED => (
        theme.colorScheme.errorContainer,
        theme.colorScheme.error,
        Icons.error_outline,
      ),
    };

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
      isThreeLine: true,
      leading: CircleAvatar(
        radius: 21,
        backgroundColor: avatarBg,
        foregroundColor: avatarFg,
        child: Icon(statusIcon, size: 20),
      ),
      title: Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(
          notification.title.trim().isEmpty ? 'Thông báo' : notification.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.titleSmall?.copyWith(
            color: AppColors.ink,
            fontWeight: notification.isRead ? FontWeight.w600 : FontWeight.w800,
            height: 1.3,
          ),
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 8,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: ShapeDecoration(
                  color: avatarBg,
                  shape: const StadiumBorder(),
                ),
                child: Text(
                  notificationStatusLabel(notification.status),
                  style: TextStyle(
                    color: avatarFg,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                notificationTypeLabel(notification.notificationType),
                style: theme.textTheme.labelSmall?.copyWith(
                  color: AppColors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            notification.body.trim().isEmpty
                ? 'Không có nội dung.'
                : notification.body,
            maxLines: 3,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: AppColors.ink.withValues(alpha: 0.8),
              height: 1.45,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'Tạo lúc: ${formatNotificationTimestamp(notification.createdAt)}',
            style: theme.textTheme.labelSmall?.copyWith(color: AppColors.muted),
          ),
        ],
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!notification.isRead &&
              notification.status == NotificationDeliveryStatus.SENT)
            const Icon(
              Icons.circle,
              size: 9,
              color: AppColors.forest,
              semanticLabel: 'Chưa đọc',
            ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right, color: AppColors.muted),
        ],
      ),
      onTap: onTap,
    );
  }
}
