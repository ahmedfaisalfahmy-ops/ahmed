import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'screens/home.dart';
import 'screens/people.dart';
import 'screens/report.dart';
import 'screens/sheets.dart';
import 'screens/sms_screen.dart';
import 'screens/wallets.dart';
import 'sms.dart';
import 'sms_sync.dart';
import 'store.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final store = await Store.load();
  runApp(StoreScope(store: store, child: const KhaznaApp()));
}

const kBrand = Color(0xFF0F5C4A);
const kGold = Color(0xFFC9971C);

class KhaznaApp extends StatelessWidget {
  const KhaznaApp({super.key});

  ThemeData _theme(Brightness b) {
    final scheme = ColorScheme.fromSeed(seedColor: kBrand, brightness: b);
    return ThemeData(
      useMaterial3: true,
      colorScheme: scheme,
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder()),
      cardTheme: const CardThemeData(margin: EdgeInsets.zero, clipBehavior: Clip.antiAlias),
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'الخزنة',
      debugShowCheckedModeBanner: false,
      locale: const Locale('ar', 'EG'),
      supportedLocales: const [Locale('ar', 'EG')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: _theme(Brightness.light),
      darkTheme: _theme(Brightness.dark),
      home: const Shell(),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _firstRun());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _sync();
  }

  Future<void> _firstRun() async {
    final s = StoreScope.read(context);
    if (s.smsAsked) return _sync();
    final yes = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: const Text('أقرا رسايل البنك والمحافظ؟'),
        content: const Text(
            'الخزنة يقدر يقرا رسايل البنوك وفودافون كاش وإنستاباي ويسجّل كل حركة لوحده: '
            'استلام ولا إرسال ولا شراء ولا سحب، ومن أنهي حساب.\n\n'
            'الرسايل بتتقري على موبايلك بس، ومش بتتبعت لأي حد.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('مش دلوقتي')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('ماشي، اقرا')),
        ],
      ),
    );
    if (!mounted) return;
    if (yes == true && await SmsReader.requestPermission()) {
      await s.setSms(on: true);
      await _sync();
    } else {
      await s.markSmsAsked();
    }
  }

  Future<void> _sync() async {
    final messenger = ScaffoldMessenger.of(context);
    final n = await SmsSync.run(StoreScope.read(context));
    if (n != null && n > 0) {
      messenger.showSnackBar(SnackBar(
        content: Text('اتسجّل $n حركة جديدة من الرسايل'),
        action: SnackBarAction(label: 'شوفها', onPressed: () => setState(() => _tab = 4)),
      ));
    }
  }

  static const _titles = ['الخزنة', 'فلوسي فين', 'ليك وعليك', 'التقرير', 'رسايل البنك'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_titles[_tab], style: const TextStyle(fontWeight: FontWeight.w800))),
      body: IndexedStack(
        index: _tab,
        children: const [HomeScreen(), WalletsScreen(), PeopleScreen(), ReportScreen(), SmsScreen()],
      ),
      floatingActionButton: _tab == 0 || _tab == 3
          ? FloatingActionButton.extended(
              onPressed: () => showTxSheet(context),
              icon: const Icon(Icons.add),
              label: const Text('سجّل حركة'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (i) => setState(() => _tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home_outlined), selectedIcon: Icon(Icons.home), label: 'الرئيسية'),
          NavigationDestination(
              icon: Icon(Icons.account_balance_wallet_outlined),
              selectedIcon: Icon(Icons.account_balance_wallet),
              label: 'فلوسي'),
          NavigationDestination(icon: Icon(Icons.people_outline), selectedIcon: Icon(Icons.people), label: 'ليك وعليك'),
          NavigationDestination(icon: Icon(Icons.bar_chart_outlined), selectedIcon: Icon(Icons.bar_chart), label: 'التقرير'),
          NavigationDestination(icon: Icon(Icons.sms_outlined), selectedIcon: Icon(Icons.sms), label: 'الرسايل'),
        ],
      ),
    );
  }
}
