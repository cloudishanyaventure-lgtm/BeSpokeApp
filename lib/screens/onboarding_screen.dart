import 'package:flutter/material.dart';

import '../theme.dart';
import '../widgets/widgets.dart';
import 'login_screen.dart';
import 'signup_screen.dart';

class _Slide {
  final String image;
  final String title;
  final String body;
  const _Slide(this.image, this.title, this.body);
}

const _slides = [
  _Slide(
    'https://images.unsplash.com/photo-1618221195710-dd6b41faaea6?q=80&w=1200&auto=format&fit=crop',
    'One designer, start to finish',
    'A dedicated studio partner managing your entire vision without the handoffs.',
  ),
  _Slide(
    'https://images.unsplash.com/photo-1616594039964-ae9021a400a0?q=80&w=1200&auto=format&fit=crop',
    'Watch every drawing',
    'Approve concepts and revisions from your phone, at your pace.',
  ),
  _Slide(
    'https://images.unsplash.com/photo-1600585154340-be6161a56a0c?q=80&w=1200&auto=format&fit=crop',
    'No surprises',
    'Line-item proposals and a live payment ledger, always visible.',
  ),
];

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _controller = PageController();
  int _page = 0;
  bool _navigating = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  // Ignore repeat taps while a route is already being pushed.
  Future<void> _go(Widget screen) async {
    if (_navigating) return;
    _navigating = true;
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
    _navigating = false;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
              child: Row(
                children: [
                  Text('BeSpoke',
                      style: display(22, color: terra, weight: FontWeight.w600)),
                  const Spacer(),
                  TextButton(
                    onPressed: () => _go(const LoginScreen()),
                    child: const Text('Sign in'),
                  ),
                ],
              ),
            ),
            Expanded(
              child: PageView.builder(
                controller: _controller,
                itemCount: _slides.length,
                onPageChanged: (i) => setState(() { _page = i; }),
                itemBuilder: (_, i) => _SlideView(_slides[i]),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                _slides.length,
                (i) => AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  height: 6,
                  width: i == _page ? 22 : 6,
                  decoration: BoxDecoration(
                    color: i == _page ? terra : line,
                    borderRadius: pillRadius,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
              child: Column(
                children: [
                  PrimaryButton(
                    label: 'Get started',
                    onPressed: () => _go(const SignupScreen()),
                  ),
                  const SizedBox(height: 4),
                  TextButton(
                    onPressed: () => _go(const LoginScreen()),
                    child: Text('I already have an account',
                        style: bodyText(14, color: inkMuted, weight: FontWeight.w500)),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SlideView extends StatelessWidget {
  final _Slide slide;
  const _SlideView(this.slide);

  @override
  Widget build(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(24),
              child: Image.network(
                slide.image,
                width: double.infinity,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Container(
                  color: surfaceTint,
                  alignment: Alignment.center,
                  child: const Icon(Icons.chair_outlined, color: terra, size: 40),
                ),
                loadingBuilder: (_, child, progress) =>
                    progress == null ? child : Container(color: surfaceTint),
              ),
            ),
          ),
          const SizedBox(height: 24),
          // Reserve two lines for title and body so the photo keeps the
          // same height from slide to slide.
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: scale(30) * 1.15 * 2),
            child: Text(slide.title, maxLines: 3, overflow: TextOverflow.ellipsis,
                style: display(30, height: 1.15)),
          ),
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: scale(15) * 1.45 * 2),
            child: Text(slide.body, maxLines: 4, overflow: TextOverflow.ellipsis,
                style: bodyText(15)),
          ),
        ],
      ),
    );
  }
}
