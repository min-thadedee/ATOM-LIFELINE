import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'domain/models.dart';
import 'localization/strings.dart';

import 'core/theme.dart';
import 'services/state.dart';
import 'presentation/components.dart';
import 'presentation/shell.dart';

void main() => runApp(const ProviderScope(child: LifeLineApp()));

class LifeLineApp extends ConsumerWidget {
  const LifeLineApp({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(preferencesProvider);
    final engine = ref.watch(engineReadyProvider);
    final language = settings.asData?.value.language ?? Language.en;
    Strings.language = language;
    return MaterialApp(
      key: ValueKey((settings.asData?.value.role, language)),
      title: 'LifeLine',
      debugShowCheckedModeBanner: false,
      theme: appTheme,
      locale: Locale(language.code),
      supportedLocales: const [Locale('en'), Locale('my')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: settings.asData?.value.large == true
              ? media.copyWith(
                  textScaler: TextScaler.linear(
                    media.textScaler.scale(16) / 16 * 1.2,
                  ),
                )
              : media,
          child: child!,
        );
      },
      home: settings.when(
        data: (value) => engine.hasError
            ? Scaffold(
                body: Center(
                  child: ErrorNotice(
                    'Could not recover the local queue.'.tr,
                    () => ref.invalidate(engineReadyProvider),
                  ),
                ),
              )
            : Shell(value),
        loading: () => const Scaffold(body: LoadingState()),
        error: (_, _) => Scaffold(
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  children: [
                    ErrorNotice('Could not load preferences.'.tr, () {
                      ref.invalidate(repositoryProvider);
                      ref.invalidate(preferencesProvider);
                    }),
                    TextButton(
                      onPressed: () =>
                          ref.read(preferencesProvider.notifier).useDefaults(),
                      child: Text('Use defaults'.tr),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
