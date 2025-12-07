import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'services/settings_service.dart';
import 'services/config.dart';
import 'services/user_state.dart';
import 'screens/login_screen.dart';
import 'screens/signup_screen.dart';
import 'screens/verify_email_screen.dart';
import 'screens/home_screen.dart';
import 'screens/gallery_screen.dart';
import 'screens/new_project_screen.dart';
import 'screens/settings_screen.dart';
import 'screens/profile_settings_screen.dart';
import 'screens/about_screen.dart';
import 'screens/tutorial_screen.dart';
import 'screens/browse_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  await Supabase.initialize(
    url: AppConfig.supabaseUrl,
    anonKey: AppConfig.supabaseAnonKey,
  );

  await SettingsService.instance.init();
  await UserState.init();

  runApp(const MyApp());
}

class MyApp extends StatefulWidget {
  const MyApp({super.key});
  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final _settings = SettingsService.instance;

  @override
  void initState() {
    super.initState();
    _settings.themeMode.addListener(_onThemeChanged);
  }

  @override
  void dispose() {
    _settings.themeMode.removeListener(_onThemeChanged);
    super.dispose();
  }

  void _onThemeChanged() => setState(() {});

  @override
  Widget build(BuildContext context) {
    final ThemeData light = ThemeData.light().copyWith(useMaterial3: true);
    final ThemeData dark = ThemeData.dark().copyWith(useMaterial3: true);

    return MaterialApp(
      title: 'Zynk',
      debugShowCheckedModeBanner: false,
      theme: light,
      darkTheme: dark,
      themeMode: _settings.themeMode.value,
      initialRoute: '/',
      routes: {
        '/': (context) => const LoginScreen(),
        '/signup': (context) => const SignupScreen(),
        '/verify': (context) => const VerifyEmailScreen(),
        '/home': (context) => const HomeScreen(),
        '/new_project': (context) => const NewProjectScreen(),
        '/gallery': (context) => const GalleryScreen(),
        '/browse': (context) => const BrowseScreen(),
        '/settings': (context) => const SettingsScreen(),
        '/profile_settings': (context) => const ProfileSettingsScreen(),
        '/about': (context) => const AboutScreen(),
        '/tutorial': (context) => const TutorialScreen(),
      },
    );
  }
}