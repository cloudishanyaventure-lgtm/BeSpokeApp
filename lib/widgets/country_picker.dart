import 'package:flutter/material.dart';

import '../theme.dart';

class Country {
  final String flag;
  final String name;
  final String dial;

  /// National number length range, without the country code.
  final int min;
  final int max;
  const Country(this.flag, this.name, this.dial, this.min, [int? max]) : max = max ?? min;

  bool get isIndia => dial == '91';

  /// Digits of [input] as a national number: drops a pasted country code or trunk 0.
  String national(String input) {
    var digits = input.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.startsWith(dial) && digits.length > max) digits = digits.substring(dial.length);
    if (digits.startsWith('0') && digits.length > max) digits = digits.substring(1);
    return digits;
  }

  bool valid(String national) => isIndia
      ? RegExp(r'^[6-9]\d{9}$').hasMatch(national)
      : RegExp('^[1-9]\\d{${min - 1},${max - 1}}\$').hasMatch(national);

  /// `countryCode` for the OTP calls, sent next to the national number.
  String get code => '+$dial';

  /// Register's `phone`: 10 digits for India, else `+9715…` with no spaces.
  String registerPhone(String national) => isIndia ? national : '+$dial$national';

  String get lengthHint => min == max ? '$min-digit' : '$min–$max digit';
}

// ponytail: short list of where customers actually are; add rows as markets open.
const countries = [
  Country('🇮🇳', 'India', '91', 10),
  Country('🇦🇪', 'United Arab Emirates', '971', 9),
  Country('🇺🇸', 'United States', '1', 10),
  Country('🇬🇧', 'United Kingdom', '44', 10),
  Country('🇨🇦', 'Canada', '1', 10),
  Country('🇦🇺', 'Australia', '61', 9),
  Country('🇸🇬', 'Singapore', '65', 8),
  Country('🇸🇦', 'Saudi Arabia', '966', 9),
  Country('🇶🇦', 'Qatar', '974', 8),
  Country('🇴🇲', 'Oman', '968', 8),
  Country('🇰🇼', 'Kuwait', '965', 8),
  Country('🇧🇭', 'Bahrain', '973', 8),
  Country('🇳🇵', 'Nepal', '977', 10),
  Country('🇧🇩', 'Bangladesh', '880', 10),
  Country('🇱🇰', 'Sri Lanka', '94', 9),
  Country('🇩🇪', 'Germany', '49', 10, 11),
  Country('🇳🇿', 'New Zealand', '64', 8, 10),
];

/// The country a stored number belongs to: `+9715…` → UAE, bare digits → India.
Country countryOf(String phone) {
  if (!phone.startsWith('+')) return countries.first;
  final digits = phone.substring(1);
  final matches = countries.where((c) => digits.startsWith(c.dial)).toList()
    ..sort((a, b) => b.dial.length.compareTo(a.dial.length));
  return matches.firstOrNull ?? countries.first;
}

/// "🇮🇳 +91 ▾" prefix for a phone field; opens a searchable list.
class CountryCodeButton extends StatelessWidget {
  final Country country;
  final ValueChanged<Country>? onChanged;
  const CountryCodeButton({super.key, required this.country, this.onChanged});

  Future<void> _pick(BuildContext context) async {
    final picked = await showModalBottomSheet<Country>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => const _CountrySheet(),
    );
    if (picked != null) onChanged?.call(picked);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: 'Country code ${country.name} +${country.dial}',
    excludeSemantics: true,
    child: InkWell(
      onTap: onChanged == null ? null : () => _pick(context),
      borderRadius: const BorderRadius.horizontal(left: Radius.circular(8)),
      child: Padding(
        padding: const EdgeInsets.only(left: 12, right: 6),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Text(country.flag, style: const TextStyle(fontSize: 18)),
          const SizedBox(width: 6),
          Text('+${country.dial}', style: bodyText(15, color: ink, weight: FontWeight.w600)),
          if (onChanged != null) const Icon(Icons.arrow_drop_down_rounded, color: inkMuted),
          Container(width: 1, height: 22, margin: const EdgeInsets.only(left: 4), color: line),
        ]),
      ),
    ),
  );
}

class _CountrySheet extends StatefulWidget {
  const _CountrySheet();
  @override
  State<_CountrySheet> createState() => _CountrySheetState();
}

class _CountrySheetState extends State<_CountrySheet> {
  String _q = '';

  @override
  Widget build(BuildContext context) {
    final q = _q.trim().toLowerCase().replaceAll('+', '');
    final shown = countries.where((c) => q.isEmpty || c.name.toLowerCase().contains(q) || c.dial.startsWith(q)).toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.6,
        child: Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: TextField(
              autofocus: true,
              onChanged: (v) => setState(() { _q = v; }),
              decoration: const InputDecoration(
                hintText: 'Search country or code',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
          ),
          Expanded(
            child: shown.isEmpty
                ? Center(child: Text('No matching country', style: bodyText(14)))
                : ListView.builder(
                    itemCount: shown.length,
                    itemBuilder: (_, i) {
                      final c = shown[i];
                      return ListTile(
                        leading: Text(c.flag, style: const TextStyle(fontSize: 22)),
                        title: Text(c.name, style: bodyText(15, color: ink)),
                        trailing: Text('+${c.dial}', style: bodyText(14)),
                        onTap: () => Navigator.of(context).pop(c),
                      );
                    },
                  ),
          ),
        ]),
      ),
    );
  }
}
