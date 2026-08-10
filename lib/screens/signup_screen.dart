import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/widgets.dart';
import 'login_screen.dart';
import 'shell.dart';

/// Signing up IS the lead capture (MOBILE_APP.md §3c): the server creates the
/// customer plus the lead. No token comes back, so there is never an
/// auto-login — customers sign in with the one-time code we email them.
class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _code = TextEditingController();
  String? _city;
  String? _propertyType;
  bool _busy = false;
  bool _done = false;
  String? _error;
  bool _verifying = false;
  String? _verifyError;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _code.dispose();
    super.dispose();
  }

  String? _validate() {
    if (_name.text.trim().isEmpty) return 'Tell us your name.';
    final email = _email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Enter a valid email address.';
    }
    if (_phone.text.trim().length < 7) return 'Enter a phone number we can reach you on.';
    if (_city == null) return 'Pick your city.';
    return null;
  }

  Future<void> _submit() async {
    final problem = _validate();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.register(
        name: _name.text.trim(),
        email: _email.text.trim(),
        phone: _phone.text.trim(),
        city: _city!,
        propertyType: _propertyType,
      );
      try {
        await Api.otpRequest(_email.text.trim());
      } catch (_) {
        // The "Resend code" link on the success screen covers a failed send.
      }
      if (!mounted) return;
      setState(() {
        _done = true;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _busy = false;
      });
    }
  }

  Future<void> _resendCode() async {
    setState(() => _verifyError = null);
    try {
      await Api.otpRequest(_email.text.trim());
    } catch (e) {
      if (!mounted) return;
      setState(() => _verifyError = e.toString());
    }
  }

  Future<void> _verify() async {
    if (_code.text.trim().isEmpty) {
      setState(() => _verifyError = 'Enter the code we emailed you.');
      return;
    }
    setState(() {
      _verifying = true;
      _verifyError = null;
    });
    try {
      await Api.otpVerify(_email.text.trim(), _code.text.trim());
      if (!mounted) return;
      Navigator.of(context)
          .pushAndRemoveUntil(MaterialPageRoute(builder: (_) => const Shell()), (_) => false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _verifyError = e.toString();
        _verifying = false;
      });
    }
  }

  void _toSignIn() => Navigator.of(context)
      .pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen()));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: bg, elevation: 0, scrolledUnderElevation: 0),
      body: SafeArea(child: _done ? _success() : _form()),
    );
  }

  Widget _success() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            children: [
              Container(
                height: 62,
                width: 62,
                decoration: const BoxDecoration(color: goodSoft, shape: BoxShape.circle),
                child: const Icon(Icons.mark_email_read_outlined, color: good, size: 26),
              ),
              const SizedBox(height: 22),
              Text("You're all set", textAlign: TextAlign.center, style: display(30)),
              const SizedBox(height: 12),
              Text(
                "Sign in with the one-time code we email to ${_email.text.trim()}, and your "
                'room-by-room brief is waiting.',
                textAlign: TextAlign.center,
                style: bodyText(15),
              ),
              const SizedBox(height: 10),
              Text(
                'BeSpoke is matching your request to the right designer now.',
                textAlign: TextAlign.center,
                style: bodyText(13, color: inkFaint),
              ),
              const SizedBox(height: 26),
              LabeledField(
                'Sign-in code',
                child: TextField(
                  controller: _code,
                  keyboardType: TextInputType.number,
                  maxLength: 6,
                  autofocus: true,
                  textAlign: TextAlign.center,
                  onSubmitted: (_) => _verifying ? null : _verify(),
                  decoration: const InputDecoration(
                    hintText: 'The 6-digit code we emailed you',
                    counterText: '',
                  ),
                ),
              ),
              if (_verifyError != null) ...[
                const SizedBox(height: 10),
                Text(_verifyError!, style: bodyText(13, color: bad)),
              ],
              const SizedBox(height: 16),
              PrimaryButton(label: 'Verify & continue', busy: _verifying, onPressed: _verify),
              const SizedBox(height: 12),
              GestureDetector(
                onTap: _resendCode,
                child: Text('Resend code',
                    style: bodyText(13, color: terra, weight: FontWeight.w600)),
              ),
              const SizedBox(height: 18),
              GestureDetector(
                onTap: _toSignIn,
                child: Text('Trouble with the code? Sign in from here',
                    style: bodyText(12, color: inkFaint)),
              ),
            ],
          ),
        ),
      );

  Widget _form() => SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Tell us about your home', style: display(32, height: 1.12)),
            const SizedBox(height: 10),
            Text('Two minutes now, and a designer picks it up from there.',
                style: bodyText(15)),
            const SizedBox(height: 24),
            SectionCard(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  LabeledField(
                    'Full name',
                    child: TextField(
                      controller: _name,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(hintText: 'Ananya Sharma'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    'Email address',
                    child: TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      autocorrect: false,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(hintText: 'you@example.com'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    'Phone',
                    child: TextField(
                      controller: _phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(hintText: '+91 98765 43210'),
                    ),
                  ),
                  const SizedBox(height: 16),
                  LabeledField(
                    'City',
                    child: DropdownButtonFormField<String>(
                      initialValue: _city,
                      isExpanded: true,
                      hint: Text('Select your city', style: bodyText(15, color: inkFaint)),
                      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: inkFaint),
                      dropdownColor: surface,
                      borderRadius: BorderRadius.circular(12),
                      style: bodyText(15, color: ink),
                      items: [
                        for (final city in cities)
                          DropdownMenuItem(value: city, child: Text(city)),
                      ],
                      onChanged: (v) => setState(() => _city = v),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const MicroLabel('Property type'),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final entry in propertyTypes.entries)
                        _TypeChip(
                          label: entry.value,
                          selected: _propertyType == entry.key,
                          onTap: () => setState(() =>
                              _propertyType = _propertyType == entry.key ? null : entry.key),
                        ),
                    ],
                  ),
                  if (_error != null) ...[
                    const SizedBox(height: 18),
                    Text(_error!, style: bodyText(13, color: bad)),
                  ],
                  const SizedBox(height: 22),
                  PrimaryButton(
                    label: 'Create my account',
                    busy: _busy,
                    onPressed: _submit,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'No password to pick — we email you a one-time code each time you '
                    'sign in. A designer reviews your request before anyone calls.',
                    style: bodyText(12, color: inkFaint),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Center(
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text('Already with us? ', style: bodyText(14)),
                  GestureDetector(
                    onTap: _toSignIn,
                    child: Text('Sign in',
                        style: bodyText(14, color: terra, weight: FontWeight.w600)),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
}

class _TypeChip extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _TypeChip({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) => Material(
        color: selected ? terra : surface,
        borderRadius: pillRadius,
        child: InkWell(
          borderRadius: pillRadius,
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              borderRadius: pillRadius,
              border: Border.all(color: selected ? terra : line),
            ),
            child: Text(
              label,
              style: bodyText(13,
                  color: selected ? Colors.white : ink, weight: FontWeight.w500),
            ),
          ),
        ),
      );
}
