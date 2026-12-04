import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:haji_ali_akbar_ledger/models/ledger_models.dart';
import 'package:haji_ali_akbar_ledger/services/api_client.dart';
import 'package:haji_ali_akbar_ledger/services/sync_service.dart';
import 'package:haji_ali_akbar_ledger/state/app_state.dart';
import 'package:haji_ali_akbar_ledger/storage/secure_local_db.dart';
import 'package:haji_ali_akbar_ledger/ui/modals/special_action_sheets.dart';

class _TestAppState extends AppState {
  _TestAppState(SecureLocalDb db, ApiClient api)
      : super(localDb: db, api: api, syncService: SyncService(db, api));

  @override
  bool canEditTab(String tabId) => true;

  @override
  Future<String?> addAccount(LedgerAccount account) async {
    accounts.add(account);
    notifyListeners();
    return null;
  }
}

void main() {
  testWidgets('adding an account closes the dialog without framework errors',
      (tester) async {
    final db = SecureLocalDb();
    final api = ApiClient(db);
    final state = _TestAppState(db, api);

    await tester.pumpWidget(
      ChangeNotifierProvider<AppState>.value(
        value: state,
        child: MaterialApp(
          home: Builder(
            builder: (context) => Scaffold(
              body: TextButton(
                onPressed: () => showAddOrEditAccountSheet(context, 'cash'),
                child: const Text('Add account'),
              ),
            ),
          ),
        ),
      ),
    );

    await tester.tap(find.text('Add account'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, 'Test account');
    await tester.tap(find.widgetWithText(FilledButton, 'Save'));
    await tester.pumpAndSettle();

    expect(state.accounts, hasLength(1));
    expect(tester.takeException(), isNull);
  });
}
