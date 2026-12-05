import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'api.dart';
import 'market.dart';
import 'screens/onboarding_screen.dart';
import 'screens/shell.dart';
import 'theme.dart';
import 'widgets/widgets.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Api.init();
  await initMarket();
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
      // Dark status/nav icons on cream everywhere; BrandSplash overrides
      // with light icons on terracotta (nearest region wins).
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: SystemUiOverlayStyle.dark.copyWith(
          statusBarColor: Colors.transparent,
          systemNavigationBarColor: bg,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: child!,
      ),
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
    await Api.initializeProjects(user: user);
  }

  @override
  Widget build(BuildContext context) => FutureBuilder<void>(
    future: session,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return const BrandSplash();
      }
      if (snapshot.hasError) {
        final e = snapshot.error;
        return Scaffold(
          body: SafeArea(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                ErrorView(
                  e is ApiException
                      ? e.message
                      : "We couldn't open your account. Check your connection.",
                  onRetry: () => setState(() => session = validate()),
                ),
                TextButton(
                  onPressed: Api.logout,
                  child: const Text('Sign out'),
                ),
              ],
            ),
          ),
        );
      }
      return const Shell();
    },
  );
}

/// Continues the native splash (terracotta + cream B, same spot and size)
/// while the saved session is checked, so launch never flashes white.
class BrandSplash extends StatelessWidget {
  const BrandSplash({super.key});

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: ColoredBox(
      color: brandSplash,
      child: Stack(
        alignment: Alignment.center,
        children: [
          Image.asset(
            'assets/brand/mark.png',
            width: 288,
            height: 288,
            semanticLabel: 'BeSpoke',
          ),
          Positioned(
            bottom: 72,
            child: SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: bg.withValues(alpha: 0.85),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

