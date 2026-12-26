import 'package:flutter_bloc/flutter_bloc.dart';

import '../../core/api_client.dart';
import 'advanced_models.dart';
import 'advanced_repository.dart';

class AdvancedState {
  const AdvancedState({
    this.isLoading = false,
    this.error,
    this.budgetPreview,
    this.mealPreview,
    this.barcodeProduct,
  });

  final bool isLoading;
  final String? error;
  final BudgetPreview? budgetPreview;
  final MealSuggestionPreview? mealPreview;
  final BarcodeProduct? barcodeProduct;

  AdvancedState copyWith({
    bool? isLoading,
    String? error,
    bool clearError = false,
    bool clearBudgetPreview = false,
    bool clearMealPreview = false,
    bool clearBarcodeProduct = false,
    BudgetPreview? budgetPreview,
    MealSuggestionPreview? mealPreview,
    BarcodeProduct? barcodeProduct,
  }) => AdvancedState(
    isLoading: isLoading ?? this.isLoading,
    error: clearError ? null : error ?? this.error,
    budgetPreview: clearBudgetPreview
        ? null
        : budgetPreview ?? this.budgetPreview,
    mealPreview: clearMealPreview ? null : mealPreview ?? this.mealPreview,
    barcodeProduct: clearBarcodeProduct
        ? null
        : barcodeProduct ?? this.barcodeProduct,
  );
}

class AdvancedCubit extends Cubit<AdvancedState> {
  AdvancedCubit(this._repository) : super(const AdvancedState());

  final AdvancedRepository _repository;

  Future<void> previewBudget({
    required String shoppingListId,
    required String budgetAmount,
  }) async {
    emit(
      state.copyWith(
        isLoading: true,
        clearError: true,
        clearBudgetPreview: true,
      ),
    );
    try {
      final result = await _repository.previewBudget(
        shoppingListId: shoppingListId,
        budgetAmount: budgetAmount,
      );
      emit(state.copyWith(isLoading: false, budgetPreview: result));
    } on ApiException catch (error) {
      emit(state.copyWith(isLoading: false, error: error.message));
    } on FormatException {
      emit(
        state.copyWith(
          isLoading: false,
          error: 'Máy chủ trả về dữ liệu không đúng định dạng.',
        ),
      );
    }
  }

  Future<void> previewMeals({
    String? servings,
    List<String>? dietaryTagIds,
    List<String>? allergenIds,
  }) async {
    emit(
      state.copyWith(isLoading: true, clearError: true, clearMealPreview: true),
    );
    try {
      final result = await _repository.previewMeals(
        servings: servings,
        dietaryTagIds: dietaryTagIds,
        allergenIds: allergenIds,
      );
      emit(state.copyWith(isLoading: false, mealPreview: result));
    } on ApiException catch (error) {
      emit(state.copyWith(isLoading: false, error: error.message));
    } on FormatException {
      emit(
        state.copyWith(
          isLoading: false,
          error: 'Máy chủ trả về dữ liệu không đúng định dạng.',
        ),
      );
    }
  }

  Future<void> lookupBarcode(String barcode) async {
    emit(
      state.copyWith(
        isLoading: true,
        clearError: true,
        clearBarcodeProduct: true,
      ),
    );
    try {
      final result = await _repository.lookupBarcode(barcode);
      emit(state.copyWith(isLoading: false, barcodeProduct: result));
    } on ApiException catch (error) {
      emit(state.copyWith(isLoading: false, error: error.message));
    } on FormatException {
      emit(
        state.copyWith(
          isLoading: false,
          error: 'Máy chủ trả về dữ liệu không đúng định dạng.',
        ),
      );
    }
  }

  void clearBarcodeProduct() {
    emit(state.copyWith(clearBarcodeProduct: true, clearError: true));
  }
}
