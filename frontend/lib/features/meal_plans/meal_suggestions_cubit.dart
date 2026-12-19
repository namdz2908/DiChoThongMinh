import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import 'meal_suggestions_models.dart';
import 'meal_suggestions_repository.dart';

enum SuggestionsStatus { initial, loading, success, empty, failure }

enum SuggestionFailureKind {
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
class SuggestionFailure {
  const SuggestionFailure(this.kind, this.message);
  final SuggestionFailureKind kind;
  final String message;
  factory SuggestionFailure.fromError(Object error) {
    if (error is FormatException) {
      return const SuggestionFailure(
        SuggestionFailureKind.invalidResponse,
        'Dữ liệu gợi ý không hợp lệ hoặc chính sách đã thay đổi. Vui lòng tải lại.',
      );
    }
    if (error is ApiException) {
      return switch (error.statusCode) {
        400 => const SuggestionFailure(
          SuggestionFailureKind.validation,
          'Kiểm tra khẩu phần, số kết quả và khoảng ngày trước khi xem gợi ý.',
        ),
        401 => const SuggestionFailure(
          SuggestionFailureKind.unauthorized,
          'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        ),
        403 => const SuggestionFailure(
          SuggestionFailureKind.forbidden,
          'Bạn không có quyền xem gợi ý cho nhóm này.',
        ),
        404 => const SuggestionFailure(
          SuggestionFailureKind.notFound,
          'Dữ liệu dùng để gợi ý không còn khả dụng. Vui lòng tải lại.',
        ),
        409 => const SuggestionFailure(
          SuggestionFailureKind.conflict,
          'Kế hoạch hoặc tồn kho vừa thay đổi. Vui lòng tải lại gợi ý.',
        ),
        final int code when code >= 500 => const SuggestionFailure(
          SuggestionFailureKind.server,
          'Máy chủ đang gặp lỗi. Vui lòng thử lại.',
        ),
        null => const SuggestionFailure(
          SuggestionFailureKind.network,
          'Không kết nối được máy chủ. Kiểm tra mạng và thử lại.',
        ),
        _ => const SuggestionFailure(
          SuggestionFailureKind.unknown,
          'Không tải được gợi ý. Vui lòng thử lại.',
        ),
      };
    }
    if (kDebugMode) debugPrint('Suggestion read failed (${error.runtimeType})');
    return const SuggestionFailure(
      SuggestionFailureKind.unknown,
      'Không tải được gợi ý. Vui lòng thử lại.',
    );
  }
}

@immutable
class SuggestionsState<T, Q> {
  const SuggestionsState({
    required this.query,
    this.status = SuggestionsStatus.initial,
    this.data,
    this.failure,
  });
  final Q query;
  final SuggestionsStatus status;
  final T? data;
  final SuggestionFailure? failure;
}

/// Both preview endpoints are reads. Reuse their loading/race/error behavior.
class SuggestionsLoader<T, Q> extends Cubit<SuggestionsState<T, Q>> {
  SuggestionsLoader(this._read, Q query, this._empty)
    : super(SuggestionsState(query: query));
  final Future<T> Function(Q) _read;
  final bool Function(T) _empty;
  int _requestId = 0;
  Future<void> load({Q? query}) async {
    if (isClosed) return;
    final next = query ?? state.query;
    final previous = next == state.query ? state.data : null;
    final request = ++_requestId;
    emit(
      SuggestionsState(
        query: next,
        status: SuggestionsStatus.loading,
        data: previous,
      ),
    );
    try {
      final data = await _read(next);
      if (isClosed || request != _requestId) return;
      emit(
        SuggestionsState(
          query: next,
          status: _empty(data)
              ? SuggestionsStatus.empty
              : SuggestionsStatus.success,
          data: data,
        ),
      );
    } catch (error) {
      if (isClosed || request != _requestId) return;
      emit(
        SuggestionsState(
          query: next,
          status: SuggestionsStatus.failure,
          data: previous,
          failure: SuggestionFailure.fromError(error),
        ),
      );
    }
  }
}

typedef MealSuggestionsState =
    SuggestionsState<MealSuggestionsPreview, MealSuggestionsQuery>;

class MealSuggestionsCubit
    extends SuggestionsLoader<MealSuggestionsPreview, MealSuggestionsQuery> {
  MealSuggestionsCubit(
    MealSuggestionsRepository repository, {
    MealSuggestionsQuery query = const MealSuggestionsQuery(),
  }) : super(repository.preview, query, (value) => value.suggestions.isEmpty);
}
