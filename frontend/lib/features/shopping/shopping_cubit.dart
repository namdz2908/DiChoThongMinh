import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import '../catalog/catalog_models.dart';
import 'shopping_models.dart';
import 'shopping_repository.dart';

enum ShoppingStatus { initial, loading, success, empty, failure }

enum ShoppingFailureKind {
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
class ShoppingFailure {
  const ShoppingFailure(this.kind, this.message);
  final ShoppingFailureKind kind;
  final String message;
  factory ShoppingFailure.fromError(Object error) {
    if (error is FormatException) {
      return const ShoppingFailure(
        ShoppingFailureKind.invalidResponse,
        'Dữ liệu mua sắm không hợp lệ. Vui lòng tải lại.',
      );
    }
    if (error is ApiException) {
      return switch (error.statusCode) {
        400 => ShoppingFailure(
          ShoppingFailureKind.validation,
          switch (error.message) {
            'Assignee must be a member of the group' =>
              'Người mua phải là thành viên của nhóm.',
            'Planned quantity must be positive' =>
              'Số lượng dự kiến phải lớn hơn 0.',
            'Purchased items require a positive purchased quantity' =>
              'Nhập số lượng đã mua lớn hơn 0.',
            'Budget cannot be negative' => 'Ngân sách không được âm.',
            'Estimated price cannot be negative' ||
            'Actual price cannot be negative' => 'Đơn giá không được âm.',
            _ => 'Dữ liệu chưa hợp lệ. Vui lòng kiểm tra các trường nhập và thử lại.',
          },
        ),
        401 => const ShoppingFailure(
          ShoppingFailureKind.unauthorized,
          'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        ),
        403 => const ShoppingFailure(
          ShoppingFailureKind.forbidden,
          'Bạn không có quyền thực hiện thao tác này.',
        ),
        404 => const ShoppingFailure(
          ShoppingFailureKind.notFound,
          'Danh sách, mặt hàng hoặc nhóm không còn tồn tại. Vui lòng tải lại.',
        ),
        409 => const ShoppingFailure(
          ShoppingFailureKind.conflict,
          'Mặt hàng đã tồn tại hoặc danh sách vừa thay đổi. Hãy tải lại trước khi tiếp tục.',
        ),
        final int code when code >= 500 => const ShoppingFailure(
          ShoppingFailureKind.server,
          'Máy chủ đang gặp lỗi. Vui lòng thử lại.',
        ),
        null => const ShoppingFailure(
          ShoppingFailureKind.network,
          'Không kết nối được máy chủ. Kiểm tra mạng và thử lại.',
        ),
        _ => const ShoppingFailure(
          ShoppingFailureKind.unknown,
          'Không thực hiện được thao tác mua sắm. Vui lòng thử lại.',
        ),
      };
    }
    if (kDebugMode) {
      debugPrint('Shopping operation failed (${error.runtimeType})');
    }
    return const ShoppingFailure(
      ShoppingFailureKind.unknown,
      'Không thực hiện được thao tác mua sắm. Vui lòng thử lại.',
    );
  }
}

@immutable
class ShoppingLoadState<T, Q> {
  const ShoppingLoadState({
    required this.query,
    this.status = ShoppingStatus.initial,
    this.data,
    this.failure,
  });
  final Q query;
  final ShoppingStatus status;
  final T? data;
  final ShoppingFailure? failure;
}

class _ShoppingLoader<T, Q> extends Cubit<ShoppingLoadState<T, Q>> {
  _ShoppingLoader(this._read, Q query, this._empty)
    : super(ShoppingLoadState(query: query));
  final Future<T> Function(Q) _read;
  final bool Function(T) _empty;
  int _requestId = 0;
  Future<void> load({Q? query}) async {
    if (isClosed) return;
    final request = ++_requestId;
    final next = query ?? state.query;
    final previous = query == null ? state.data : null;
    emit(
      ShoppingLoadState(
        query: next,
        status: ShoppingStatus.loading,
        data: previous,
      ),
    );
    try {
      final data = await _read(next);
      if (isClosed || request != _requestId) return;
      emit(
        ShoppingLoadState(
          query: next,
          status: _empty(data) ? ShoppingStatus.empty : ShoppingStatus.success,
          data: data,
        ),
      );
    } catch (error) {
      if (isClosed || request != _requestId) return;
      emit(
        ShoppingLoadState(
          query: next,
          status: ShoppingStatus.failure,
          data: previous,
          failure: ShoppingFailure.fromError(error),
        ),
      );
    }
  }
}

typedef ShoppingListsState =
    ShoppingLoadState<PageResult<ShoppingList>, ShoppingQuery>;

class ShoppingListsCubit
    extends _ShoppingLoader<PageResult<ShoppingList>, ShoppingQuery> {
  ShoppingListsCubit(ShoppingRepository repository)
    : super(
        repository.getLists,
        const ShoppingQuery(),
        (data) => data.items.isEmpty,
      );
  Future<void> goToPage(int page) async {
    if (state.status == ShoppingStatus.loading ||
        page < 1 ||
        (page > state.query.page && state.data?.hasNextPage != true)) {
      return;
    }
    await load(query: state.query.atPage(page));
  }
}

typedef ShoppingDetailState = ShoppingLoadState<ShoppingList, String>;

class ShoppingDetailCubit extends _ShoppingLoader<ShoppingList, String> {
  ShoppingDetailCubit(ShoppingRepository repository, String id)
    : super(repository.getList, id, (_) => false);
}

@immutable
class ShoppingActionState {
  const ShoppingActionState({
    this.isSubmitting = false,
    this.completed = false,
    this.failure,
    this.savedList,
  });
  final bool isSubmitting;
  final bool completed;
  final ShoppingFailure? failure;
  final ShoppingList? savedList;
}

class ShoppingActionsCubit extends Cubit<ShoppingActionState> {
  ShoppingActionsCubit(this._repository, {required this.isLeader})
    : super(const ShoppingActionState());
  final ShoppingRepository _repository;
  final bool isLeader;
  void clearFailure() {
    if (!isClosed && !state.isSubmitting) emit(const ShoppingActionState());
  }

  Future<bool> create(CreateShoppingList draft) async {
    if (!isLeader && draft.assignedToUserId != null) return _forbidden();
    return _run(() => _repository.create(draft));
  }

  Future<bool> update(String id, UpdateShoppingList patch) =>
      _run(() => _repository.update(id, patch));
  Future<bool> assign(String id, String? userId) async {
    if (!isLeader) return _forbidden();
    return _run(() => _repository.assign(id, userId));
  }

  Future<bool> transition(String id, ShoppingListStatus status) =>
      _run(() => _repository.transition(id, status));
  Future<bool> remove(String id) => _run(() async {
    await _repository.remove(id);
    return null;
  });
  Future<bool> addItem(String listId, CreateShoppingItem draft) =>
      _run(() async {
        await _repository.addItem(listId, draft);
        return null;
      });
  Future<bool> updateItem(String listId, String id, UpdateShoppingItem patch) =>
      _run(() async {
        await _repository.updateItem(listId, id, patch);
        return null;
      });
  Future<bool> removeItem(String listId, String id) => _run(() async {
    await _repository.removeItem(listId, id);
    return null;
  });
  bool _forbidden() {
    if (!isClosed && !state.isSubmitting) {
      emit(
        const ShoppingActionState(
          failure: ShoppingFailure(
            ShoppingFailureKind.forbidden,
            'Chỉ trưởng nhóm được phân công người mua.',
          ),
        ),
      );
    }
    return false;
  }

  Future<bool> _run(Future<ShoppingList?> Function() operation) async {
    if (isClosed || state.isSubmitting) return false;
    emit(const ShoppingActionState(isSubmitting: true));
    try {
      final result = await operation();
      if (!isClosed) {
        emit(ShoppingActionState(completed: true, savedList: result));
      }
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(ShoppingActionState(failure: ShoppingFailure.fromError(error)));
      }
      return false;
    }
  }
}
