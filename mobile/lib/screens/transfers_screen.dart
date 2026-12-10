import 'package:flutter/material.dart';

import '../api.dart';
import '../models.dart';
import '../theme.dart';
import 'new_transfer_screen.dart';

/// null means "All".
const statusFilters = <String?>[null, 'PENDING', 'PAID', 'FAILED', 'CANCELLED'];

/// Home screen: pick a customer, see their transfers newest first, filter by
/// status, cancel a PENDING one, or start a new transfer.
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
  List<Transfer> _transfers = [];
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
      final transfers = await widget.api.transfers(customer.id, status: _status);
      if (!mounted) return;
      setState(() {
        _transfers = transfers;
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel this transfer?'),
        content: Text('USD ${transfer.total} to ${transfer.recipientName} will not be sent.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Keep it'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Cancel transfer'),
          ),
        ],
      ),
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
    _showMessage('Transfer ${created.id} created: USD ${created.total}, ${created.status}');
    await _loadTransfers(showSpinner: false);
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  void _selectStatus(String? status) {
    setState(() => _status = status);
    _loadTransfers();
  }

  void _selectCustomer(Customer? customer) {
    setState(() => _customer = customer);
    _loadTransfers();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: wiremitAppBar('Wiremit Transfers'),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _customer == null ? null : _openNewTransfer,
        backgroundColor: WiremitColors.green,
        foregroundColor: WiremitColors.ink,
        shape: const RoundedRectangleBorder(),
        icon: const Icon(Icons.send),
        label: const Text('Send money'),
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Row(
              children: [
                const Text('Customer'),
                const SizedBox(width: 16),
                Expanded(
                  child: DropdownButton<Customer>(
                    isExpanded: true,
                    value: _customer,
                    hint: const Text('Loading customers...'),
                    items: [
                      for (final customer in _customers)
                        DropdownMenuItem(value: customer, child: Text(customer.fullName)),
                    ],
                    onChanged: _selectCustomer,
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                for (final status in statusFilters)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: ChoiceChip(
                      label: Text(status ?? 'All'),
                      selected: _status == status,
                      showCheckmark: false,
                      selectedColor: WiremitColors.green,
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: WiremitColors.line),
                      onSelected: (_) => _selectStatus(status),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(child: _buildList()),
        ],
      ),
    );
  }

  Widget _buildList() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: () => _customers.isEmpty ? _loadCustomers() : _loadTransfers(),
                child: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    }
    if (_transfers.isEmpty) {
      return const Center(child: Text('No transfers'));
    }
    return RefreshIndicator(
      onRefresh: () => _loadTransfers(showSpinner: false),
      child: ListView.separated(
        padding: const EdgeInsets.only(bottom: 88),
        itemCount: _transfers.length,
        separatorBuilder: (context, index) => const Divider(height: 1),
        itemBuilder: (context, index) => TransferTile(transfer: _transfers[index], onCancel: _cancel),
      ),
    );
  }
}

class TransferTile extends StatelessWidget {
  const TransferTile({super.key, required this.transfer, required this.onCancel});

  final Transfer transfer;
  final void Function(Transfer transfer) onCancel;

  @override
  Widget build(BuildContext context) {
    final hint = transfer.isPending ? '  ·  tap to cancel' : '';
    return ListTile(
      tileColor: Colors.white,
      title: Text(
        transfer.recipientName,
        style: const TextStyle(color: WiremitColors.ink, fontWeight: FontWeight.w600),
      ),
      subtitle: Text('USD ${transfer.amount} + ${transfer.fee} fee\n${formatDate(transfer.createdAt)}$hint'),
      isThreeLine: true,
      trailing: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Text('USD ${transfer.total}', style: const TextStyle(color: WiremitColors.ink, fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          StatusBadge(status: transfer.status),
        ],
      ),
      onTap: transfer.isPending ? () => onCancel(transfer) : null,
    );
  }
}

class StatusBadge extends StatelessWidget {
  const StatusBadge({super.key, required this.status});

  final String status;

  static const _colors = <String, Color>{
    'PENDING': WiremitColors.pending,
    'PAID': WiremitColors.green,
    'FAILED': WiremitColors.failed,
    'CANCELLED': WiremitColors.cancelled,
  };

  @override
  Widget build(BuildContext context) {
    final color = _colors[status] ?? Colors.blueGrey;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: color),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(status, style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.w600)),
    );
  }
}

String formatDate(DateTime time) {
  String two(int n) => n.toString().padLeft(2, '0');
  return '${time.year}-${two(time.month)}-${two(time.day)} ${two(time.hour)}:${two(time.minute)}';
}
