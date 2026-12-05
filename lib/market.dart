import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'api.dart';
import 'widgets/widgets.dart' show groupIndian;

/// Everything that differs by country on the designer flow: currency, units,
/// pricing model, consultation formats and the cancellation rule. Layout and
/// steps are shared; a new country is one more pack, not new screens.
class Market {
  final String country;
  final String name;
  final String symbol;
  final String taxLine;
  final String areaUnit;
  final String timeZoneLabel;

  /// Where confirmations land ("WhatsApp and email").
  final String channel;

  /// True: BeSpoke sets package prices. False: each designer sets fees.
  final bool platformPackages;
  final String? pricingNote;
  final List<MarketPackage> packages;
  final List<ConsultFormat> formats;

  /// 0 = choosing a designer is final (India today).
  final int cancelDays;
  final String chooseTitle;
  final String chooseBody;
  final String? legalLine;
  final List<(String, String)> steps;
  final List<(String, String)> protection;

  Market.fromJson(Map<String, dynamic> j)
    : country = (j['country'] ?? 'IN') as String,
      name = (j['name'] ?? '') as String,
      symbol = (j['symbol'] ?? '₹') as String,
      taxLine = (j['taxLine'] ?? '') as String,
      areaUnit = (j['areaUnit'] ?? 'sq ft') as String,
      timeZoneLabel = (j['timeZoneLabel'] ?? '') as String,
      channel = (j['channel'] ?? 'email') as String,
      platformPackages = j['pricingModel'] == 'PLATFORM_PACKAGES',
      pricingNote = j['pricingNote'] as String?,
      packages = [
        for (final p in j['packages'] as List? ?? const [])
          if (p is Map) MarketPackage.fromJson(Map<String, dynamic>.from(p)),
      ],
      formats = [
        for (final f in j['formats'] as List? ?? const [])
          if (f is Map) ConsultFormat.fromJson(Map<String, dynamic>.from(f)),
      ],
      cancelDays = j['cancelDays'] is num ? (j['cancelDays'] as num).toInt() : 0,
      chooseTitle = (j['chooseTitle'] ?? '') as String,
      chooseBody = (j['chooseBody'] ?? '') as String,
      legalLine = j['legalLine'] as String?,
      steps = _pairs(j['steps']),
      protection = _pairs(j['protection']);

  static List<(String, String)> _pairs(dynamic v) => [
    for (final e in v as List? ?? const [])
      if (e is Map) ('${e['title'] ?? ''}', '${e['body'] ?? ''}'),
  ];

  bool get isIndia => country == 'IN';
  bool get canCancel => cancelDays > 0;

  /// `₹12,34,567` in India, `£7,200` elsewhere. Whole units only.
  String money(num amount) {
    final v = amount.round();
    if (isIndia) return '$symbol${groupIndian(v)}';
    final s = v.abs().toString().replaceAllMapped(RegExp(r'\B(?=(\d{3})+$)'), (_) => ',');
    return '${v < 0 ? '-' : ''}$symbol$s';
  }

  /// India reads large sums in lakh (`₹13.4 L`); other markets stay in full.
  String moneyShort(num amount) {
    if (!isIndia || amount < 100000) return money(amount);
    final lakh = (amount / 100000).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
    return '$symbol$lakh L';
  }

  String range(num? min, num? max) => min == null && max == null
      ? ''
      : min == null || max == null || min == max
      ? moneyShort(min ?? max!)
      : '${moneyShort(min)}–${moneyShort(max)}';
}

class MarketPackage {
  final String name;
  final String? includes;

  /// Home type ("3BHK") → starting price. Empty until BeSpoke publishes prices.
  final Map<String, num> from;
  MarketPackage.fromJson(Map<String, dynamic> j)
    : name = (j['name'] ?? '') as String,
      includes = j['includes'] as String?,
      from = {
        for (final e in (j['from'] as Map? ?? const {}).entries)
          if (e.value is num) '${e.key}': e.value as num,
      };
}

class ConsultFormat {
  /// SITE_VISIT | VIDEO
  final String code;
  final String label;
  final int minutes;
  ConsultFormat.fromJson(Map<String, dynamic> j)
    : code = (j['code'] ?? 'VIDEO') as String,
      label = (j['label'] ?? '') as String,
      minutes = j['minutes'] is num ? (j['minutes'] as num).toInt() : 30;

  bool get isVisit => code == 'SITE_VISIT';
}

// ---- bundled packs ----------------------------------------------------------
// Used until `/api/public/market` answers, and whenever it can't be reached.
// Policy here is today's live rule only: no held money, no protection cap.

const _steps = [
  {'title': 'Talk', 'body': 'A free first conversation with up to 3 designers.'},
  {'title': 'Choose', 'body': 'Pick the designer you want to work with.'},
  {'title': 'Design', 'body': 'You approve the quote and every drawing.'},
  {'title': 'Build and handover', 'body': 'Site updates in your project until handover.'},
];

const _packs = <String, Map<String, dynamic>>{
  'IN': {
    'country': 'IN',
    'name': 'India',
    'symbol': '₹',
    'taxLine': 'Prices include GST.',
    'areaUnit': 'sq ft',
    'timeZoneLabel': 'India time (IST)',
    'channel': 'WhatsApp and email',
    'pricingModel': 'PLATFORM_PACKAGES',
    'pricingNote': 'BeSpoke packages cost the same with every designer.',
    'packages': [],
    'formats': [
      {'code': 'SITE_VISIT', 'label': 'Site visit', 'minutes': 60},
      {'code': 'VIDEO', 'label': 'Video call', 'minutes': 30},
    ],
    'cancelDays': 0,
    'chooseTitle': 'Connecting is final',
    'chooseBody': "Once you choose, your project stays with this studio. It can't be moved to another studio later.",
    'steps': _steps,
    'protection': [
      {'title': 'When you pay', 'body': 'Nothing until your quote fixes the price. Then in stages, by BeSpoke invoice.'},
      {'title': 'Every payment on record', 'body': 'Invoices and receipts stay in your project, in the app.'},
      {'title': 'If something goes wrong', 'body': 'Raise it from your project. BeSpoke support picks it up.'},
      {'title': 'Connecting is final', 'body': 'Once you choose, your project stays with that studio. Compare first.'},
    ],
  },
  'GB': {
    'country': 'GB',
    'name': 'United Kingdom',
    'symbol': '£',
    'taxLine': 'Prices include VAT.',
    'areaUnit': 'm²',
    'timeZoneLabel': 'UK time',
    'channel': 'email',
    'pricingModel': 'DESIGNER_FEES',
    'pricingNote': 'Each designer sets their own fees.',
    'packages': [],
    'formats': [
      {'code': 'VIDEO', 'label': 'Video call', 'minutes': 30},
    ],
    'cancelDays': 14,
    'chooseTitle': 'Nothing is signed yet',
    'chooseBody':
        'Choosing lets your designer prepare a quote. You can leave free of charge until you accept it, '
        'and for 14 days after.',
    'steps': _steps,
    'protection': [
      {'title': 'When you pay', 'body': 'Nothing until you accept a quote. Then in stages, by invoice.'},
      {'title': 'Every payment on record', 'body': 'Invoices and receipts stay in your project, in the app.'},
      {'title': 'If something goes wrong', 'body': 'Raise it from your project. BeSpoke support picks it up.'},
      {'title': '14 days to change your mind', 'body': 'You can cancel for 14 days after accepting a quote.'},
    ],
  },
};

/// The customer's market. Chosen on the sign-in screen, saved on the device,
/// and replaced by the account's own country once signed in.
final marketCountry = ValueNotifier<String>('IN');
final _served = <String, Market>{};

Market get market => _served[marketCountry.value] ?? Market.fromJson(_packs[marketCountry.value] ?? _packs['IN']!);

bool marketSupported(String? country) => _packs.containsKey(country);

Future<void> initMarket() async {
  try {
    final saved = (await SharedPreferences.getInstance()).getString('market_country');
    if (marketSupported(saved)) marketCountry.value = saved!;
  } catch (_) {}
  refreshMarket();
}

/// Unknown countries are ignored: the app only has packs for markets it serves.
Future<void> selectMarket(String? country) async {
  if (!marketSupported(country) || country == marketCountry.value) return;
  marketCountry.value = country!;
  try {
    await (await SharedPreferences.getInstance()).setString('market_country', country);
  } catch (_) {}
  refreshMarket();
}

/// Server pack wins when it answers; the bundled one covers the gap.
Future<void> refreshMarket() async {
  final country = marketCountry.value;
  try {
    _served[country] = Market.fromJson(await Api.marketPack(country));
  } catch (_) {}
}

@visibleForTesting
void setMarketForTesting(String country, [Map<String, dynamic>? pack]) {
  _served.remove(country);
  if (pack != null) _served[country] = Market.fromJson(pack);
  marketCountry.value = country;
}
