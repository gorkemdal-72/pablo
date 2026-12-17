import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/providers/auth_provider.dart';
import '../features/main/presentation/main_screen.dart';

import '../features/profile/providers/settings_provider.dart';

void main() {
  ApiClient.initialize(); // Dio interceptor'larını başlatıyoruz
  runApp(
    // Uygulamamızı ProviderScope ile sarıyoruz ki Riverpod çalışabilsin
    const ProviderScope(
      child: MyApp(),
    ),
  );
}

class MyApp extends ConsumerWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final authState = ref.watch(authProvider);
    final settingsState = ref.watch(settingsProvider);

    ThemeMode themeMode = ThemeMode.system;
    if (settingsState.themeMode == 'light') {
      themeMode = ThemeMode.light;
    } else if (settingsState.themeMode == 'dark') {
      themeMode = ThemeMode.dark;
    }

    return MaterialApp(
      title: 'Pablo',
      debugShowCheckedModeBanner: false,
      themeMode: themeMode,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.light, 
        ),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark, 
        ),
        useMaterial3: true,
      ),
      home: authState.value == true 
          ? const MainScreen() 
          : (authState.isLoading && !authState.hasValue) 
              ? const Scaffold(body: Center(child: CircularProgressIndicator()))
              : LoginScreen(),
    );
  }
}
