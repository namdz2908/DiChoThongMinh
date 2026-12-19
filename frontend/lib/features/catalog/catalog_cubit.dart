import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import 'catalog_models.dart';

enum CatalogStatus { initial, loading, success, empty, failure }

enum CatalogFailureKind {
  validation,
  unauthorized,
  forbidden,
  notFound,
  conflict,
  server,
  network,
  invalidResponse,
  unknown,
}

@immutable
class CatalogFailure {
  const CatalogFailure(this.kind, this.message);
  final CatalogFailureKind kind;
  final String message;

  factory CatalogFailure.fromError(Object error) {
    if (error is FormatException) {
      return const CatalogFailure(
        CatalogFailureKind.invalidResponse,
        'Dữ liệu danh mục không hợp lệ. Vui lòng thử lại.',
      );
    }
    if (error is ApiException) {
      return switch (error.statusCode) {
        400 => CatalogFailure(CatalogFailureKind.validation, error.message),
        401 => const CatalogFailure(
          CatalogFailureKind.unauthorized,
          'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        ),
        403 => const CatalogFailure(
          CatalogFailureKind.forbidden,
          'Bạn không có quyền xem danh mục này.',
        ),
        404 => const CatalogFailure(
          CatalogFailureKind.notFound,
          'Không tìm thấy danh mục yêu cầu.',
        ),
        409 => const CatalogFailure(
          CatalogFailureKind.conflict,
          'Dữ liệu đã thay đổi. Vui lòng tải lại.',
        ),
        final int status when status >= 500 => const CatalogFailure(
          CatalogFailureKind.server,
          'Máy chủ đang gặp lỗi. Vui lòng thử lại.',
        ),
        null => const CatalogFailure(
          CatalogFailureKind.network,
          'Không kết nối được máy chủ. Kiểm tra mạng và thử lại.',
        ),
        _ => const CatalogFailure(
          CatalogFailureKind.unknown,
          'Không tải được danh mục. Vui lòng thử lại.',
        ),
      };
    }
    if (kDebugMode) debugPrint('Catalog request failed (${error.runtimeType})');
    return const CatalogFailure(
      CatalogFailureKind.unknown,
      'Không tải được danh mục. Vui lòng thử lại.',
    );
  }
}

@immutable
class CatalogState<T> {
  const CatalogState({
    this.status = CatalogStatus.initial,
    this.query = const CatalogQuery(),
    this.result,
    this.failure,
  });

  final CatalogStatus status;
  final CatalogQuery query;
  final PageResult<T>? result;
  final CatalogFailure? failure;
  List<T> get items => result?.items ?? List<T>.empty();
}

class CatalogCubit<T> extends Cubit<CatalogState<T>> {
  CatalogCubit(this._loadPage, {CatalogQuery query = const CatalogQuery()})
    : super(CatalogState(query: query));

  final Future<PageResult<T>> Function(CatalogQuery) _loadPage;
  int _requestId = 0;

  Future<void> load({CatalogQuery? query}) async {
    final request = ++_requestId;
    final nextQuery = query ?? state.query;
    // Keep previous data only for a refresh of the same query.
    final previous = query == null ? state.result : null;
    emit(
      CatalogState(
        status: CatalogStatus.loading,
        query: nextQuery,
        result: previous,
      ),
    );
    try {
      final result = await _loadPage(nextQuery);
      if (isClosed || request != _requestId) return;
      emit(
        CatalogState(
          status: result.items.isEmpty
              ? CatalogStatus.empty
              : CatalogStatus.success,
          query: nextQuery,
          result: result,
        ),
      );
    } catch (error) {
      if (isClosed || request != _requestId) return;
      emit(
        CatalogState(
          status: CatalogStatus.failure,
          query: nextQuery,
          result: previous,
          failure: CatalogFailure.fromError(error),
        ),
      );
    }
  }

  Future<void> search(String value) =>
      load(query: state.query.copyWith(page: 1, search: value.trim()));

  Future<void> filterCategory(String? id) => load(
    query: state.query.copyWith(
      page: 1,
      categoryId: id,
      clearCategory: id == null,
    ),
  );

  Future<void> nextPage() async {
    if (state.status == CatalogStatus.loading ||
        state.result?.hasNextPage != true) {
      return;
    }
    await load(query: state.query.copyWith(page: state.query.page + 1));
  }

  Future<void> previousPage() async {
    if (state.status == CatalogStatus.loading || state.query.page <= 1) return;
    await load(query: state.query.copyWith(page: state.query.page - 1));
  }
}
