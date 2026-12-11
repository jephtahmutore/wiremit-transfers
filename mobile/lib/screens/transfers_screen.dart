import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import '../widgets.dart';
import 'new_transfer_screen.dart';

/// Filter options: (label, status). null status means "All".
/// Four buttons so they fit across a phone; cancelled transfers show under All.
const statusFilters = <(String, String?)>[
  ('All', null),
  ('Pending', 'PENDING'),
  ('Paid', 'PAID'),
  ('Failed', 'FAILED'),
];

/// Home screen, laid out like a wallet app: the customer's account card
/// (tap or swipe to switch customer), quick actions, this month's spending
/// with a breakdown by status, and recent transfers.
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
  bool _cardForward = true; // which way the card slides when switching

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
      if (!mounted || customer.id != _customer?.id) return; // the user switched customer meanwhile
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
      backgroundColor: WiremitColors.surfaceHigh,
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
        content: Text(message, style: const TextStyle(color: WiremitColors.ink, fontWeight: FontWeight.w700)),
        backgroundColor: WiremitColors.cream,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(20, 0, 20, 100),
        shape: const StadiumBorder(),
      ),
    );
  }

  void _selectStatus(String? status) {
    setState(() => _status = status);
    _loadTransfers();
  }

  /// Moves to the next (or previous) customer's card.
  void _switchCustomer({bool forward = true}) {
    if (_customers.length < 2 || _customer == null) return;
    final index = _customers.indexWhere((c) => c.id == _customer!.id);
    final next = (index + (forward ? 1 : -1)) % _customers.length;
    setState(() {
      _cardForward = forward;
      _customer = _customers[next < 0 ? next + _customers.length : next];
      _status = null;
    });
    _loadTransfers();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) => constraints.maxWidth >= wideLayoutWidth
                  ? _wideLayout(constraints.maxWidth)
                  : _phoneLayout(constraints.maxWidth),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 20,
            child: Center(
              child: _BottomBar(
                onSend: _openNewTransfer,
                onRefresh: () => _loadTransfers(showSpinner: false),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The account: header, card stack, quick actions and this month's spending.
  List<Widget> _overview() => [
        _header(),
        const SizedBox(height: 16),
        _cardStack(),
        const SizedBox(height: 22),
        _actions(),
        if (_all.isNotEmpty) ...[
          const SizedBox(height: 22),
          FadeSlideIn(child: _SpendingCard(transfers: _all)),
        ],
      ];

  /// The transfers: filter switch and the list.
  List<Widget> _activity() => [
        const Text('RECENT TRANSFERS', style: eyebrowStyle),
        const SizedBox(height: 10),
        _filters(),
        const SizedBox(height: 14),
        ..._listBody(),
      ];

  Widget _refreshable(Widget child) => RefreshIndicator(
        color: WiremitColors.green,
        backgroundColor: WiremitColors.surfaceHigh,
        onRefresh: () => _loadTransfers(showSpinner: false),
        child: child,
      );

  /// Phones: one column. On a wider window the column stays phone width and
  /// sits in the middle, instead of stretching across the screen.
  Widget _phoneLayout(double width) {
    return _refreshable(
      ListView(
        padding: EdgeInsets.fromLTRB(sidePadding(width), 12, sidePadding(width), 130),
        children: [..._overview(), const SizedBox(height: 22), ..._activity()],
      ),
    );
  }

  /// Tablets and laptops: the account on the left, transfers on the right,
  /// each scrolling on its own.
  Widget _wideLayout(double width) {
    final side = width > 1240 ? (width - 1200) / 2 : 20.0;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: side),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            flex: 5,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(0, 12, 0, 120),
              children: _overview(),
            ),
          ),
          const SizedBox(width: 28),
          Expanded(
            flex: 6,
            child: _refreshable(
              ListView(
                padding: const EdgeInsets.fromLTRB(0, 70, 0, 120),
                children: _activity(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _header() {
    return Row(
      children: [
        const Expanded(
          child: Text(
            'Transfers',
            style: TextStyle(color: WiremitColors.text, fontSize: 30, fontWeight: FontWeight.w800),
          ),
        ),
        Pressable(
          child: Material(
            color: WiremitColors.button,
            shape: const CircleBorder(),
            child: IconButton(
              tooltip: 'New transfer',
              icon: const Icon(Icons.add_rounded, color: WiremitColors.ink),
              onPressed: _openNewTransfer,
            ),
          ),
        ),
      ],
    );
  }

  /// The customer's card on top of two more, like a stack of cards in a wallet.
  Widget _cardStack() {
    final customer = _customer;
    if (customer == null) {
      return const SizedBox(
        height: 214,
        child: Center(child: Text('Loading customers...', style: TextStyle(color: WiremitColors.muted))),
      );
    }
    return Column(
      children: [
        GestureDetector(
          onTap: () => _switchCustomer(),
          onHorizontalDragEnd: (details) {
            final velocity = details.primaryVelocity ?? 0;
            if (velocity.abs() > 100) _switchCustomer(forward: velocity < 0);
          },
          child: SizedBox(
            height: 214,
            child: Stack(
              children: [
                Positioned(
                  top: 0,
                  left: 28,
                  right: 28,
                  child: _backCard(const Color(0xFF0B4F45)),
                ),
                Positioned(
                  top: 12,
                  left: 14,
                  right: 14,
                  child: _backCard(const Color(0xFF0D7353)),
                ),
                Positioned(
                  top: 26,
                  left: 0,
                  right: 0,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 380),
                    switchInCurve: Curves.easeOutCubic,
                    switchOutCurve: Curves.easeInCubic,
                    transitionBuilder: (child, animation) => SlideTransition(
                      position: Tween<Offset>(
                        begin: Offset(_cardForward ? 0.25 : -0.25, 0),
                        end: Offset.zero,
                      ).animate(animation),
                      child: FadeTransition(opacity: animation, child: child),
                    ),
                    child: WalletCard(key: ValueKey(customer.id), customer: customer),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final c in _customers)
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                margin: const EdgeInsets.symmetric(horizontal: 3),
                width: c.id == customer.id ? 22 : 7,
                height: 7,
                decoration: BoxDecoration(
                  color: c.id == customer.id ? WiremitColors.green : WiremitColors.line,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        const Text('Tap or swipe the card to switch customer', style: TextStyle(color: WiremitColors.muted, fontSize: 11)),
      ],
    );
  }

  Widget _backCard(Color color) {
    return Container(
      height: 60,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(26)),
    );
  }

  Widget _actions() {
    // Four equal slots, so the buttons line up and fit on any width.
    return Row(
      children: [
        Expanded(child: RoundAction(icon: Icons.send_rounded, label: 'Send money', filled: true, onTap: _openNewTransfer)),
        Expanded(child: RoundAction(icon: Icons.swap_horiz_rounded, label: 'Switch', onTap: () => _switchCustomer())),
        Expanded(
          child: RoundAction(icon: Icons.hourglass_bottom_rounded, label: 'Pending', onTap: () => _selectStatus('PENDING')),
        ),
        Expanded(
          child: RoundAction(icon: Icons.refresh_rounded, label: 'Refresh', onTap: () => _loadTransfers(showSpinner: false)),
        ),
      ],
    );
  }

  /// A pill-shaped switch; the green highlight slides to the chosen status.
  Widget _filters() {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: WiremitColors.surface,
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: WiremitColors.line),
      ),
      child: Row(
        children: [
          for (final (label, status) in statusFilters)
            Expanded(
              child: GestureDetector(
                key: ValueKey('filter-${status ?? 'ALL'}'),
                onTap: () => _selectStatus(status),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  curve: Curves.easeOut,
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: _status == status ? WiremitColors.green : Colors.transparent,
                    borderRadius: BorderRadius.circular(24),
                  ),
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        label,
                        style: TextStyle(
                          color: _status == status ? WiremitColors.ink : WiremitColors.text,
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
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
              Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: WiremitColors.text)),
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

/// "Sent this month" with a count-up total, a paid-versus-pending bar,
/// and every status as a share of all the customer's transfers.
class _SpendingCard extends StatelessWidget {
  const _SpendingCard({required this.transfers});

  final List<Transfer> transfers;

  static const _labels = {'PAID': 'Paid', 'PENDING': 'Pending', 'FAILED': 'Failed', 'CANCELLED': 'Cancelled'};
  static const _icons = {
    'PAID': Icons.check_rounded,
    'PENDING': Icons.hourglass_bottom_rounded,
    'FAILED': Icons.error_outline_rounded,
    'CANCELLED': Icons.block_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    var paidMonth = 0, pendingMonth = 0, feesMonth = 0;
    final byStatus = <String, int>{};
    final countByStatus = <String, int>{};
    for (final t in transfers) {
      byStatus[t.status] = (byStatus[t.status] ?? 0) + cents(t.total);
      countByStatus[t.status] = (countByStatus[t.status] ?? 0) + 1;
      final thisMonth = t.createdAt.year == now.year && t.createdAt.month == now.month;
      if (!thisMonth) continue;
      if (t.status == 'PAID') paidMonth += cents(t.total);
      if (t.status == 'PENDING') pendingMonth += cents(t.total);
      if (t.status == 'PAID' || t.status == 'PENDING') feesMonth += cents(t.fee);
    }
    final sentMonth = paidMonth + pendingMonth;
    final grand = byStatus.values.fold(0, (a, b) => a + b);
    final statuses = statusColors.keys.where((s) => (byStatus[s] ?? 0) > 0).toList();

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: WiremitColors.surface,
        borderRadius: BorderRadius.circular(26),
        border: Border.all(color: WiremitColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Sent this month', style: TextStyle(color: WiremitColors.muted, fontSize: 12)),
                    const SizedBox(height: 4),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: sentMonth / 100),
                      duration: const Duration(milliseconds: 800),
                      curve: Curves.easeOutCubic,
                      builder: (context, value, _) => MoneyText(
                        value.toStringAsFixed(2),
                        size: 34,
                        color: WiremitColors.mint,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  const Text('Fees', style: TextStyle(color: WiremitColors.muted, fontSize: 12)),
                  MoneyText(fromCents(feesMonth), size: 16),
                ],
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Paid share of this month's money, growing in from the left.
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Container(
              height: 8,
              color: const Color(0x1FFFFFFF),
              alignment: Alignment.centerLeft,
              child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: sentMonth == 0 ? 0 : paidMonth / sentMonth),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, value, _) => FractionallySizedBox(
                  widthFactor: value,
                  child: Container(color: WiremitColors.green),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'USD ${money(fromCents(paidMonth))} paid · USD ${money(fromCents(pendingMonth))} pending',
            style: const TextStyle(color: WiremitColors.muted, fontSize: 11),
          ),
          if (grand > 0) ...[
            const SizedBox(height: 18),
            const Text('BY STATUS', style: eyebrowStyle),
            const SizedBox(height: 10),
            Row(
              children: [
                for (var i = 0; i < statuses.length; i++)
                  Expanded(
                    flex: byStatus[statuses[i]]!,
                    child: Container(
                      height: 8,
                      margin: EdgeInsets.only(right: i == statuses.length - 1 ? 0 : 4),
                      decoration: BoxDecoration(
                        color: statusColors[statuses[i]],
                        borderRadius: BorderRadius.circular(6),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            for (final s in statuses)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: statusColors[s]!.withAlpha(30),
                      ),
                      child: Icon(_icons[s], size: 16, color: statusColors[s]),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(_labels[s]!, style: const TextStyle(color: WiremitColors.text, fontWeight: FontWeight.w600)),
                          Text(
                            '${countByStatus[s]} transfer${countByStatus[s] == 1 ? '' : 's'}',
                            style: const TextStyle(color: WiremitColors.muted, fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                    MoneyText(fromCents(byStatus[s]!), size: 16),
                    SizedBox(
                      width: 46,
                      child: Text(
                        '${(byStatus[s]! * 100 / grand).round()}%',
                        textAlign: TextAlign.right,
                        style: const TextStyle(color: WiremitColors.muted, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// The floating ink pill at the bottom of the screen.
class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.onSend, required this.onRefresh});

  final VoidCallback onSend;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: WiremitColors.surfaceHigh,
        borderRadius: BorderRadius.circular(40),
        border: Border.all(color: WiremitColors.line),
        boxShadow: wiremitShadow,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _item(Icons.home_rounded, 'Home', 'Home', selected: true, onTap: () {}),
          _item(Icons.send_rounded, 'Send', 'New transfer', onTap: onSend),
          _item(Icons.refresh_rounded, 'Refresh', 'Refresh', onTap: onRefresh),
        ],
      ),
    );
  }

  /// One bar button: an icon with its name underneath, so every button says what it does.
  Widget _item(IconData icon, String label, String tooltip, {required VoidCallback onTap, bool selected = false}) {
    final color = selected ? WiremitColors.ink : WiremitColors.text;
    return Pressable(
      child: Tooltip(
        message: tooltip,
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Container(
            width: 76,
            height: 56,
            margin: const EdgeInsets.symmetric(horizontal: 2),
            decoration: BoxDecoration(
              color: selected ? WiremitColors.green : Colors.transparent,
              borderRadius: BorderRadius.circular(30),
            ),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, color: color, size: 22),
                const SizedBox(height: 2),
                Text(label, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ),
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
        color: WiremitColors.surface,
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
            color: WiremitColors.surface,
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
                            style: const TextStyle(color: WiremitColors.text, fontWeight: FontWeight.w700, fontSize: 15),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'USD ${money(t.amount)} + ${t.fee} fee',
                            style: const TextStyle(color: WiremitColors.muted, fontSize: 12),
                          ),
                          Text(
                            '#${t.id.toString().padLeft(4, '0')}  ·  ${formatDate(t.createdAt)}'
                            '${t.isPending ? '  ·  tap to cancel' : ''}',
                            style: const TextStyle(color: WiremitColors.muted, fontSize: 12, fontFeatures: tabular),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        MoneyText(t.total, size: 18),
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
            style: TextStyle(color: WiremitColors.text, fontSize: 22, fontWeight: FontWeight.w700),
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

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "10 Dec, 21:05", with the year added only when it isn't this year.
String formatDate(DateTime time) {
  String two(int n) => n.toString().padLeft(2, '0');
  final year = time.year == DateTime.now().year ? '' : ' ${time.year}';
  return '${time.day} ${_months[time.month - 1]}$year, ${two(time.hour)}:${two(time.minute)}';
}
