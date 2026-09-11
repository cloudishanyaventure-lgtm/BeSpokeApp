import 'package:flutter/material.dart';

import 'api.dart';
import 'screens/onboarding_screen.dart';
import 'screens/shell.dart';
import 'theme.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.init();
  // Deliberately not awaited: picklists refresh silently, fallbacks cover
  // the gap (and every launch after the first while offline).
  Api.refreshOptions();
  runApp(const BeSpokeApp());
}

class BeSpokeApp extends StatefulWidget {
  const BeSpokeApp({super.key});

  @override
  State<BeSpokeApp> createState() => _BeSpokeAppState();
}

class _BeSpokeAppState extends State<BeSpokeApp> {
  final navigator = GlobalKey<NavigatorState>();
  @override
  void initState() {
    super.initState();
    Api.authenticated.addListener(sessionChanged);
  }

  void sessionChanged() {
    if (!Api.isSignedIn) {
      navigator.currentState?.pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const OnboardingScreen()),
        (_) => false,
      );
    }
  }

  @override
  void dispose() {
    Api.authenticated.removeListener(sessionChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: navigator,
      title: 'BeSpoke',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(),
      home: Api.isSignedIn ? const SessionGate() : const OnboardingScreen(),
    );
  }
}

/// Validate a saved session before loading private data. Connection failures
/// preserve credentials and offer retry instead of treating offline as logout.
class SessionGate extends StatefulWidget {
  const SessionGate({super.key});
  @override
  State<SessionGate> createState() => _SessionGateState();
}

class _SessionGateState extends State<SessionGate> {
  late Future<void> session = validate();
  Future<void> validate() async {
    final user = await Api.me();
    if (user.role != 'CUSTOMER') {
      await Api.logout();
      throw ApiException('Please use the partner app for this account.', 403);
    }
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: session,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const Scaffold(body: Center(child: CircularProgressIndicator()));
      }
      if (snapshot.hasError) {
        return Scaffold(
          body: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.cloud_off_outlined, size: 40),
                    const SizedBox(height: 16),
                    Text(
                      snapshot.error.toString(),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => setState(() {
                        session = validate();
                      }),
                      child: const Text('Try again'),
                    ),
                    TextButton(
                      onPressed: Api.logout,
                      child: const Text('Sign out'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }
      return const Shell();
    },
  );
}
