
import 'dart:convert';
import 'package:http/http.dart' as http;

class CurrencyService {
  CurrencyService._();

  static final CurrencyService instance = CurrencyService._();

  static const String baseCurrency = 'INR';

  static const Map<String, String> symbols = {
    'INR': '₹',
    'USD': '\$',
    'EUR': '€',
    'GBP': '£',
  };

  Map<String, double> _rates = {
    'INR': 1.0,
  };

  String? _rateDate;
  DateTime? _lastFetched;

  bool get hasForeignRates => _rates.containsKey('USD');

  String get rateDate => _rateDate ?? 'Not loaded';

  String codeFromSymbol(String symbol) {
    switch (symbol) {
      case '\$':
        return 'USD';
      case '€':
        return 'EUR';
      case '£':
        return 'GBP';
      case '₹':
      default:
        return 'INR';
    }
  }

  String symbolFromCode(String code) {
    return symbols[code] ?? '₹';
  }

  Future<void> loadRates({bool forceRefresh = false}) async {
    final now = DateTime.now();

    // Cache rates for 12 hours to avoid repeated API calls.
    if (!forceRefresh &&
        _lastFetched != null &&
        now.difference(_lastFetched!).inHours < 12 &&
        hasForeignRates) {
      return;
    }

    final uri = Uri.https(
      'api.frankfurter.dev',
      '/v2/rates',
      {
        'base': 'INR',
        'quotes': 'USD,EUR,GBP',
      },
    );

    final response = await http.get(uri).timeout(
      const Duration(seconds: 15),
    );

    if (response.statusCode != 200) {
      throw Exception('Exchange rate request failed');
    }

    final List<dynamic> data = jsonDecode(response.body);

    final Map<String, double> newRates = {'INR': 1.0};
    String? latestDate;

    for (final item in data) {
      final code = item['quote'] as String?;
      final rate = (item['rate'] as num?)?.toDouble();

      if (code != null && rate != null && rate > 0) {
        newRates[code] = rate;
        latestDate = item['date'] as String? ?? latestDate;
      }
    }

    for (final code in ['USD', 'EUR', 'GBP']) {
      if (!newRates.containsKey(code)) {
        throw Exception('Rate unavailable for $code');
      }
    }

    _rates = newRates;
    _rateDate = latestDate;
    _lastFetched = now;
  }

  double convertFromINR(double amount, String targetCode) {
    if (targetCode == 'INR') return amount;

    final rate = _rates[targetCode];
    if (rate == null) {
      throw Exception('Rate not loaded for $targetCode');
    }

    return amount * rate;
  }

  // Use this only when the user enters an amount in the selected
  // display currency and it needs to be saved as INR.
  double convertToINR(double amount, String sourceCode) {
    if (sourceCode == 'INR') return amount;

    final rate = _rates[sourceCode];
    if (rate == null || rate <= 0) {
      throw Exception('Rate not loaded for $sourceCode');
    }

    return amount / rate;
  }

  String formatAmount(double amount, String currencyCode) {
    final symbol = symbolFromCode(currencyCode);
    return '$symbol${amount.toStringAsFixed(2)}';
  }
}
