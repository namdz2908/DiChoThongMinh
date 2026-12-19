import '../meal_plans/meal_suggestions_cubit.dart';
import 'shopping_suggestions_models.dart';
import 'shopping_suggestions_repository.dart';

typedef ShoppingSuggestionsState =
    SuggestionsState<ShoppingSuggestionsPreview, ShoppingSuggestionsQuery>;

class ShoppingSuggestionsCubit
    extends
        SuggestionsLoader<
          ShoppingSuggestionsPreview,
          ShoppingSuggestionsQuery
        > {
  ShoppingSuggestionsCubit(
    ShoppingSuggestionsRepository repository, {
    required ShoppingSuggestionsQuery query,
  }) : super(repository.preview, query, (value) => value.suggestions.isEmpty);
}
