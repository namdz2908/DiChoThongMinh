import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import '../catalog/catalog_models.dart';
import 'recipe_models.dart';
import 'recipe_repository.dart';

enum RecipeStatus { initial, loading, success, empty, failure }

enum RecipeFailureKind {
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
class RecipeFailure {
  const RecipeFailure(this.kind, this.message);
  final RecipeFailureKind kind;
  final String message;
  factory RecipeFailure.fromError(Object error) {
    if (error is FormatException) {
      return const RecipeFailure(
        RecipeFailureKind.invalidResponse,
        'Dữ liệu công thức không hợp lệ. Vui lòng tải lại.',
      );
    }
    if (error is ApiException) {
      return switch (error.statusCode) {
        400 => RecipeFailure(RecipeFailureKind.validation, switch (error
            .message) {
          'Recipe is used by meal plans and cannot be deleted' =>
            'Công thức đang được dùng trong kế hoạch bữa ăn nên không thể xóa.',
          'A food can appear only once in a recipe' =>
            'Mỗi thực phẩm chỉ được xuất hiện một lần trong công thức.',
          'Recipe scope cannot be changed' =>
            'Không thể đổi phạm vi công thức sau khi tạo.',
          'Ingredient quantity must be positive' =>
            'Số lượng nguyên liệu phải lớn hơn 0.',
          'Servings must be positive' => 'Số khẩu phần phải lớn hơn 0.',
          _ => 'Dữ liệu chưa hợp lệ. Kiểm tra các trường nhập và thử lại.',
        }),
        401 => const RecipeFailure(
          RecipeFailureKind.unauthorized,
          'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
        ),
        403 => const RecipeFailure(
          RecipeFailureKind.forbidden,
          'Bạn không có quyền sửa công thức này. Công thức dùng chung chỉ System Admin được quản lý.',
        ),
        404 => const RecipeFailure(
          RecipeFailureKind.notFound,
          'Công thức, thực phẩm hoặc đơn vị không còn khả dụng. Vui lòng tải lại.',
        ),
        409 => const RecipeFailure(
          RecipeFailureKind.conflict,
          'Dữ liệu vừa thay đổi. Vui lòng tải lại trước khi tiếp tục.',
        ),
        final int code when code >= 500 => const RecipeFailure(
          RecipeFailureKind.server,
          'Máy chủ đang gặp lỗi. Vui lòng thử lại.',
        ),
        null => const RecipeFailure(
          RecipeFailureKind.network,
          'Không kết nối được máy chủ. Kiểm tra mạng và thử lại.',
        ),
        _ => const RecipeFailure(
          RecipeFailureKind.unknown,
          'Không thực hiện được thao tác công thức. Vui lòng thử lại.',
        ),
      };
    }
    if (kDebugMode) {
      debugPrint('Recipe operation failed (${error.runtimeType})');
    }
    return const RecipeFailure(
      RecipeFailureKind.unknown,
      'Không thực hiện được thao tác công thức. Vui lòng thử lại.',
    );
  }
}

@immutable
class RecipeLoadState<T, Q> {
  const RecipeLoadState({
    required this.query,
    this.status = RecipeStatus.initial,
    this.data,
    this.failure,
  });
  final Q query;
  final RecipeStatus status;
  final T? data;
  final RecipeFailure? failure;
}

class _RecipeLoader<T, Q> extends Cubit<RecipeLoadState<T, Q>> {
  _RecipeLoader(this._read, Q query, this._empty)
    : super(RecipeLoadState(query: query));
  final Future<T> Function(Q) _read;
  final bool Function(T) _empty;
  int _requestId = 0;
  Future<void> load({Q? query}) async {
    if (isClosed) return;
    final request = ++_requestId;
    final next = query ?? state.query;
    final previous = query == null ? state.data : null;
    emit(
      RecipeLoadState(
        query: next,
        status: RecipeStatus.loading,
        data: previous,
      ),
    );
    try {
      final data = await _read(next);
      if (isClosed || request != _requestId) return;
      emit(
        RecipeLoadState(
          query: next,
          status: _empty(data) ? RecipeStatus.empty : RecipeStatus.success,
          data: data,
        ),
      );
    } catch (error) {
      if (isClosed || request != _requestId) return;
      emit(
        RecipeLoadState(
          query: next,
          status: RecipeStatus.failure,
          data: previous,
          failure: RecipeFailure.fromError(error),
        ),
      );
    }
  }
}

typedef RecipesState = RecipeLoadState<PageResult<Recipe>, RecipeQuery>;

class RecipesCubit extends _RecipeLoader<PageResult<Recipe>, RecipeQuery> {
  RecipesCubit(RecipesRepository repository)
    : super(
        repository.getRecipes,
        const RecipeQuery(),
        (data) => data.items.isEmpty,
      );
  Future<void> goToPage(int page) async {
    if (state.status == RecipeStatus.loading ||
        page < 1 ||
        (page > state.query.page && state.data?.hasNextPage != true)) {
      return;
    }
    await load(query: state.query.atPage(page));
  }
}

typedef RecipeDetailState = RecipeLoadState<Recipe, String>;

class RecipeDetailCubit extends _RecipeLoader<Recipe, String> {
  RecipeDetailCubit(RecipesRepository repository, String id)
    : super(repository.getRecipe, id, (_) => false);
}

@immutable
class RecipeActionState {
  const RecipeActionState({
    this.isSubmitting = false,
    this.completed = false,
    this.failure,
    this.savedRecipe,
  });
  final bool isSubmitting;
  final bool completed;
  final RecipeFailure? failure;
  final Recipe? savedRecipe;
}

class RecipeActionsCubit extends Cubit<RecipeActionState> {
  RecipeActionsCubit(this._repository, {required this.access})
    : super(const RecipeActionState());
  final RecipesRepository _repository;
  final RecipeAccess access;
  Future<bool> create(CreateRecipe draft) async {
    if (draft.scope == RecipeScope.COMMON && !access.isSystemAdmin) {
      return _forbidden();
    }
    return _run(() => _repository.create(draft));
  }

  Future<bool> update(Recipe recipe, UpdateRecipe patch) async {
    if (!access.canEdit(recipe)) return _forbidden();
    return _run(() => _repository.update(recipe.id, patch));
  }

  Future<bool> remove(Recipe recipe) async {
    if (!access.canEdit(recipe)) return _forbidden();
    return _run(() async {
      await _repository.remove(recipe.id);
      return null;
    });
  }

  bool _forbidden() {
    if (!isClosed && !state.isSubmitting) {
      emit(
        RecipeActionState(
          failure: RecipeFailure.fromError(
            const ApiException('Forbidden', statusCode: 403),
          ),
        ),
      );
    }
    return false;
  }

  Future<bool> _run(Future<Recipe?> Function() operation) async {
    if (isClosed || state.isSubmitting) return false;
    emit(const RecipeActionState(isSubmitting: true));
    try {
      final recipe = await operation();
      if (!isClosed) {
        emit(RecipeActionState(completed: true, savedRecipe: recipe));
      }
      return true;
    } catch (error) {
      if (!isClosed) {
        emit(RecipeActionState(failure: RecipeFailure.fromError(error)));
      }
      return false;
    }
  }
}
