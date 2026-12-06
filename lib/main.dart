import 'package:firebase_core/firebase_core.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'firebase_options.dart';
import 'screens/auth.dart';
import 'screens/lock.dart';
import 'screens/shell.dart';
import 'state.dart';
import 'theme.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  var cloud = false;
  if (DefaultFirebaseOptions.isConfigured) {
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      cloud = true;
    } catch (e) {
      debugPrint('Firebase init failed, using demo mode: $e');
    }
  }
  final prefs = await SharedPreferences.getInstance();
  runApp(ChangeNotifierProvider(
    create: (_) => AppState(prefs, cloud: cloud),
    child: const QaltaApp(),
  ));
}

class QaltaApp extends StatelessWidget {
  const QaltaApp({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return MaterialApp(
      title: 'Qalta',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: s.themeMode,
      builder: (context, child) => ColoredBox(
        color: Theme.of(context).brightness == Brightness.dark ? const Color(0xFF080D0C) : const Color(0xFFE4E9E7),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: child,
          ),
        ),
      ),
      home: switch (s.mode) {
        AuthMode.loading => const Scaffold(body: Center(child: CircularProgressIndicator())),
        AuthMode.signedOut => const AuthScreen(),
        _ when s.locked => const LockScreen(),
        _ when s.needPinSetup => const PinSetupScreen(),
        _ => const Shell(),
      },
    );
  }
}
