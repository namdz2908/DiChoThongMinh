import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'app/admin_app.dart';
import 'core/api_client.dart';
import 'core/token_storage.dart';
import 'features/advanced/advanced_repository.dart';
import 'features/admin/admin_repository.dart';
import 'features/auth/auth_cubit.dart';
import 'features/auth/auth_repository.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final storage = TokenStorage();
  final api = ApiClient(tokenStorage: storage);
  final adminRepository = AdminRepository(api);
  final advancedRepository = AdvancedRepository(api);
  final authRepository = AuthRepository(api, storage);
  runApp(
    MultiRepositoryProvider(
      providers: [
        RepositoryProvider.value(value: adminRepository),
        RepositoryProvider.value(value: advancedRepository),
        RepositoryProvider.value(value: authRepository),
      ],
      child: BlocProvider(
        create: (_) =>
            AuthCubit(authRepository, adminRepository)..restoreSession(),
        child: const AdminApp(),
      ),
    ),
  );
}
