import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../models.dart';
import '../receipt_pdf.dart';
import '../widgets.dart';

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key, required this.database});
  final AppDatabase database;
  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _search = TextEditingController();
  final _paid = TextEditingController();
  final Map<String, double> _cart = {};
  String _customer = 'walk-in';
  String _payment = 'Cash';
  bool _busy = false;
  @override
  void dispose() {
    _search.dispose();
    _paid.dispose();
    super.dispose();
  }

  List<SaleLine> get _lines {
    final products = {
      for (final item in widget.database.products) item.id: item,
    };
    return [
      for (final entry in _cart.entries)
        if (products[entry.key] case final p?)
          SaleLine(
            productId: p.id,
            name: p.name,
            quantity: entry.value,
            unit: p.unit,
            price: p.sellingPrice,
          ),
    ];
  }

  double get _total => _lines.fold(0, (sum, line) => sum + line.total);
  double get _receivedValue =>
      double.tryParse(_paid.text.trim()) ?? (_payment == 'Credit' ? 0 : _total);
  double get _changeDue => _payment == 'Cash'
      ? (_receivedValue - _total).clamp(0, double.infinity).toDouble()
      : 0;
  double get _balanceDue => (_total - _receivedValue.clamp(0, _total))
      .clamp(0, double.infinity)
      .toDouble();

  void _add(Product product) {
    final current = _cart[product.id] ?? 0;
    if (current >= product.quantity) {
      showMessage(
        context,
        'Only ${quantityText(product.quantity, product.unit)} available.',
        error: true,
      );
      return;
    }
    setState(() => _cart[product.id] = current + 1);
  }

  void _change(Product product, double delta) {
    final value = (_cart[product.id] ?? 0) + delta;
    setState(() {
      if (value <= 0) {
        _cart.remove(product.id);
      } else {
        _cart[product.id] = value;
      }
    });
  }

  Future<void> _complete() async {
    if (_lines.isEmpty) return;
    final total = _total;
    final received = _paid.text.trim().isEmpty
        ? (_payment == 'Credit' ? 0.0 : total)
        : double.tryParse(_paid.text.trim());
    if (received == null ||
        !received.isFinite ||
        received < 0 ||
        (_payment == 'Cash' && received < total) ||
        (_payment != 'Cash' && received > total)) {
      showMessage(
        context,
        _payment == 'Cash'
            ? 'Cash received must be at least ${money(total)}.'
            : 'Enter an amount from ₹0 to ${money(total)}.',
        error: true,
      );
      return;
    }
    setState(() => _busy = true);
    final now = DateTime.now();
    final selectedCustomer = widget.database.customers
        .where((item) => item.id == _customer)
        .firstOrNull;
    final sale = Sale(
      id: now.microsecondsSinceEpoch.toString(),
      number: 'INV-${now.millisecondsSinceEpoch}',
      createdAt: now,
      customer: selectedCustomer?.name ?? 'Walk-in',
      paymentMethod: _payment,
      lines: _lines,
      received: received,
    );
    try {
      final error = await widget.database.createSale(sale, notify: false);
      if (!mounted) return;
      if (error != null) {
        showMessage(context, error, error: true);
      } else {
        setState(() {
          _cart.clear();
          _paid.clear();
          _customer = 'walk-in';
          _payment = 'Cash';
        });
        widget.database.notifyChanged();
        await showDialog<void>(
          context: context,
          builder: (_) =>
              SaleReceiptDialog(sale: sale, shop: widget.database.shop),
        );
      }
    } catch (error) {
      if (mounted) {
        showMessage(context, 'Could not save sale: $error', error: true);
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final search = _search.text.trim().toLowerCase();
    final products = widget.database.products
        .where(
          (item) =>
              item.quantity > 0 &&
              (search.isEmpty ||
                  item.name.toLowerCase().contains(search) ||
                  item.sku.toLowerCase().contains(search)),
        )
        .toList();
    final customers = widget.database.customers;
    if (_customer != 'walk-in' &&
        !customers.any((item) => item.id == _customer)) {
      _customer = 'walk-in';
    }
    return PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeading(
            title: 'Checkout',
            subtitle:
                'Build a cart, take payment, and reduce stock automatically.',
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 850) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _catalogue(products),
                    const SizedBox(height: 18),
                    _cartPanel(customers),
                  ],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 6, child: _catalogue(products)),
                  const SizedBox(width: 16),
                  Expanded(flex: 5, child: _cartPanel(customers)),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _catalogue(List<Product> products) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      TextField(
        controller: _search,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search),
          hintText: 'Find an item to sell',
        ),
      ),
      const SizedBox(height: 12),
      if (products.isEmpty)
        const EmptyState(
          icon: Icons.inventory_2_outlined,
          title: 'No sellable items',
          message: 'Add products and stock before checkout.',
        ),
      for (final product in products.take(30))
        Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(
              product.name,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            subtitle: Text(
              '${product.sku.isEmpty ? product.category : product.sku} · ${quantityText(product.quantity, product.unit)} available',
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  money(product.sellingPrice),
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 10),
                IconButton.filledTonal(
                  onPressed: () => _add(product),
                  icon: const Icon(Icons.add),
                  tooltip: 'Add to cart',
                ),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _cartPanel(List<Contact> customers) => HubCard(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Sale cart',
                style: Theme.of(
                  context,
                ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
              ),
            ),
            Text(
              '${_cart.length} items',
              style: const TextStyle(color: Color(0xFF72807E)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (_cart.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Text(
              'Add products from the list to start a sale.',
              style: TextStyle(color: Color(0xFF72807E)),
            ),
          )
        else ...[
          for (final line in _lines)
            _CartLine(
              line: line,
              onMinus: () => _change(
                widget.database.products.firstWhere(
                  (item) => item.id == line.productId,
                ),
                -1,
              ),
              onPlus: () => _change(
                widget.database.products.firstWhere(
                  (item) => item.id == line.productId,
                ),
                1,
              ),
            ),
          const Divider(height: 20),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Total',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
              Text(
                money(_total),
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 18,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            initialValue: _customer,
            decoration: const InputDecoration(labelText: 'Customer'),
            items: [
              const DropdownMenuItem(
                value: 'walk-in',
                child: Text('Walk-in customer'),
              ),
              for (final item in customers)
                DropdownMenuItem(value: item.id, child: Text(item.name)),
            ],
            onChanged: (value) =>
                setState(() => _customer = value ?? 'walk-in'),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            initialValue: _payment,
            decoration: const InputDecoration(labelText: 'Payment method'),
            items: const [
              DropdownMenuItem(value: 'Cash', child: Text('Cash')),
              DropdownMenuItem(value: 'UPI', child: Text('UPI')),
              DropdownMenuItem(value: 'Card', child: Text('Card')),
              DropdownMenuItem(value: 'Credit', child: Text('Credit / due')),
            ],
            onChanged: (value) => setState(() => _payment = value ?? 'Cash'),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _paid,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              labelText: _payment == 'Cash'
                  ? 'Cash received'
                  : 'Amount received',
              prefixText: '₹ ',
              hintText: _payment == 'Credit'
                  ? '0.00'
                  : _total.toStringAsFixed(2),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerRight,
            child: Text(
              _payment == 'Cash' && _receivedValue < _total
                  ? 'Still to collect: ${money(_total - _receivedValue)}'
                  : _payment == 'Cash'
                  ? 'Change to give: ${money(_changeDue)}'
                  : 'Balance due: ${money(_balanceDue)}',
              style: TextStyle(
                fontWeight: FontWeight.w700,
                color:
                    _payment == 'Cash' &&
                        _receivedValue >= _total &&
                        _changeDue > 0
                    ? const Color(0xFF176B63)
                    : _payment == 'Cash' && _receivedValue < _total
                    ? const Color(0xFFAD6A14)
                    : const Color(0xFF72807E),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed: _busy ? null : _complete,
              icon: const Icon(Icons.check),
              label: Text(_busy ? 'Saving sale…' : 'Complete sale'),
            ),
          ),
        ],
      ],
    ),
  );
}

class _CartLine extends StatelessWidget {
  const _CartLine({
    required this.line,
    required this.onMinus,
    required this.onPlus,
  });
  final SaleLine line;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                line.name,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              Text(
                '${money(line.price)} / ${line.unit}',
                style: const TextStyle(fontSize: 11, color: Color(0xFF72807E)),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: onMinus,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        Text(
          quantityText(line.quantity),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        IconButton(
          onPressed: onPlus,
          icon: const Icon(Icons.add_circle_outline),
        ),
        const SizedBox(width: 4),
        Text(
          money(line.total),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ],
    ),
  );
}

class SalesPage extends StatelessWidget {
  const SalesPage({super.key, required this.database});
  final AppDatabase database;
  @override
  Widget build(BuildContext context) {
    final sales = database.sales;
    final due = sales.fold(0.0, (sum, sale) => sum + sale.due);
    return PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeading(
            title: 'Sales & invoices',
            subtitle: '${sales.length} receipts · ${money(due)} outstanding',
          ),
          const SizedBox(height: 18),
          if (sales.isEmpty)
            const EmptyState(
              icon: Icons.receipt_long_outlined,
              title: 'No invoices yet',
              message: 'Completed checkouts will appear here.',
            )
          else
            HubCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < sales.length; i++)
                    _SaleRow(
                      sale: sales[i],
                      shop: database.shop,
                      last: i == sales.length - 1,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _SaleRow extends StatelessWidget {
  const _SaleRow({required this.sale, required this.shop, required this.last});
  final Sale sale;
  final ShopProfile? shop;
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
        subtitle: Text(
          '${sale.customer} · ${dateTime(sale.createdAt)} · ${sale.lines.length} lines',
        ),
        trailing: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              money(sale.total),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            Text(
              sale.due > 0 ? 'Due ${money(sale.due)}' : sale.paymentMethod,
              style: TextStyle(
                fontSize: 11,
                color: sale.due > 0
                    ? const Color(0xFFAD6A14)
                    : const Color(0xFF72807E),
              ),
            ),
          ],
        ),
        onTap: () => showDialog<void>(
          context: context,
          builder: (_) => SaleReceiptDialog(sale: sale, shop: shop),
        ),
      ),
      if (!last) const Divider(height: 1, indent: 70, endIndent: 14),
    ],
  );
}

class SaleReceiptDialog extends StatelessWidget {
  const SaleReceiptDialog({super.key, required this.sale, required this.shop});
  final Sale sale;
  final ShopProfile? shop;

  String get shopName =>
      shop?.name.trim().isNotEmpty == true ? shop!.name.trim() : 'Hardware Hub';

  Future<void> _print(BuildContext context) async {
    try {
      await printSaleReceipt(sale, shop);
    } catch (error) {
      if (context.mounted) {
        showMessage(context, 'Could not create receipt: $error', error: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(shopName),
    content: SizedBox(
      width: 460,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Receipt ${sale.number} · ${dateTime(sale.createdAt)}',
              style: const TextStyle(color: Color(0xFF72807E)),
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Text('Customer: ${sale.customer}'),
          ),
          const Divider(height: 20),
          for (final line in sale.lines)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      '${line.name}  ×  ${quantityText(line.quantity, line.unit)}',
                    ),
                  ),
                  Text(money(line.total)),
                ],
              ),
            ),
          const Divider(height: 20),
          _AmountRow(label: 'Total', value: sale.total),
          if (sale.paymentMethod == 'Cash') ...[
            _AmountRow(label: 'Cash received', value: sale.received),
            _AmountRow(label: 'Change to give', value: sale.change),
          ],
          _AmountRow(
            label: 'Amount paid · ${sale.paymentMethod}',
            value: sale.paid,
          ),
          if (sale.due > 0) _AmountRow(label: 'Balance due', value: sale.due),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Close'),
      ),
      FilledButton.icon(
        onPressed: () => _print(context),
        icon: const Icon(Icons.print_outlined),
        label: const Text('Print / Save PDF'),
      ),
    ],
  );
}

class _AmountRow extends StatelessWidget {
  const _AmountRow({required this.label, required this.value});
  final String label;
  final double value;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        Expanded(child: Text(label)),
        Text(money(value), style: const TextStyle(fontWeight: FontWeight.w700)),
      ],
    ),
  );
}
