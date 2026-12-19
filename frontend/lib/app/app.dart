import 'package:flutter/material.dart';

import 'admin_app.dart';
import 'user_app.dart';

class GroceryApp extends StatelessWidget {
  const GroceryApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Đi Chợ Thông Minh',
    debugShowCheckedModeBanner: false,
    theme: _theme(),
    routes: {'/': (_) => const UserApp(), '/admin': (_) => const AdminApp()},
    onUnknownRoute: (_) => MaterialPageRoute<void>(
      settings: const RouteSettings(name: '/'),
      builder: (_) => const UserApp(),
    ),
  );
}

ThemeData _theme() => ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(
    seedColor: const Color(0xFF16845B),
    primary: const Color(0xFF16845B),
    surface: const Color(0xFFF7F9F8),
  ),
  scaffoldBackgroundColor: const Color(0xFFF7F9F8),
  cardTheme: CardThemeData(
    color: Colors.white,
    elevation: 0,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: Color(0xFFE7ECE9)),
      borderRadius: BorderRadius.circular(14),
    ),
  ),
  inputDecorationTheme: InputDecorationTheme(
    filled: true,
    fillColor: Colors.white,
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFFE0E7E3)),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: const BorderSide(color: Color(0xFFE0E7E3)),
    ),
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
  ),
);
