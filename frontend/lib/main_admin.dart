import 'package:flutter/material.dart';

import 'screens/admin/admin_dashboard_screen.dart';
import 'theme/brand.dart';

/// Standalone design preview. Production access needs server-side admin auth.
void main() => runApp(const AdminPreviewApp());

class AdminPreviewApp extends StatelessWidget {
  const AdminPreviewApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'FarmYerng Admin',
    debugShowCheckedModeBanner: false,
    theme: buildTheme(Brightness.light),
    home: const AdminDashboardScreen(),
  );
}
