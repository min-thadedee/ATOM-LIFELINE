// End-to-end checks on the real Windows or Android embedding.
//
// Run: flutter test integration_test -d windows
// Uses a temporary SQLite file and a synthetic operator grant. No network
// host, radio, location reading or real credential is involved.
import 'dart:io';

import 'package:disasterlink/data/local_store.dart';
import 'package:disasterlink/domain/models.dart';
import 'package:disasterlink/localization/strings.dart';
import 'package:disasterlink/main.dart';
import 'package:disasterlink/services/access.dart';
import 'package:disasterlink/services/state.dart';
import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

class SyntheticGrant extends OperatorAccess {
  @override
  bool get allowed => true;
}

Future<void> settle(WidgetTester t) async {
  // The skeleton loader animates while records load, so pump in bounded steps.
  for (var i = 0; i < 40; i++) {
    await t.pump(const Duration(milliseconds: 100));
    if (!t.binding.hasScheduledFrame) break;
  }
}

Future<void> tapText(WidgetTester t, String text) async {
  final target = find.text(text).first;
  await t.ensureVisible(target);
  await settle(t);
  await t.tap(target);
  await settle(t);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late Directory temp;
  late File file;
  setUp(() async {
    temp = await Directory.systemTemp.createTemp('disasterlink-e2e-');
    file = File('${temp.path}/e2e.sqlite');
  });
  tearDown(() async {
    Strings.language = Language.en;
    await temp.delete(recursive: true);
  });

  LocalStore openStore() => LocalStore(
    NativeDatabase.createInBackground(file),
    canOperate: () => true,
  );

  Future<LocalStore> launch(WidgetTester t, Preferences prefs) async {
    final db = openStore();
    await db.write(prefs);
    await t.pumpWidget(
      ProviderScope(
        overrides: [
          accessProvider.overrideWithValue(SyntheticGrant()),
          repositoryProvider.overrideWithValue(db),
        ],
        child: const LifeLineApp(),
      ),
    );
    await settle(t);
    return db;
  }

  Future<void> shutdown(WidgetTester t, LocalStore db) async {
    await t.pumpWidget(const SizedBox.shrink());
    await settle(t);
    await db.close();
  }

  testWidgets(
    'simulated SOS reaches the virtual operator and survives a reopen',
    (t) async {
      final db = await launch(t, const Preferences(mode: Mode.simulation));
      await tapText(t, 'Pause');
      await tapText(t, 'Submit simulated emergency');
      for (var i = 0; i < 16; i++) {
        if (find.textContaining('Acknowledged').evaluate().isNotEmpty) break;
        await tapText(t, 'Step');
      }
      expect(find.textContaining('Acknowledged'), findsWidgets);
      final incidents = await db.incidents(Mode.simulation);
      expect(incidents, isNotEmpty);
      await shutdown(t, db);

      final reopened = openStore();
      addTearDown(reopened.close);
      expect(await reopened.incidents(Mode.simulation), isNotEmpty);
      expect((await reopened.read()).mode, Mode.simulation);
    },
  );

  testWidgets('virtual chat is stored and the Myanmar interface persists', (
    t,
  ) async {
    final db = await launch(t, const Preferences(mode: Mode.simulation));
    final desktop = Platform.isWindows;
    if (desktop) {
      await tapText(t, 'Messages');
    } else {
      await t.tap(find.byTooltip('Messages'));
      await settle(t);
    }
    await tapText(t, 'New conversation');
    await tapText(t, 'eoc');
    await t.enterText(find.byType(EditableText).last, 'Synthetic e2e note');
    await settle(t);
    await tapText(t, 'Send');
    final stored = await db.watchActivity(Mode.simulation).first;
    expect(
      stored.messages.any((m) => m.displayText == 'Synthetic e2e note'),
      isTrue,
    );

    await db.write((await db.read()).copy(language: Language.my));
    await shutdown(t, db);
    final probe = openStore();
    final saved = await probe.read();
    await probe.close();
    expect(saved.language, Language.my);
    final again = await launch(t, saved);
    expect(Strings.language, Language.my);
    expect(find.text('မက်ဆေ့ချ်များ'), findsWidgets);
    await shutdown(t, again);
  });
}
