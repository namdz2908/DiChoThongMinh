import 'package:flutter/material.dart';

import '../../../core/theme/app_theme.dart';
import '../notification_cubit.dart';
import '../notification_models.dart';

String formatNotificationTimestamp(DateTime timestamp) {
  final date = timestamp.toLocal();
  String two(int value) => value.toString().padLeft(2, '0');
  return '${two(date.hour)}:${two(date.minute)} · ${two(date.day)}/${two(date.month)}/${date.year.toString().padLeft(4, '0')}';
}

class NotificationErrorPanel extends StatelessWidget {
  const NotificationErrorPanel({
    super.key,
    required this.failure,
    required this.onRetry,
  });
  final NotificationFailure failure;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
    decoration: BoxDecoration(
      border: Border(
        left: BorderSide(
          color: Theme.of(context).colorScheme.error,
          width: 3,
        ),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          failure.message,
          style: TextStyle(
            color: Theme.of(context).colorScheme.error,
            fontWeight: FontWeight.w600,
            height: 1.4,
          ),
        ),
        const SizedBox(height: 8),
        TextButton.icon(
          style: TextButton.styleFrom(
            shape: const StadiumBorder(),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
          onPressed: onRetry,
          icon: const Icon(Icons.refresh, size: 18),
          label: const Text('Tải lại thông báo'),
        ),
      ],
    ),
  );
}

/// The API has no detail/read-receipt route. Opening only displays this snapshot.
Future<void> showNotificationContent(
  BuildContext context,
  NotificationRecord notification,
) => showDialog<void>(
  context: context,
  builder: (context) => AlertDialog(
    scrollable: true,
    title: Text(
      notification.title.trim().isEmpty ? 'Thông báo' : notification.title,
    ),
    content: SizedBox(
      width: 600,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            notificationTypeLabel(notification.notificationType),
            style: const TextStyle(
              color: AppColors.forest,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Trạng thái gửi: ${notificationStatusLabel(notification.status)}',
          ),
          const SizedBox(height: 4),
          Text(
            'Tạo lúc: ${formatNotificationTimestamp(notification.createdAt)}',
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 4),
          Text(
            notification.sentAt == null
                ? 'Chưa có thời điểm gửi.'
                : 'Gửi lúc: ${formatNotificationTimestamp(notification.sentAt!)}',
            style: const TextStyle(color: AppColors.muted, fontSize: 13),
          ),
          const SizedBox(height: 14),
          const Divider(height: 1),
          const SizedBox(height: 14),
          SelectableText(
            notification.body.trim().isEmpty
                ? 'Không có nội dung.'
                : notification.body,
            style: const TextStyle(height: 1.5),
          ),
          const SizedBox(height: 16),
          const Text(
            'Thông tin từ lần tải danh sách gần nhất. Thời gian theo múi giờ thiết bị.',
            style: TextStyle(color: AppColors.muted, fontSize: 12, height: 1.4),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        style: TextButton.styleFrom(shape: const StadiumBorder()),
        onPressed: () => Navigator.pop(context),
        child: const Text('Đóng'),
      ),
    ],
  ),
);
