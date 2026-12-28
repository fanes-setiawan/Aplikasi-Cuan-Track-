import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/services/encryption_service.dart';

class SavingsHistoryEntity {
  final String id;
  final String goalId;
  final String goalTitle;
  final double amount;
  final DateTime date;

  SavingsHistoryEntity({
    required this.id,
    required this.goalId,
    required this.goalTitle,
    required this.amount,
    required this.date,
  });

  factory SavingsHistoryEntity.fromMap(Map<String, dynamic> map, String id) {
    final enc = EncryptionService.instance;
    return SavingsHistoryEntity(
      id: id,
      goalId: map['goalId'] ?? '',
      goalTitle: enc.decryptString(map['goalTitle']) ?? '',
      amount: enc.decryptDouble(map['amount']),
      date: (map['date'] as Timestamp).toDate(),
    );
  }

  Map<String, dynamic> toMap() {
    final enc = EncryptionService.instance;
    return {
      'goalId': goalId,
      'goalTitle': enc.encryptString(goalTitle),
      'amount': enc.encryptNum(amount),
      'date': Timestamp.fromDate(date),
    };
  }
}
