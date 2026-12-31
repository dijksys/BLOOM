import 'package:material_ui/material_ui.dart';

import 'app_router.dart';
import 'app_shell.dart';
import 'app_theme.dart';

class BloomApp extends StatelessWidget {
  const BloomApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BLOOM',
      debugShowCheckedModeBanner: false,
      theme: buildBloomTheme(),
      themeMode: ThemeMode.light,
      home: const AppShell(),
      onGenerateRoute: onGenerateAppRoute,
    );
  }
}
