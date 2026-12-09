
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class CurrencyConverterScreen extends StatefulWidget {
  const CurrencyConverterScreen({super.key});

  @override
  State<CurrencyConverterScreen> createState() =>
      _CurrencyConverterScreenState();
}

class _CurrencyConverterScreenState
    extends State<CurrencyConverterScreen> {
  final TextEditingController _amountController =
  TextEditingController(text: '1');

  final Map<String, String> _currencies = {
    'INR': 'Indian Rupee',
    'USD': 'US Dollar',
    'EUR': 'Euro',
    'GBP': 'British Pound',
    'AED': 'UAE Dirham',
    'JPY': 'Japanese Yen',
    'CAD': 'Canadian Dollar',
    'AUD': 'Australian Dollar',
    'SGD': 'Singapore Dollar',
  };

  String _fromCurrency = 'INR';
  String _toCurrency = 'USD';

  Map<String, double> _rates = {'INR': 1.0};
  String? _rateDate;
  double? _convertedAmount;
  double? _conversionRate;
  bool _isLoading = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadRates();
  }

  Future<void> _loadRates() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final quotes = _currencies.keys
          .where((code) => code != 'INR')
          .join(',');

      final url = Uri.parse(
        'https://api.frankfurter.dev/v2/rates'
            '?base=INR&quotes=$quotes',
      );

      final response = await http.get(url).timeout(
        const Duration(seconds: 20),
      );

      if (response.statusCode != 200) {
        throw Exception('Could not fetch exchange rates.');
      }

      final List<dynamic> data = jsonDecode(response.body);
      final Map<String, double> newRates = {'INR': 1.0};
      String? latestDate;

      for (final item in data) {
        final code = item['quote']?.toString();
        final rate = (item['rate'] as num?)?.toDouble();
        final date = item['date']?.toString();

        if (code != null && rate != null) {
          newRates[code] = rate;
        }

        if (date != null &&
            (latestDate == null || date.compareTo(latestDate) > 0)) {
          latestDate = date;
        }
      }

      if (!mounted) return;

      setState(() {
        _rates = newRates;
        _rateDate = latestDate;
      });

      _convertAmount(showErrors: false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage =
        'Rates load nahi ho paaye. Internet check karke retry karo.';
      });
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _convertAmount({bool showErrors = true}) {
    final amount = double.tryParse(_amountController.text.trim());
    final fromRate = _rates[_fromCurrency];
    final toRate = _rates[_toCurrency];

    if (amount == null || amount < 0) {
      setState(() {
        _convertedAmount = null;
        _conversionRate = null;
        if (showErrors) {
          _errorMessage = 'Please enter a valid amount.';
        }
      });
      return;
    }

    if (fromRate == null || toRate == null || fromRate == 0) {
      setState(() {
        _convertedAmount = null;
        _conversionRate = null;
        if (showErrors) {
          _errorMessage = 'Is currency pair ka rate available nahi hai.';
        }
      });
      return;
    }

    final rate = toRate / fromRate;

    setState(() {
      _convertedAmount = amount * rate;
      _conversionRate = rate;
      _errorMessage = null;
    });
  }

  void _swapCurrencies() {
    setState(() {
      final oldFrom = _fromCurrency;
      _fromCurrency = _toCurrency;
      _toCurrency = oldFrom;
    });
    _convertAmount();
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Widget _currencyDropdown({
    required String value,
    required ValueChanged<String?> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      value: value,
      isExpanded: true,
      decoration: InputDecoration(
        filled: true,
        fillColor: Theme.of(context).scaffoldBackgroundColor,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
      items: _currencies.entries.map((entry) {
        return DropdownMenuItem<String>(
          value: entry.key,
          child: Text(
            '${entry.key} - ${entry.value}',
            overflow: TextOverflow.ellipsis,
          ),
        );
      }).toList(),
      onChanged: onChanged,
    );
  }

  @override
  Widget build(BuildContext context) {
    const green = Color(0xff718F2F);
    const darkGreen = Color(0xff4F6525);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Currency Converter'),
        backgroundColor: green,
        foregroundColor: Colors.white,
        actions: [
          IconButton(
            tooltip: 'Refresh rates',
            onPressed: _isLoading ? null : _loadRates,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [green, darkGreen],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(22),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.currency_exchange_rounded,
                    color: Colors.white,
                    size: 34,
                  ),
                  SizedBox(height: 12),
                  Text(
                    'Convert your money',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 23,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 5),
                  Text(
                    'Check available exchange rates easily.',
                    style: TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),
            TextField(
              controller: _amountController,
              keyboardType:
              const TextInputType.numberWithOptions(decimal: true),
              onChanged: (_) {
                if (_rates.isNotEmpty) _convertAmount();
              },
              decoration: InputDecoration(
                labelText: 'Amount',
                prefixIcon: const Icon(
                  Icons.payments_outlined,
                  color: green,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'From currency',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            _currencyDropdown(
              value: _fromCurrency,
              onChanged: (value) {
                if (value == null) return;
                setState(() => _fromCurrency = value);
                _convertAmount();
              },
            ),
            const SizedBox(height: 12),
            Center(
              child: IconButton.filled(
                onPressed: _swapCurrencies,
                style: IconButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.white,
                ),
                icon: const Icon(Icons.swap_vert_rounded),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'To currency',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            _currencyDropdown(
              value: _toCurrency,
              onChanged: (value) {
                if (value == null) return;
                setState(() => _toCurrency = value);
                _convertAmount();
              },
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              height: 50,
              child: ElevatedButton.icon(
                onPressed: _isLoading
                    ? null
                    : () => _convertAmount(),
                icon: const Icon(Icons.calculate_rounded),
                label: const Text(
                  'Convert Currency',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: green,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            if (_isLoading)
              const Center(
                child: CircularProgressIndicator(color: green),
              ),
            if (_errorMessage != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.red.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _errorMessage!,
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            if (_convertedAmount != null &&
                _conversionRate != null &&
                !_isLoading) ...[
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: green.withValues(alpha: 0.10),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: green.withValues(alpha: 0.25),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Converted Amount',
                      style: TextStyle(color: Colors.grey),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${_convertedAmount!.toStringAsFixed(2)} $_toCurrency',
                      style: const TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.bold,
                        color: darkGreen,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      '1 $_fromCurrency = '
                          '${_conversionRate!.toStringAsFixed(6)} $_toCurrency',
                    ),
                    if (_rateDate != null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Rate date: $_rateDate',
                        style: const TextStyle(
                          color: Colors.grey,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 26),
            const Text(
              'Available Exchange Rates',
              style: TextStyle(
                fontSize: 19,
                fontWeight: FontWeight.bold,
                color: darkGreen,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Rates per 1 INR${_rateDate == null ? '' : ' • $_rateDate'}',
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
            const SizedBox(height: 12),
            if (!_isLoading && _rates.length <= 1)
              const Text(
                'Exchange rates will appear here after loading.',
                style: TextStyle(color: Colors.grey),
              ),
            ..._rates.entries
                .where((entry) => entry.key != 'INR')
                .map(
                  (entry) => Card(
                elevation: 0,
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: Color(0x1F718F2F),
                    child: Icon(
                      Icons.currency_exchange,
                      color: green,
                    ),
                  ),
                  title: Text(
                    '${entry.key} - ${_currencies[entry.key]}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  trailing: Text(
                    entry.value.toStringAsFixed(4),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      color: darkGreen,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              'Rates are reference rates and may differ from bank or card provider rates.',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
