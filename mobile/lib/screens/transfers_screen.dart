import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'new_transfer_screen.dart';

/// null means "All".
const statusFilters = <String?>[null, 'PENDING', 'PAID', 'FAILED', 'CANCELLED'];

/// Home screen: a dark summary panel, the customer switcher, status filters
/// and the customer's transfers, newest first. Tap a PENDING one to cancel it.
class TransfersScreen extends StatefulWidget {
  const TransfersScreen({super.key, required this.api});

  final WiremitApi api;

  @override
  State<TransfersScreen> createState() => _TransfersScreenState();
}

class _TransfersScreenState extends State<TransfersScreen> {
  List<Customer> _customers = [];
  Customer? _customer;
  String? _status;
  List<Transfer> _all = []; // every transfer of the customer, for the summary
  List<Transfer> _transfers = []; // what the list shows (after the filter)
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadCustomers();
  }

  Future<void> _loadCustomers() async {
    try {
      final customers = await widget.api.customers();
      if (!mounted) return;
      setState(() {
        _customers = customers;
        _customer = customers.isEmpty ? null : customers.first;
      });
      await _loadTransfers();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _loadTransfers({bool showSpinner = true}) async {
    final customer = _customer;
    if (!mounted) return;
    if (customer == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = showSpinner;
      _error = null;
    });
    try {
      final all = await widget.api.transfers(customer.id);
      final shown = _status == null ? all : await widget.api.transfers(customer.id, status: _status);
      if (!mounted) return;
      setState(() {
        _all = all;
        _transfers = shown;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  Future<void> _cancel(Transfer transfer) async {
    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: WiremitColors.cream,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (sheetContext) => _CancelSheet(transfer: transfer),
    );
    if (confirmed != true) return;

    try {
      await widget.api.cancelTransfer(transfer.id);
      _showMessage('Transfer ${transfer.id} cancelled');
    } on ApiException catch (e) {
      // For example 409, if it was paid while the screen was open.
      _showMessage(e.message);
    }
    await _loadTransfers(showSpinner: false);
  }

  Future<void> _openNewTransfer() async {
    final customer = _customer;
    if (customer == null) return;
    final created = await Navigator.of(context).push<Transfer>(
      MaterialPageRoute(builder: (_) => NewTransferScreen(api: widget.api, customer: customer)),
    );
    if (created == null) return;
    await _loadTransfers(showSpinner: false);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: WiremitColors.ink,
        behavior: SnackBarBehavior.floating,
        shape: const StadiumBorder(),
      ),
    );
  }

  void _selectStatus(String? status) {
    setState(() => _status = status);
    _loadTransfers();
  }

  void _selectCustomer(Customer customer) {
    setState(() {
      _customer = customer;
      _status = null;
    });
    _loadTransfers();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      floatingActionButton: _customer == null
          ? null
          : PillButton(label: 'Send money', icon: Icons.arrow_forward, onPressed: _openNewTransfer),
      body: SafeArea(
        child: RefreshIndicator(
          color: WiremitColors.ink,
          onRefresh: () => _loadTransfers(showSpinner: false),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 110),
            children: [
              _brandRow(),
              const SizedBox(height: 18),
              FadeSlideIn(child: _SummaryPanel(customer: _customer, transfers: _all)),
              const SizedBox(height: 22),
              const Text('CUSTOMER', style: eyebrowStyle),
              const SizedBox(height: 10),
              _customerSwitcher(),
              const SizedBox(height: 22),
              const Text('TRANSFERS', style: eyebrowStyle),
              const SizedBox(height: 10),
              _filters(),
              const SizedBox(height: 14),
              ..._listBody(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _brandRow() {
    return Row(
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: const BoxDecoration(color: WiremitColors.green, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        const Text(
          'Wiremit Transfers',
          style: TextStyle(color: WiremitColors.ink, fontSize: 20, fontWeight: FontWeight.w700),
        ),
      ],
    );
  }

  Widget _customerSwitcher() {
    if (_customers.isEmpty) {
      return const Text('Loading customers...', style: TextStyle(color: WiremitColors.muted));
    }
    return SizedBox(
      height: 48,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: _customers.length,
        separatorBuilder: (context, index) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final customer = _customers[index];
          final selected = customer.id == _customer?.id;
          return Pressable(
            child: GestureDetector(
              onTap: () => _selectCustomer(customer),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 220),
                curve: Curves.easeOut,
                padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
                decoration: BoxDecoration(
                  color: selected ? WiremitColors.ink : Colors.white,
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(color: selected ? WiremitColors.ink : WiremitColors.line),
                ),
                child: Row(
                  children: [
                    Initials(name: customer.fullName, size: 34, selected: selected),
                    const SizedBox(width: 8),
                    Text(
                      customer.fullName,
                      style: TextStyle(
                        color: selected ? Colors.white : WiremitColors.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _filters() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final status in statusFilters)
          ChoiceChip(
            label: Text(status ?? 'All'),
            selected: _status == status,
            onSelected: (_) => _selectStatus(status),
            showCheckmark: false,
            selectedColor: WiremitColors.green,
            backgroundColor: Colors.white,
            shape: const StadiumBorder(),
            side: BorderSide(color: _status == status ? WiremitColors.green : WiremitColors.line),
            labelStyle: const TextStyle(color: WiremitColors.ink, fontWeight: FontWeight.w600),
          ),
      ],
    );
  }

  List<Widget> _listBody() {
    if (_loading) {
      return const [
        Padding(
          padding: EdgeInsets.all(40),
          child: Center(child: CircularProgressIndicator(color: WiremitColors.green)),
        ),
      ];
    }
    if (_error != null) {
      return [
        _Panel(
          child: Column(
            children: [
              Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: WiremitColors.ink)),
              const SizedBox(height: 14),
              PillButton(
                label: 'Try again',
                primary: false,
                icon: Icons.refresh,
                onPressed: () => _customers.isEmpty ? _loadCustomers() : _loadTransfers(),
              ),
            ],
          ),
        ),
      ];
    }
    if (_transfers.isEmpty) {
      return const [
        _Panel(
          child: Column(
            children: [
              Icon(Icons.receipt_long_outlined, color: WiremitColors.muted, size: 32),
              SizedBox(height: 8),
              Text('No transfers', style: TextStyle(color: WiremitColors.muted)),
            ],
          ),
        ),
      ];
    }
    return [
      for (var i = 0; i < _transfers.length; i++)
        FadeSlideIn(
          key: ValueKey('${_transfers[i].id}-${_transfers[i].status}'),
          index: i,
          child: Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: TransferCard(transfer: _transfers[i], onCancel: _cancel),
          ),
        ),
    ];
  }
}

/// The dark panel at the top, with a soft green glow in the corner.
class _SummaryPanel extends StatelessWidget {
  const _SummaryPanel({required this.customer, required this.transfers});

  final Customer? customer;
  final List<Transfer> transfers;

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    var sentCents = 0;
    var pending = 0;
    for (final t in transfers) {
      if (t.status == 'PENDING') pending++;
      final thisMonth = t.createdAt.year == now.year && t.createdAt.month == now.month;
      if (thisMonth && (t.status == 'PAID' || t.status == 'PENDING')) {
        sentCents += (double.parse(t.total) * 100).round();
      }
    }
    final firstName = customer?.fullName.split(' ').first ?? '';
    final sent = (sentCents / 100).toStringAsFixed(2);

    return ClipRRect(
      borderRadius: BorderRadius.circular(28),
      child: Container(
        color: WiremitColors.ink,
        child: Stack(
          children: [
            Positioned(
              right: -80,
              top: -80,
              child: Container(
                width: 240,
                height: 240,
                decoration: const BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(colors: [Color(0x5517CF17), Color(0x0017CF17)]),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    firstName.isEmpty ? 'WELCOME' : 'HI, ${firstName.toUpperCase()}',
                    style: eyebrowStyle.copyWith(color: const Color(0xB3FFFFFF)),
                  ),
                  const SizedBox(height: 10),
                  const Text('Sent this month', style: TextStyle(color: Color(0xB3FFFFFF), fontSize: 13)),
                  const SizedBox(height: 4),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: sentCents / 100),
                    duration: const Duration(milliseconds: 700),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, _) => Text(
                      'USD ${money(value.toStringAsFixed(2))}',
                      semanticsLabel: 'USD $sent',
                      style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      _Stat(label: 'Pending', value: '$pending'),
                      const SizedBox(width: 10),
                      _Stat(label: 'Transfers', value: '${transfers.length}'),
                      const SizedBox(width: 10),
                      const _Stat(label: 'Fee', value: '3%'),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0x14FFFFFF),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0x26FFFFFF)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: const TextStyle(color: WiremitColors.green, fontWeight: FontWeight.w700, fontSize: 16)),
          Text(label, style: const TextStyle(color: Color(0xB3FFFFFF), fontSize: 11)),
        ],
      ),
    );
  }
}

/// A white rounded card. Lifts slightly under the mouse on web.
class _Panel extends StatelessWidget {
  const _Panel({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: WiremitColors.line),
      ),
      child: child,
    );
  }
}

class TransferCard extends StatefulWidget {
  const TransferCard({super.key, required this.transfer, required this.onCancel});

  final Transfer transfer;
  final void Function(Transfer transfer) onCancel;

  @override
  State<TransferCard> createState() => _TransferCardState();
}

class _TransferCardState extends State<TransferCard> {
  bool _hover = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.transfer;
    return MouseRegion(
      onEnter: (_) => setState(() => _hover = true),
      onExit: (_) => setState(() => _hover = false),
      child: Pressable(
        enabled: t.isPending,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOut,
          transform: Matrix4.translationValues(0, _hover ? -2 : 0, 0),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: _hover ? const Color(0x4717CF17) : WiremitColors.line),
            boxShadow: _hover ? wiremitShadow : const [],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(22),
              onTap: t.isPending ? () => widget.onCancel(t) : null,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Initials(name: t.recipientName),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.recipientName,
                            style: const TextStyle(color: WiremitColors.ink, fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'USD ${money(t.amount)} + ${t.fee} fee',
                            style: const TextStyle(color: WiremitColors.muted, fontSize: 12),
                          ),
                          Text(
                            t.isPending ? '${formatDate(t.createdAt)}  ·  tap to cancel' : formatDate(t.createdAt),
                            style: const TextStyle(color: WiremitColors.muted, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'USD ${money(t.total)}',
                          style: const TextStyle(color: WiremitColors.ink, fontWeight: FontWeight.w700, fontSize: 15),
                        ),
                        const SizedBox(height: 6),
                        StatusPill(status: t.status),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _CancelSheet extends StatelessWidget {
  const _CancelSheet({required this.transfer});

  final Transfer transfer;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('CANCEL TRANSFER', style: eyebrowStyle),
          const SizedBox(height: 8),
          const Text(
            'Cancel this transfer?',
            style: TextStyle(color: WiremitColors.ink, fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            'USD ${money(transfer.total)} to ${transfer.recipientName} will not be sent.',
            style: const TextStyle(color: WiremitColors.muted),
          ),
          const SizedBox(height: 22),
          PillButton(
            label: 'Cancel transfer',
            icon: Icons.close,
            onPressed: () => Navigator.pop(context, true),
          ),
          const SizedBox(height: 10),
          PillButton(
            label: 'Keep it',
            primary: false,
            icon: null,
            onPressed: () => Navigator.pop(context, false),
          ),
        ],
      ),
    );
  }
}

String formatDate(DateTime time) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${time.year}-${two(time.month)}-${two(time.day)} ${two(time.hour)}:${two(time.minute)}';
}
