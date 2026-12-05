import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../models.dart';
import '../widgets.dart';

class DashboardPage extends StatelessWidget {
  const DashboardPage({
    super.key,
    required this.database,
    required this.onNavigate,
  });
  final AppDatabase database;
  final ValueChanged<int> onNavigate;

  @override
  Widget build(BuildContext context) {
    final shop = database.shop;
    final low = database.lowStock.take(5).toList();
    final recent = database.sales.take(5).toList();
    return PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeading(
            title: 'Good ${_greeting()}, ${shop?.owner ?? 'there'}',
            subtitle: 'Here is your shop overview for today.',
          ),
          const SizedBox(height: 20),
          LayoutBuilder(
            builder: (context, constraints) {
              final count = constraints.maxWidth > 950
                  ? 4
                  : constraints.maxWidth > 560
                  ? 2
                  : 1;
              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: count,
                crossAxisSpacing: 14,
                mainAxisSpacing: 14,
                childAspectRatio: count == 4
                    ? 1.8
                    : count == 2
                    ? 1.55
                    : 2.7,
                children: [
                  StatCard(
                    title: 'Products',
                    value: '${database.products.length}',
                    icon: Icons.inventory_2_outlined,
                  ),
                  StatCard(
                    title: 'Low stock items',
                    value: '${database.lowStock.length}',
                    icon: Icons.warning_amber_rounded,
                    tint: const Color(0xFFFFF0D9),
                  ),
                  StatCard(
                    title: 'Inventory at cost',
                    value: money(database.stockValue),
                    icon: Icons.account_balance_wallet_outlined,
                    tint: const Color(0xFFEEF0FA),
                  ),
                  StatCard(
                    title: 'Sales today',
                    value: money(database.todaySales),
                    icon: Icons.trending_up,
                    tint: const Color(0xFFE9F4E8),
                  ),
                ],
              );
            },
          ),
          sectionTitle(context, 'Quick actions'),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _QuickAction(
                icon: Icons.add_box_outlined,
                label: 'Add product',
                onTap: () => onNavigate(1),
              ),
              _QuickAction(
                icon: Icons.point_of_sale_outlined,
                label: 'New sale',
                onTap: () => onNavigate(2),
              ),
              _QuickAction(
                icon: Icons.local_shipping_outlined,
                label: 'Receive stock',
                onTap: () => onNavigate(3),
              ),
              _QuickAction(
                icon: Icons.person_add_alt_1_outlined,
                label: 'Add customer',
                onTap: () => onNavigate(5),
              ),
            ],
          ),
          sectionTitle(
            context,
            'Stock to check',
            trailing: TextButton(
              onPressed: () => onNavigate(1),
              child: const Text('All products'),
            ),
          ),
          if (low.isEmpty)
            EmptyState(
              icon: Icons.check_circle_outline,
              title: database.products.isEmpty
                  ? 'Start with your first product'
                  : 'All stock levels look good',
              message: database.products.isEmpty
                  ? 'Add products to track stock and sales.'
                  : 'Low stock items will appear here.',
            )
          else
            HubCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < low.length; i++)
                    _LowStockRow(product: low[i], last: i == low.length - 1),
                ],
              ),
            ),
          sectionTitle(
            context,
            'Recent sales',
            trailing: TextButton(
              onPressed: () => onNavigate(4),
              child: const Text('Sales history'),
            ),
          ),
          if (recent.isEmpty)
            const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No sales recorded',
              message: 'Completed sales will show up here.',
            )
          else
            HubCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < recent.length; i++)
                    _RecentSaleRow(
                      sale: recent[i],
                      last: i == recent.length - 1,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'morning';
    if (hour < 17) return 'afternoon';
    return 'evening';
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: onTap,
    icon: Icon(icon),
    label: Text(label),
    style: OutlinedButton.styleFrom(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(13)),
    ),
  );
}

class _LowStockRow extends StatelessWidget {
  const _LowStockRow({required this.product, required this.last});
  final Product product;
  final bool last;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFFFF0D9),
          child: Icon(Icons.inventory_2_outlined, color: Color(0xFFA66C18)),
        ),
        title: Text(
          product.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${product.category} · Reorder at ${quantityText(product.reorderLevel, product.unit)}',
        ),
        trailing: Text(
          '${quantityText(product.quantity, product.unit)} left',
          style: const TextStyle(
            color: Color(0xFFA66C18),
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      if (!last) const Divider(height: 1, indent: 68, endIndent: 14),
    ],
  );
}

class _RecentSaleRow extends StatelessWidget {
  const _RecentSaleRow({required this.sale, required this.last});
  final Sale sale;
  final bool last;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFE9F4E8),
          child: Icon(Icons.receipt_long_outlined, color: Color(0xFF32785D)),
        ),
        title: Text(
          sale.number,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text('${sale.customer} · ${dateTime(sale.createdAt)}'),
        trailing: Text(
          money(sale.total),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      if (!last) const Divider(height: 1, indent: 68, endIndent: 14),
    ],
  );
}
