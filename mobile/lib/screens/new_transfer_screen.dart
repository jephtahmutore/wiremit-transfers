import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';

/// Send money: choose one of the customer's saved recipients, type an amount,
/// see the fee and total from the server, then send.
class NewTransferScreen extends StatefulWidget {
  const NewTransferScreen({super.key, required this.api, required this.customer});

  final WiremitApi api;
  final Customer customer;

  @override
  State<NewTransferScreen> createState() => _NewTransferScreenState();
}

class _NewTransferScreenState extends State<NewTransferScreen> {
  final _amount = TextEditingController();
  List<Recipient> _recipients = [];
  Recipient? _recipient;
  FeeQuote? _quote;
  String? _amountError;
  String? _error;
  bool _loadingRecipients = true;
  bool _sending = false;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _loadRecipients();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _amount.dispose();
    super.dispose();
  }

  Future<void> _loadRecipients() async {
    try {
      final recipients = await widget.api.recipients(widget.customer.id);
      if (!mounted) return;
      setState(() {
        _recipients = recipients;
        _recipient = recipients.isEmpty ? null : recipients.first;
        _loadingRecipients = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loadingRecipients = false;
      });
    }
  }

  /// Asks the server for the fee 400 ms after the user stops typing, so the
  /// app never has its own copy of the fee rule that could drift.
  void _onAmountChanged(String value) {
    _debounce?.cancel();
    setState(() {
      _quote = null;
      _amountError = null;
    });
    final amount = value.trim();
    if (amount.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 400), () => _fetchQuote(amount));
  }

  Future<void> _fetchQuote(String amount) async {
    try {
      final quote = await widget.api.quote(amount);
      // Ignore the answer if the user has typed something else since.
      if (!mounted || _amount.text.trim() != amount) return;
      setState(() => _quote = quote);
    } on ApiException catch (e) {
      if (!mounted || _amount.text.trim() != amount) return;
      setState(() => _amountError = e.message);
    }
  }

  Future<void> _send() async {
    final recipient = _recipient;
    if (recipient == null) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final transfer = await widget.api.createTransfer(
        customerId: widget.customer.id,
        recipientId: recipient.id,
        amount: _amount.text.trim(),
      );
      if (!mounted) return;
      Navigator.of(context).pop(transfer);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _sending = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final canSend = _recipient != null && _quote != null && !_sending;
    final quote = _quote;

    return Scaffold(
      appBar: wiremitAppBar('Send money'),
      body: _loadingRecipients
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text('From ${widget.customer.fullName}', style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 16),
                const Text('Recipient'),
                DropdownButton<Recipient>(
                  isExpanded: true,
                  value: _recipient,
                  hint: const Text('No saved recipients'),
                  items: [
                    for (final recipient in _recipients)
                      DropdownMenuItem(
                        value: recipient,
                        child: Text('${recipient.fullName}  (${recipient.phone})'),
                      ),
                  ],
                  onChanged: (recipient) => setState(() => _recipient = recipient),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: _amount,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: InputDecoration(
                    labelText: 'Amount',
                    prefixText: 'USD ',
                    helperText: 'Between 10.00 and 1,000.00',
                    errorText: _amountError,
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(color: WiremitColors.line),
                    ),
                  ),
                  onChanged: _onAmountChanged,
                ),
                const SizedBox(height: 16),
                if (quote != null) FeeSummary(quote: quote),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                  ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  style: wiremitButton,
                  onPressed: canSend ? _send : null,
                  icon: const Icon(Icons.send),
                  label: Text(_sending ? 'Sending...' : 'Send'),
                ),
              ],
            ),
    );
  }
}

class FeeSummary extends StatelessWidget {
  const FeeSummary({super.key, required this.quote});

  final FeeQuote quote;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: Colors.white,
      elevation: 0,
      shape: wiremitCardShape,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            _row('Fee (3%, minimum USD 2.00)', 'USD ${quote.fee}'),
            const SizedBox(height: 8),
            _row('You pay', 'USD ${quote.total}', bold: true),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value, {bool bold = false}) {
    final style = TextStyle(color: WiremitColors.ink, fontWeight: bold ? FontWeight.bold : FontWeight.normal);
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [Text(label, style: style), Text(value, style: style)],
    );
  }
}
