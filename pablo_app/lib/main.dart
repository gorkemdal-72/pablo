import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/network/api_client.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/providers/auth_provider.dart';
import '../features/main/presentation/main_screen.dart';
import '../features/home/presentation/home_screen.dart'; 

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

    return MaterialApp(
      title: 'Pablo',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: Colors.deepPurple,
          brightness: Brightness.dark, // Pablo için modern bir Dark Mode
        ),
        useMaterial3: true,
      ),
      // authState yükleniyorsa Splash Screen, veri varsa (true) Ana Ekran, yoksa (false/hata) LoginScreen
      home: authState.value == true 
          ? const MainScreen() 
          : (authState.isLoading && !authState.hasValue) 
              ? const Scaffold(body: Center(child: CircularProgressIndicator()))
              : LoginScreen(),
    );
  }
}
