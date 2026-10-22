import 'package:flutter/material.dart';
import 'theme/hotel_theme.dart';
import 'state/app_state.dart';
import 'screens/splash_screen.dart';

import 'services/notification_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    AppStateProvider(
      notifier: AppState(),
      child: const MyApp(),
    ),
  );
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final state = AppStateProvider.of(context);
    HotelTheme.isDarkMode = state.isDarkMode;
    
    return MaterialApp(
      navigatorKey: NotificationService.navigatorKey,
      title: 'Seyeya Courts',
      debugShowCheckedModeBanner: false,
      theme: HotelTheme.themeData,
      home: const SplashScreen(),
    );
  }
}
