import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/services/encryption_service.dart';

class DebtEntity {
  final String id;
  final String personName;
  final String type;
  final double amount;
  final double paidAmount;
  final DateTime dueDate;
  final DateTime? startDate;
  final bool isPaid;
  final String description;
  final String title;
  final bool isInstallment;
  final int totalMonths;
  final List<int> paidInstallmentMonths;
  final double monthlyPayment;

  bool get hasInstallmentSchedule =>
      isInstallment && totalMonths > 0 && monthlyPayment > 0;

  /// Valid, deduplicated 0-based installment month indices sorted ascending.
  List<int> get normalizedPaidInstallmentMonths {
    final seen = <int>{};
    for (final idx in paidInstallmentMonths) {
      if (idx < 0) continue;
      if (totalMonths > 0 && idx >= totalMonths) continue;
      seen.add(idx);
    }
    final sorted = seen.toList()..sort();
    return sorted;
  }

  int get paidMonths => normalizedPaidInstallmentMonths.length;
  DateTime get effectiveStartDate => startDate ?? dueDate;

  /// Total obligation: `totalMonths * monthlyPayment` for installment schedules,
  /// otherwise raw `amount`.
  double get effectiveTotalAmount =>
      hasInstallmentSchedule ? totalMonths * monthlyPayment : amount;

  /// Synchronized paid amount: derived from `paidMonths * monthlyPayment` for
  /// installment schedules (preventing drift from legacy bugs), falling back to
  /// raw `paidAmount` for non-installment or legacy unscheduled records.
  double get effectivePaidAmount {
    final total = effectiveTotalAmount;
    if (hasInstallmentSchedule) {
      final paidCount = paidMonths;
      if (paidCount > 0 || paidAmount <= 0) {
        return (paidCount * monthlyPayment).clamp(0.0, total);
      }
    }
    if (total <= 0) return paidAmount < 0 ? 0.0 : paidAmount;
    return paidAmount.clamp(0.0, total);
  }

  double get remainingAmount =>
      (effectiveTotalAmount - effectivePaidAmount).clamp(0.0, double.infinity);

  double get progressRatio {
    if (isInstallment && totalMonths > 0) {
      return (paidMonths / totalMonths).clamp(0.0, 1.0);
    }
    final total = effectiveTotalAmount;
    if (total <= 0) return 0.0;
    return (effectivePaidAmount / total).clamp(0.0, 1.0);
  }

  bool get effectiveIsPaid {
    if (hasInstallmentSchedule) {
      return paidMonths >= totalMonths;
    }
    return isPaid ||
        (effectiveTotalAmount > 0 &&
            effectivePaidAmount >= effectiveTotalAmount);
  }

  DebtEntity({
    required this.id,
    required this.personName,
    required this.type,
    required this.amount,
    required this.paidAmount,
    required this.dueDate,
    this.startDate,
    this.isPaid = false,
    this.description = '',
    this.title = '',
    this.isInstallment = false,
    this.totalMonths = 0,
    this.paidInstallmentMonths = const [],
    this.monthlyPayment = 0.0,
  });

  factory DebtEntity.fromMap(Map<String, dynamic> map, String id) {
    final enc = EncryptionService.instance;
    final paidMonthsList = map['paidInstallmentMonths'] as List? ?? [];
    final List<int> paidList = paidMonthsList
        .map((e) => (e as num).toInt())
        .toList();
    return DebtEntity(
      id: id,
      personName: enc.decryptString(map['personName']) ?? '',
      type: map['type'] ?? 'hutang',
      amount: enc.decryptDouble(map['amount']),
      paidAmount: enc.decryptDouble(map['paidAmount']),
      dueDate: map['dueDate'] is Timestamp
          ? (map['dueDate'] as Timestamp).toDate()
          : DateTime.now(),
      startDate: map['startDate'] is Timestamp
          ? (map['startDate'] as Timestamp).toDate()
          : null,
      isPaid: map['isPaid'] ?? false,
      description: enc.decryptString(map['description']) ?? '',
      title: enc.decryptString(map['title']) ?? '',
      isInstallment: map['isInstallment'] ?? false,
      totalMonths: map['installmentMonths'] != null
          ? (map['installmentMonths'] is String
                ? int.tryParse(map['installmentMonths']) ?? 0
                : (map['installmentMonths'] as num).toInt())
          : 0,
      paidInstallmentMonths: paidList,
      monthlyPayment: enc.decryptDouble(map['monthlyAmount']),
    );
  }

  Map<String, dynamic> toMap() {
    final enc = EncryptionService.instance;
    return {
      'personName': enc.encryptString(personName),
      'type': type,
      'amount': enc.encryptNum(amount),
      'paidAmount': enc.encryptNum(paidAmount),
      'dueDate': Timestamp.fromDate(dueDate),
      'startDate': startDate != null ? Timestamp.fromDate(startDate!) : null,
      'isPaid': isPaid,
      'description': enc.encryptString(description),
      'title': enc.encryptString(title),
      'isInstallment': isInstallment,
      'installmentMonths': totalMonths,
      'monthlyAmount': enc.encryptNum(monthlyPayment),
      'paidInstallmentMonths': paidInstallmentMonths,
    };
  }

  DebtEntity copyWith({
    String? id,
    String? personName,
    String? type,
    double? amount,
    double? paidAmount,
    DateTime? dueDate,
    DateTime? startDate,
    bool? isPaid,
    String? description,
    String? title,
    bool? isInstallment,
    int? totalMonths,
    List<int>? paidInstallmentMonths,
    double? monthlyPayment,
  }) {
    return DebtEntity(
      id: id ?? this.id,
      personName: personName ?? this.personName,
      type: type ?? this.type,
      amount: amount ?? this.amount,
      paidAmount: paidAmount ?? this.paidAmount,
      dueDate: dueDate ?? this.dueDate,
      startDate: startDate ?? this.startDate,
      isPaid: isPaid ?? this.isPaid,
      description: description ?? this.description,
      title: title ?? this.title,
      isInstallment: isInstallment ?? this.isInstallment,
      totalMonths: totalMonths ?? this.totalMonths,
      paidInstallmentMonths:
          paidInstallmentMonths ?? this.paidInstallmentMonths,
      monthlyPayment: monthlyPayment ?? this.monthlyPayment,
    );
  }
}
