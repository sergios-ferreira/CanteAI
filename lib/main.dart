import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_windows/webview_windows.dart';
import 'package:window_manager/window_manager.dart';

import 'db.dart';
import 'screens/home.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await windowManager.ensureInitialized();
  await Db.open();
  try {
    // Libera o autoplay com som. Precisa rodar antes de criar qualquer webview.
    await WebviewController.initializeEnvironment(
        additionalArguments: '--autoplay-policy=no-user-gesture-required');
  } on PlatformException catch (e) {
    debugPrint('WebView2: ${e.message}');
  }
  runApp(const CanteAiApp());
}

class CanteAiApp extends StatelessWidget {
  const CanteAiApp({super.key});

  Future<void> _toggleFullScreen() async {
    await windowManager.setFullScreen(!await windowManager.isFullScreen());
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.f11): _toggleFullScreen},
      child: MaterialApp(
        title: 'CanteAí',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          colorSchemeSeed: const Color(0xFFFF2E88),
          scaffoldBackgroundColor: const Color(0xFF0E0B16),
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
