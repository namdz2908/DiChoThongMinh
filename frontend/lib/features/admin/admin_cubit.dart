import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import 'admin_models.dart';
import 'admin_repository.dart';

enum AdminSection { overview, users, categories, foods }

const adminPageSize = 100;

class AdminState {
  const AdminState({
    this.section = AdminSection.overview,
    this.isLoading = false,
    this.search = '',
    this.page = 1,
    this.error,
    this.stats,
    this.users = const [],
    this.categories = const [],
    this.foods = const [],
    this.total = 0,
  });

  final AdminSection section;
  final bool isLoading;
  final String search;
  final int page;
  final String? error;
  final DashboardStats? stats;
  final List<AdminUser> users;
  final List<FoodCategory> categories;
  final List<FoodItem> foods;
  final int total;

  AdminState copyWith({
    AdminSection? section,
    bool? isLoading,
    String? search,
    int? page,
    String? error,
    bool clearError = false,
    DashboardStats? stats,
    List<AdminUser>? users,
    List<FoodCategory>? categories,
    List<FoodItem>? foods,
    int? total,
  }) => AdminState(
    section: section ?? this.section,
    isLoading: isLoading ?? this.isLoading,
    search: search ?? this.search,
    page: page ?? this.page,
    error: clearError ? null : error ?? this.error,
    stats: stats ?? this.stats,
    users: users ?? this.users,
    categories: categories ?? this.categories,
    foods: foods ?? this.foods,
    total: total ?? this.total,
  );
}

class AdminCubit extends Cubit<AdminState> {
  AdminCubit(this._repository) : super(const AdminState());

  final AdminRepository _repository;
  int _loadRequestId = 0;

  Future<void> load(AdminSection section, {String? search, int? page}) async {
    final requestId = ++_loadRequestId;
    final activeSearch = section == state.section
        ? search ?? state.search
        : search ?? '';
    final activePage =
        section != state.section || (search != null && search != state.search)
        ? 1
        : page ?? state.page;
    emit(
      state.copyWith(
        section: section,
        isLoading: true,
        search: activeSearch,
        page: activePage,
        clearError: true,
      ),
    );
    try {
      switch (section) {
        case AdminSection.overview:
          final stats = await _repository.getDashboardStats();
          if (isClosed || requestId != _loadRequestId) return;
          emit(state.copyWith(isLoading: false, stats: stats));
          break;
        case AdminSection.users:
          final result = await _repository.getUsers(
            page: activePage,
            limit: adminPageSize,
            search: activeSearch,
          );
          if (isClosed || requestId != _loadRequestId) return;
          emit(
            state.copyWith(
              isLoading: false,
              users: result.items,
              total: result.total,
            ),
          );
          break;
        case AdminSection.categories:
          final result = await _repository.getCategories(
            page: activePage,
            limit: adminPageSize,
            search: activeSearch,
          );
          if (isClosed || requestId != _loadRequestId) return;
          emit(
            state.copyWith(
              isLoading: false,
              categories: result.items,
              total: result.total,
            ),
          );
          break;
        case AdminSection.foods:
          final result = await _repository.getFoods(
            page: activePage,
            limit: adminPageSize,
            search: activeSearch,
          );
          if (isClosed || requestId != _loadRequestId) return;
          emit(
            state.copyWith(
              isLoading: false,
              foods: result.items,
              total: result.total,
            ),
          );
          break;
      }
    } on ApiException catch (error) {
      if (isClosed || requestId != _loadRequestId) return;
      emit(state.copyWith(isLoading: false, error: error.message));
    } on FormatException {
      if (isClosed || requestId != _loadRequestId) return;
      emit(
        state.copyWith(
          isLoading: false,
          error: 'Máy chủ trả về dữ liệu không đúng định dạng.',
        ),
      );
    }
  }

  Future<bool> updateUserStatus(AdminUser user, bool isActive) =>
      _mutate(() => _repository.updateUserStatus(user.id, isActive));

  Future<bool> updateSystemRole(AdminUser user, bool isAdmin) =>
      _mutate(() => _repository.updateSystemRole(user.id, isAdmin));

  Future<bool> saveCategory({String? id, required String name}) => _mutate(
    () => id == null
        ? _repository.createCategory(name)
        : _repository.updateCategory(id, name),
  );

  Future<bool> deleteCategory(String id) =>
      _mutate(() => _repository.deleteCategory(id));

  Future<bool> saveFood({
    String? id,
    required String name,
    required String categoryId,
    required String? unitId,
    required String? customUnit,
    bool? isActive,
  }) => _mutate(
    () => id == null
        ? _repository.createFood(
            name: name,
            categoryId: categoryId,
            unitId: unitId,
            customUnit: customUnit,
          )
        : _repository.updateFood(
            id: id,
            name: name,
            categoryId: categoryId,
            unitId: unitId,
            customUnit: customUnit,
            isActive: isActive,
          ),
  );

  Future<bool> deleteFood(String id) =>
      _mutate(() => _repository.deleteFood(id));

  Future<bool> _mutate(Future<void> Function() action) async {
    emit(state.copyWith(isLoading: true, clearError: true));
    try {
      await action();
      await load(state.section, search: state.search);
      return true;
    } on ApiException catch (error) {
      emit(state.copyWith(isLoading: false, error: error.message));
      return false;
    }
  }
}
