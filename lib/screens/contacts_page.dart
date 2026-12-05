import 'package:flutter/material.dart';

import '../data/app_database.dart';
import '../models.dart';
import '../widgets.dart';

class ContactsPage extends StatelessWidget {
  const ContactsPage({
    super.key,
    required this.database,
    required this.collection,
  });
  final AppDatabase database;
  final String collection;
  bool get _customers => collection == 'customers';

  @override
  Widget build(BuildContext context) {
    final contacts = _customers ? database.customers : database.suppliers;
    final title = _customers ? 'Customers' : 'Suppliers';
    return PageFrame(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PageHeading(
            title: title,
            subtitle:
                'Keep your ${_customers ? 'customer' : 'supplier'} details in one place.',
            action: FilledButton.icon(
              onPressed: () => _edit(context),
              icon: const Icon(Icons.person_add_alt_1),
              label: Text('Add ${_customers ? 'customer' : 'supplier'}'),
            ),
          ),
          const SizedBox(height: 18),
          if (contacts.isEmpty)
            EmptyState(
              icon: _customers
                  ? Icons.people_outline
                  : Icons.store_mall_directory_outlined,
              title: 'No ${title.toLowerCase()} yet',
              message:
                  'Save names and contact details for faster checkout and purchases.',
              actionLabel: 'Add ${_customers ? 'customer' : 'supplier'}',
              onAction: () => _edit(context),
            )
          else
            HubCard(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  for (var i = 0; i < contacts.length; i++)
                    _ContactRow(
                      contact: contacts[i],
                      last: i == contacts.length - 1,
                      onEdit: () => _edit(context, contacts[i]),
                      onDelete: () => _delete(context, contacts[i]),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _edit(BuildContext context, [Contact? contact]) async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => ContactFormDialog(
        database: database,
        collection: collection,
        existing: contact,
      ),
    );
    if (saved == true) database.notifyChanged();
  }

  Future<void> _delete(BuildContext context, Contact contact) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete contact?'),
        content: Text('${contact.name} will be removed from this list.'),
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
    if (ok == true) await database.deleteContact(collection, contact.id);
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow({
    required this.contact,
    required this.last,
    required this.onEdit,
    required this.onDelete,
  });
  final Contact contact;
  final bool last;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  @override
  Widget build(BuildContext context) => Column(
    children: [
      ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        leading: CircleAvatar(
          backgroundColor: const Color(0xFFEAF3F1),
          child: Text(
            contact.name.isEmpty ? '?' : contact.name[0].toUpperCase(),
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF176B63),
            ),
          ),
        ),
        title: Text(
          contact.name,
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(
          [
            contact.company,
            contact.phone,
            contact.email,
          ].where((item) => item.isNotEmpty).join(' · '),
        ),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') onEdit();
            if (value == 'delete') onDelete();
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'edit', child: Text('Edit')),
            PopupMenuItem(value: 'delete', child: Text('Delete')),
          ],
        ),
      ),
      if (!last) const Divider(height: 1, indent: 72, endIndent: 14),
    ],
  );
}

class ContactFormDialog extends StatefulWidget {
  const ContactFormDialog({
    super.key,
    required this.database,
    required this.collection,
    this.existing,
  });
  final AppDatabase database;
  final String collection;
  final Contact? existing;
  @override
  State<ContactFormDialog> createState() => _ContactFormDialogState();
}

class _ContactFormDialogState extends State<ContactFormDialog> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.existing?.name ?? '');
  late final _company = TextEditingController(
    text: widget.existing?.company ?? '',
  );
  late final _phone = TextEditingController(text: widget.existing?.phone ?? '');
  late final _email = TextEditingController(text: widget.existing?.email ?? '');
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  String? _error;
  bool _busy = false;
  String get _kind =>
      widget.collection == 'customers' ? 'customer' : 'supplier';
  @override
  void dispose() {
    _name.dispose();
    _company.dispose();
    _phone.dispose();
    _email.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    final contact = Contact(
      id:
          widget.existing?.id ??
          DateTime.now().microsecondsSinceEpoch.toString(),
      name: _name.text.trim(),
      company: _company.text.trim(),
      phone: _phone.text.trim(),
      email: _email.text.trim(),
      note: _note.text.trim(),
    );
    try {
      await widget.database.saveContact(
        widget.collection,
        contact,
        notify: false,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _error = 'Could not save contact: $error';
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('${widget.existing == null ? 'Add' : 'Edit'} $_kind'),
    content: SizedBox(
      width: 460,
      child: Form(
        key: _form,
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              textInput(_name, 'Name', requiredField: true),
              const SizedBox(height: 10),
              textInput(_company, 'Company (optional)'),
              const SizedBox(height: 10),
              textInput(_phone, 'Phone'),
              const SizedBox(height: 10),
              textInput(_email, 'Email'),
              const SizedBox(height: 10),
              textInput(_note, 'Note'),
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
        child: Text(_busy ? 'Saving…' : 'Save'),
      ),
    ],
  );
}
