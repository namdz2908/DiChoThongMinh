import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_web_plugins/url_strategy.dart';

import 'app/app.dart';
import 'core/api_client.dart';
import 'core/token_storage.dart';
import 'features/advanced/advanced_repository.dart';
import 'features/admin/admin_repository.dart';
import 'features/auth/auth_cubit.dart';
import 'features/auth/auth_repository.dart';
import 'features/catalog/catalog_repository.dart';
import 'features/fridge/fridge_repository.dart';
import 'features/groups/group_repository.dart';
import 'features/meal_plans/meal_plan_repository.dart';
import 'features/meal_plans/meal_suggestions_repository.dart';
import 'features/notifications/notification_repository.dart';
import 'features/recipes/recipe_repository.dart';
import 'features/shopping/shopping_repository.dart';
import 'features/shopping/shopping_suggestions_repository.dart';
import 'features/users/user_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  usePathUrlStrategy();
  final storage = TokenStorage();
  final api = ApiClient(tokenStorage: storage);
  final adminRepository = AdminRepository(api);
  final advancedRepository = AdvancedRepository(api);
  final authRepository = AuthRepository(api, storage);
  final groupRepository = GroupRepository(api);
  final userRepository = UserRepository(api);
  final catalogRepository = ApiCatalogRepository(api);
  final fridgeRepository = ApiFridgeRepository(api);
  final shoppingRepository = ApiShoppingRepository(api);
  final shoppingSuggestionsRepository = ApiShoppingSuggestionsRepository(api);
  final recipesRepository = ApiRecipesRepository(api);
  final mealPlansRepository = ApiMealPlansRepository(api);
  final mealSuggestionsRepository = ApiMealSuggestionsRepository(api);
  final notificationsRepository = ApiNotificationsRepository(api);
  final authCubit = AuthCubit(authRepository);
  api.onSessionExpired = authCubit.expireSession;
  authCubit.restoreSession();
  runApp(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: adminRepository),
        RepositoryProvider.value(value: advancedRepository),
        RepositoryProvider.value(value: authRepository),
        RepositoryProvider.value(value: groupRepository),
        RepositoryProvider.value(value: userRepository),
        RepositoryProvider<CatalogRepository>.value(value: catalogRepository),
        RepositoryProvider<FridgeRepository>.value(value: fridgeRepository),
        RepositoryProvider<ShoppingRepository>.value(value: shoppingRepository),
        RepositoryProvider<ShoppingSuggestionsRepository>.value(
          value: shoppingSuggestionsRepository,
        ),
        RepositoryProvider<RecipesRepository>.value(value: recipesRepository),
        RepositoryProvider<MealPlansRepository>.value(
          value: mealPlansRepository,
        ),
        RepositoryProvider<MealSuggestionsRepository>.value(
          value: mealSuggestionsRepository,
        ),
        RepositoryProvider<NotificationsRepository>.value(
          value: notificationsRepository,
        ),
      ],
      child: BlocProvider(create: (_) => authCubit, child: const GroceryApp()),
    ),
  );
}
