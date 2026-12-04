import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'services/api_client.dart';
import 'services/sync_service.dart';
import 'state/app_state.dart';
import 'storage/secure_local_db.dart';
import 'ui/home_shell.dart';
import 'ui/login_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final localDb = SecureLocalDb();
  final api = ApiClient(localDb);
  final syncService = SyncService(localDb, api);

  runApp(
    ChangeNotifierProvider(
      create: (_) => AppState(localDb: localDb, api: api, syncService: syncService)..init(),
      child: const HajiAliAkbarLedgerApp(),
    ),
  );
}

class HajiAliAkbarLedgerApp extends StatelessWidget {
  const HajiAliAkbarLedgerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    return MaterialApp(
      title: 'HAJI ALI AKBAR enterprises',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorSchemeSeed: const Color(0xFF3B82F6),
        scaffoldBackgroundColor: const Color(0xFFF6F8FC),
      ),
      home: !state.initialized
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : (state.isLoggedIn ? const HomeShell() : const LoginScreen()),
    );
  }
}
