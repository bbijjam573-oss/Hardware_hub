import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../models.dart';
import '../widgets.dart';

class ProductsPage extends StatefulWidget {
  const ProductsPage({super.key, required this.database});
  final AppDatabase database;
  @override
  State<ProductsPage> createState() => _ProductsPageState();
}

class _ProductsPageState extends State<ProductsPage> {
  final _search = TextEditingController();
  String _category = 'All';
  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final all = widget.database.products;
    final categories = all.map((item) => item.category).toSet().toList()
      ..sort();
    final query = _search.text.trim().toLowerCase();
    final filtered = all
        .where(
          (item) =>
              (_category == 'All' || item.category == _category) &&
              (query.isEmpty ||
                  item.name.toLowerCase().contains(query) ||
                  item.sku.toLowerCase().contains(query)),
        )
        .toList();
    return PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeading(
            title: 'Products',
            subtitle: '${all.length} items in your catalogue',
            action: FilledButton.icon(
              onPressed: () => _edit(context),
              icon: const Icon(Icons.add),
              label: const Text('Add product'),
            ),
          ),
          const SizedBox(height: 20),
          TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              prefixIcon: Icon(Icons.search),
              hintText: 'Search name or SKU',
            ),
          ),
          const SizedBox(height: 13),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final category in ['All', ...categories])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(category),
                      selected: _category == category,
                      onSelected: (_) => setState(() => _category = category),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 9),
          if (filtered.isEmpty)
            EmptyState(
              icon: all.isEmpty ? Icons.inventory_2_outlined : Icons.search_off,
              title: all.isEmpty ? 'No products yet' : 'No matching items',
              message: all.isEmpty
                  ? 'Add your catalogue and starting quantities.'
                  : 'Try another name, SKU, or category.',
              actionLabel: all.isEmpty ? 'Add a product' : null,
              onAction: all.isEmpty ? () => _edit(context) : null,
            )
          else
            ...filtered.map(
              (product) => _ProductCard(
                product: product,
                onEdit: () => _edit(context, product),
                onDelete: () => _delete(context, product),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context, [Product? product]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) =>
          ProductFormDialog(database: widget.database, existing: product),
    );
    if (saved == true) widget.database.notifyChanged();
  }

  Future<void> _delete(BuildContext context, Product product) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete product?'),
        content: Text(
          '${product.name} will be removed. Past sale and purchase records keep their saved item details.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed == true) await widget.database.deleteProduct(product.id);
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.onEdit,
    required this.onDelete,
  });
  final Product product;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) {
    final out = product.quantity <= 0;
    final low = product.isLow;
    final color = out
        ? const Color(0xFFB84D43)
        : low
        ? const Color(0xFFA66C18)
        : const Color(0xFF32785D);
    return Card(
      margin: const EdgeInsets.only(bottom: 9),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(15, 9, 8, 9),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF3F1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.handyman_outlined,
                color: Color(0xFF35665F),
              ),
            ),
            const SizedBox(width: 13),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${product.category} · ${product.sku.isEmpty ? 'No SKU' : product.sku} · ${money(product.sellingPrice)} / ${product.unit}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF72807E),
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  quantityText(product.quantity, product.unit),
                  style: TextStyle(color: color, fontWeight: FontWeight.w800),
                ),
                Text(
                  out
                      ? 'Out of stock'
                      : low
                      ? 'Low stock'
                      : 'In stock',
                  style: TextStyle(color: color, fontSize: 11),
                ),
              ],
            ),
            PopupMenuButton<String>(
              onSelected: (value) {
                if (value == 'edit') onEdit();
                if (value == 'delete') onDelete();
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'edit', child: Text('Edit')),
                PopupMenuItem(value: 'delete', child: Text('Delete')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class ProductFormDialog extends StatefulWidget {
  const ProductFormDialog({super.key, required this.database, this.existing});
  final AppDatabase database;
  final Product? existing;
  @override
  State<ProductFormDialog> createState() => _ProductFormDialogState();
}

class _ProductFormDialogState extends State<ProductFormDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _category = TextEditingController(
    text: widget.existing?.category ?? 'General',
  );
  late final _sku = TextEditingController(text: widget.existing?.sku ?? '');
  late final _quantity = TextEditingController(
    text: widget.existing == null
        ? '0'
        : quantityText(widget.existing!.quantity),
  );
  late final _reorder = TextEditingController(
    text: quantityText(widget.existing?.reorderLevel ?? 0),
  );
  late final _cost = TextEditingController(
    text: widget.existing == null
        ? ''
        : quantityText(widget.existing!.costPrice),
  );
  late final _price = TextEditingController(
    text: widget.existing == null
        ? ''
        : quantityText(widget.existing!.sellingPrice),
  );
  String _unit = 'pcs';
  String? _error;
  bool _busy = false;
  final _units = const ['pcs', 'box', 'pack', 'm', 'kg', 'L', 'set'];

  @override
  void initState() {
    super.initState();
    _unit = widget.existing?.unit ?? 'pcs';
  }

  @override
  void dispose() {
    _name.dispose();
    _category.dispose();
    _sku.dispose();
    _quantity.dispose();
    _reorder.dispose();
    _cost.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final product = Product(
      id:
          widget.existing?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      name: _name.text.trim(),
      category: _category.text.trim(),
      sku: _sku.text.trim(),
      unit: _unit,
      quantity: widget.existing?.quantity ?? double.parse(_quantity.text),
      reorderLevel: double.parse(_reorder.text),
      costPrice: double.parse(_cost.text),
      sellingPrice: double.parse(_price.text),
    );
    try {
      final error = await widget.database.saveProduct(
        product,
        isNew: widget.existing == null,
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
      Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Could not save product: $error';
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final units = _units.contains(_unit) ? _units : [..._units, _unit];
    return AlertDialog(
      title: Text(widget.existing == null ? 'Add product' : 'Edit product'),
      content: SizedBox(
        width: 510,
        child: Form(
          key: _form,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                textInput(_name, 'Product name', requiredField: true),
                const SizedBox(height: 10),
                textInput(_category, 'Category', requiredField: true),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(child: textInput(_sku, 'SKU / code')),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        initialValue: _unit,
                        decoration: const InputDecoration(labelText: 'Unit'),
                        items: [
                          for (final item in units)
                            DropdownMenuItem(value: item, child: Text(item)),
                        ],
                        onChanged: (value) =>
                            setState(() => _unit = value ?? _unit),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: textInput(
                        _quantity,
                        widget.existing == null
                            ? 'Starting quantity'
                            : 'Current quantity',
                        number: true,
                        requiredField: true,
                        enabled: widget.existing == null,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: textInput(
                        _reorder,
                        'Low-stock alert at',
                        number: true,
                        requiredField: true,
                      ),
                    ),
                  ],
                ),
                if (widget.existing != null)
                  const Padding(
                    padding: EdgeInsets.only(top: 5),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Change stock from Checkout or Purchases.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF72807E),
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: textInput(
                        _cost,
                        'Cost price',
                        number: true,
                        requiredField: true,
                        prefix: '₹ ',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: textInput(
                        _price,
                        'Selling price',
                        number: true,
                        requiredField: true,
                        prefix: '₹ ',
                      ),
                    ),
                  ],
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      _error!,
                      style: const TextStyle(color: Color(0xFFB84D43)),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy ? null : () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _busy ? null : _save,
          child: Text(_busy ? 'Saving…' : 'Save product'),
        ),
      ],
    );
  }
}
