import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'theme.dart';
import 'services/theme_storage.dart';
import 'providers/auth_provider.dart';
import 'providers/theme_provider.dart';
import 'router/app_router.dart';

final scaffoldMessengerKey = GlobalKey<ScaffoldMessengerState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(statusBarColor: Colors.transparent),
  );

  final initialTheme = await ThemeStorage.load();

  runApp(
    ProviderScope(
      retry: (_, _) => null,
      overrides: [
        themeProvider.overrideWith(() => ThemeNotifier(initialTheme)),
      ],
      child: const CandelaApp(),
    ),
  );
}

class CandelaApp extends ConsumerWidget {
  const CandelaApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mode = ref.watch(themeProvider);
    ref.listen(authProvider, (prev, next) {
      final expired =
          prev?.value == AuthStatus.authenticated &&
          next.value == AuthStatus.unauthenticated &&
          ref.read(authProvider.notifier).sessionExpired;
      if (!expired) return;
      scaffoldMessengerKey.currentState?.showSnackBar(
        const SnackBar(
          content: Text('Tu sesión expiró. Vuelve a entrar.'),
          margin: EdgeInsets.all(spacingScreen),
        ),
      );
    });
    return MaterialApp.router(
      routerConfig: ref.watch(goRouterProvider),
      scaffoldMessengerKey: scaffoldMessengerKey,
      title: 'Candela',
      debugShowCheckedModeBanner: false,
      theme: CandleTheme.light(),
      darkTheme: CandleTheme.dark(),
      themeMode: mode,
      builder: (context, child) {
        final isDark = Theme.of(context).brightness == Brightness.dark;
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: SystemUiOverlayStyle(
            statusBarColor: Colors.transparent,
            statusBarIconBrightness: isDark
                ? Brightness.light
                : Brightness.dark,
            statusBarBrightness: isDark ? Brightness.dark : Brightness.light,
          ),
          child: child ?? const SizedBox.shrink(),
        );
      },
    );
  }
}
