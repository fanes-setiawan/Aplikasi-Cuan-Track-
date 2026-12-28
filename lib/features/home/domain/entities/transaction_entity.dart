import 'package:equatable/equatable.dart';
import '../../../../core/services/encryption_service.dart';

class TransactionEntity extends Equatable {
  final String id;
  final String userId;
  final String title;
  final double amount;
  final String type;
  final String categoryId;
  final String? categoryName;
  final String? paymentMethodId;
  final DateTime date;
  final String? notes;

  const TransactionEntity({
    required this.id,
    required this.userId,
    required this.title,
    required this.amount,
    required this.type,
    required this.categoryId,
    this.categoryName,
    this.paymentMethodId,
    required this.date,
    this.notes,
  });

  @override
  List<Object?> get props => [
    id,
    userId,
    title,
    amount,
    type,
    categoryId,
    categoryName,
    paymentMethodId,
    date,
    notes,
  ];

  factory TransactionEntity.fromMap(Map<String, dynamic> map, String id) {
    final enc = EncryptionService.instance;
    return TransactionEntity(
      id: id,
      userId: map['userId'] ?? '',
      title: enc.decryptString(map['title']) ?? '',
      amount: enc.decryptDouble(map['amount']),
      type: map['type'] ?? 'expense',
      categoryId: map['categoryId'] ?? '',
      categoryName: enc.decryptString(map['categoryName']),
      paymentMethodId: map['paymentMethodId'],
      date: map['date'] != null
          ? (map['date'] as dynamic).toDate()
          : DateTime.now(),
      notes: enc.decryptString(map['notes']),
    );
  }

  Map<String, dynamic> toMap() {
    final enc = EncryptionService.instance;
    return {
      'userId': userId,
      'title': enc.encryptString(title),
      'amount': enc.encryptNum(amount),
      'type': type,
      'categoryId': categoryId,
      'categoryName': enc.encryptString(categoryName),
      'paymentMethodId': paymentMethodId,
      'date': date,
      'notes': enc.encryptString(notes),
    };
  }
}
