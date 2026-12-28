import 'package:equatable/equatable.dart';
import '../../../../core/services/encryption_service.dart';

class BudgetEntity extends Equatable {
  final String id;
  final String userId;
  final String categoryName;
  final double amount;
  final String period;
  final bool remindMe;
  final DateTime createdAt;

  const BudgetEntity({
    required this.id,
    required this.userId,
    required this.categoryName,
    required this.amount,
    required this.period,
    required this.remindMe,
    required this.createdAt,
  });

  @override
  List<Object?> get props => [
    id,
    userId,
    categoryName,
    amount,
    period,
    remindMe,
    createdAt,
  ];

  factory BudgetEntity.fromMap(Map<String, dynamic> map, String id) {
    final enc = EncryptionService.instance;
    return BudgetEntity(
      id: id,
      userId: map['userId'] ?? '',
      categoryName: enc.decryptString(map['categoryName']) ?? '',
      amount: enc.decryptDouble(map['amount']),
      period: map['period'] ?? 'Bulanan',
      remindMe: map['remindMe'] ?? false,
      createdAt: map['createdAt'] != null
          ? (map['createdAt'] as dynamic).toDate()
          : DateTime.now(),
    );
  }

  Map<String, dynamic> toMap() {
    final enc = EncryptionService.instance;
    return {
      'userId': userId,
      'categoryName': enc.encryptString(categoryName),
      'amount': enc.encryptNum(amount),
      'period': period,
      'remindMe': remindMe,
      'createdAt': createdAt,
    };
  }
}
