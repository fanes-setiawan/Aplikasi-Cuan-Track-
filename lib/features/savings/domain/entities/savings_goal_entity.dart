import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/services/encryption_service.dart';

class SavingsGoalEntity {
  final String id;
  final String title;
  final double targetAmount;
  final double currentAmount;
  final DateTime deadline;
  final bool isAchieved;
  final String? categoryId;
  final String? categoryName;
  final String? categoryIconName;
  final String? categoryColorHex;

  SavingsGoalEntity({
    required this.id,
    required this.title,
    required this.targetAmount,
    required this.currentAmount,
    required this.deadline,
    this.isAchieved = false,
    this.categoryId,
    this.categoryName,
    this.categoryIconName,
    this.categoryColorHex,
  });

  factory SavingsGoalEntity.fromMap(Map<String, dynamic> map, String id) {
    final enc = EncryptionService.instance;
    return SavingsGoalEntity(
      id: id,
      title: enc.decryptString(map['title']) ?? '',
      targetAmount: enc.decryptDouble(map['targetAmount']),
      currentAmount: enc.decryptDouble(map['currentAmount']),
      deadline: (map['deadline'] as Timestamp).toDate(),
      isAchieved: map['isAchieved'] ?? false,
      categoryId: map['categoryId'],
      categoryName: enc.decryptString(map['categoryName']),
      categoryIconName: map['categoryIconName'],
      categoryColorHex: map['categoryColorHex'],
    );
  }

  Map<String, dynamic> toMap() {
    final enc = EncryptionService.instance;
    return {
      'title': enc.encryptString(title),
      'targetAmount': enc.encryptNum(targetAmount),
      'currentAmount': enc.encryptNum(currentAmount),
      'deadline': Timestamp.fromDate(deadline),
      'isAchieved': isAchieved,
      'categoryId': categoryId,
      'categoryName': enc.encryptString(categoryName),
      'categoryIconName': categoryIconName,
      'categoryColorHex': categoryColorHex,
    };
  }
}
