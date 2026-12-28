import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import '../services/encryption_service.dart';

/// Service to migrate legacy plaintext documents in Firestore to encrypted format.
/// Can be run directly from an admin action in the app, or automatically on app start / login.
class DataMigrationService {
  final FirebaseFirestore _firestore;
  final EncryptionService _enc = EncryptionService.instance;

  DataMigrationService({FirebaseFirestore? firestore})
    : _firestore = firestore ?? FirebaseFirestore.instance;

  /// Migrates all data for a specific user (safe for client-side rules).
  /// Returns a summary report with counts of migrated documents.
  Future<Map<String, int>> migrateUserData(String userId) async {
    final summary = <String, int>{
      'transactions': 0,
      'budgets': 0,
      'debts': 0,
      'savings_goals': 0,
      'savings_history': 0,
      'payment_methods': 0,
    };

    try {
      // 1. Transactions: collection 'transactions' where 'userId' == userId
      final txSnapshot = await _firestore
          .collection('transactions')
          .where('userId', isEqualTo: userId)
          .get();

      for (final doc in txSnapshot.docs) {
        final data = doc.data();
        final updates = <String, dynamic>{};

        _checkAndEncryptString(data, 'title', updates);
        _checkAndEncryptNum(data, 'amount', updates);
        _checkAndEncryptString(data, 'categoryName', updates);
        _checkAndEncryptString(data, 'notes', updates);

        if (updates.isNotEmpty) {
          await doc.reference.update(updates);
          summary['transactions'] = (summary['transactions'] ?? 0) + 1;
        }
      }

      // 2. Budgets: users/{userId}/budgets
      final budgetSnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('budgets')
          .get();

      for (final doc in budgetSnapshot.docs) {
        final data = doc.data();
        final updates = <String, dynamic>{};

        _checkAndEncryptString(data, 'categoryName', updates);
        _checkAndEncryptNum(data, 'amount', updates);

        if (updates.isNotEmpty) {
          await doc.reference.update(updates);
          summary['budgets'] = (summary['budgets'] ?? 0) + 1;
        }
      }

      // 3. Debts: users/{userId}/debts
      final debtSnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('debts')
          .get();

      for (final doc in debtSnapshot.docs) {
        final data = doc.data();
        final updates = <String, dynamic>{};

        _checkAndEncryptString(data, 'personName', updates);
        _checkAndEncryptString(data, 'title', updates);
        _checkAndEncryptString(data, 'description', updates);
        _checkAndEncryptNum(data, 'amount', updates);
        _checkAndEncryptNum(data, 'paidAmount', updates);
        _checkAndEncryptNum(data, 'monthlyAmount', updates);

        if (updates.isNotEmpty) {
          await doc.reference.update(updates);
          summary['debts'] = (summary['debts'] ?? 0) + 1;
        }
      }

      // 4. Savings Goals: users/{userId}/savings_goals
      final goalsSnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('savings_goals')
          .get();

      for (final doc in goalsSnapshot.docs) {
        final data = doc.data();
        final updates = <String, dynamic>{};

        _checkAndEncryptString(data, 'title', updates);
        _checkAndEncryptString(data, 'categoryName', updates);
        _checkAndEncryptNum(data, 'targetAmount', updates);
        _checkAndEncryptNum(data, 'currentAmount', updates);

        if (updates.isNotEmpty) {
          await doc.reference.update(updates);
          summary['savings_goals'] = (summary['savings_goals'] ?? 0) + 1;
        }
      }

      // 5. Savings History: users/{userId}/savings_history
      final historySnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('savings_history')
          .get();

      for (final doc in historySnapshot.docs) {
        final data = doc.data();
        final updates = <String, dynamic>{};

        _checkAndEncryptString(data, 'goalTitle', updates);
        _checkAndEncryptNum(data, 'amount', updates);

        if (updates.isNotEmpty) {
          await doc.reference.update(updates);
          summary['savings_history'] = (summary['savings_history'] ?? 0) + 1;
        }
      }

      // 6. Payment Methods: users/{userId}/payment_methods
      final pmSnapshot = await _firestore
          .collection('users')
          .doc(userId)
          .collection('payment_methods')
          .get();

      for (final doc in pmSnapshot.docs) {
        final data = doc.data();
        final updates = <String, dynamic>{};

        _checkAndEncryptString(data, 'name', updates);
        _checkAndEncryptString(data, 'accountNumber', updates);
        _checkAndEncryptNum(data, 'balance', updates);

        if (updates.isNotEmpty) {
          await doc.reference.update(updates);
          summary['payment_methods'] = (summary['payment_methods'] ?? 0) + 1;
        }
      }

      debugPrint(
        'DataMigrationService: Completed user $userId migration: $summary',
      );
    } catch (e) {
      debugPrint(
        'DataMigrationService: Error during user $userId migration: $e',
      );
      rethrow;
    }

    return summary;
  }

  void _checkAndEncryptString(
    Map<String, dynamic> data,
    String key,
    Map<String, dynamic> updates,
  ) {
    final val = data[key];
    if (val != null && val is String && val.isNotEmpty) {
      if (!val.startsWith(EncryptionService.prefix)) {
        updates[key] = _enc.encryptString(val);
      }
    }
  }

  void _checkAndEncryptNum(
    Map<String, dynamic> data,
    String key,
    Map<String, dynamic> updates,
  ) {
    final val = data[key];
    if (val != null) {
      if (val is num) {
        updates[key] = _enc.encryptNum(val);
      } else if (val is String && !val.startsWith(EncryptionService.prefix)) {
        final n = num.tryParse(val);
        if (n != null) {
          updates[key] = _enc.encryptNum(n);
        }
      }
    }
  }
}
