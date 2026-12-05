import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';

import 'data/app_database.dart';
import 'screens/contacts_page.dart';
import 'screens/dashboard_page.dart';
import 'screens/products_page.dart';
import 'screens/purchases_page.dart';
import 'screens/reports_page.dart';
import 'screens/sales_page.dart';
import 'widgets.dart';

void main() => runApp(const HardwareHubApp());

class HardwareHubApp extends StatefulWidget {
  const HardwareHubApp({super.key});
  @override
  State<HardwareHubApp> createState() => _HardwareHubAppState();
}

class _HardwareHubAppState extends State<HardwareHubApp> {
  final AppDatabase _database = AppDatabase();
  late Future<void> _loading = _database.load();
  bool _signedIn = false;

  @override
  void dispose() {
    _database.dispose();
    super.dispose();
  }

  void _retry() => setState(() => _loading = _database.load());

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Hardware Hub',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF176B63)),
      scaffoldBackgroundColor: const Color(0xFFF4F6F5),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFF4F6F5),
        surfaceTintColor: Colors.transparent,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(18),
          side: const BorderSide(color: Color(0xFFE5EBE9)),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFDCE4E2)),
        ),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 13,
        ),
      ),
    ),
    home: FutureBuilder<void>(
      future: _loading,
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const _LoadingScreen();
        }
        if (snapshot.hasError) {
          return _DatabaseErrorScreen(
            error: snapshot.error.toString(),
            onRetry: _retry,
          );
        }
        if (!_database.isSetUp) {
          return ShopSetupScreen(
            database: _database,
            onComplete: () => setState(() => _signedIn = true),
          );
        }
        if (!_signedIn) {
          return LoginScreen(
            database: _database,
            onSuccess: () => setState(() => _signedIn = true),
          );
        }
        return MainShell(
          database: _database,
          onLock: () => setState(() => _signedIn = false),
        );
      },
    ),
  );
}

class _LoadingScreen extends StatelessWidget {
  const _LoadingScreen();
  @override
  Widget build(BuildContext context) =>
      const Scaffold(body: Center(child: CircularProgressIndicator()));
}

class _DatabaseErrorScreen extends StatelessWidget {
  const _DatabaseErrorScreen({required this.error, required this.onRetry});
  final String error;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: HubCard(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.warning_amber_rounded,
                  color: Color(0xFFB84D43),
                  size: 42,
                ),
                const SizedBox(height: 12),
                Text(
                  'Could not open the shop database',
                  style: Theme.of(context).textTheme.titleLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Color(0xFF72807E)),
                ),
                const SizedBox(height: 18),
                FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

class ShopSetupScreen extends StatefulWidget {
  const ShopSetupScreen({
    super.key,
    required this.database,
    required this.onComplete,
  });
  final AppDatabase database;
  final VoidCallback onComplete;
  @override
  State<ShopSetupScreen> createState() => _ShopSetupScreenState();
}

class _ShopSetupScreenState extends State<ShopSetupScreen> {
  final _form = GlobalKey<FormState>();
  final _shop = TextEditingController();
  final _owner = TextEditingController();
  final _phone = TextEditingController();
  final _address = TextEditingController();
  final _email = TextEditingController();
  final _gstin = TextEditingController();
  final _pin = TextEditingController();
  final _confirm = TextEditingController();
  String _logoBase64 = '';
  bool _busy = false;
  String? _error;
  @override
  void dispose() {
    _shop.dispose();
    _owner.dispose();
    _phone.dispose();
    _address.dispose();
    _email.dispose();
    _gstin.dispose();
    _pin.dispose();
    _confirm.dispose();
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

  Future<void> _create() async {
    if (!(_form.currentState?.validate() ?? false)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.database.setupShop(
        name: _shop.text,
        owner: _owner.text,
        pin: _pin.text,
        phone: _phone.text,
        address: _address.text,
        email: _email.text,
        gstin: _gstin.text,
        logoBase64: _logoBase64,
      );
      if (mounted) widget.onComplete();
    } catch (error) {
      if (mounted) {
        setState(() => _error = 'Could not save the shop profile: $error');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => _AuthLayout(
    icon: Icons.storefront_outlined,
    title: 'Set up your shop',
    subtitle: 'Add your shop details for customer invoices and create a PIN.',
    child: Form(
      key: _form,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _shop,
            decoration: const InputDecoration(
              labelText: 'Shop name',
              prefixIcon: Icon(Icons.store),
            ),
            validator: _required,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _owner,
            decoration: const InputDecoration(
              labelText: 'Owner name',
              prefixIcon: Icon(Icons.person_outline),
            ),
            validator: _required,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _phone,
            keyboardType: TextInputType.phone,
            decoration: const InputDecoration(
              labelText: 'Shop phone number',
              prefixIcon: Icon(Icons.phone_outlined),
            ),
            validator: _required,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _address,
            minLines: 2,
            maxLines: 3,
            decoration: const InputDecoration(
              labelText: 'Shop address',
              alignLabelWithHint: true,
              prefixIcon: Icon(Icons.location_on_outlined),
            ),
            validator: _required,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            decoration: const InputDecoration(
              labelText: 'Email (optional)',
              prefixIcon: Icon(Icons.email_outlined),
            ),
            validator: (value) {
              final email = value?.trim() ?? '';
              if (email.isNotEmpty &&
                  !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
                return 'Enter a valid email address.';
              }
              return null;
            },
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _gstin,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'GSTIN (optional)',
              prefixIcon: Icon(Icons.receipt_long_outlined),
            ),
          ),
          const SizedBox(height: 12),
          ShopLogoPicker(
            logoBase64: _logoBase64,
            onPick: _pickLogo,
            onRemove: () => setState(() => _logoBase64 = ''),
          ),
          const SizedBox(height: 16),
          TextFormField(
            controller: _pin,
            obscureText: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Create a 4–8 digit PIN',
              prefixIcon: Icon(Icons.lock_outline),
            ),
            validator: (value) =>
                value == null || !RegExp(r'^\d{4,8}$').hasMatch(value)
                ? 'Use 4 to 8 digits.'
                : null,
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _confirm,
            obscureText: true,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(
              labelText: 'Confirm PIN',
              prefixIcon: Icon(Icons.lock_reset_outlined),
            ),
            validator: (value) =>
                value != _pin.text ? 'PINs do not match.' : null,
          ),
          if (_error != null) ...[
            const SizedBox(height: 10),
            Text(_error!, style: const TextStyle(color: Color(0xFFB84D43))),
          ],
          const SizedBox(height: 18),
          FilledButton(
            onPressed: _busy ? null : _create,
            child: Text(_busy ? 'Saving…' : 'Create shop profile'),
          ),
          const SizedBox(height: 12),
          const Text(
            'Your shop data stays on this device.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Color(0xFF72807E), fontSize: 12),
          ),
        ],
      ),
    ),
  );
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({
    super.key,
    required this.database,
    required this.onSuccess,
  });
  final AppDatabase database;
  final VoidCallback onSuccess;
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _pin = TextEditingController();
  String? _error;
  bool _busy = false;
  @override
  void dispose() {
    _pin.dispose();
    super.dispose();
  }

  Future<void> _login() async {
    setState(() => _busy = true);
    await Future<void>.delayed(const Duration(milliseconds: 120));
    if (!mounted) return;
    if (widget.database.verifyPin(_pin.text)) {
      widget.onSuccess();
    } else {
      setState(() => _error = 'That PIN did not match. Try again.');
    }
    setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => _AuthLayout(
    icon: Icons.handyman_outlined,
    logoBase64: widget.database.shop?.logoBase64,
    title: widget.database.shop?.name ?? 'Hardware Hub',
    subtitle:
        'Welcome back, ${widget.database.shop?.owner ?? 'owner'}. Enter your PIN.',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _pin,
          autofocus: true,
          obscureText: true,
          keyboardType: TextInputType.number,
          onSubmitted: (_) => _login(),
          decoration: const InputDecoration(
            labelText: 'Owner PIN',
            prefixIcon: Icon(Icons.lock_outline),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 10),
          Text(_error!, style: const TextStyle(color: Color(0xFFB84D43))),
        ],
        const SizedBox(height: 18),
        FilledButton(
          onPressed: _busy ? null : _login,
          child: Text(_busy ? 'Checking…' : 'Sign in'),
        ),
      ],
    ),
  );
}

class _AuthLayout extends StatelessWidget {
  const _AuthLayout({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.child,
    this.logoBase64,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final Widget child;
  final String? logoBase64;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 450),
          child: HubCard(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: (logoBase64 ?? '').isNotEmpty
                        ? Padding(
                            padding: const EdgeInsets.all(5),
                            child: Image.memory(
                              base64Decode(logoBase64!),
                              fit: BoxFit.contain,
                            ),
                          )
                        : Icon(icon, color: Colors.white, size: 30),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    title,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    subtitle,
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: Color(0xFF72807E)),
                  ),
                  const SizedBox(height: 22),
                  child,
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.database, required this.onLock});
  final AppDatabase database;
  final VoidCallback onLock;
  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selected = 0;
  static const _titles = [
    'Dashboard',
    'Products',
    'Checkout',
    'Purchases',
    'Sales & invoices',
    'Customers',
    'Suppliers',
    'Reports',
    'Settings',
  ];

  Widget _page() => switch (_selected) {
    0 => DashboardPage(
      database: widget.database,
      onNavigate: (page) => setState(() => _selected = page),
    ),
    1 => ProductsPage(database: widget.database),
    2 => CheckoutPage(database: widget.database),
    3 => PurchasesPage(database: widget.database),
    4 => SalesPage(database: widget.database),
    5 => ContactsPage(database: widget.database, collection: 'customers'),
    6 => ContactsPage(database: widget.database, collection: 'suppliers'),
    7 => ReportsPage(database: widget.database),
    _ => SettingsPage(database: widget.database, onLock: widget.onLock),
  };

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 980;
    void select(int page) {
      setState(() => _selected = page);
      if (!wide && Navigator.canPop(context)) Navigator.pop(context);
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(
          _titles[_selected],
          style: const TextStyle(fontWeight: FontWeight.w700),
        ),
        leading: wide
            ? null
            : Builder(
                builder: (context) => IconButton(
                  icon: const Icon(Icons.menu),
                  onPressed: () => Scaffold.of(context).openDrawer(),
                ),
              ),
        actions: [
          if (_selected != 2)
            Padding(
              padding: const EdgeInsets.only(right: 16),
              child: FilledButton.icon(
                onPressed: () => select(2),
                icon: const Icon(Icons.point_of_sale_outlined),
                label: const Text('New sale'),
              ),
            ),
        ],
      ),
      drawer: wide
          ? null
          : Drawer(
              child: SafeArea(
                child: _SideNav(
                  database: widget.database,
                  selected: _selected,
                  onSelect: select,
                  onLock: widget.onLock,
                ),
              ),
            ),
      body: Row(
        children: [
          if (wide)
            SizedBox(
              width: 250,
              child: _SideNav(
                database: widget.database,
                selected: _selected,
                onSelect: select,
                onLock: widget.onLock,
              ),
            ),
          if (wide)
            const VerticalDivider(
              width: 1,
              thickness: 1,
              color: Color(0xFFE5EBE9),
            ),
          Expanded(
            child: AnimatedBuilder(
              animation: widget.database,
              builder: (context, _) => _page(),
            ),
          ),
        ],
      ),
    );
  }
}

class _SideNav extends StatelessWidget {
  const _SideNav({
    required this.database,
    required this.selected,
    required this.onSelect,
    required this.onLock,
  });
  final AppDatabase database;
  final int selected;
  final ValueChanged<int> onSelect;
  final VoidCallback onLock;
  static const _items = [
    (0, 'Dashboard', Icons.grid_view_outlined),
    (1, 'Products', Icons.inventory_2_outlined),
    (2, 'Checkout', Icons.point_of_sale_outlined),
    (3, 'Purchases', Icons.local_shipping_outlined),
    (4, 'Sales & invoices', Icons.receipt_long_outlined),
    (5, 'Customers', Icons.people_outline),
    (6, 'Suppliers', Icons.store_mall_directory_outlined),
    (7, 'Reports', Icons.bar_chart_outlined),
    (8, 'Settings', Icons.settings_outlined),
  ];
  @override
  Widget build(BuildContext context) => Container(
    color: Colors.white,
    child: Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 18, 14, 16),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primary,
                  borderRadius: BorderRadius.circular(13),
                ),
                clipBehavior: Clip.antiAlias,
                child: (database.shop?.logoBase64 ?? '').isNotEmpty
                    ? Padding(
                        padding: const EdgeInsets.all(3),
                        child: Image.memory(
                          base64Decode(database.shop!.logoBase64),
                          fit: BoxFit.contain,
                        ),
                      )
                    : const Icon(Icons.handyman_outlined, color: Colors.white),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      database.shop?.name ?? 'Hardware Hub',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const Text(
                      'SHOP MANAGEMENT',
                      style: TextStyle(
                        letterSpacing: 1,
                        fontSize: 9,
                        color: Color(0xFF72807E),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
            children: [
              for (final item in _items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 3),
                  child: ListTile(
                    selected: selected == item.$1,
                    selectedTileColor: const Color(0xFFEAF3F1),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    leading: Icon(item.$3, size: 21),
                    title: Text(
                      item.$2,
                      style: TextStyle(
                        fontWeight: selected == item.$1
                            ? FontWeight.w700
                            : FontWeight.w500,
                        fontSize: 14,
                      ),
                    ),
                    onTap: () => onSelect(item.$1),
                  ),
                ),
            ],
          ),
        ),
        const Divider(height: 1),
        Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Row(
                children: [
                  Icon(Icons.lock_outline, size: 15, color: Color(0xFF72807E)),
                  SizedBox(width: 6),
                  Text(
                    'Private on this device',
                    style: TextStyle(fontSize: 11, color: Color(0xFF72807E)),
                  ),
                ],
              ),
              const SizedBox(height: 7),
              TextButton.icon(
                onPressed: onLock,
                icon: const Icon(Icons.logout, size: 17),
                label: const Text('Lock app'),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

String? _required(String? value) =>
    value == null || value.trim().isEmpty ? 'Required' : null;
