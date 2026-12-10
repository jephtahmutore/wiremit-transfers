// Data classes for the JSON the API returns.
// Money stays a String ("103.00") exactly as the server sent it, so the app
// never rounds or changes an amount.

class Customer {
  const Customer({required this.id, required this.fullName});

  final int id;
  final String fullName;

  factory Customer.fromJson(Map<String, dynamic> json) =>
      Customer(id: json['id'] as int, fullName: json['fullName'] as String);
}

class Recipient {
  const Recipient({required this.id, required this.fullName, required this.phone});

  final int id;
  final String fullName;
  final String phone;

  factory Recipient.fromJson(Map<String, dynamic> json) => Recipient(
        id: json['id'] as int,
        fullName: json['fullName'] as String,
        phone: json['phone'] as String,
      );
}

class Transfer {
  const Transfer({
    required this.id,
    required this.recipientName,
    required this.amount,
    required this.fee,
    required this.total,
    required this.status,
    required this.createdAt,
  });

  final int id;
  final String recipientName;
  final String amount;
  final String fee;
  final String total;
  final String status;
  final DateTime createdAt;

  bool get isPending => status == 'PENDING';

  factory Transfer.fromJson(Map<String, dynamic> json) => Transfer(
        id: json['id'] as int,
        recipientName: (json['recipientName'] as String?) ?? 'Recipient ${json['recipientId']}',
        amount: json['amount'] as String,
        fee: json['fee'] as String,
        total: json['total'] as String,
        status: json['status'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
      );
}

class FeeQuote {
  const FeeQuote({required this.amount, required this.fee, required this.total});

  final String amount;
  final String fee;
  final String total;

  factory FeeQuote.fromJson(Map<String, dynamic> json) => FeeQuote(
        amount: json['amount'] as String,
        fee: json['fee'] as String,
        total: json['total'] as String,
      );
}
