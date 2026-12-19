import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'notification_cubit.dart';
import 'notification_models.dart';
import 'notification_repository.dart';
import 'widgets/notification_widgets.dart';

class NotificationsPage extends StatelessWidget {
  const NotificationsPage({
    super.key,
    required this.userId,
    this.onOpenLogin,
    this.initialQuery = const NotificationQuery(),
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
                const Text('Đăng nhập để xem thông báo của bạn.'),
                if (onOpenLogin != null)
                  FilledButton(
                    onPressed: onOpenLogin,
                    child: const Text('Đăng nhập'),
                  ),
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
      _status = null;
      _type.clear();
    });
    _form.currentState!.validate();
    _cubit.load(
      query: NotificationQuery(pageSize: _cubit.state.query.pageSize),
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
      final draft = _draft();
      final dirty =
          draft.status != state.query.status ||
          draft.typeFilter != state.query.typeFilter;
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
            padding: const EdgeInsets.all(16),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text('Lịch sử gửi thông báo'),
                    Form(
                      key: _form,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          DropdownButtonFormField<NotificationDeliveryStatus>(
                            key: ValueKey(_status),
                            initialValue: _status,
                            isExpanded: true,
                            decoration: const InputDecoration(
                              labelText: 'Trạng thái gửi',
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
                          TextFormField(
                            controller: _type,
                            decoration: const InputDecoration(
                              labelText: 'Mã loại thông báo (tùy chọn)',
                              hintText: 'VD: FRIDGE_EXPIRY_DIGEST',
                            ),
                            maxLength: 60,
                            validator: (value) =>
                                (value?.trim().length ?? 0) > 60
                                ? 'Mã loại tối đa 60 ký tự.'
                                : null,
                            onChanged: (_) => setState(() {}),
                          ),
                          Wrap(
                            spacing: 8,
                            children: [
                              ActionChip(
                                label: const Text('Nhắc hạn thực phẩm'),
                                onPressed: () => setState(
                                  () => _type.text = 'FRIDGE_EXPIRY_DIGEST',
                                ),
                              ),
                              ActionChip(
                                label: const Text('Phân công mua sắm'),
                                onPressed: () => setState(
                                  () => _type.text = 'SHOPPING_LIST_ASSIGNED',
                                ),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            children: [
                              FilledButton(
                                onPressed: loading ? null : _filter,
                                child: const Text('Lọc thông báo'),
                              ),
                              TextButton(
                                onPressed: loading ? null : _clear,
                                child: const Text('Bỏ bộ lọc'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    if (dirty)
                      const Text(
                        'Bộ lọc đã thay đổi. Nhấn Lọc thông báo để cập nhật.',
                      ),
                    Text(
                      'Đang xem: ${state.query.status == null ? 'tất cả trạng thái gửi' : notificationStatusLabel(state.query.status!)} · ${state.query.typeFilter == null ? 'tất cả loại' : notificationTypeLabel(state.query.typeFilter!)}',
                    ),
                    if (loading) const LinearProgressIndicator(),
                    if (state.failure != null)
                      NotificationErrorPanel(
                        failure: state.failure!,
                        onRetry: () => _cubit.load(),
                      ),
                    if (data != null && (loading || state.failure != null))
                      const Text(
                        'Đang hiển thị dữ liệu cũ, chưa được cập nhật.',
                      ),
                    if (state.status == NotificationsStatus.empty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Text('Chưa có thông báo phù hợp.'),
                      ),
                    for (final notification
                        in data?.items ?? <NotificationRecord>[])
                      Card(
                        child: ListTile(
                          leading: Icon(switch (notification.status) {
                            NotificationDeliveryStatus.PENDING =>
                              Icons.schedule,
                            NotificationDeliveryStatus.SENT =>
                              Icons.send_outlined,
                            NotificationDeliveryStatus.FAILED =>
                              Icons.error_outline,
                          }),
                          title: Text(
                            notification.title.trim().isEmpty
                                ? 'Thông báo'
                                : notification.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                notificationTypeLabel(
                                  notification.notificationType,
                                ),
                              ),
                              Text(
                                notificationStatusLabel(notification.status),
                              ),
                              Text(
                                notification.body.trim().isEmpty
                                    ? 'Không có nội dung.'
                                    : notification.body,
                                maxLines: 3,
                                overflow: TextOverflow.ellipsis,
                              ),
                              Text(
                                'Tạo lúc: ${formatNotificationTimestamp(notification.createdAt)}',
                              ),
                            ],
                          ),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () =>
                              showNotificationContent(context, notification),
                        ),
                      ),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: 'Trang trước',
                          onPressed: loading || state.query.page <= 1
                              ? null
                              : () => _cubit.goToPage(state.query.page - 1),
                          icon: const Icon(Icons.chevron_left),
                        ),
                        Flexible(
                          child: Text(
                            'Trang ${state.query.page}${data == null ? '' : ' · ${data.total} thông báo'}',
                          ),
                        ),
                        IconButton(
                          tooltip: 'Trang sau',
                          onPressed: loading || data?.hasNextPage != true
                              ? null
                              : () => _cubit.goToPage(state.query.page + 1),
                          icon: const Icon(Icons.chevron_right),
                        ),
                      ],
                    ),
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
