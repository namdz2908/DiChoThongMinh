// Values are delivery states from the backend, not read/unread states.
// ignore_for_file: constant_identifier_names
import 'package:flutter/foundation.dart';

import '../catalog/catalog_models.dart';

enum NotificationDeliveryStatus { PENDING, SENT, FAILED }

String notificationStatusLabel(NotificationDeliveryStatus status) =>
    switch (status) {
      NotificationDeliveryStatus.PENDING => 'Chờ gửi',
      NotificationDeliveryStatus.SENT => 'Đã gửi',
      NotificationDeliveryStatus.FAILED => 'Gửi thất bại',
    };
String notificationTypeLabel(String type) => switch (type) {
  'FRIDGE_EXPIRY_DIGEST' => 'Nhắc hạn thực phẩm',
  'GROUP_DELETED' => 'Nhóm đã bị xóa',
  'SHOPPING_LIST_ASSIGNED' => 'Phân công mua sắm',
  'TEST_PUSH' => 'Thông báo thử',
  _ => 'Loại khác: $type',
};

@immutable
class NotificationRecord {
  const NotificationRecord({
    required this.id,
    required this.groupId,
    required this.notificationType,
    required this.title,
    required this.body,
    required this.status,
    required this.sentAt,
    required this.readAt,
    required this.createdAt,
  });
  final String id;
  final String? groupId;

  /// The API defines a free-form string here, not an enum.
  final String notificationType;
  final String title;
  final String body;
  final NotificationDeliveryStatus status;
  final DateTime? sentAt;
  final DateTime? readAt;
  final DateTime createdAt;
  bool get isRead => readAt != null;

  NotificationRecord copyWith({DateTime? readAt}) => NotificationRecord(
    id: id,
    groupId: groupId,
    notificationType: notificationType,
    title: title,
    body: body,
    status: status,
    sentAt: sentAt,
    readAt: readAt ?? this.readAt,
    createdAt: createdAt,
  );

  factory NotificationRecord.fromJson(Map<String, dynamic> json) {
    final status = NotificationDeliveryStatus.values
        .where((value) => value.name == json['status'])
        .firstOrNull;
    if (status == null ||
        !json.containsKey('groupId') ||
        !json.containsKey('sentAt') ||
        !json.containsKey('readAt')) {
      throw const FormatException('Invalid notification record');
    }
    final group = json['groupId'];
    if (group != null && (group is! String || group.trim().isEmpty)) {
      throw const FormatException('Invalid notification group');
    }
    return NotificationRecord(
      id: _text(json, 'id', nonEmpty: true),
      groupId: group as String?,
      notificationType: _text(json, 'notificationType', nonEmpty: true),
      title: _text(json, 'title'),
      body: _text(json, 'body'),
      status: status,
      sentAt: json['sentAt'] == null
          ? null
          : notificationTimestamp(json['sentAt']),
      readAt: json['readAt'] == null
          ? null
          : notificationTimestamp(json['readAt']),
      createdAt: notificationTimestamp(json['createdAt']),
    );
  }
}

String _text(Map<String, dynamic> json, String key, {bool nonEmpty = false}) {
  final value = json[key];
  if (value is! String || (nonEmpty && value.trim().isEmpty)) {
    throw FormatException('Invalid notification field: $key');
  }
  return value;
}

DateTime notificationTimestamp(Object? value) {
  if (value is! String || value != value.trim()) {
    throw const FormatException('Invalid notification timestamp');
  }
  final match = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})T(\d{2}):(\d{2}):(\d{2})(?:\.\d{1,6})?(Z|[+-](\d{2}):(\d{2}))$',
  ).firstMatch(value);
  if (match == null) {
    throw const FormatException('Invalid notification timestamp');
  }
  final year = int.parse(match[1]!);
  final month = int.parse(match[2]!);
  final day = int.parse(match[3]!);
  final date = DateTime.utc(year, month, day);
  if (year < 1 ||
      date.year != year ||
      date.month != month ||
      date.day != day ||
      int.parse(match[4]!) > 23 ||
      int.parse(match[5]!) > 59 ||
      int.parse(match[6]!) > 59 ||
      (match[8] != null &&
          (int.parse(match[8]!) > 23 || int.parse(match[9]!) > 59))) {
    throw const FormatException('Invalid notification timestamp');
  }
  final result = DateTime.tryParse(value);
  if (result == null) {
    throw const FormatException('Invalid notification timestamp');
  }
  return result;
}

@immutable
class NotificationQuery {
  const NotificationQuery({
    this.page = 1,
    this.pageSize = 20,
    this.status,
    this.notificationType,
  });
  final int page;
  final int pageSize;
  final NotificationDeliveryStatus? status;
  final String? notificationType;
  String? get typeFilter {
    final value = notificationType?.trim();
    return value == null || value.isEmpty ? null : value;
  }

  NotificationQuery atPage(int value) => NotificationQuery(
    page: value,
    pageSize: pageSize,
    status: status,
    notificationType: notificationType,
  );
  Map<String, Object> toQuery() {
    if (page < 1 ||
        pageSize < 1 ||
        pageSize > 100 ||
        (typeFilter?.length ?? 0) > 60) {
      throw const FormatException('Invalid notification query');
    }
    return {
      'page': page,
      'pageSize': pageSize,
      if (status != null) 'status': status!.name,
      'notificationType': ?typeFilter,
    };
  }

  @override
  bool operator ==(Object other) =>
      other is NotificationQuery &&
      page == other.page &&
      pageSize == other.pageSize &&
      status == other.status &&
      typeFilter == other.typeFilter;
  @override
  int get hashCode => Object.hash(page, pageSize, status, typeFilter);
}

PageResult<NotificationRecord> notificationPage(Object? value) {
  final json = catalogJsonObject(value);
  final meta = catalogJsonObject(json['meta']);
  final page = meta['page'];
  final size = meta['pageSize'];
  final total = meta['total'];
  final values = json['data'];
  if (page is! int ||
      page < 1 ||
      size is! int ||
      size < 1 ||
      size > 100 ||
      total is! int ||
      total < 0 ||
      values is! List ||
      values.length > size ||
      values.length > total) {
    throw const FormatException('Invalid notification pagination');
  }
  return PageResult(
    items: values
        .map((item) => NotificationRecord.fromJson(catalogJsonObject(item)))
        .toList(),
    page: page,
    pageSize: size,
    total: total,
  );
}
