import 'package:flutter/material.dart';
import 'screens/dashboard_screen.dart';
import 'services/task_storage_service.dart';
import 'theme/neo_pop_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const TaskDefenseApp());
}

class TaskDefenseApp extends StatefulWidget {
  final TaskStorageService? storageService;

  const TaskDefenseApp({
    super.key,
    this.storageService,
  });

  @override
  State<TaskDefenseApp> createState() => _TaskDefenseAppState();
}

class _TaskDefenseAppState extends State<TaskDefenseApp> {
  late final TaskStorageService _storageService;
  bool _isDarkMode = false;

  @override
  void initState() {
    super.initState();
    _storageService = widget.storageService ?? TaskStorageService();
    _loadThemeMode();
  }

  Future<void> _loadThemeMode() async {
    final saved = await _storageService.loadDarkMode();
    if (!mounted) return;
    setState(() {
      _isDarkMode = saved;
    });
  }

  Future<void> _toggleDarkMode() async {
    final next = !_isDarkMode;
    setState(() {
      _isDarkMode = next;
    });
    await _storageService.saveDarkMode(next);
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: '과제 방어전',
      debugShowCheckedModeBanner: false,
      themeMode: _isDarkMode ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: NeoPopTheme.ink,
          primary: NeoPopTheme.ink,
          secondary: NeoPopTheme.peach,
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: NeoPopTheme.lightCanvas,
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: NeoPopTheme.peach,
          primary: NeoPopTheme.peach,
          secondary: NeoPopTheme.peachDeep,
          brightness: Brightness.dark,
        ),
        scaffoldBackgroundColor: NeoPopTheme.darkCanvas,
        cardColor: NeoPopTheme.darkCard,
      ),
      home: DashboardScreen(
        storageService: _storageService,
        isDarkMode: _isDarkMode,
        onToggleDarkMode: _toggleDarkMode,
      ),
    );
  }
}
