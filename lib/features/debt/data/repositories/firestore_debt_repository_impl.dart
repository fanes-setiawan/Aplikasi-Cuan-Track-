import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../../core/services/encryption_service.dart';
import '../../domain/entities/debt_entity.dart';

class DebtPaymentCalculationResult {
  final double paidAmount;
  final bool isPaid;
  final List<int>? paidInstallmentMonths;

  const DebtPaymentCalculationResult({
    required this.paidAmount,
    required this.isPaid,
    this.paidInstallmentMonths,
  });
}

abstract class DebtRepository {
  Stream<List<DebtEntity>> watchDebts(String userId);
  Future<void> addDebt(String userId, DebtEntity debt);
  Future<void> updateDebt(String userId, DebtEntity debt);
  Future<void> deleteDebt(String userId, String debtId);
  Future<void> addPaymentToDebt(String userId, String debtId, double amount);
  Future<void> toggleInstallmentMonth(
    String userId,
    String debtId,
    int monthIndex,
    bool isPaid,
    double monthlyAmount,
  );
}

class FirestoreDebtRepositoryImpl implements DebtRepository {
  final FirebaseFirestore firestore;

  FirestoreDebtRepositoryImpl({required this.firestore});

  static List<int> normalizePaidMonths(
    Iterable<int> rawMonths,
    int totalMonths,
  ) {
    final seen = <int>{};
    for (final idx in rawMonths) {
      if (idx < 0) continue;
      if (totalMonths > 0 && idx >= totalMonths) continue;
      seen.add(idx);
    }
    final sorted = seen.toList()..sort();
    return sorted;
  }

  /// Pure calculation for [addPaymentToDebt], safe for multi-year installments
  /// (>12 months) without modulo-12 index wrap-around or paidAmount drift.
  static DebtPaymentCalculationResult computeAddPaymentUpdate({
    required double currentPaidAmount,
    required double totalAmount,
    required bool isInstallment,
    required int totalMonths,
    required double monthlyAmount,
    required List<int> currentPaidMonths,
    required double paymentAmount,
  }) {
    if (isInstallment && totalMonths > 0 && monthlyAmount > 0) {
      final paidSet = normalizePaidMonths(
        currentPaidMonths,
        totalMonths,
      ).toSet();
      final remainingMonths = (totalMonths - paidSet.length).clamp(
        0,
        totalMonths,
      );

      if (remainingMonths > 0 && paymentAmount > 0) {
        final monthsToMark = paymentAmount >= monthlyAmount
            ? (paymentAmount / monthlyAmount).floor().clamp(1, remainingMonths)
            : 1;

        var marked = 0;
        for (var i = 0; i < totalMonths && marked < monthsToMark; i++) {
          if (!paidSet.contains(i)) {
            paidSet.add(i);
            marked++;
          }
        }
      }

      final sortedMonths = paidSet.toList()..sort();
      final effectiveTotal = totalMonths * monthlyAmount;
      final newPaidAmount = (sortedMonths.length * monthlyAmount).clamp(
        0.0,
        effectiveTotal,
      );
      final isPaidOff = sortedMonths.length >= totalMonths;

      return DebtPaymentCalculationResult(
        paidAmount: newPaidAmount,
        isPaid: isPaidOff,
        paidInstallmentMonths: sortedMonths,
      );
    }

    final safeTotal = totalAmount > 0 ? totalAmount : double.infinity;
    final newPaidAmount = (currentPaidAmount + paymentAmount).clamp(
      0.0,
      safeTotal,
    );
    final isPaidOff = totalAmount > 0 && newPaidAmount >= totalAmount;

    if (isInstallment && totalMonths > 0) {
      final paidSet = normalizePaidMonths(
        currentPaidMonths,
        totalMonths,
      ).toSet();
      for (var i = 0; i < totalMonths; i++) {
        if (!paidSet.contains(i)) {
          paidSet.add(i);
          break;
        }
      }
      final sortedMonths = paidSet.toList()..sort();
      return DebtPaymentCalculationResult(
        paidAmount: newPaidAmount,
        isPaid: isPaidOff || sortedMonths.length >= totalMonths,
        paidInstallmentMonths: sortedMonths,
      );
    }

    return DebtPaymentCalculationResult(
      paidAmount: newPaidAmount,
      isPaid: isPaidOff,
    );
  }

  /// Pure idempotent calculation for [toggleInstallmentMonth].
  static DebtPaymentCalculationResult computeToggleInstallmentUpdate({
    required double currentPaidAmount,
    required double totalAmount,
    required int totalMonths,
    required double monthlyAmount,
    required List<int> currentPaidMonths,
    required int monthIndex,
    required bool isPaid,
  }) {
    final paidSet = normalizePaidMonths(currentPaidMonths, totalMonths).toSet();
    final isValidIndex =
        monthIndex >= 0 && (totalMonths <= 0 || monthIndex < totalMonths);

    if (isValidIndex) {
      if (isPaid) {
        paidSet.add(monthIndex);
      } else {
        paidSet.remove(monthIndex);
      }
    }

    final sortedMonths = paidSet.toList()..sort();
    final hasSchedule = totalMonths > 0 && monthlyAmount > 0;
    final effectiveTotal = hasSchedule
        ? totalMonths * monthlyAmount
        : totalAmount;

    final double newPaidAmount;
    if (hasSchedule) {
      newPaidAmount = (sortedMonths.length * monthlyAmount).clamp(
        0.0,
        effectiveTotal,
      );
    } else {
      final rawPaid = sortedMonths.length * monthlyAmount;
      final cap = effectiveTotal > 0 ? effectiveTotal : double.infinity;
      newPaidAmount = rawPaid.clamp(0.0, cap);
    }

    final isPaidOff = hasSchedule
        ? sortedMonths.length >= totalMonths
        : ((totalMonths > 0 && sortedMonths.length >= totalMonths) ||
              (effectiveTotal > 0 && newPaidAmount >= effectiveTotal));

    return DebtPaymentCalculationResult(
      paidAmount: newPaidAmount,
      isPaid: isPaidOff,
      paidInstallmentMonths: sortedMonths,
    );
  }

  @override
  Stream<List<DebtEntity>> watchDebts(String userId) {
    return firestore
        .collection('users')
        .doc(userId)
        .collection('debts')
        .snapshots()
        .map((snapshot) {
          return snapshot.docs.map((doc) {
            return DebtEntity.fromMap(doc.data(), doc.id);
          }).toList();
        });
  }

  @override
  Future<void> addDebt(String userId, DebtEntity debt) async {
    await firestore
        .collection('users')
        .doc(userId)
        .collection('debts')
        .add(debt.toMap());
  }

  @override
  Future<void> updateDebt(String userId, DebtEntity debt) async {
    await firestore
        .collection('users')
        .doc(userId)
        .collection('debts')
        .doc(debt.id)
        .update(debt.toMap());
  }

  @override
  Future<void> deleteDebt(String userId, String debtId) async {
    await firestore
        .collection('users')
        .doc(userId)
        .collection('debts')
        .doc(debtId)
        .delete();
  }

  @override
  Future<void> addPaymentToDebt(
    String userId,
    String debtId,
    double amount,
  ) async {
    final docRef = firestore
        .collection('users')
        .doc(userId)
        .collection('debts')
        .doc(debtId);

    await firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) throw Exception("Debt not found!");

      final data = snapshot.data();
      final enc = EncryptionService.instance;
      final paidAmount = enc.decryptDouble(data?['paidAmount']);
      final totalAmount = enc.decryptDouble(data?['amount']);
      final isInstallment = data?['isInstallment'] ?? false;
      final rawMonths = data?['installmentMonths'];
      final totalMonths = rawMonths is String
          ? int.tryParse(rawMonths) ?? 0
          : (rawMonths as num?)?.toInt() ?? 0;
      final monthlyAmount = enc.decryptDouble(data?['monthlyAmount']);
      final paidMonthsList = (data?['paidInstallmentMonths'] as List? ?? [])
          .map((e) => (e as num).toInt())
          .toList();

      final result = computeAddPaymentUpdate(
        currentPaidAmount: paidAmount,
        totalAmount: totalAmount,
        isInstallment: isInstallment,
        totalMonths: totalMonths,
        monthlyAmount: monthlyAmount,
        currentPaidMonths: paidMonthsList,
        paymentAmount: amount,
      );

      final updates = <String, dynamic>{
        'paidAmount': enc.encryptNum(result.paidAmount),
        'isPaid': result.isPaid,
      };
      if (result.paidInstallmentMonths != null) {
        updates['paidInstallmentMonths'] = result.paidInstallmentMonths;
      }

      transaction.update(docRef, updates);
    });
  }

  @override
  Future<void> toggleInstallmentMonth(
    String userId,
    String debtId,
    int monthIndex,
    bool isPaid,
    double monthlyAmount,
  ) async {
    final docRef = firestore
        .collection('users')
        .doc(userId)
        .collection('debts')
        .doc(debtId);

    await firestore.runTransaction((transaction) async {
      final snapshot = await transaction.get(docRef);
      if (!snapshot.exists) throw Exception("Debt not found!");

      final data = snapshot.data();
      final enc = EncryptionService.instance;
      final paidAmount = enc.decryptDouble(data?['paidAmount']);
      final totalAmount = enc.decryptDouble(data?['amount']);
      final rawMonths = data?['installmentMonths'];
      final totalMonths = rawMonths is String
          ? int.tryParse(rawMonths) ?? 0
          : (rawMonths as num?)?.toInt() ?? 0;
      final storedMonthly = enc.decryptDouble(data?['monthlyAmount']);
      final effectiveMonthly = monthlyAmount > 0
          ? monthlyAmount
          : storedMonthly;
      final paidMonthsList = (data?['paidInstallmentMonths'] as List? ?? [])
          .map((e) => (e as num).toInt())
          .toList();

      final result = computeToggleInstallmentUpdate(
        currentPaidAmount: paidAmount,
        totalAmount: totalAmount,
        totalMonths: totalMonths,
        monthlyAmount: effectiveMonthly,
        currentPaidMonths: paidMonthsList,
        monthIndex: monthIndex,
        isPaid: isPaid,
      );

      transaction.update(docRef, {
        'paidInstallmentMonths': result.paidInstallmentMonths ?? const <int>[],
        'paidAmount': enc.encryptNum(result.paidAmount),
        'isPaid': result.isPaid,
      });
    });
  }
}
