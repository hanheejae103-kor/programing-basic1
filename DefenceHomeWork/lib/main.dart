import 'package:flutter/material.dart';
import 'screens/dashboard_screen.dart';
import 'services/task_storage_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TaskDefenseApp());
}

class TaskDefenseApp extends StatelessWidget {
  final TaskStorageService? storageService;

  const TaskDefenseApp({
    super.key,
    this.storageService,
  });

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '과제 방어전',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF4F46E5),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF8FAFC),
      ),
      home: DashboardScreen(
        storageService: storageService ?? TaskStorageService(),
      ),
    );
  }
}
