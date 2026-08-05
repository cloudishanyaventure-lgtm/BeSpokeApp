import 'package:flutter/material.dart';

import '../api.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'shell.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _code = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _obscure = true;
  bool _codeSent = false;
  bool _passwordMode = false; // staff/testing fallback
  String? _error;
  String? _info;

  @override
  void dispose() {
    _email.dispose();
    _code.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() async {
    final email = _email.text.trim();
    if (email.isEmpty) {
      setState(() => _error = 'Enter your email address.');
      return;
    }
    await _run(() async {
      final message = await Api.otpRequest(email);
      if (!mounted) return;
      setState(() {
        _codeSent = true;
        _info = message;
      });
    });
  }

  Future<void> _signIn() async {
    final email = _email.text.trim();
    if (_passwordMode) {
      if (email.isEmpty || _password.text.isEmpty) {
        setState(() => _error = 'Enter your email and password.');
        return;
      }
    } else if (_code.text.trim().isEmpty) {
      setState(() => _error = 'Enter the code we emailed you.');
      return;
    }
    await _run(() async {
      if (_passwordMode) {
        await Api.login(email, _password.text);
      } else {
        await Api.otpVerify(email, _code.text.trim());
      }
      if (!mounted) return;
      Navigator.of(context)
          .pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const Shell()), (_) => false);
    });
  }

  void _toggleMode() => setState(() {
        _passwordMode = !_passwordMode;
        _codeSent = false;
        _error = null;
        _info = null;
        _code.clear();
      });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: bg, elevation: 0, scrolledUnderElevation: 0),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Welcome back', style: display(34, height: 1.1)),
              const SizedBox(height: 10),
              Text(
                _passwordMode
                    ? 'Sign in to continue your atelier experience.'
                    : "We'll email you a one-time code — no password needed.",
                style: bodyText(15),
              ),
              const SizedBox(height: 28),
              SectionCard(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LabeledField(
                      'Email address',
                      child: TextField(
                        controller: _email,
                        keyboardType: TextInputType.emailAddress,
                        autocorrect: false,
                        textInputAction:
                            _passwordMode || _codeSent ? TextInputAction.next : TextInputAction.done,
                        onSubmitted: (_) =>
                            _busy || _passwordMode || _codeSent ? null : _sendCode(),
                        decoration: const InputDecoration(hintText: 'you@example.com'),
                      ),
                    ),
                    if (_passwordMode) ...[
                      const SizedBox(height: 16),
                      LabeledField(
                        'Password',
                        child: TextField(
                          controller: _password,
                          obscureText: _obscure,
                          onSubmitted: (_) => _busy ? null : _signIn(),
                          decoration: InputDecoration(
                            hintText: 'The password we emailed you',
                            suffixIcon: IconButton(
                              icon: Icon(
                                _obscure
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                                size: 19,
                                color: inkFaint,
                              ),
                              onPressed: () => setState(() => _obscure = !_obscure),
                            ),
                          ),
                        ),
                      ),
                    ] else if (_codeSent) ...[
                      const SizedBox(height: 16),
                      LabeledField(
                        'Verification code',
                        child: TextField(
                          controller: _code,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          autofocus: true,
                          onSubmitted: (_) => _busy ? null : _signIn(),
                          decoration: const InputDecoration(
                            hintText: 'The 6-digit code we emailed you',
                            counterText: '',
                          ),
                        ),
                      ),
                      if (_info != null) ...[
                        const SizedBox(height: 10),
                        Text(_info!, style: bodyText(13, color: good)),
                      ],
                    ],
                    if (_error != null) ...[
                      const SizedBox(height: 16),
                      Text(_error!, style: bodyText(13, color: bad)),
                    ],
                    const SizedBox(height: 22),
                    PrimaryButton(
                      label: _passwordMode
                          ? 'Sign in'
                          : (_codeSent ? 'Verify & sign in' : 'Send code'),
                      busy: _busy,
                      onPressed: _passwordMode || _codeSent ? _signIn : _sendCode,
                    ),
                    if (_codeSent && !_passwordMode) ...[
                      const SizedBox(height: 12),
                      Center(
                        child: GestureDetector(
                          onTap: _busy ? null : _sendCode,
                          child: Text('Send a new code',
                              style: bodyText(13, color: terra, weight: FontWeight.w600)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: GestureDetector(
                  onTap: _toggleMode,
                  child: Text(
                    _passwordMode ? 'Email me a code instead' : 'Sign in with password',
                    style: bodyText(13.5, color: inkMuted, weight: FontWeight.w600),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Center(
                child: Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text('New to BeSpoke? ', style: bodyText(14)),
                    GestureDetector(
                      onTap: () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute(builder: (_) => const SignupScreen()),
                      ),
                      child: Text(
                        'Create an account',
                        style: bodyText(14, color: terra, weight: FontWeight.w600),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
