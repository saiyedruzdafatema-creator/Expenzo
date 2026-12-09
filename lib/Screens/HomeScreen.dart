import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:fl_chart/fl_chart.dart';
import 'LoginScreen.dart';
import '../main.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import '../Services/FirestoreService.dart';
import '../Services/CurrencyService.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int _currentIndex = 0;
  String _searchQuery = "";
  String _selectedFilterCategory = "All";
  DateTime? _selectedFilterDate;
  final FirestoreService _firestoreService = FirestoreService();
  String _currencyCode = 'INR';
  bool _ratesLoading = false;
  String? _ratesError;
  Uint8List? _profilePhotoBytes;
  bool _photoUploading = false;

  @override
  void initState() {
    super.initState();
    _loadProfilePhoto();
    final settingsBox = Hive.box('settingsBox');
    final symbol = settingsBox.get('currencySymbol', defaultValue: '₹') as String;
    _currencyCode = CurrencyService.instance.codeFromSymbol(symbol);
    if (_currencyCode != 'INR') {
      _ratesLoading = true;
      _loadRates();
    }
  }

  String _formatINRAmount(num? amount, {int decimals = 2}) {
    final inrAmount = (amount ?? 0).toDouble();
    final converted = CurrencyService.instance.convertFromINR(inrAmount, _currencyCode);
    return '${CurrencyService.instance.symbolFromCode(_currencyCode)}${converted.toStringAsFixed(decimals)}';
  }

  Future<void> _loadRates() async {
    try {
      await CurrencyService.instance.loadRates();
      if (!mounted) return;
      setState(() {
        _ratesLoading = false;
        _ratesError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _ratesLoading = false;
        _ratesError = 'Exchange rates could not load. Please retry.';
      });
    }
  }

  Future<void> _changeCurrency(String? symbol) async {
    if (symbol == null) return;
    final code = CurrencyService.instance.codeFromSymbol(symbol);
    final settingsBox = Hive.box('settingsBox');

    if (code == 'INR') {
      await settingsBox.put('currencySymbol', '₹');
      if (!mounted) return;
      setState(() {
        _currencyCode = 'INR';
        _ratesLoading = false;
        _ratesError = null;
      });
      return;
    }

    setState(() {
      _ratesLoading = true;
      _ratesError = null;
    });
    try {
      await CurrencyService.instance.loadRates();
      await settingsBox.put('currencySymbol', symbol);
      if (!mounted) return;
      setState(() {
        _currencyCode = code;
        _ratesLoading = false;
        _ratesError = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _ratesLoading = false;
        _ratesError = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Exchange rates unavailable. Please try again.')),
      );
    }
  }

  void _showSetBudgetDialog(BuildContext context) {
    final TextEditingController budgetController = TextEditingController();
    var settingsBox = Hive.box('settingsBox');
    final double currentBudget = (settingsBox.get('monthlyBudget', defaultValue: 10000.0) as num).toDouble();
    final String currency = settingsBox.get('currencySymbol', defaultValue: '₹');
    budgetController.text = CurrencyService.instance.convertFromINR(currentBudget, _currencyCode).toStringAsFixed(0);

    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text("Set Monthly Budget", style: TextStyle(color: Color(0xff4F6525), fontWeight: FontWeight.bold)),
          content: TextField(
            controller: budgetController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              labelText: "Monthly Budget ($currency)",
              prefixIcon: const Icon(Icons.currency_exchange, color: Color(0xff718F2F)),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
            ),
            ElevatedButton(
              onPressed: () {
                if (budgetController.text.isNotEmpty) {
                  final enteredBudget = double.tryParse(budgetController.text.trim());
                  if (enteredBudget == null || enteredBudget <= 0) {
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Please enter a valid budget')));
                    return;
                  }
                  final newBudget = CurrencyService.instance.convertToINR(enteredBudget, _currencyCode);
                  settingsBox.put('monthlyBudget', newBudget);
                  setState(() {});
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text("Monthly budget updated successfully")),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xff718F2F),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
              child: const Text("Save"),
            ),
          ],
        );
      },
    );
  }

  void _showAddTransactionSheet(BuildContext context, {dynamic transactionKey, Map? existingData}) {
    final TextEditingController titleController = TextEditingController(
      text: existingData != null ? (existingData['title'] ?? '').toString() : '',
    );
    final TextEditingController amountController = TextEditingController(
      text: existingData != null
          ? CurrencyService.instance.convertFromINR((existingData['amount'] as num? ?? 0).toDouble(), _currencyCode).toStringAsFixed(2)
          : '',
    );
    final TextEditingController notesController = TextEditingController(
      text: existingData != null ? (existingData['notes'] ?? '').toString() : '',
    );

    final settingsBox = Hive.box('settingsBox');
    final String currency = settingsBox.get('currencySymbol', defaultValue: '₹');
    String transactionType = existingData != null ? (existingData['type'] ?? 'Expense').toString() : 'Expense';
    String selectedCategory = existingData != null ? (existingData['category'] ?? 'Food').toString() : 'Food';
    DateTime selectedDate = existingData != null && existingData['date'] != null
        ? DateTime.tryParse(existingData['date'].toString()) ?? DateTime.now()
        : DateTime.now();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Theme.of(context).cardColor,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(sheetContext).viewInsets.bottom,
            left: 20, right: 20, top: 20,
          ),
          child: StatefulBuilder(
            builder: (context, setSheetState) {
              return SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Center(child: Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(2)))),
                    const SizedBox(height: 16),
                    Text(transactionKey == null ? "Add Transaction" : "Edit Transaction", style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: Color(0xff4F6525))),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text("Expense")),
                            selected: transactionType == 'Expense',
                            selectedColor: Colors.red.shade100,
                            labelStyle: TextStyle(
                              color: transactionType == 'Expense'
                                  ? Colors.red.shade800
                                  : Colors.grey,
                              fontWeight: FontWeight.bold,
                            ),
                            onSelected: (_) => setSheetState(
                                  () => transactionType = 'Expense',
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ChoiceChip(
                            label: const Center(child: Text("Income")),
                            selected: transactionType == 'Income',
                            selectedColor:
                            const Color(0xff718F2F).withOpacity(0.2),
                            labelStyle: TextStyle(
                              color: transactionType == 'Income'
                                  ? const Color(0xff718F2F)
                                  : Colors.grey,
                              fontWeight: FontWeight.bold,
                            ),
                            onSelected: (_) => setSheetState(
                                  () => transactionType = 'Income',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(controller: titleController, decoration: InputDecoration(labelText: transactionType == 'Expense' ? "Title (Optional)" : "Title (Optional - defaults to Salary)", prefixIcon: const Icon(Icons.title))),
                    const SizedBox(height: 12),
                    TextField(controller: amountController, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: "Amount ($currency)", prefixIcon: const Icon(Icons.currency_exchange))),
                    const SizedBox(height: 12),
                    if (transactionType == 'Expense') ...[
                      DropdownButtonFormField<String>(
                        value: ['Food', 'Travel', 'Shopping', 'Bills', 'Entertainment', 'Other'].contains(selectedCategory) ? selectedCategory : 'Food',
                        decoration: const InputDecoration(labelText: "Category", prefixIcon: Icon(Icons.category_outlined)),
                        items: ['Food', 'Travel', 'Shopping', 'Bills', 'Entertainment', 'Other'].map((cat) => DropdownMenuItem(value: cat, child: Text(cat))).toList(),
                        onChanged: (value) { if (value != null) setSheetState(() => selectedCategory = value); },
                      ),
                      const SizedBox(height: 12),
                    ],
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(border: Border.all(color: Colors.grey.shade400), borderRadius: BorderRadius.circular(12)),
                      child: Row(children: [
                        const Icon(Icons.calendar_today_rounded, color: Color(0xff718F2F), size: 20),
                        const SizedBox(width: 12),
                        Text("Date: ${selectedDate.day}/${selectedDate.month}/${selectedDate.year}", style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w500)),
                        const Spacer(),
                        TextButton(onPressed: () async {
                          final pickedDate = await showDatePicker(context: context, initialDate: selectedDate, firstDate: DateTime(2023), lastDate: DateTime(2030));
                          if (pickedDate != null) setSheetState(() => selectedDate = pickedDate);
                        }, child: const Text("Change", style: TextStyle(color: Color(0xff718F2F), fontWeight: FontWeight.bold))),
                      ]),
                    ),
                    const SizedBox(height: 12),
                    TextField(controller: notesController, decoration: const InputDecoration(labelText: "Notes (Optional)", prefixIcon: Icon(Icons.note_alt_outlined))),
                    const SizedBox(height: 24),
                    SizedBox(width: double.infinity, height: 50, child: ElevatedButton(
                      onPressed: () async {
                        final amount = double.tryParse(amountController.text.trim());
                        if (amount == null || amount <= 0) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Please enter a valid amount")));
                          return;
                        }
                        final finalCategory = transactionType == 'Income' ? 'Salary' : selectedCategory;
                        final finalTitle = titleController.text.trim().isEmpty ? finalCategory : titleController.text.trim();
                        final amountInINR = CurrencyService.instance.convertToINR(amount, _currencyCode);
                        final transactionData = <String, dynamic>{
                          'title': finalTitle, 'amount': amountInINR, 'category': finalCategory,
                          'type': transactionType, 'notes': notesController.text.trim(),
                          'date': selectedDate.toIso8601String(),
                        };
                        try {
                          if (transactionKey == null) {
                            await _firestoreService.addTransaction(transactionData);
                          } else {
                            await _firestoreService.updateTransaction(transactionKey.toString(), transactionData);
                          }
                          if (!context.mounted) return;
                          Navigator.pop(sheetContext);
                          ScaffoldMessenger.of(this.context).showSnackBar(SnackBar(content: Text(transactionKey == null ? "Transaction added successfully" : "Transaction updated successfully")));
                        } catch (e) {
                          if (!context.mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not save transaction: $e')));
                        }
                      },
                      style: ElevatedButton.styleFrom(backgroundColor: const Color(0xff718F2F), foregroundColor: Colors.white, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12))),
                      child: Text(transactionKey == null ? "Save Transaction" : "Update Transaction", style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                    )),
                    const SizedBox(height: 20),
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  void _confirmAndDelete(BuildContext context, dynamic transactionId) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Delete Transaction", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.redAccent)),
        content: const Text("Are you sure you want to delete this transaction? This action cannot be undone."),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel", style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            onPressed: () async {
              try {
                await _firestoreService.deleteTransaction(transactionId.toString());
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Transaction deleted successfully")));
              } catch (e) {
                if (!ctx.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Could not delete transaction: $e")));
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
            child: const Text("Delete"),
          ),
        ],
      ),
    );
  }

  void _deleteCategoryTransactions(String category) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text("Delete All $category?", style: const TextStyle(fontWeight: FontWeight.bold, color: Colors.redAccent)),
        content: Text("Are you sure you want to delete all transactions under '$category'?"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("Cancel", style: TextStyle(color: Colors.grey))),
          ElevatedButton(
            onPressed: () async {
              try {
                final snapshot = await _firestoreService.watchTransactions().first;
                for (final doc in snapshot.docs.where((doc) => doc.data()['category'] == category)) {
                  await _firestoreService.deleteTransaction(doc.id);
                }
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("All $category transactions deleted successfully")));
              } catch (e) {
                if (!ctx.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("Could not delete transactions: $e")));
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
            child: const Text("Delete All"),
          ),
        ],
      ),
    );
  }

  IconData _getCategoryIcon(String category) {
    switch (category) {
      case 'Food': return Icons.fastfood_rounded;
      case 'Travel': return Icons.directions_car_rounded;
      case 'Shopping': return Icons.shopping_bag_rounded;
      case 'Bills': return Icons.flash_on_rounded;
      case 'Salary': return Icons.account_balance_wallet_rounded;
      case 'Entertainment': return Icons.movie_rounded;
      default: return Icons.category_rounded;
    }
  }

  Color _getCategoryColor(String category) {
    switch (category) {
      case 'Food': return Colors.orangeAccent;
      case 'Travel': return Colors.blueAccent;
      case 'Shopping': return Colors.purpleAccent;
      case 'Bills': return Colors.redAccent;
      case 'Salary': return const Color(0xff718F2F);
      case 'Entertainment': return Colors.teal;
      default: return Colors.grey;
    }
  }

  Widget _buildHomeDashboard(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _firestoreService.watchTransactions(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('Could not load transactions. Please try again.'));
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: Color(0xff718F2F)));
        final docs = snapshot.data?.docs ?? [];
        double totalBalance = 0;
        double totalIncome = 0;
        double totalExpense = 0;
        for (final doc in docs) {
          final tx = doc.data();
          final amt = (tx['amount'] as num? ?? 0).toDouble();
          if (tx['type'] == 'Income') { totalIncome += amt; totalBalance += amt; }
          else { totalExpense += amt; totalBalance -= amt; }
        }

        var settingsBox = Hive.box('settingsBox');
        double monthlyBudget = settingsBox.get('monthlyBudget', defaultValue: 10000.0);
        String currency = settingsBox.get('currencySymbol', defaultValue: '₹');
        double budgetProgress = monthlyBudget > 0 ? (totalExpense / monthlyBudget).clamp(0.0, 1.0) : 0.0;

        return SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 100),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Welcome Back,", style: TextStyle(fontSize: 14, color: Colors.grey, fontWeight: FontWeight.w500)),
                      SizedBox(height: 2),
                      Text("My Wallet", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xff4F6525))),
                    ],
                  ),
                  IconButton(
                    onPressed: () async {
                      try {
                        await FirebaseAuth.instance.signOut();
                        if (!context.mounted) return;
                        Navigator.pushAndRemoveUntil(context, MaterialPageRoute(builder: (context) => const LoginScreen()), (route) => false);
                      } catch (e) {
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Logout failed: $e')));
                      }
                    },
                    icon: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Theme.of(context).cardColor,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.1), blurRadius: 8, offset: const Offset(0, 3))],
                      ),
                      child: const Icon(Icons.logout_rounded, color: Color(0xff718F2F), size: 22),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(colors: [Color(0xff718F2F), Color(0xff4F6525)], begin: Alignment.topLeft, end: Alignment.bottomRight),
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [BoxShadow(color: const Color(0xff718F2F).withOpacity(0.3), blurRadius: 20, offset: const Offset(0, 10))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text("Total Balance", style: TextStyle(color: Colors.white70, fontSize: 14, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 8),
                    Text(_formatINRAmount(totalBalance), style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 24),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle), child: const Icon(Icons.arrow_downward, color: Colors.white, size: 16)),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("Income", style: TextStyle(color: Colors.white70, fontSize: 12)),
                                Text(_formatINRAmount(totalIncome), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                              ],
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Container(padding: const EdgeInsets.all(6), decoration: BoxDecoration(color: Colors.white.withOpacity(0.2), shape: BoxShape.circle), child: const Icon(Icons.arrow_upward, color: Colors.white, size: 16)),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text("Expenses", style: TextStyle(color: Colors.white70, fontSize: 12)),
                                Text(_formatINRAmount(totalExpense), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Theme.of(context).cardColor,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text("Monthly Budget Goal", style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                        TextButton.icon(
                          onPressed: () => _showSetBudgetDialog(context),
                          icon: const Icon(Icons.edit, size: 16, color: Color(0xff718F2F)),
                          label: const Text("Edit", style: TextStyle(color: Color(0xff718F2F), fontWeight: FontWeight.bold)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text("Spent: ${_formatINRAmount(totalExpense, decimals: 0)}", style: const TextStyle(color: Colors.grey, fontSize: 13)),
                        Text("Limit: ${_formatINRAmount(monthlyBudget, decimals: 0)}", style: const TextStyle(color: Colors.grey, fontSize: 13)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: budgetProgress,
                        minHeight: 10,
                        backgroundColor: Colors.grey.shade200,
                        valueColor: AlwaysStoppedAnimation<Color>(budgetProgress > 0.8 ? Colors.redAccent : const Color(0xff718F2F)),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              TextField(
                onChanged: (value) => setState(() => _searchQuery = value.toLowerCase()),
                decoration: InputDecoration(
                  hintText: "Search transactions...",
                  prefixIcon: const Icon(Icons.search, color: Color(0xff718F2F)),
                  filled: true,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () async {
                        DateTime? picked = await showDatePicker(
                          context: context,
                          initialDate: _selectedFilterDate ?? DateTime.now(),
                          firstDate: DateTime(2023),
                          lastDate: DateTime(2030),
                        );
                        if (picked != null) {
                          setState(() => _selectedFilterDate = picked);
                        }
                      },
                      icon: const Icon(Icons.filter_list_rounded, color: Color(0xff718F2F), size: 18),
                      label: Text(
                        _selectedFilterDate == null
                            ? "Filter by Date"
                            : "Date: ${_selectedFilterDate!.day}/${_selectedFilterDate!.month}/${_selectedFilterDate!.year}",
                        style: const TextStyle(fontSize: 13),
                      ),
                      style: OutlinedButton.styleFrom(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        side: BorderSide(color: Colors.grey.shade300),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                  if (_selectedFilterDate != null) ...[
                    const SizedBox(width: 8),
                    IconButton(
                      onPressed: () => setState(() => _selectedFilterDate = null),
                      icon: const Icon(Icons.clear, color: Colors.redAccent),
                      tooltip: "Clear Date Filter",
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: ['All', 'Food', 'Travel', 'Shopping', 'Bills', 'Salary', 'Entertainment', 'Other'].map((category) {
                    bool isSelected = _selectedFilterCategory == category;
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ChoiceChip(
                        label: Text(category),
                        selected: isSelected,
                        selectedColor: const Color(0xff718F2F),
                        labelStyle: TextStyle(color: isSelected ? Colors.white : Colors.black87, fontWeight: FontWeight.w600),
                        onSelected: (selected) => setState(() => _selectedFilterCategory = category),
                      ),
                    );
                  }).toList(),
                ),
              ),
              const SizedBox(height: 16),
              if (_selectedFilterCategory != 'All')
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton.icon(
                      onPressed: () => _deleteCategoryTransactions(_selectedFilterCategory),
                      icon: const Icon(Icons.delete_sweep_rounded, color: Colors.redAccent),
                      label: Text("Delete All $_selectedFilterCategory Transactions", style: const TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.redAccent),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        padding: const EdgeInsets.symmetric(vertical: 12),
                      ),
                    ),
                  ),
                ),
              const Text("Transactions", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Builder(
                builder: (context) {
                  var keys = docs.reversed.toList();

                  keys = keys.where((doc) {
                    final tx = doc.data();
                    String title = (tx['title'] ?? '').toString().toLowerCase();
                    String category = tx['category'] ?? '';
                    String dateStr = tx['date'] ?? '';

                    bool matchesSearch = title.contains(_searchQuery);
                    bool matchesCategory = _selectedFilterCategory == 'All' || category == _selectedFilterCategory;

                    bool matchesDate = true;
                    if (_selectedFilterDate != null && dateStr.isNotEmpty) {
                      try {
                        final txDate = DateTime.parse(dateStr);
                        matchesDate = txDate.year == _selectedFilterDate!.year &&
                            txDate.month == _selectedFilterDate!.month &&
                            txDate.day == _selectedFilterDate!.day;
                      } catch (_) {
                        matchesDate = false;
                      }
                    }

                    return matchesSearch && matchesCategory && matchesDate;
                  }).toList();

                  if (keys.isEmpty) {
                    return const Center(
                      child: Padding(
                        padding: EdgeInsets.all(30.0),
                        child: Text("No matching transactions found.", textAlign: TextAlign.center, style: TextStyle(color: Colors.grey, fontSize: 15)),
                      ),
                    );
                  }

                  return ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: keys.length,
                    itemBuilder: (context, index) {
                      final doc = keys[index];
                      final tx = doc.data();

                      String title = (tx['title'] ?? '').toString();
                      String category = (tx['category'] ?? 'Other').toString();
                      double amount = (tx['amount'] as num? ?? 0).toDouble();
                      String type = (tx['type'] ?? 'Expense').toString();
                      bool isExpense = type == 'Expense';

                      String dateStr = tx['date'] ?? '';
                      String formattedDate = '';
                      if (dateStr.isNotEmpty) {
                        try {
                          DateTime parsedDate = DateTime.parse(dateStr);
                          formattedDate = "${parsedDate.day}/${parsedDate.month}/${parsedDate.year}";
                        } catch (e) {
                          formattedDate = '';
                        }
                      }

                      return Dismissible(
                        key: Key(doc.id),
                        direction: DismissDirection.endToStart,
                        confirmDismiss: (direction) async {
                          _confirmAndDelete(context, doc.id);
                          return false;
                        },
                        background: Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          alignment: Alignment.centerRight,
                          padding: const EdgeInsets.symmetric(horizontal: 20),
                          decoration: BoxDecoration(color: Colors.redAccent, borderRadius: BorderRadius.circular(16)),
                          child: const Icon(Icons.delete_rounded, color: Colors.white, size: 24),
                        ),
                        child: GestureDetector(
                          onTap: () => _showAddTransactionSheet(context, transactionKey: doc.id, existingData: Map<String, dynamic>.from(tx)),
                          child: Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Theme.of(context).cardColor,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))],
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(color: const Color(0xff718F2F).withOpacity(0.1), borderRadius: BorderRadius.circular(12)),
                                  child: Icon(_getCategoryIcon(category), color: const Color(0xff718F2F), size: 24),
                                ),
                                const SizedBox(width: 15),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                                      const SizedBox(height: 3),
                                      Row(
                                        children: [
                                          Text(category, style: TextStyle(fontSize: 13, color: Colors.grey.shade500)),
                                          if (formattedDate.isNotEmpty) ...[
                                            const Text(" • ", style: TextStyle(color: Colors.grey)),
                                            Text(formattedDate, style: TextStyle(fontSize: 12, color: Colors.grey.shade400)),
                                          ],
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                Text(
                                  "${isExpense ? '-' : '+'} ${_formatINRAmount(amount)}",
                                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: isExpense ? Colors.redAccent : const Color(0xff718F2F)),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAnalyticsScreen(BuildContext context) {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _firestoreService.watchTransactions(),
      builder: (context, snapshot) {
        if (snapshot.hasError) return const Center(child: Text('Could not load analytics. Please try again.'));
        if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator(color: Color(0xff718F2F)));
        final docs = snapshot.data?.docs ?? [];
        final settingsBox = Hive.box('settingsBox');
        final String currency = settingsBox.get('currencySymbol', defaultValue: '₹');
        final Map<String, double> categoryExpenses = {};
        double totalExpense = 0;
        for (final doc in docs) {
          final tx = doc.data();
          if (tx['type'] == 'Expense') {
            final category = (tx['category'] ?? 'Other').toString();
            final amount = (tx['amount'] as num? ?? 0).toDouble();
            totalExpense += amount;
            categoryExpenses[category] = (categoryExpenses[category] ?? 0) + amount;
          }
        }
        if (categoryExpenses.isEmpty) return const Center(child: Text("No expense data available for analytics.", style: TextStyle(color: Colors.grey, fontSize: 16)));
        final pieSections = categoryExpenses.entries.map((entry) {
          final percentage = totalExpense > 0 ? (entry.value / totalExpense) * 100 : 0.0;
          return PieChartSectionData(color: _getCategoryColor(entry.key), value: entry.value, title: '${percentage.toStringAsFixed(1)}%', radius: 50, titleStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.white));
        }).toList();
        return SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text("Expense Analytics", style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold, color: Color(0xff4F6525))),
            const SizedBox(height: 20),
            Container(height: 220, padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(20), boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, 4))]), child: PieChart(PieChartData(sections: pieSections, centerSpaceRadius: 40, sectionsSpace: 2))),
            const SizedBox(height: 24),
            const Text("Category Breakdown", style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            ListView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: categoryExpenses.length, itemBuilder: (context, index) {
              final category = categoryExpenses.keys.elementAt(index);
              final amount = categoryExpenses[category]!;
              final percentage = totalExpense > 0 ? (amount / totalExpense) * 100 : 0.0;
              return Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: Theme.of(context).cardColor, borderRadius: BorderRadius.circular(14), boxShadow: [BoxShadow(color: Colors.grey.withOpacity(0.03), blurRadius: 6, offset: const Offset(0, 2))]), child: Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                Row(children: [Container(width: 14, height: 14, decoration: BoxDecoration(color: _getCategoryColor(category), shape: BoxShape.circle)), const SizedBox(width: 12), Text(category, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600))]),
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [Text(_formatINRAmount(amount), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.bold, color: Colors.redAccent)), Text('${percentage.toStringAsFixed(1)}% of total', style: TextStyle(fontSize: 12, color: Colors.grey.shade500))]),
              ]));
            }),
          ]),
        );
      },
    );
  }

  // ---------------------------------------------------------------------------
  // Profile Settings helpers (Firebase Auth account management)
  // ---------------------------------------------------------------------------

  String _authErrorMessage(FirebaseAuthException e) {
    switch (e.code) {
      case 'wrong-password':
      case 'invalid-credential':
        return 'The current password is incorrect.';
      case 'weak-password':
        return 'The new password is too weak.';
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'requires-recent-login':
        return 'Please log out and log in again, then retry.';
      case 'too-many-requests':
        return 'Too many attempts. Please try again later.';
      case 'network-request-failed':
        return 'Network error. Please check your connection.';
      case 'user-not-found':
        return 'No account found for this user.';
      default:
        return e.message ?? 'Something went wrong. Please try again.';
    }
  }

  Future<void> _reauthenticate(User user, String currentPassword) async {
    final email = user.email;
    if (email == null || email.isEmpty) {
      throw FirebaseAuthException(
        code: 'invalid-email',
        message: 'No email is linked to this account.',
      );
    }
    final credential = EmailAuthProvider.credential(
      email: email,
      password: currentPassword,
    );
    await user.reauthenticateWithCredential(credential);
  }

  String _profilePhotoKey() {
    final uid = FirebaseAuth.instance.currentUser?.uid ?? 'guest';
    return 'profilePhoto_$uid';
  }

  void _loadProfilePhoto() {
    try {
      final saved = Hive.box('settingsBox').get(_profilePhotoKey());
      if (saved is Uint8List && saved.isNotEmpty) {
        _profilePhotoBytes = saved;
      } else if (saved is List<int> && saved.isNotEmpty) {
        _profilePhotoBytes = Uint8List.fromList(saved);
      }
    } catch (_) {
      // Photo is optional, so the profile still works without it.
    }
  }

  Future<void> _pickAndUploadProfilePhoto() async {
    if (FirebaseAuth.instance.currentUser == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('No user is logged in.')));
      return;
    }
    try {
      final picked = await ImagePicker().pickImage(
        source: ImageSource.gallery,
        maxWidth: 400,
        maxHeight: 400,
        imageQuality: 70,
      );
      if (picked == null) return;
      setState(() => _photoUploading = true);

      final bytes = await picked.readAsBytes();
      await Hive.box('settingsBox').put(_profilePhotoKey(), bytes);

      if (!mounted) return;
      setState(() {
        _profilePhotoBytes = bytes;
        _photoUploading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Profile picture updated successfully")));
    } on PlatformException catch (e) {
      if (!mounted) return;
      setState(() => _photoUploading = false);
      final denied = e.code == 'photo_access_denied' || e.code == 'camera_access_denied';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(denied
            ? 'Gallery permission denied. Please allow photo access in your device settings.'
            : 'Could not open gallery: ${e.message ?? e.code}'),
      ));
    } catch (e) {
      if (!mounted) return;
      setState(() => _photoUploading = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not update picture: $e')));
    }
  }

  void _showEditNameDialog() {
    final user = FirebaseAuth.instance.currentUser;
    final TextEditingController nameController =
    TextEditingController(text: user?.displayName ?? '');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Edit Name", style: TextStyle(color: Color(0xff4F6525), fontWeight: FontWeight.bold)),
        content: TextField(
          controller: nameController,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: "Display Name",
            prefixIcon: Icon(Icons.person_outline, color: Color(0xff718F2F)),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () async {
              final newName = nameController.text.trim();
              if (newName.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Please enter a valid name')));
                return;
              }
              if (user == null) {
                ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('No user is logged in.')));
                return;
              }
              try {
                await user.updateDisplayName(newName);
                await user.reload();
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (!mounted) return;
                setState(() {});
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Name updated successfully")));
              } on FirebaseAuthException catch (e) {
                if (!ctx.mounted) return;
                ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(_authErrorMessage(e))));
              } catch (e) {
                if (!ctx.mounted) return;
                ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Could not update name: $e')));
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff718F2F),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  void _showChangePasswordDialog() {
    final user = FirebaseAuth.instance.currentUser;
    final TextEditingController currentPasswordController = TextEditingController();
    final TextEditingController newPasswordController = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text("Change Password", style: TextStyle(color: Color(0xff4F6525), fontWeight: FontWeight.bold)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: currentPasswordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: "Current Password",
                  prefixIcon: Icon(Icons.lock_outline, color: Color(0xff718F2F)),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newPasswordController,
                obscureText: true,
                decoration: const InputDecoration(
                  labelText: "New Password (min 6 characters)",
                  prefixIcon: Icon(Icons.lock_reset_rounded, color: Color(0xff718F2F)),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () async {
              final currentPassword = currentPasswordController.text;
              final newPassword = newPasswordController.text;
              if (currentPassword.isEmpty) {
                ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('Please enter your current password')));
                return;
              }
              if (newPassword.length < 6) {
                ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('New password must be at least 6 characters')));
                return;
              }
              if (user == null) {
                ScaffoldMessenger.of(ctx).showSnackBar(const SnackBar(content: Text('No user is logged in.')));
                return;
              }
              try {
                await _reauthenticate(user, currentPassword);
                await user.updatePassword(newPassword);
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text("Password changed successfully")));
              } on FirebaseAuthException catch (e) {
                if (!ctx.mounted) return;
                ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(_authErrorMessage(e))));
              } catch (e) {
                if (!ctx.mounted) return;
                ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Could not change password: $e')));
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xff718F2F),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text("Update"),
          ),
        ],
      ),
    );
  }

  Future<void> _sendPasswordResetEmail() async {
    final email = FirebaseAuth.instance.currentUser?.email;
    if (email == null || email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No registered email found for this account.')),
      );
      return;
    }
    try {
      await FirebaseAuth.instance.sendPasswordResetEmail(email: email);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text("Password reset email requested for $email. Please check your inbox.")),
      );
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(_authErrorMessage(e))));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not send reset email: $e')));
    }
  }

  void _confirmAndLogout() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text("Logout", style: TextStyle(fontWeight: FontWeight.bold, color: Colors.redAccent)),
        content: const Text("Are you sure you want to log out?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text("Cancel", style: TextStyle(color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () async {
              try {
                await FirebaseAuth.instance.signOut();
                if (!ctx.mounted) return;
                Navigator.pop(ctx);
                if (!mounted) return;
                Navigator.pushAndRemoveUntil(
                  context,
                  MaterialPageRoute(builder: (context) => const LoginScreen()),
                      (route) => false,
                );
              } catch (e) {
                if (!ctx.mounted) return;
                ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text('Logout failed: $e')));
              }
            },
            style: ElevatedButton.styleFrom(backgroundColor: Colors.redAccent, foregroundColor: Colors.white),
            child: const Text("Logout"),
          ),
        ],
      ),
    );
  }

  Widget _buildProfileScreen(BuildContext context) {
    var settingsBox = Hive.box('settingsBox');
    bool isDarkMode = settingsBox.get('isDarkMode', defaultValue: false);
    String currentCurrency = settingsBox.get('currencySymbol', defaultValue: '₹');
    bool notificationsEnabled = settingsBox.get('notificationsEnabled', defaultValue: true) as bool;

    final user = FirebaseAuth.instance.currentUser;
    final userName = user?.displayName;
    final userEmail = user?.email;

    return SingleChildScrollView(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Profile & Settings",
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Color(0xff4F6525),
            ),
          ),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                GestureDetector(
                  onTap: _photoUploading ? null : _pickAndUploadProfilePhoto,
                  child: Stack(
                    children: [
                      CircleAvatar(
                        radius: 36,
                        backgroundColor: const Color(0xff718F2F).withOpacity(0.1),
                        backgroundImage: _profilePhotoBytes != null ? MemoryImage(_profilePhotoBytes!) : null,
                        child: _photoUploading
                            ? const CircularProgressIndicator(color: Color(0xff718F2F), strokeWidth: 3)
                            : (_profilePhotoBytes == null
                            ? const Icon(Icons.person_rounded, color: Color(0xff718F2F), size: 36)
                            : null),
                      ),
                      Positioned(
                        right: 0,
                        bottom: 0,
                        child: Container(
                          padding: const EdgeInsets.all(5),
                          decoration: BoxDecoration(
                            color: const Color(0xff718F2F),
                            shape: BoxShape.circle,
                            border: Border.all(color: Theme.of(context).cardColor, width: 2),
                          ),
                          child: const Icon(Icons.camera_alt_rounded, color: Colors.white, size: 14),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        (userName != null && userName.trim().isNotEmpty)
                            ? userName
                            : (userEmail != null && userEmail.contains('@')
                            ? userEmail.split('@').first
                            : 'User'),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        userEmail ?? 'No email available',
                        style: TextStyle(
                          fontSize: 14,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            "Account",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(
                    Icons.person_outline_rounded,
                    color: Color(0xff718F2F),
                  ),
                  title: const Text("Edit Name"),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                  onTap: _showEditNameDialog,
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(
                    Icons.lock_outline_rounded,
                    color: Color(0xff718F2F),
                  ),
                  title: const Text("Change Password"),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                  onTap: _showChangePasswordDialog,
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(
                    Icons.mark_email_read_outlined,
                    color: Color(0xff718F2F),
                  ),
                  title: const Text("Forgot Password"),
                  subtitle: const Text("Send a reset link to your registered email"),
                  trailing: const Icon(Icons.chevron_right_rounded, color: Colors.grey),
                  onTap: _sendPasswordResetEmail,
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            "Preferences",
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              color: Theme.of(context).cardColor,
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.grey.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(
                    Icons.dark_mode_rounded,
                    color: Color(0xff718F2F),
                  ),
                  title: const Text("Dark Theme"),
                  value: isDarkMode,
                  activeColor: const Color(0xff718F2F),
                  onChanged: (bool value) {
                    settingsBox.put('isDarkMode', value);
                    themeNotifier.value =
                    value ? ThemeMode.dark : ThemeMode.light;
                    setState(() {});
                  },
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                SwitchListTile(
                  secondary: const Icon(
                    Icons.notifications_active_outlined,
                    color: Color(0xff718F2F),
                  ),
                  title: const Text("Notifications"),
                  subtitle: const Text("Saves your preference only"),
                  value: notificationsEnabled,
                  activeColor: const Color(0xff718F2F),
                  onChanged: (bool value) {
                    settingsBox.put('notificationsEnabled', value);
                    setState(() {});
                  },
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(
                    Icons.currency_exchange,
                    color: Color(0xff718F2F),
                  ),
                  title: const Text("Currency"),
                  trailing: DropdownButton<String>(
                    value: currentCurrency,
                    underline: const SizedBox(),
                    items: ['₹', '\$', '€', '£']
                        .map(
                          (cur) => DropdownMenuItem(
                        value: cur,
                        child: Text(
                          cur,
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xff718F2F),
                          ),
                        ),
                      ),
                    )
                        .toList(),
                    onChanged: _ratesLoading ? null : _changeCurrency,
                  ),
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(
                    Icons.delete_forever_rounded,
                    color: Colors.redAccent,
                  ),
                  title: const Text(
                    "Reset All Data",
                    style: TextStyle(color: Colors.redAccent),
                  ),
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text("Reset Data"),
                        content: const Text(
                          "Are you sure you want to delete all transactions?",
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text("Cancel"),
                          ),
                          TextButton(
                            onPressed: () async {
                              try {
                                final snapshot =
                                await _firestoreService.watchTransactions().first;

                                for (final doc in snapshot.docs) {
                                  await _firestoreService.deleteTransaction(doc.id);
                                }

                                if (!ctx.mounted) return;

                                Navigator.pop(ctx);

                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text("All data has been cleared"),
                                  ),
                                );
                              } catch (e) {
                                if (!ctx.mounted) return;

                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('Could not clear data: $e'),
                                  ),
                                );
                              }
                            },
                            child: const Text(
                              "Delete",
                              style: TextStyle(color: Colors.red),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const Divider(height: 1, indent: 16, endIndent: 16),
                ListTile(
                  leading: const Icon(
                    Icons.logout_rounded,
                    color: Colors.redAccent,
                  ),
                  title: const Text(
                    "Logout",
                    style: TextStyle(color: Colors.redAccent),
                  ),
                  onTap: _confirmAndLogout,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
  Widget _buildBottomNavItem({
    required IconData icon,
    required String label,
    required int index,
  }) {
    final bool isSelected = _currentIndex == index;
    const Color accentColor = Color(0xff718F2F);

    return Center(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => setState(() => _currentIndex = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
          decoration: BoxDecoration(
            color: isSelected ? accentColor.withValues(alpha: 0.12) : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 23,
                color: isSelected ? accentColor : Colors.grey.shade500,
              ),
              const SizedBox(height: 3),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  height: 1.1,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected ? accentColor : Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_ratesLoading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: Color(0xff718F2F))),
      );
    }
    if (_ratesError != null) {
      return Scaffold(
        body: Center(
          child: Padding(
            padding: const  EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_ratesError!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                ElevatedButton(onPressed: () { setState(() { _ratesLoading = true; _ratesError = null; }); _loadRates(); }, child: const Text('Retry')),
                TextButton(onPressed: () => _changeCurrency('₹'), child: const Text('Switch to INR')),
              ],
            ),
          ),
        ),
      );
    }
    return Scaffold(
      body: SafeArea(
        child: _currentIndex == 0
            ? _buildHomeDashboard(context)
            : _currentIndex == 1
            ? _buildAnalyticsScreen(context)
            : _buildProfileScreen(context),
      ),
      floatingActionButton: _currentIndex == 0
          ? FloatingActionButton(
        onPressed: () => _showAddTransactionSheet(context),
        backgroundColor: const Color(0xff718F2F),
        foregroundColor: Colors.white,
        elevation: 5,
        shape: const CircleBorder(),
        child: const Icon(Icons.add_rounded, size: 30),
      )
          : null,
      floatingActionButtonLocation: FloatingActionButtonLocation.endFloat,
      bottomNavigationBar: BottomAppBar(
        elevation: 8,
        color: Theme.of(context).cardColor,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        child: SizedBox(
          height: 64,
          child: Row(
            children: [
              Expanded(
                child: _buildBottomNavItem(
                  icon: Icons.home_rounded,
                  label: 'Home',
                  index: 0,
                ),
              ),
              Expanded(
                child: _buildBottomNavItem(
                  icon: Icons.pie_chart_rounded,
                  label: 'Analytics',
                  index: 1,
                ),
              ),
              Expanded(
                child: _buildBottomNavItem(
                  icon: Icons.person_rounded,
                  label: 'Profile',
                  index: 2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}