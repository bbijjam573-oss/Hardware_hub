import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../widgets.dart';

class ReportsPage extends StatelessWidget {
  const ReportsPage({super.key, required this.database});
  final AppDatabase database;
  @override
  Widget build(BuildContext context) {
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    final recent = database.sales
        .where((sale) => sale.createdAt.isAfter(cutoff))
        .toList();
    final total = recent.fold(0.0, (sum, sale) => sum + sale.total);
    final paid = recent.fold(0.0, (sum, sale) => sum + sale.paid);
    final due = recent.fold(0.0, (sum, sale) => sum + sale.due);
    final byProduct = <String, double>{};
    for (final sale in recent) {
      for (final line in sale.lines) {
        byProduct.update(
          line.name,
          (value) => value + line.quantity,
          ifAbsent: () => line.quantity,
        );
      }
    }
    final top = byProduct.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const PageHeading(
            title: 'Reports',
            subtitle: 'A quick view of sales and stock for the last 30 days.',
          ),
          const SizedBox(height: 18),
          LayoutBuilder(
            builder: (context, constraints) {
              final count = constraints.maxWidth > 900
                  ? 4
                  : constraints.maxWidth > 540
                  ? 2
                  : 1;
              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: count,
                crossAxisSpacing: 13,
                mainAxisSpacing: 13,
                childAspectRatio: count == 4
                    ? 1.85
                    : count == 2
                    ? 1.6
                    : 2.8,
                children: [
                  StatCard(
                    title: 'Sales total',
                    value: money(total),
                    icon: Icons.trending_up,
                  ),
                  StatCard(
                    title: 'Payments received',
                    value: money(paid),
                    icon: Icons.payments_outlined,
                    tint: const Color(0xFFE9F4E8),
                  ),
                  StatCard(
                    title: 'Customer balance due',
                    value: money(due),
                    icon: Icons.account_balance_outlined,
                    tint: const Color(0xFFFFF0D9),
                  ),
                  StatCard(
                    title: 'Items below reorder',
                    value: '${database.lowStock.length}',
                    icon: Icons.warning_amber_rounded,
                    tint: const Color(0xFFEEF0FA),
                  ),
                ],
              );
            },
          ),
          sectionTitle(context, 'Best-selling products'),
          if (top.isEmpty)
            const EmptyState(
              icon: Icons.bar_chart_outlined,
              title: 'No sales data yet',
              message:
                  'Product sales will appear after you complete a checkout.',
            )
          else
            HubCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < top.take(10).length; i++)
                    _TopProductRow(
                      rank: i + 1,
                      name: top[i].key,
                      quantity: top[i].value,
                      last: i == top.take(10).length - 1,
                    ),
                ],
              ),
            ),
          sectionTitle(context, 'Inventory valuation'),
          HubCard(
            child: Row(
              children: [
                const Expanded(
                  child: Text(
                    'Current stock value at cost',
                    style: TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                Text(
                  money(database.stockValue),
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TopProductRow extends StatelessWidget {
  const _TopProductRow({
    required this.rank,
    required this.name,
    required this.quantity,
    required this.last,
  });
  final int rank;
  final String name;
  final double quantity;
  final bool last;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        leading: CircleAvatar(
          radius: 17,
          backgroundColor: const Color(0xFFEAF3F1),
          child: Text(
            '$rank',
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: Color(0xFF176B63),
            ),
          ),
        ),
        title: Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
        trailing: Text(
          '${quantityText(quantity)} sold',
          style: const TextStyle(color: Color(0xFF72807E)),
        ),
      ),
      if (!last) const Divider(height: 1, indent: 64, endIndent: 14),
    ],
  );
}

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key, required this.database, required this.onLock});
  final AppDatabase database;
  final VoidCallback onLock;
  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  late final Future<String> _location = widget.database.location;
  bool _exporting = false;
  Future<void> _export() async {
    setState(() => _exporting = true);
    try {
      await widget.database.exportBackup();
      if (mounted) showMessage(context, 'JSON backup saved.');
    } catch (error) {
      if (mounted) {
        showMessage(context, 'Could not export backup: $error', error: true);
      }
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  Future<void> _changePin() async {
    final changed = await showDialog<bool>(
      context: context,
      builder: (_) => _ChangePinDialog(database: widget.database),
    );
    if (changed == true) {
      widget.database.notifyChanged();
      if (mounted) showMessage(context, 'PIN updated.');
    }
  }

  Future<void> _editShopDetails() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => _EditShopDetailsDialog(database: widget.database),
    );
    if (saved == true) {
      widget.database.notifyChanged();
      if (mounted) showMessage(context, 'Shop receipt details updated.');
    }
  }

  @override
  Widget build(BuildContext context) => PageFrame(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PageHeading(
          title: 'Settings',
          subtitle: 'Shop profile, local data, and access.',
        ),
        const SizedBox(height: 18),
        HubCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if ((widget.database.shop?.logoBase64 ?? '').isNotEmpty) ...[
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF3F1),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: Image.memory(
                        base64Decode(widget.database.shop!.logoBase64),
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.database.shop?.name ?? 'Shop',
                          style: Theme.of(context).textTheme.titleLarge
                              ?.copyWith(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 4),
                        Text('Owner: ${widget.database.shop?.owner ?? '—'}'),
                        if ((widget.database.shop?.phone ?? '').isNotEmpty)
                          Text('Phone: ${widget.database.shop!.phone}'),
                        if ((widget.database.shop?.address ?? '').isNotEmpty)
                          Text('Address: ${widget.database.shop!.address}'),
                        if ((widget.database.shop?.email ?? '').isNotEmpty)
                          Text('Email: ${widget.database.shop!.email}'),
                        if ((widget.database.shop?.gstin ?? '').isNotEmpty)
                          Text('GSTIN: ${widget.database.shop!.gstin}'),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _editShopDetails,
                icon: const Icon(Icons.edit_outlined),
                label: const Text('Edit shop receipt details'),
              ),
              const Divider(height: 25),
              const Text(
                'JSON database location',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 6),
              FutureBuilder<String>(
                future: _location,
                builder: (context, snapshot) => SelectableText(
                  snapshot.data ?? 'Finding database file…',
                  style: const TextStyle(
                    color: Color(0xFF72807E),
                    fontSize: 12,
                  ),
                ),
              ),
              const SizedBox(height: 5),
              const Text(
                'On Chrome the app keeps JSON data in browser storage. On Windows and mobile it writes a JSON file in app storage.',
                style: TextStyle(color: Color(0xFF72807E), fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        HubCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Back up your data',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 5),
              const Text(
                'Create a copy of your products, contacts, sales, and purchases as a JSON file.',
              ),
              const SizedBox(height: 13),
              FilledButton.tonalIcon(
                onPressed: _exporting ? null : _export,
                icon: const Icon(Icons.download_outlined),
                label: Text(
                  _exporting ? 'Preparing backup…' : 'Download JSON backup',
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        HubCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Access',
                style: Theme.of(
                  context,
                ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  OutlinedButton.icon(
                    onPressed: _changePin,
                    icon: const Icon(Icons.lock_reset_outlined),
                    label: const Text('Change owner PIN'),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.onLock,
                    icon: const Icon(Icons.lock_outline),
                    label: const Text('Lock app'),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _EditShopDetailsDialog extends StatefulWidget {
  const _EditShopDetailsDialog({required this.database});
  final AppDatabase database;

  @override
  State<_EditShopDetailsDialog> createState() => _EditShopDetailsDialogState();
}

class _EditShopDetailsDialogState extends State<_EditShopDetailsDialog> {
  final _form = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _owner;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _email;
  late final TextEditingController _gstin;
  late String _logoBase64;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final shop = widget.database.shop!;
    _name = TextEditingController(text: shop.name);
    _owner = TextEditingController(text: shop.owner);
    _phone = TextEditingController(text: shop.phone);
    _address = TextEditingController(text: shop.address);
    _email = TextEditingController(text: shop.email);
    _gstin = TextEditingController(text: shop.gstin);
    _logoBase64 = shop.logoBase64;
  }

  @override
  void dispose() {
    _name.dispose();
    _owner.dispose();
    _phone.dispose();
    _address.dispose();
    _email.dispose();
    _gstin.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['png', 'jpg', 'jpeg'],
      );
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > 1500 * 1024) {
        if (mounted) {
          setState(() => _error = 'Choose a logo image smaller than 1.5 MB.');
        }
        return;
      }
      if (mounted) {
        setState(() {
          _logoBase64 = base64Encode(bytes);
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) setState(() => _error = 'Could not open that image: $error');
    }
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.database.updateShopDetails(
        name: _name.text,
        owner: _owner.text,
        phone: _phone.text,
        address: _address.text,
        email: _email.text,
        gstin: _gstin.text,
        logoBase64: _logoBase64,
        notify: false,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not save shop details: $error');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  String? _required(String? value) =>
      value == null || value.trim().isEmpty ? 'This field is required.' : null;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Shop receipt details'),
    content: SizedBox(
      width: 480,
      child: SingleChildScrollView(
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                decoration: const InputDecoration(labelText: 'Shop name'),
                validator: _required,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _owner,
                decoration: const InputDecoration(labelText: 'Owner name'),
                validator: _required,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _phone,
                keyboardType: TextInputType.phone,
                decoration: const InputDecoration(labelText: 'Shop phone'),
                validator: _required,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _address,
                minLines: 2,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Shop address',
                  alignLabelWithHint: true,
                ),
                validator: _required,
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Email (optional)',
                ),
                validator: (value) {
                  final email = value?.trim() ?? '';
                  return email.isNotEmpty &&
                          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)
                      ? 'Enter a valid email address.'
                      : null;
                },
              ),
              const SizedBox(height: 10),
              TextFormField(
                controller: _gstin,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'GSTIN (optional)',
                ),
              ),
              const SizedBox(height: 10),
              ShopLogoPicker(
                logoBase64: _logoBase64,
                onPick: _pickLogo,
                onRemove: () => setState(() => _logoBase64 = ''),
              ),
              if (_error != null) ...[
                const SizedBox(height: 8),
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
        onPressed: _saving ? null : () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(_saving ? 'Saving…' : 'Save details'),
      ),
    ],
  );
}

class _ChangePinDialog extends StatefulWidget {
  const _ChangePinDialog({required this.database});
  final AppDatabase database;
  @override
  State<_ChangePinDialog> createState() => _ChangePinDialogState();
}

class _ChangePinDialogState extends State<_ChangePinDialog> {
  final _form = GlobalKey<FormState>();
  final _old = TextEditingController();
  final _new = TextEditingController();
  final _confirm = TextEditingController();
  String? _error;
  bool _busy = false;
  @override
  void dispose() {
    _old.dispose();
    _new.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    if (!widget.database.verifyPin(_old.text)) {
      setState(() => _error = 'Current PIN is not correct.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.database.changePin(_new.text, notify: false);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Could not change PIN: $error';
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Change owner PIN'),
    content: SizedBox(
      width: 400,
      child: Form(
        key: _form,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            textInput(_old, 'Current PIN', requiredField: true, obscure: true),
            const SizedBox(height: 10),
            textInput(
              _new,
              'New 4–8 digit PIN',
              requiredField: true,
              obscure: true,
              validator: (value) =>
                  value == null || !RegExp(r'^\d{4,8}$').hasMatch(value)
                  ? 'Use 4 to 8 digits.'
                  : null,
            ),
            const SizedBox(height: 10),
            textInput(
              _confirm,
              'Confirm new PIN',
              requiredField: true,
              obscure: true,
              validator: (value) =>
                  value != _new.text ? 'PINs do not match.' : null,
            ),
            if (_error != null) ...[
              const SizedBox(height: 9),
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
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.pop(context, false),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _busy ? null : _save,
        child: Text(_busy ? 'Saving…' : 'Update PIN'),
      ),
    ],
  );
}
