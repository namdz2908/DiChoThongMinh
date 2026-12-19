import 'package:flutter/material.dart';

import '../recipe_cubit.dart';

class RecipeErrorPanel extends StatelessWidget {
  const RecipeErrorPanel({super.key, required this.failure, this.onRetry});
  final RecipeFailure failure;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: Column(
      children: [
        Text(
          failure.message,
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
        if (onRetry != null)
          TextButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Tải lại'),
          ),
      ],
    ),
  );
}

String? recipeEmptyToNull(String value) =>
    value.trim().isEmpty ? null : value.trim();
