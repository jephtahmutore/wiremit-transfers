import 'package:flutter/material.dart';

import 'api.dart';
import 'screens/transfers_screen.dart';

void main() => runApp(WiremitApp(api: WiremitApi()));

class WiremitApp extends StatelessWidget {
  const WiremitApp({super.key, required this.api});

  // Passed in (not created inside) so tests can give the app a fake server.
  final WiremitApi api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Wiremit Transfers',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF0B5FFF))),
      home: TransfersScreen(api: api),
    );
  }
}
