import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api.dart';
import '../main.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets/country_picker.dart';
import '../widgets/widgets.dart';
import 'login_screen.dart';

class SignupScreen extends StatefulWidget {
  final String? verifiedIdentifier;
  final String? verifiedCode;
  final bool phoneVerified;

  /// Country of a phone-verified [verifiedIdentifier] (a national number).
  final Country? phoneCountry;
  const SignupScreen({
    super.key,
    this.verifiedIdentifier,
    this.verifiedCode,
    this.phoneVerified = true,
    this.phoneCountry,
  });
  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _form = GlobalKey<FormState>();
  Country _country = countries.first;
  String? _city;
  String? _propertyType;
  bool _busy = false;
  String? _error;

  /// 400 `fieldErrors` (e.g. email already registered), shown under each input until edited.
  Map<String, String> _serverErrors = const {};

  String? _check(String field, String? local) => _serverErrors[field] ?? local;

  void _edited(String field) {
    if (!_serverErrors.containsKey(field)) return;
    _serverErrors = {..._serverErrors}..remove(field);
    _form.currentState?.validate();
  }


  @override
  void initState() {
    super.initState();
    final id = widget.verifiedIdentifier ?? '';
    if (widget.phoneVerified) {
      _country = widget.phoneCountry ?? countries.first;
      _phone.text = id;
    } else {
      _email.text = id;
    }
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_busy) return;
    _serverErrors = const {};
    if (!(_form.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await Api.register(
        name: _name.text.trim(),
        email: _email.text.trim(),
        phone: _country.registerPhone(_phone.text.trim()),
        city: _city!,
        propertyType: _propertyType!,
        code: widget.phoneVerified ? null : widget.verifiedCode,
        phoneCode: widget.phoneVerified ? widget.verifiedCode : null,
      );
      if (!mounted) {
        return;
      }
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const SessionGate()),
        (_) => false,
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      // The verified code ran out while the form was open: verify again.
      if (e.status == 400 &&
          e.fieldErrors.isEmpty &&
          e.message.toLowerCase().contains('code')) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() {
        _busy = false;
        _error = e.message;
        _serverErrors = e.fieldErrors;
      });
      if (e.fieldErrors.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => _form.currentState?.validate(),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = userMessage(e);
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.verifiedIdentifier == null || widget.verifiedCode == null) {
      return const LoginScreen();
    }
    return Scaffold(
      appBar: AppBar(title: const Text('Your details')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Let’s make it yours', style: display(30)),
                const SizedBox(height: 12),
                Text(
                  'Complete your profile so we can start your design journey.',
                  style: bodyText(15),
                ),
                const SizedBox(height: 24),
                SectionCard(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    children: [
                      LabeledField(
                        'Full name',
                        child: TextFormField(
                          controller: _name,
                          enabled: !_busy,
                          textCapitalization: TextCapitalization.words,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.name],
                          maxLength: 80,
                          onChanged: (_) => _edited('name'),
                          validator: (v) => _check(
                            'name',
                            (v?.trim().length ?? 0) < 2
                                ? 'Enter your name.'
                                : null,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      LabeledField(
                        'Email address',
                        child: TextFormField(
                          controller: _email,
                          readOnly: !widget.phoneVerified,
                          enabled: !_busy,
                          keyboardType: TextInputType.emailAddress,
                          textInputAction: TextInputAction.next,
                          autocorrect: false,
                          autofillHints: const [AutofillHints.email],
                          inputFormatters: [
                            FilteringTextInputFormatter.deny(RegExp(r'\s')),
                          ],
                          onChanged: (_) => _edited('email'),
                          validator: (v) => _check(
                            'email',
                            RegExp(
                                  r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                                ).hasMatch(v?.trim() ?? '')
                                ? null
                                : 'Enter a valid email address.',
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      LabeledField(
                        'Phone number',
                        child: TextFormField(
                          controller: _phone,
                          readOnly: widget.phoneVerified,
                          enabled: !_busy,
                          keyboardType: TextInputType.phone,
                          autofillHints: const [AutofillHints.telephoneNumberNational],
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(_country.max),
                          ],
                          decoration: InputDecoration(
                            prefixIcon: CountryCodeButton(
                              country: _country,
                              onChanged: widget.phoneVerified || _busy
                                  ? null
                                  : (c) => setState(() {
                                      _country = c;
                                      _edited('phone');
                                    }),
                            ),
                          ),
                          onChanged: (_) => _edited('phone'),
                          validator: (v) => _check(
                            'phone',
                            widget.phoneVerified || _country.valid(v?.trim() ?? '')
                                ? null
                                : 'Enter a valid ${_country.lengthHint} mobile number.',
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      LabeledField(
                        'City',
                        child: DropdownButtonFormField<String>(
                          icon: const Icon(
                            Icons.expand_more_rounded,
                            color: inkMuted,
                          ),
                          isExpanded: true,
                          initialValue: _city,
                          hint: const Text('Choose your city'),
                          items: [
                            for (final c in cities)
                              DropdownMenuItem(value: c, child: Text(c)),
                          ],
                          onChanged: _busy
                              ? null
                              : (v) => setState(() {
                                  _city = v;
                                  _serverErrors = {..._serverErrors}
                                    ..remove('city');
                                }),
                          validator: (v) => _check(
                            'city',
                            v == null ? 'Choose your city.' : null,
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      LabeledField(
                        'Property type',
                        child: DropdownButtonFormField<String>(
                          icon: const Icon(
                            Icons.expand_more_rounded,
                            color: inkMuted,
                          ),
                          isExpanded: true,
                          initialValue: _propertyType,
                          hint: const Text('Choose your property type'),
                          items: [
                            for (final e in propertyTypes.entries)
                              DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value),
                              ),
                          ],
                          onChanged: _busy
                              ? null
                              : (v) => setState(() {
                                  _propertyType = v;
                                  _serverErrors = {..._serverErrors}
                                    ..remove('propertyType');
                                }),
                          validator: (v) => _check(
                            'propertyType',
                            v == null ? 'Choose your property type.' : null,
                          ),
                        ),
                      ),
                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        Semantics(
                          liveRegion: true,
                          child: Text(_error!, style: bodyText(13, color: bad)),
                        ),
                      ],
                      const SizedBox(height: 24),
                      PrimaryButton(
                        label: 'Create my account',
                        busy: _busy,
                        onPressed: _submit,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
