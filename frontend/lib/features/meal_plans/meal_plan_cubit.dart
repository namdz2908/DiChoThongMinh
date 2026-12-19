import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import '../catalog/catalog_models.dart';
import 'meal_plan_models.dart';
import 'meal_plan_repository.dart';

enum MealLoadStatus { initial, loading, success, empty, failure }

enum MealFailureKind {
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
class MealFailure {
  const MealFailure(this.kind, this.message, {this.requiresReload = false});
  final MealFailureKind kind;
  final String message;
  final bool requiresReload;
  factory MealFailure.fromError(Object error) {
    if (error is FormatException) {
      return const MealFailure(
        MealFailureKind.invalidResponse,
        'Dữ liệu kế hoạch bữa ăn không hợp lệ. Vui lòng tải lại.',
      );
    }
    if (error is ApiException) {
      if (error.statusCode == 409) {
        final message = error.message;
        if (message ==
            'A meal plan already exists for this date and meal period') {
          return const MealFailure(
            MealFailureKind.conflict,
            'Đã có kế hoạch cho ngày và bữa này. Chọn ngày/bữa khác hoặc quay lại mở kế hoạch hiện có.',
          );
        }
        return MealFailure(
          MealFailureKind.conflict,
          message.startsWith('Insufficient usable inventory for food ')
              ? 'Tủ lạnh không đủ nguyên liệu còn sử dụng được theo đúng đơn vị. Kiểm tra tồn kho trước khi hoàn tất.'
              : message.startsWith('Recipe ') &&
                    message.endsWith(
                      ' needs base servings before it can be scaled',
                    )
              ? 'Công thức chưa có khẩu phần gốc để tính lượng nguyên liệu. Cập nhật công thức hoặc bỏ khẩu phần tùy chỉnh.'
              : message.startsWith('Only planned meals')
              ? 'Chỉ bữa ăn đang lên kế hoạch mới được thay đổi. Vui lòng tải lại.'
              : 'Kế hoạch hoặc tồn kho vừa thay đổi. Tải lại để kiểm tra trạng thái trước khi tiếp tục.',
          requiresReload: true,
        );
      }
      return switch (error.statusCode) {
        400 => const MealFailure(
          MealFailureKind.validation,
          'Kiểm tra ngày, món ăn, số lượng, đơn vị và khẩu phần trước khi lưu.',
        ),
        401 => const MealFailure(
          MealFailureKind.unauthorized,
          'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        ),
        403 => const MealFailure(
          MealFailureKind.forbidden,
          'Bạn không còn quyền thao tác với kế hoạch của nhóm này.',
        ),
        404 => const MealFailure(
          MealFailureKind.notFound,
          'Kế hoạch, thực phẩm, công thức hoặc đơn vị không còn khả dụng. Vui lòng tải lại.',
        ),
        final int code when code >= 500 => const MealFailure(
          MealFailureKind.server,
          'Máy chủ đang gặp lỗi. Vui lòng thử lại.',
        ),
        null => const MealFailure(
          MealFailureKind.network,
          'Không kết nối được máy chủ. Kiểm tra mạng và thử lại.',
        ),
        _ => const MealFailure(
          MealFailureKind.unknown,
          'Không thực hiện được thao tác bữa ăn. Vui lòng thử lại.',
        ),
      };
    }
    if (kDebugMode) {
      debugPrint('Meal plan operation failed (${error.runtimeType})');
    }
    return const MealFailure(
      MealFailureKind.unknown,
      'Không thực hiện được thao tác bữa ăn. Vui lòng thử lại.',
    );
  }
}

@immutable
class MealLoadState<T, Q> {
  const MealLoadState({
    required this.query,
    this.status = MealLoadStatus.initial,
    this.data,
    this.failure,
  });
  final Q query;
  final MealLoadStatus status;
  final T? data;
  final MealFailure? failure;
}

class _MealLoader<T, Q> extends Cubit<MealLoadState<T, Q>> {
  _MealLoader(this._read, Q query, this._empty)
    : super(MealLoadState(query: query));
  final Future<T> Function(Q) _read;
  final bool Function(T) _empty;
  int _requestId = 0;
  Future<void> load({Q? query}) async {
    if (isClosed) return;
    final request = ++_requestId;
    final next = query ?? state.query;
    final previous = query == null ? state.data : null;
    emit(
      MealLoadState(
        query: next,
        status: MealLoadStatus.loading,
        data: previous,
      ),
    );
    try {
      final data = await _read(next);
      if (isClosed || request != _requestId) return;
      emit(
        MealLoadState(
          query: next,
          status: _empty(data) ? MealLoadStatus.empty : MealLoadStatus.success,
          data: data,
        ),
      );
    } catch (error) {
      if (isClosed || request != _requestId) return;
      emit(
        MealLoadState(
          query: next,
          status: MealLoadStatus.failure,
          data: previous,
          failure: MealFailure.fromError(error),
        ),
      );
    }
  }
}

typedef MealPlansState = MealLoadState<PageResult<MealPlan>, MealPlanQuery>;

class MealPlansCubit extends _MealLoader<PageResult<MealPlan>, MealPlanQuery> {
  MealPlansCubit(MealPlansRepository repository, {required MealPlanQuery query})
    : super(repository.getPlans, query, (data) => data.items.isEmpty);
  Future<void> goToPage(int page) async {
    if (state.status == MealLoadStatus.loading ||
        page < 1 ||
        (page > state.query.page && state.data?.hasNextPage != true)) {
      return;
    }
    await load(query: state.query.atPage(page));
  }
}

typedef MealPlanDetailState = MealLoadState<MealPlan, String>;

class MealPlanDetailCubit extends _MealLoader<MealPlan, String> {
  MealPlanDetailCubit(MealPlansRepository repository, String id)
    : super(repository.getPlan, id, (_) => false);
}

@immutable
class MealActionState {
  const MealActionState({
    this.isSubmitting = false,
    this.completed = false,
    this.failure,
    this.savedPlan,
  });
  final bool isSubmitting;
  final bool completed;
  final MealFailure? failure;
  final MealPlan? savedPlan;
}

class MealPlanActionsCubit extends Cubit<MealActionState> {
  MealPlanActionsCubit(this._repository, {required this.access})
    : super(const MealActionState());
  final MealPlansRepository _repository;
  final MealPlanAccess access;
  Future<bool> create(CreateMealPlan draft) =>
      _run(() => _repository.create(draft));
  Future<bool> update(MealPlan plan, UpdateMealPlan patch) async {
    if (!_check(plan)) return false;
    return _run(() => _repository.update(plan.id, patch));
  }

  Future<bool> transition(MealPlan plan, MealPlanStatus next) async {
    if (!_check(plan)) return false;
    if (next == MealPlanStatus.PLANNED) return false;
    return _run(() => _repository.transition(plan.id, next));
  }

  bool _check(MealPlan plan) {
    if (isClosed || state.isSubmitting) return false;
    if (access.canChange(plan)) return true;
    emit(
      MealActionState(
        failure: plan.groupId != access.groupId
            ? MealFailure.fromError(
                const ApiException('Forbidden', statusCode: 403),
              )
            : MealFailure.fromError(
                const ApiException(
                  'Only planned meals can be changed',
                  statusCode: 409,
                ),
              ),
      ),
    );
    return false;
  }

  Future<bool> _run(Future<MealPlan> Function() operation) async {
    if (isClosed || state.isSubmitting) return false;
    emit(const MealActionState(isSubmitting: true));
    try {
      final plan = await operation();
      if (!isClosed) emit(MealActionState(completed: true, savedPlan: plan));
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(MealActionState(failure: MealFailure.fromError(error)));
      }
      return false;
    }
  }
}
