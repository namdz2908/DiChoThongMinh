import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import '../catalog/catalog_models.dart';
import 'fridge_models.dart';
import 'fridge_repository.dart';

enum FridgeStatus { initial, loading, success, empty, failure }

enum FridgeFailureKind {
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
class FridgeFailure {
  const FridgeFailure(this.kind, this.message);
  final FridgeFailureKind kind;
  final String message;
  factory FridgeFailure.fromError(Object error) {
    if (error is FormatException) {
      return const FridgeFailure(
        FridgeFailureKind.invalidResponse,
        'Dữ liệu tủ lạnh không hợp lệ. Vui lòng tải lại.',
      );
    }
    if (error is ApiException) {
      return switch (error.statusCode) {
        400 => FridgeFailure(FridgeFailureKind.validation, error.message),
        401 => const FridgeFailure(
          FridgeFailureKind.unauthorized,
          'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        ),
        403 => const FridgeFailure(
          FridgeFailureKind.forbidden,
          'Bạn không có quyền thực hiện thao tác này.',
        ),
        404 => const FridgeFailure(
          FridgeFailureKind.notFound,
          'Không tìm thấy lô thực phẩm hoặc nhóm. Vui lòng tải lại.',
        ),
        409 => const FridgeFailure(
          FridgeFailureKind.conflict,
          'Tồn kho vừa thay đổi hoặc không đủ. Hãy tải lại trước khi thao tác tiếp.',
        ),
        final int status when status >= 500 => const FridgeFailure(
          FridgeFailureKind.server,
          'Máy chủ đang gặp lỗi. Vui lòng thử lại.',
        ),
        null => const FridgeFailure(
          FridgeFailureKind.network,
          'Không kết nối được máy chủ. Kiểm tra mạng và thử lại.',
        ),
        _ => const FridgeFailure(
          FridgeFailureKind.unknown,
          'Không thực hiện được thao tác. Vui lòng thử lại.',
        ),
      };
    }
    if (kDebugMode) {
      debugPrint('Fridge operation failed (${error.runtimeType})');
    }
    return const FridgeFailure(
      FridgeFailureKind.unknown,
      'Không thực hiện được thao tác. Vui lòng thử lại.',
    );
  }
}

@immutable
class FridgeLoadState<T, Q> {
  const FridgeLoadState({
    required this.query,
    this.status = FridgeStatus.initial,
    this.data,
    this.failure,
  });
  final Q query;
  final FridgeStatus status;
  final T? data;
  final FridgeFailure? failure;
}

class _FridgeLoader<T, Q> extends Cubit<FridgeLoadState<T, Q>> {
  _FridgeLoader(this._read, Q query, this._isEmpty)
    : super(FridgeLoadState(query: query));
  final Future<T> Function(Q) _read;
  final bool Function(T) _isEmpty;
  int _requestId = 0;
  Future<void> load({Q? query}) async {
    if (isClosed) return;
    final requestId = ++_requestId;
    final next = query ?? state.query;
    final previous = query == null ? state.data : null;
    emit(
      FridgeLoadState(
        query: next,
        status: FridgeStatus.loading,
        data: previous,
      ),
    );
    try {
      final data = await _read(next);
      if (isClosed || requestId != _requestId) return;
      emit(
        FridgeLoadState(
          query: next,
          status: _isEmpty(data) ? FridgeStatus.empty : FridgeStatus.success,
          data: data,
        ),
      );
    } catch (error) {
      if (isClosed || requestId != _requestId) return;
      emit(
        FridgeLoadState(
          query: next,
          status: FridgeStatus.failure,
          data: previous,
          failure: FridgeFailure.fromError(error),
        ),
      );
    }
  }
}

typedef FridgeListState = FridgeLoadState<PageResult<FridgeItem>, FridgeQuery>;

class FridgeListCubit
    extends _FridgeLoader<PageResult<FridgeItem>, FridgeQuery> {
  FridgeListCubit(FridgeRepository repository)
    : super(
        repository.getItems,
        const FridgeQuery(),
        (data) => data.items.isEmpty,
      );
  Future<void> goToPage(int page) async {
    if (state.status == FridgeStatus.loading ||
        page < 1 ||
        (page > state.query.page && state.data?.hasNextPage != true)) {
      return;
    }
    await load(query: state.query.atPage(page));
  }
}

typedef FridgeDetailState = FridgeLoadState<FridgeDetail, String>;

class FridgeDetailCubit extends _FridgeLoader<FridgeDetail, String> {
  FridgeDetailCubit(FridgeRepository repository, String id)
    : super(repository.getDetail, id, (_) => false);
}

typedef FridgeOverviewState = FridgeLoadState<FridgeOverview, int>;

class FridgeOverviewCubit extends _FridgeLoader<FridgeOverview, int> {
  FridgeOverviewCubit(FridgeRepository repository)
    : super(
        repository.getOverview,
        3,
        (data) => data.summary.isEmpty && data.expiring.isEmpty,
      );
}

typedef FridgeHistoryState =
    FridgeLoadState<PageResult<InventoryEvent>, InventoryQuery>;

class FridgeHistoryCubit
    extends _FridgeLoader<PageResult<InventoryEvent>, InventoryQuery> {
  FridgeHistoryCubit(
    FridgeRepository repository, {
    InventoryQuery query = const InventoryQuery(),
  }) : super(repository.getHistory, query, (data) => data.items.isEmpty);
  Future<void> goToPage(int page) async {
    if (state.status == FridgeStatus.loading ||
        page < 1 ||
        (page > state.query.page && state.data?.hasNextPage != true)) {
      return;
    }
    await load(query: state.query.atPage(page));
  }
}

@immutable
class FridgeActionState {
  const FridgeActionState({
    this.isSubmitting = false,
    this.completed = false,
    this.failure,
  });
  final bool isSubmitting;
  final bool completed;
  final FridgeFailure? failure;
}

typedef FridgeStatisticsState =
    FridgeLoadState<InventoryStatistics, InventoryQuery>;

class FridgeStatisticsCubit
    extends _FridgeLoader<InventoryStatistics, InventoryQuery> {
  FridgeStatisticsCubit(FridgeRepository repository)
    : super(repository.getStatistics, const InventoryQuery(), (_) => false);
}

/// Mutations are never auto-retried. Callers explicitly refresh related resources.
class FridgeActionsCubit extends Cubit<FridgeActionState> {
  FridgeActionsCubit(this._repository) : super(const FridgeActionState());
  final FridgeRepository _repository;
  Future<bool> create(CreateFridgeItem item) => _run(() async {
    await _repository.create(item);
  });
  Future<bool> createMany(List<CreateFridgeItem> items) => _run(() async {
    await _repository.createMany(List.unmodifiable(items));
  });
  Future<bool> update(String id, UpdateFridgeItem changes) => _run(() async {
    await _repository.update(id, changes);
  });
  Future<bool> consume(String id, String quantity, {String? note}) =>
      _run(() async {
        await _repository.consume(id, quantity, note: note);
      });
  Future<bool> discard(String id, {String? quantity, String? note}) =>
      _run(() async {
        await _repository.discard(id, quantity: quantity, note: note);
      });
  Future<bool> remove(String id) => _run(() => _repository.remove(id));
  Future<bool> consumeByFood(
    FridgeSummary summary,
    String quantity, {
    String? note,
  }) => _run(
    () => _repository.consumeByFood(
      foodId: summary.food.id,
      unitId: summary.unit.id,
      customUnit: summary.unit.customUnit,
      quantity: quantity,
      note: note,
    ),
  );
  Future<bool> _run(Future<void> Function() operation) async {
    if (isClosed || state.isSubmitting) return false;
    emit(const FridgeActionState(isSubmitting: true));
    try {
      await operation();
      if (!isClosed) emit(const FridgeActionState(completed: true));
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(FridgeActionState(failure: FridgeFailure.fromError(error)));
      }
      return false;
    }
  }
}
