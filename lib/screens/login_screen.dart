import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../main.dart';
import '../market.dart';
import '../theme.dart';
import '../widgets/country_picker.dart';
import '../widgets/native.dart';
import '../widgets/widgets.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _identifier = TextEditingController();
  final _code = TextEditingController();
  // The market sets the default method (India: SMS, UK: email). Both stay
  // one tap away, so a returning customer reaches the account they have.
  bool _phone = marketCountry.value == 'IN';
  Country _country = _countryFor(marketCountry.value);

  static Country _countryFor(String market) =>
      countries.firstWhere((c) => c.dial == (market == 'GB' ? '44' : '91'), orElse: () => countries.first);

  void _setMarket(String code) {
    if (_busy || code == marketCountry.value) return;
    selectMarket(code);
    final wantsPhone = code == 'IN';
    if (wantsPhone != _phone) _changeMethod();
    setState(() { _country = _countryFor(code); });
  }
  bool _sent = false;
  bool _busy = false;
  String? _sentTo;
  String? _error;
  String? _info;

  /// Seconds before "Resend code" unlocks; stops repeat sends and server rate limits.
  int _cooldown = 0;
  Timer? _timer;
  StreamSubscription<String>? _sms;

  @override
  void initState() {
    super.initState();
    // A read SMS fills the field and signs in, exactly like typing the 6th digit.
    _sms = smsCodes.listen((code) {
      if (!mounted || !_sent || !_phone || _busy) return;
      _code.text = code;
      _verify();
    });
  }

  @override
  void dispose() {
    _sms?.cancel();
    stopSmsCode();
    _timer?.cancel();
    _identifier.dispose();
    _code.dispose();
    super.dispose();
  }

  void _startCooldown() {
    _timer?.cancel();
    _cooldown = 30;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() {
        _cooldown--;
      });
      if (_cooldown <= 0) t.cancel();
    });
  }

  bool _hintAsked = false;

  /// Android's Phone Number Hint: offer the SIM's own number once, the first
  /// time the empty field is tapped. Dismissing it just leaves the keyboard.
  Future<void> _offerHint() async {
    if (!_phone || _hintAsked || _sent || _identifier.text.isNotEmpty) return;
    _hintAsked = true;
    final number = await phoneNumberHint();
    if (number == null || !mounted || _sent || _identifier.text.isNotEmpty) return;
    final country = countryOf(number.startsWith('+') ? number : '+$number');
    setState(() {
      _country = country;
      _identifier.text = country.national(number);
      _error = null;
    });
  }

  /// Back to the number/email step, keeping what was typed.
  void _editAddress() {
    stopSmsCode();
    _timer?.cancel();
    setState(() {
      _sent = false;
      _sentTo = null;
      _cooldown = 0;
      _code.clear();
      _info = null;
      _error = null;
    });
  }

  String get _address {
    final value = _identifier.text.trim();
    if (!_phone) return value;
    // +91 98765 43210, 098765 43210 → 9876543210
    return _country.national(value);
  }

  /// Server 400s read "phone: Enter your…"; on a one-field form show just the reason.
  static String _message(Object e) =>
      e is ApiException && e.fieldErrors.isNotEmpty
      ? e.fieldErrors.values.first
      : userMessage(e);

  Future<void> _run(Future<void> Function() action) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    if (_busy || (_sent && _cooldown > 0)) return;
    final national = _address;
    if (_phone
        ? !_country.valid(national)
        : !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(national)) {
      setState(() {
        _error = _phone
            ? 'Enter a valid ${_country.lengthHint} mobile number for ${_country.name}.'
            : 'Enter a valid email address.';
      });
      return;
    }
    final address = national;
    await _run(() async {
      // Listen before sending (and again on resend) so a fast SMS isn't missed.
      if (_phone) unawaited(listenForSmsCode());
      final message = await Api.otpRequest(address, phone: _phone, countryCode: _country.code);
      if (!mounted) return;
      setState(() {
        _sent = true;
        _sentTo = address;
        _info = _phone
            ? '$message (+${_country.dial} $national)'
            : '$message ($address)';
        _code.clear();
        _startCooldown();
      });
    });
  }

  Future<void> _verify() async {
    if (_busy) return;
    final code = _code.text.trim();
    if (!RegExp(r'^\d{6}$').hasMatch(code)) {
      setState(() {
        _error = 'Enter the 6-digit verification code.';
      });
      return;
    }
    final address = _sentTo;
    if (address == null) return;
    await _run(() async {
      final result = await Api.otpVerify(address, code, phone: _phone, countryCode: _country.code);
      if (!mounted) return;
      if (result.newAccount) {
        final expired = await Navigator.of(context).push<bool>(
          MaterialPageRoute(
            builder: (_) => SignupScreen(
              verifiedIdentifier: address,
              phoneCountry: _country,
              verifiedCode: code,
              phoneVerified: _phone,
            ),
          ),
        );
        // Signup consumes the code; if it expired meanwhile, ask for a new one.
        if (expired == true && mounted) {
          setState(() {
            _code.clear();
            _info = null;
            _error = 'That code has expired. Tap Resend code to get a new one.';
          });
        }
      } else {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const SessionGate()),
          (_) => false,
        );
      }
    });
  }

  void _changeMethod() {
    if (_busy) return;
    stopSmsCode();
    _timer?.cancel();
    setState(() {
      _phone = !_phone;
      _sent = false;
      _sentTo = null;
      _cooldown = 0;
      _error = null;
      _info = null;
      _identifier.clear();
      _code.clear();
    });
  }

  @override
  Widget build(BuildContext context) => PopScope(
    // System back on the code step returns to the number step first.
    canPop: !_sent || _busy,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop) _editAddress();
    },
    child: Scaffold(
      appBar: AppBar(),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: AutofillGroup(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Welcome to BeSpoke', style: display(32, height: 1.12)),
                const SizedBox(height: 12),
                Text(
                  _phone
                      ? 'Your home, thoughtfully designed. Sign in with a code sent by SMS.'
                      : 'Sign in with a one-time code sent to your email.',
                  style: bodyText(15),
                ),
                if (!_sent) ...[
                  const SizedBox(height: 20),
                  const MicroLabel('Where is your home?'),
                  const SizedBox(height: 8),
                  SegmentedButton<String>(
                    showSelectedIcon: false,
                    segments: const [
                      ButtonSegment(value: 'IN', label: Text('India')),
                      ButtonSegment(value: 'GB', label: Text('United Kingdom')),
                    ],
                    selected: {marketCountry.value},
                    onSelectionChanged: (v) => _setMarket(v.first),
                  ),
                ],
                const SizedBox(height: 28),
                SectionCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LabeledField(
                        _phone ? 'Phone number' : 'Email address',
                        child: TextField(
                          controller: _identifier,
                          enabled: !_busy && !_sent,
                          keyboardType: _phone
                              ? TextInputType.phone
                              : TextInputType.emailAddress,
                          inputFormatters: _phone
                              ? [
                                  FilteringTextInputFormatter.allow(
                                    RegExp(r'[0-9+ \-()]'),
                                  ),
                                  LengthLimitingTextInputFormatter(18),
                                ]
                              : [
                                  FilteringTextInputFormatter.deny(
                                    RegExp(r'\s'),
                                  ),
                                ],
                          autofillHints: [
                            _phone
                                ? AutofillHints.telephoneNumber
                                : AutofillHints.email,
                          ],
                          autocorrect: false,
                          textInputAction: TextInputAction.done,
                          onTap: _offerHint,
                          onSubmitted: (_) => _sent ? null : _send(),
                          decoration: InputDecoration(
                            hintText: _phone
                                ? '${_country.lengthHint} mobile number'
                                : 'you@example.com',
                            prefixIcon: _phone
                                ? CountryCodeButton(
                                    country: _country,
                                    onChanged: _busy || _sent
                                        ? null
                                        : (c) => setState(() {
                                            _country = c;
                                            _error = null;
                                          }),
                                  )
                                : null,
                          ),
                        ),
                      ),
                      if (_sent) ...[
                        const SizedBox(height: 16),
                        LabeledField(
                          'Verification code',
                          child: TextField(
                            controller: _code,
                            keyboardType: TextInputType.number,
                            autofillHints: const [AutofillHints.oneTimeCode],
                            inputFormatters: [
                              FilteringTextInputFormatter.digitsOnly,
                              LengthLimitingTextInputFormatter(6),
                            ],
                            maxLength: 6,
                            autofocus: true,
                            enabled: !_busy,
                            // Verify as soon as the 6th digit lands (typed or pasted).
                            onChanged: (v) {
                              if (v.length == 6) _verify();
                            },
                            onSubmitted: (_) => _verify(),
                            decoration: const InputDecoration(
                              hintText: '6-digit code',
                              counterText: '',
                            ),
                          ),
                        ),
                      ],
                      if (_info != null) ...[
                        const SizedBox(height: 12),
                        Text(_info!, style: bodyText(13, color: good)),
                      ],
                      if (_error != null) ...[
                        const SizedBox(height: 12),
                        Semantics(
                          liveRegion: true,
                          child: Text(_error!, style: bodyText(13, color: bad)),
                        ),
                      ],
                      const SizedBox(height: 24),
                      PrimaryButton(
                        label: _sent
                            ? 'Verify & continue'
                            : 'Send verification code',
                        busy: _busy,
                        onPressed: _sent ? _verify : _send,
                      ),
                      if (_sent)
                        OverflowBar(
                          alignment: MainAxisAlignment.spaceBetween,
                          overflowAlignment: OverflowBarAlignment.center,
                          children: [
                            TextButton(
                              onPressed: _busy || _cooldown > 0 ? null : _send,
                              child: Text(
                                _cooldown > 0
                                    ? 'Resend code in ${_cooldown}s'
                                    : 'Resend code',
                              ),
                            ),
                            TextButton(
                              onPressed: _busy ? null : _editAddress,
                              child: Text(
                                _phone
                                    ? 'Use a different number'
                                    : 'Use a different email',
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Center(
                  child: TextButton(
                    onPressed: _busy ? null : _changeMethod,
                    child: Text(
                      _phone ? 'Use email instead' : 'Use phone instead',
                    ),
                  ),
                ),
                Text(
                  'New here? Verify your phone or email first, then we’ll help you create your account.',
                  style: bodyText(13),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
