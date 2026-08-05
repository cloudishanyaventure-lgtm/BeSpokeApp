import 'package:flutter/material.dart';

import 'api.dart';
import 'screens/onboarding_screen.dart';
import 'screens/shell.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.init();
  runApp(const BeSpokeApp());
}

class BeSpokeApp extends StatelessWidget {
  const BeSpokeApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BeSpoke',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: Api.isSignedIn ? const Shell() : const OnboardingScreen(),
    );
  }
}

/// Call after signing out — clears the whole stack back to onboarding.
void restartToOnboarding(BuildContext context) => Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const OnboardingScreen()),
      (_) => false,
    );
