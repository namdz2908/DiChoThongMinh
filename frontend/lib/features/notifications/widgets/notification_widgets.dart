import 'package:flutter/material.dart';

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
          Text(notificationTypeLabel(notification.notificationType)),
          Text(
            'Trạng thái gửi: ${notificationStatusLabel(notification.status)}',
          ),
          Text(
            'Tạo lúc: ${formatNotificationTimestamp(notification.createdAt)}',
          ),
          Text(
            notification.sentAt == null
                ? 'Chưa có thời điểm gửi.'
                : 'Gửi lúc: ${formatNotificationTimestamp(notification.sentAt!)}',
          ),
          const SizedBox(height: 12),
          SelectableText(
            notification.body.trim().isEmpty
                ? 'Không có nội dung.'
                : notification.body,
          ),
          const SizedBox(height: 12),
          const Text(
            'Thông tin từ lần tải danh sách gần nhất. Thời gian theo múi giờ thiết bị.',
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Đóng'),
      ),
    ],
  ),
);
