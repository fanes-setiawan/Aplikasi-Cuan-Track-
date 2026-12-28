import 'package:equatable/equatable.dart';
import '../../../../core/services/encryption_service.dart';

class PaymentMethodEntity extends Equatable {
  final String id;
  final String userId;
  final String name;
  final String type;
  final String accountNumber;
  final double balance;
  final String iconPath;

  const PaymentMethodEntity({
    required this.id,
    required this.userId,
    required this.name,
    required this.type,
    required this.accountNumber,
    required this.balance,
    required this.iconPath,
  });

  factory PaymentMethodEntity.fromMap(Map<String, dynamic> map, String docId) {
    final enc = EncryptionService.instance;
    return PaymentMethodEntity(
      id: docId,
      userId: map['userId'] ?? '',
      name: enc.decryptString(map['name']) ?? '',
      type: map['type'] ?? 'Tunai',
      accountNumber: enc.decryptString(map['accountNumber']) ?? '',
      balance: enc.decryptDouble(map['balance']),
      iconPath: map['iconPath'] ?? '',
    );
  }

  Map<String, dynamic> toMap() {
    final enc = EncryptionService.instance;
    return {
      'userId': userId,
      'name': enc.encryptString(name),
      'type': type,
      'accountNumber': enc.encryptString(accountNumber),
      'balance': enc.encryptNum(balance),
      'iconPath': iconPath,
    };
  }

  @override
  List<Object?> get props => [
    id,
    userId,
    name,
    type,
    accountNumber,
    balance,
    iconPath,
  ];
}
