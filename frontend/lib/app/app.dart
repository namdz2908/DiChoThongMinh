import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import 'admin_app.dart';
import 'user_app.dart';

class GroceryApp extends StatelessWidget {
  const GroceryApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Đi Chợ Thông Minh',
    debugShowCheckedModeBanner: false,
    theme: buildAppTheme(),
    routes: {'/': (_) => const UserApp(), '/admin': (_) => const AdminApp()},
    onUnknownRoute: (_) => MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/'),
      builder: (_) => const UserApp(),
    ),
  );
}
