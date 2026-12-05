import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../models.dart';
import '../widgets.dart';

class PurchasesPage extends StatefulWidget {
  const PurchasesPage({super.key, required this.database});
  final AppDatabase database;
  @override
  State<PurchasesPage> createState() => _PurchasesPageState();
}

class _PurchasesPageState extends State<PurchasesPage> {
  final _form = GlobalKey<FormState>();
  final _quantity = TextEditingController();
  final _cost = TextEditingController();
  final _note = TextEditingController();
  String? _productId;
  String _supplierId = 'none';
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _quantity.dispose();
    _cost.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _receive() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    final item = widget.database.products
        .where((product) => product.id == _productId)
        .firstOrNull;
    if (item == null) {
      setState(() => _error = 'Choose a product first.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    final now = DateTime.now();
    final qty = double.parse(_quantity.text);
    final unitCost = double.parse(_cost.text);
    final purchase = Purchase(
      id: now.microsecondsSinceEpoch.toString(),
      number: 'PO-${now.millisecondsSinceEpoch}',
      createdAt: now,
      supplier:
          widget.database.suppliers
              .where((contact) => contact.id == _supplierId)
              .firstOrNull
              ?.name ??
          'Supplier not selected',
      lines: [
        SaleLine(
          productId: item.id,
          name: item.name,
          quantity: qty,
          unit: item.unit,
          price: unitCost,
        ),
      ],
      note: _note.text.trim(),
    );
    try {
      final error = await widget.database.createPurchase(
        purchase,
        notify: false,
      );
      if (!mounted) return;
      if (error != null) {
        setState(() {
          _error = error;
          _busy = false;
        });
        return;
      }
      setState(() {
        _quantity.clear();
        _cost.clear();
        _note.clear();
        _busy = false;
      });
      widget.database.notifyChanged();
      showMessage(context, 'Stock received · ${purchase.number}');
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Could not save purchase: $error';
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final products = widget.database.products;
    if (_productId == null || !products.any((item) => item.id == _productId)) {
      _productId = products.isEmpty ? null : products.first.id;
    }
    final suppliers = widget.database.suppliers;
    if (_supplierId != 'none' &&
        !suppliers.any((item) => item.id == _supplierId)) {
      _supplierId = 'none';
    }
    return PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeading(
            title: 'Purchases',
            subtitle: 'Record stock received from suppliers.',
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final form = _purchaseForm(products, suppliers);
              final history = _history(widget.database.purchases);
              if (constraints.maxWidth < 900) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [form, const SizedBox(height: 20), history],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(flex: 5, child: form),
                  const SizedBox(width: 18),
                  Expanded(flex: 6, child: history),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _purchaseForm(
    List<Product> products,
    List<Contact> suppliers,
  ) => HubCard(
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Receive stock',
            style: Theme.of(
              context,
            ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 14),
          if (products.isEmpty)
            const Text(
              'Add a product before recording a purchase.',
              style: TextStyle(color: Color(0xFF72807E)),
            )
          else ...[
            DropdownButtonFormField<String>(
              initialValue: _productId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Product'),
              items: [
                for (final item in products)
                  DropdownMenuItem(
                    value: item.id,
                    child: Text(
                      '${item.name} · ${quantityText(item.quantity, item.unit)} now',
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) => setState(() => _productId = value),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<String>(
              initialValue: _supplierId,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Supplier'),
              items: [
                const DropdownMenuItem(
                  value: 'none',
                  child: Text('Select later / unknown'),
                ),
                for (final item in suppliers)
                  DropdownMenuItem(
                    value: item.id,
                    child: Text(item.name, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) =>
                  setState(() => _supplierId = value ?? 'none'),
            ),
            const SizedBox(height: 10),
            textInput(
              _quantity,
              'Quantity received',
              number: true,
              requiredField: true,
            ),
            const SizedBox(height: 10),
            textInput(
              _cost,
              'Cost per unit',
              number: true,
              requiredField: true,
              prefix: '₹ ',
            ),
            const SizedBox(height: 10),
            textInput(_note, 'Note / supplier invoice number'),
            if (_error != null) ...[
              const SizedBox(height: 8),
              Text(_error!, style: const TextStyle(color: Color(0xFFB84D43))),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _busy ? null : _receive,
              icon: const Icon(Icons.add_box_outlined),
              label: Text(_busy ? 'Saving…' : 'Add stock to inventory'),
            ),
          ],
        ],
      ),
    ),
  );

  Widget _history(List<Purchase> purchases) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        'Recent purchases',
        style: Theme.of(
          context,
        ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
      ),
      const SizedBox(height: 10),
      if (purchases.isEmpty)
        const EmptyState(
          icon: Icons.local_shipping_outlined,
          title: 'No purchases yet',
          message: 'Stock receipts and supplier details will appear here.',
        )
      else
        HubCard(
          padding: EdgeInsets.zero,
          child: Column(
            children: [
              for (var i = 0; i < purchases.length; i++)
                _PurchaseRow(
                  purchase: purchases[i],
                  last: i == purchases.length - 1,
                ),
            ],
          ),
        ),
    ],
  );
}

class _PurchaseRow extends StatelessWidget {
  const _PurchaseRow({required this.purchase, required this.last});
  final Purchase purchase;
  final bool last;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        leading: const CircleAvatar(
          backgroundColor: Color(0xFFEAF3F1),
          child: Icon(Icons.local_shipping_outlined, color: Color(0xFF35665F)),
        ),
        title: Text(
          purchase.number,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          '${purchase.supplier} · ${purchase.lines.map((line) => line.name).join(', ')} · ${dateTime(purchase.createdAt)}',
        ),
        trailing: Text(
          money(purchase.total),
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
      ),
      if (!last) const Divider(height: 1, indent: 70, endIndent: 14),
    ],
  );
}
