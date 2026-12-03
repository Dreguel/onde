import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit/media_kit.dart';

import 'core/app_state.dart';
import 'core/theme.dart';
import 'screens/login_screen.dart';
import 'screens/shell.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  await AppState.I.init();
  SystemChrome.setSystemUIOverlayStyle(const SystemUiOverlayStyle(
    statusBarColor: Colors.transparent,
    systemNavigationBarColor: C.bg,
  ));
  runApp(const OndeApp());
}

class OndeApp extends StatelessWidget {
  const OndeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'ONDE',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      shortcuts: tvShortcuts,
      home: ListenableBuilder(
        listenable: AppState.I,
        builder: (_, __) => AppState.I.current == null ? const LoginScreen() : const Shell(),
      ),
    );
  }
}
