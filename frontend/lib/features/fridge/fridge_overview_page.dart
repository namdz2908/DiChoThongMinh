import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import 'fridge_cubit.dart';
import 'fridge_detail_page.dart';
import 'fridge_models.dart';
import 'fridge_repository.dart';
import 'widgets/fridge_amount_dialog.dart';
import 'widgets/fridge_widgets.dart';

class FridgeOverviewPage extends StatelessWidget {
  const FridgeOverviewPage({super.key, required this.membership});
  final FridgeMembership membership;
  @override
  Widget build(BuildContext context) => BlocProvider(
    create: (_) =>
        FridgeOverviewCubit(context.read<FridgeRepository>())..load(),
    child: _OverviewScreen(membership: membership),
  );
}

class _OverviewScreen extends StatelessWidget {
  const _OverviewScreen({required this.membership});
  final FridgeMembership membership;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Tổng quan tủ lạnh')),
    body: BlocBuilder<FridgeOverviewCubit, FridgeOverviewState>(
      builder: (context, state) {
        final cubit = context.read<FridgeOverviewCubit>();
        final enabled = state.status == FridgeStatus.success;
        return FridgeReadView(
          loading: state.status == FridgeStatus.loading,
          failure: state.failure,
          empty: state.status == FridgeStatus.empty,
          onRefresh: () => cubit.load(),
          children: [
            DropdownButtonFormField<int>(
              initialValue: state.query,
              decoration: const InputDecoration(labelText: 'Cảnh báo hạn dùng'),
              items: const [
                DropdownMenuItem(
                  value: 0,
                  child: Text('Hết hạn hoặc đến hạn hôm nay'),
                ),
                DropdownMenuItem(value: 3, child: Text('Trong 3 ngày')),
                DropdownMenuItem(value: 7, child: Text('Trong 7 ngày')),
                DropdownMenuItem(value: 14, child: Text('Trong 14 ngày')),
              ],
              onChanged: (value) {
                if (value != null) cubit.load(query: value);
              },
            ),
            const SizedBox(height: 16),
            Text(
              'Tồn kho theo thực phẩm và đơn vị',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Text(
              'Các đơn vị khác nhau được giữ riêng. Không cộng hoặc quy đổi ngầm.',
            ),
            for (final summary in state.data?.summary ?? <FridgeSummary>[])
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        summary.food.name,
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      Text(
                        '${summary.totalQuantity} ${summary.unit.abbreviation} · ${summary.lotCount} lô',
                      ),
                      Text(
                        'Hạn gần nhất: ${summary.nearestExpiryDate ?? 'Không có'} · ${expiryLabel(summary.status)}',
                      ),
                      TextButton(
                        onPressed: !enabled
                            ? null
                            : () async {
                                await showFridgeAmountDialog(
                                  context,
                                  action: FridgeAmountAction.consumeByFood,
                                  summary: summary,
                                );
                                if (context.mounted) await cubit.load();
                              },
                        child: const Text('Tiêu thụ theo món'),
                      ),
                    ],
                  ),
                ),
              ),
            const SizedBox(height: 16),
            Text(
              'Lô hết hạn và sắp hết hạn',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const Text('Danh sách cảnh báo gồm cả các lô đã hết hạn.'),
            if (state.data != null && state.data!.expiring.isEmpty)
              const Text('Không có lô cần cảnh báo trong khoảng đã chọn.'),
            for (final item in state.data?.expiring ?? <FridgeItem>[])
              FridgeItemTile(
                item: item,
                onTap: !enabled
                    ? null
                    : () async {
                        await Navigator.push<bool>(
                          context,
                          MaterialPageRoute(
                            builder: (_) => FridgeDetailPage(
                              id: item.id,
                              membership: membership,
                            ),
                          ),
                        );
                        if (context.mounted) await cubit.load();
                      },
              ),
          ],
        );
      },
    ),
  );
}
