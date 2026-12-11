import 'dart:async';

import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';

/// Send money: pick a saved recipient, type or tap an amount, see the fee
/// and total from the server, send, and get a confirmation.
class NewTransferScreen extends StatefulWidget {
  const NewTransferScreen({super.key, required this.api, required this.customer});

  final WiremitApi api;
  final Customer customer;

  @override
  State<NewTransferScreen> createState() => _NewTransferScreenState();
}

class _NewTransferScreenState extends State<NewTransferScreen> {
  static const quickAmounts = ['50', '100', '250', '500'];

  final _amount = TextEditingController();
  List<Recipient> _recipients = [];
  Recipient? _recipient;
  FeeQuote? _quote;
  String? _amountError;
  String? _error;
  bool _loadingRecipients = true;
  bool _sending = false;
  Transfer? _created;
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
      _error = null;
    });
    final amount = value.trim();
    if (amount.isEmpty) return;
    _debounce = Timer(const Duration(milliseconds: 400), () => _fetchQuote(amount));
  }

  void _pickAmount(String amount) {
    _amount.text = amount;
    _amount.selection = TextSelection.collapsed(offset: amount.length);
    _onAmountChanged(amount);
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
      setState(() {
        _created = transfer;
        _sending = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _sending = false;
      });
    }
  }

  void _close() => Navigator.of(context).pop(_created);

  @override
  Widget build(BuildContext context) {
    final created = _created;
    return Scaffold(
      body: SafeArea(
        top: created != null,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 350),
          child: created != null
              ? _Success(key: const ValueKey('done'), transfer: created, onDone: _close)
              : _form(),
        ),
      ),
    );
  }

  Widget _form() {
    final quote = _quote;
    final side = sidePadding(MediaQuery.sizeOf(context).width);
    return Column(
      key: const ValueKey('form'),
      children: [
        _topBar(side),
        Expanded(
          child: ListView(
            padding: EdgeInsets.fromLTRB(side, 16, side, 24),
            children: _formFields(quote),
          ),
        ),
        _sendBar(quote, side),
      ],
    );
  }

  /// A light bar across the top with a dark Back button, so the way back
  /// stands out clearly against the dark page.
  Widget _topBar(double side) {
    return Container(
      key: const ValueKey('top-bar'),
      color: WiremitColors.cream,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(side, 10, side, 10),
          child: Row(
            children: [
              Pressable(
                child: Tooltip(
                  message: 'Back',
                  child: Material(
                    color: WiremitColors.ink,
                    shape: const StadiumBorder(),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: _close,
                      child: const Padding(
                        padding: EdgeInsets.fromLTRB(12, 10, 18, 10),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.arrow_back_rounded, color: Colors.white, size: 20),
                            SizedBox(width: 6),
                            Text('Back', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 14),
              const Flexible(
                child: Text(
                  'New transfer',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: WiremitColors.ink, fontWeight: FontWeight.w800, fontSize: 16),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The Send button, pinned to the bottom of the screen so it is always in
  /// view, whatever the screen size and however far the form is scrolled.
  Widget _sendBar(FeeQuote? quote, double side) {
    return Container(
      padding: EdgeInsets.fromLTRB(side, 12, side, 16),
      decoration: const BoxDecoration(
        color: WiremitColors.bg,
        border: Border(top: BorderSide(color: WiremitColors.line)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            // The total beside the button, when there is room for both.
            if (quote != null && MediaQuery.sizeOf(context).width >= 400) ...[
              Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('YOU PAY', style: eyebrowStyle),
                  MoneyText(quote.total, size: 20, color: WiremitColors.mint),
                ],
              ),
              const SizedBox(width: 16),
            ],
            Expanded(
              child: PillButton(
                label: quote == null ? 'Send' : 'Send USD ${money(quote.total)}',
                busy: _sending,
                onPressed: _recipient != null && quote != null ? _send : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<Widget> _formFields(FeeQuote? quote) {
    return [
        const Text(
          'Send money',
          style: TextStyle(color: WiremitColors.text, fontSize: 26, fontWeight: FontWeight.w700, height: 1.15),
        ),
        const SizedBox(height: 6),
        Text('From ${widget.customer.fullName}', style: const TextStyle(color: WiremitColors.muted)),
        const SizedBox(height: 14),
        FadeSlideIn(child: WalletCard(customer: widget.customer)),
        const SizedBox(height: 20),
        const Text('RECIPIENT', style: eyebrowStyle),
        const SizedBox(height: 10),
        if (_loadingRecipients)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator(color: WiremitColors.green)),
          )
        else
          _recipientPicker(),
        const SizedBox(height: 18),
        FadeSlideIn(index: 1, child: _amountCard()),
        const SizedBox(height: 12),
        // Quick amounts: four equal pills in one row.
        Row(
          children: [
            for (var i = 0; i < quickAmounts.length; i++) ...[
              if (i > 0) const SizedBox(width: 8),
              Expanded(
                child: Pressable(
                  child: Material(
                    color: WiremitColors.button,
                    shape: const StadiumBorder(),
                    child: InkWell(
                      customBorder: const StadiumBorder(),
                      onTap: () => _pickAmount(quickAmounts[i]),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Center(
                          child: Text(
                            'USD ${quickAmounts[i]}',
                            maxLines: 1,
                            style: const TextStyle(color: WiremitColors.ink, fontWeight: FontWeight.w700, fontSize: 12),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 16),
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOut,
          child: quote == null ? const SizedBox(width: double.infinity) : FeeBreakdown(quote: quote),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Text(_error!, style: const TextStyle(color: WiremitColors.failed)),
          ),
    ];
  }

  Widget _recipientPicker() {
    if (_recipients.isEmpty) {
      return const Text('No saved recipients', style: TextStyle(color: WiremitColors.muted));
    }
    return SizedBox(
      height: 120,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _recipients.length,
        separatorBuilder: (context, index) => const SizedBox(width: 14),
        itemBuilder: (context, index) {
          final recipient = _recipients[index];
          final selected = recipient.id == _recipient?.id;
          return FadeSlideIn(
            index: index,
            child: Pressable(
              child: GestureDetector(
                onTap: () => setState(() => _recipient = recipient),
                child: SizedBox(
                  width: 80,
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 220),
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: selected ? WiremitColors.green : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: Initials(name: recipient.fullName, size: 56, selected: selected),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        recipient.fullName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          color: WiremitColors.text,
                          fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _amountCard() {
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 10),
      decoration: BoxDecoration(
        color: WiremitColors.surface,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _amountError == null ? WiremitColors.line : WiremitColors.failed),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('AMOUNT', style: eyebrowStyle),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(color: WiremitColors.text, fontSize: 40, fontWeight: FontWeight.w800, fontFeatures: tabular),
            cursorColor: WiremitColors.green,
            decoration: InputDecoration(
              border: InputBorder.none,
              focusedBorder: InputBorder.none,
              enabledBorder: InputBorder.none,
              errorBorder: InputBorder.none,
              focusedErrorBorder: InputBorder.none,
              prefixText: 'USD ',
              prefixStyle: const TextStyle(color: WiremitColors.muted, fontSize: 22, fontWeight: FontWeight.w600),
              hintText: '0.00',
              hintStyle: const TextStyle(color: Color(0x33FFFFFF)),
              helperText: 'Between 10.00 and 1,000.00',
              helperStyle: const TextStyle(color: WiremitColors.muted),
              errorText: _amountError,
              errorStyle: const TextStyle(color: WiremitColors.failed),
            ),
            onChanged: _onAmountChanged,
          ),
        ],
      ),
    );
  }
}

/// The dark breakdown card: amount, fee and what the customer pays.
class FeeBreakdown extends StatelessWidget {
  const FeeBreakdown({super.key, required this.quote});

  final FeeQuote quote;

  @override
  Widget build(BuildContext context) {
    return FadeSlideIn(
      key: ValueKey(quote.total),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: WiremitColors.surfaceHigh,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: const Color(0x4D17CF17)),
          boxShadow: greenGlow,
        ),
        child: Column(
          children: [
            _row('Amount', quote.amount),
            const SizedBox(height: 10),
            _row('Fee (3%, minimum USD 2.00)', quote.fee),
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Divider(height: 1, color: Color(0x26FFFFFF)),
            ),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Expanded(
                  child: Text('You pay', style: TextStyle(color: WiremitColors.text, fontWeight: FontWeight.w600, fontSize: 15)),
                ),
                MoneyText(quote.total, size: 28, color: WiremitColors.mint),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _row(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Flexible(child: Text(label, style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 13))),
        MoneyText(value, size: 16),
      ],
    );
  }
}

/// Shown after a successful send: a green tick that pops in, and the details.
class _Success extends StatelessWidget {
  const _Success({super.key, required this.transfer, required this.onDone});

  final Transfer transfer;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: maxContentWidth),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 650),
                curve: Curves.elasticOut,
                builder: (context, t, child) => Transform.scale(scale: t, child: child),
                child: Container(
                  width: 96,
                  height: 96,
                  decoration: const BoxDecoration(
                    color: WiremitColors.green,
                    shape: BoxShape.circle,
                    boxShadow: greenGlow,
                  ),
                  child: const Icon(Icons.check_rounded, color: WiremitColors.ink, size: 56),
                ),
              ),
              const SizedBox(height: 24),
              const Text('TRANSFER CREATED', style: eyebrowStyle),
              const SizedBox(height: 8),
              const Text(
                'Money on its way',
                style: TextStyle(color: WiremitColors.text, fontSize: 26, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 8),
              Text(
                'Transfer #${transfer.id.toString().padLeft(4, '0')}: '
                'USD ${money(transfer.total)} to ${transfer.recipientName}',
                textAlign: TextAlign.center,
                style: const TextStyle(color: WiremitColors.muted, fontFeatures: tabular),
              ),
              const SizedBox(height: 12),
              StatusPill(status: transfer.status),
              const SizedBox(height: 28),
              SizedBox(
                width: double.infinity,
                child: PillButton(label: 'Back to transfers', onPressed: onDone),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
