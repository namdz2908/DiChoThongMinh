class PageResult<T> {
  const PageResult({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.totalPages,
  });

  final List<T> items;
  final int page;
  final int pageSize;
  final int total;
  final int totalPages;

  factory PageResult.fromJson(
    Object? value,
    T Function(Map<String, dynamic>) decode,
  ) {
    final payload = _jsonMap(value);
    final rawItems = payload['data'];
    final meta = _jsonMap(payload['meta']);
    if (rawItems is! List) {
      throw const FormatException('Pagination data is missing');
    }

    final page = _int(meta, 'page');
    final pageSize = meta['pageSize'] ?? meta['limit'];
    if (pageSize is! int) {
      throw const FormatException('Pagination page size is missing');
    }

    return PageResult<T>(
      items: rawItems.map((item) => decode(_jsonMap(item))).toList(),
      page: page,
      pageSize: pageSize,
      total: _int(meta, 'total'),
      totalPages: meta['totalPages'] is int
          ? meta['totalPages'] as int
          : (_int(meta, 'total') + pageSize - 1) ~/ pageSize,
    );
  }
}

Map<String, dynamic> _jsonMap(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) return Map<String, dynamic>.from(value);
  throw const FormatException('Expected an object in API response');
}

int _int(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is int) return value;
  throw FormatException('Missing integer field "$key" in API response');
}
