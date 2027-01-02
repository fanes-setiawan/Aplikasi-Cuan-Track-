import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../debt/domain/entities/debt_entity.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/services/ai_tone_service.dart';
import '../../../../core/services/encryption_service.dart';
import '../../../../core/services/remote_config_service.dart';
import '../../../../injection_container.dart';
import '../datasources/groq_remote_datasource.dart';

class UserProfileContext {
  final String? name;
  final String? email;
  final bool? isPremium;

  const UserProfileContext({this.name, this.email, this.isPremium});

  String toPromptBlock() {
    final cleanName = name?.trim();
    final cleanEmail = email?.trim();
    final nameStr = (cleanName != null && cleanName.isNotEmpty)
        ? cleanName
        : 'Belum diatur';
    final emailStr = (cleanEmail != null && cleanEmail.isNotEmpty)
        ? cleanEmail
        : 'Tidak tersedia';
    final statusStr = isPremium == null
        ? 'Tidak tersedia'
        : (isPremium! ? 'Premium' : 'Reguler');

    return 'PROFIL PENGGUNA (Akun aktif saat ini — JANGAN MENGARANG info di luar data ini):\n'
        '- Nama: $nameStr\n'
        '- Email: $emailStr\n'
        '- Status Akun: $statusStr';
  }
}

class AIChatRepository {
  static const int _maxHistoryMessages = 14;

  final FirebaseFirestore? _firestore;
  final RemoteConfigService _remoteConfig;
  final GroqRemoteDatasource _groqDatasource;
  final AIToneService _toneService;
  final Future<String> Function(String userId)? _contextProviderOverride;
  final Future<UserProfileContext> Function(String userId)?
  _userProfileProviderOverride;

  final List<Map<String, String>> _conversationHistory = [];
  String? _activeUserId;
  CuanAiTone? _activeTone;

  AIChatRepository({
    FirebaseFirestore? firestore,
    RemoteConfigService? remoteConfig,
    GroqRemoteDatasource? groqDatasource,
    AIToneService? toneService,
    Future<String> Function(String userId)? contextProviderOverride,
    Future<UserProfileContext> Function(String userId)?
    userProfileProviderOverride,
  }) : _firestore =
           firestore ??
           (contextProviderOverride == null
               ? FirebaseFirestore.instance
               : null),
       _remoteConfig = remoteConfig ?? sl<RemoteConfigService>(),
       _groqDatasource = groqDatasource ?? GroqRemoteDatasource(),
       _toneService = toneService ?? AIToneService.instance,
       _contextProviderOverride = contextProviderOverride,
       _userProfileProviderOverride = userProfileProviderOverride;

  Future<String> getAIResponse(String message, String userId) async {
    try {
      final currentTone = _toneService.currentTone;
      // Prevent cross-account conversation leakage or stale tone bias.
      if ((_activeUserId != null && _activeUserId != userId) ||
          (_activeTone != null && _activeTone != currentTone)) {
        _conversationHistory.clear();
      }
      _activeUserId = userId;
      _activeTone = currentTone;

      final String context;
      if (_contextProviderOverride != null) {
        final baseContext = await _contextProviderOverride(userId);
        if (_userProfileProviderOverride != null) {
          final profile = await _userProfileProviderOverride(userId);
          context = '${profile.toPromptBlock()}\n\n$baseContext';
        } else {
          context = baseContext;
        }
      } else {
        context = await _getFinancialContext(userId);
      }

      final systemInstruction = _toneService.buildSystemInstruction(
        baseTemplate: _remoteConfig.chatAiSystemInstruction,
        financialContext: context,
        toneOverride: currentTone,
      );

      final requestMessages = <Map<String, String>>[
        {'role': 'system', 'content': systemInstruction},
        ..._conversationHistory,
        {'role': 'user', 'content': message},
      ];

      final reply = await _groqDatasource.sendChatCompletion(
        proxyUrl: _remoteConfig.groqProxyUrl,
        model: _remoteConfig.groqAiModel,
        messages: requestMessages,
        temperature: currentTone.temperature,
      );

      _conversationHistory.add({'role': 'user', 'content': message});
      _conversationHistory.add({'role': 'assistant', 'content': reply});

      if (_conversationHistory.length > _maxHistoryMessages) {
        _conversationHistory.removeRange(
          0,
          _conversationHistory.length - _maxHistoryMessages,
        );
      }

      return reply;
    } on GroqProxyException catch (e) {
      switch (e.code) {
        case GroqProxyErrorCode.unconfigured:
          return "Asisten Keuangan belum terhubung ke server. Pastikan parameter groq_proxy_url di pengaturan server sudah terpasang ya! ⚙️";
        case GroqProxyErrorCode.unauthenticated:
          return "Sesi akunmu perlu diperbarui. Silakan keluar dan masuk ulang lalu coba lagi ya! 🔐";
        case GroqProxyErrorCode.rateLimited:
          return "Waduh, kamu nanyanya terlalu cepat nih (batas sementara tercapai). Tunggu sekitar 15 detik ya, baru tanya lagi! ⏳😌";
        case GroqProxyErrorCode.network:
          return "Hmm, sepertinya koneksi internetmu terputus. Pastikan internet lancar lalu coba lagi ya! 📡🔌";
        case GroqProxyErrorCode.server:
        case GroqProxyErrorCode.invalidResponse:
          return "Maaf, sedang ada gangguan teknis sejenak. Silakan coba lagi nanti! 🙏";
      }
    } catch (_) {
      return "Maaf, sedang ada gangguan teknis sejenak. Silakan coba lagi nanti! 🙏";
    }
  }

  Future<UserProfileContext> _getUserProfileContext(
    FirebaseFirestore firestore,
    String userId,
  ) async {
    if (_userProfileProviderOverride != null) {
      return _userProfileProviderOverride(userId);
    }

    String? name;
    String? email;
    bool? isPremium;

    try {
      final authUser = FirebaseAuth.instance.currentUser;
      if (authUser != null && authUser.uid == userId) {
        if (authUser.displayName != null &&
            authUser.displayName!.trim().isNotEmpty) {
          name = authUser.displayName!.trim();
        }
        if (authUser.email != null && authUser.email!.trim().isNotEmpty) {
          email = authUser.email!.trim();
        }
      }
    } catch (_) {}

    try {
      final userDoc = await firestore.collection('users').doc(userId).get();
      if (userDoc.exists) {
        final data = userDoc.data();
        if (data != null) {
          final enc = EncryptionService.instance;
          final rawName =
              enc.decryptString(data['name']) ??
              enc.decryptString(data['displayName']);
          if (rawName != null && rawName.trim().isNotEmpty) {
            name = rawName.trim();
          }
          final rawEmail = enc.decryptString(data['email']);
          if (rawEmail != null && rawEmail.trim().isNotEmpty) {
            email = rawEmail.trim();
          }
          if (data.containsKey('isPremium')) {
            isPremium = data['isPremium'] == true;
          }
        }
      }
    } catch (_) {}

    return UserProfileContext(name: name, email: email, isPremium: isPremium);
  }

  Future<String> _getFinancialContext(String userId) async {
    try {
      final firestore = _firestore ?? FirebaseFirestore.instance;
      final now = DateTime.now();
      final startOfMonth = DateTime(now.year, now.month, 1);

      final profile = await _getUserProfileContext(firestore, userId);

      final snapshot = await firestore
          .collection('transactions')
          .where('userId', isEqualTo: userId)
          .where('date', isGreaterThanOrEqualTo: startOfMonth)
          .get();

      double totalIncome = 0;
      double totalExpense = 0;
      double totalIncomeToday = 0;
      double totalExpenseToday = 0;
      Map<String, double> categories = {};

      final enc = EncryptionService.instance;
      List<String> transactionLogs = [];
      for (var doc in snapshot.docs) {
        final data = doc.data();
        final amount = enc.decryptDouble(data['amount']);
        final type = data['type'] ?? 'expense';
        final category = enc.decryptString(data['categoryName']) ?? 'Lainnya';
        final title = enc.decryptString(data['title']) ?? 'Tanpa Judul';
        final notes = enc.decryptString(data['notes']) ?? '';

        DateTime date = now;
        if (data['date'] is Timestamp) {
          date = (data['date'] as Timestamp).toDate();
        } else if (data['date'] is String) {
          date = DateTime.tryParse(data['date']) ?? now;
        }

        bool isToday =
            date.year == now.year &&
            date.month == now.month &&
            date.day == now.day;

        if (type == 'income') {
          totalIncome += amount;
          if (isToday) totalIncomeToday += amount;
        } else {
          totalExpense += amount;
          if (isToday) totalExpenseToday += amount;
          categories[category] = (categories[category] ?? 0) + amount;
        }

        String dateStr = "${date.day}/${date.month}";
        String noteStr = notes.isNotEmpty ? " (Catatan: $notes)" : "";
        transactionLogs.add(
          "- [$dateStr] ${type == 'income' ? 'Pemasukan' : 'Pengeluaran'} | $title: Rp ${amount.toStringAsFixed(0)} [$category]$noteStr",
        );
      }

      String categoryBreakdown = categories.isEmpty
          ? "Belum ada pengeluaran tercatat di bulan ini."
          : categories.entries
                .map((e) => "- ${e.key}: Rp ${e.value.toStringAsFixed(0)}")
                .join("\n");

      String recentTransactions = transactionLogs.isEmpty
          ? "Belum ada transaksi di bulan ini."
          : (transactionLogs.length > 25
                ? transactionLogs
                      .sublist(transactionLogs.length - 25)
                      .join("\n")
                : transactionLogs.join("\n"));

      // Budgets (read-only, decrypting enc:v1 fields safely)
      String budgetStr = "Belum ada anggaran yang diatur.";
      try {
        final budgetSnapshot = await firestore
            .collection('users')
            .doc(userId)
            .collection('budgets')
            .get();
        final List<String> budgetDetails = [];
        for (var doc in budgetSnapshot.docs) {
          final data = doc.data();
          final catName = enc.decryptString(data['categoryName']) ?? 'Lainnya';
          final limitAmount = enc.decryptDouble(data['amount']);
          final spent = categories[catName] ?? 0;
          final pct = limitAmount > 0
              ? ((spent / limitAmount) * 100).round()
              : 0;
          budgetDetails.add(
            "- $catName: Terpakai Rp ${spent.toStringAsFixed(0)} / Batas Rp ${limitAmount.toStringAsFixed(0)} ($pct%)",
          );
        }
        if (budgetDetails.isNotEmpty) {
          budgetStr = budgetDetails.join("\n");
        }
      } catch (_) {}

      final savingsSnapshot = await firestore
          .collection('users')
          .doc(userId)
          .collection('savings_goals')
          .get();

      List<String> savingsDetails = [];
      for (var doc in savingsSnapshot.docs) {
        final data = doc.data();
        final title = enc.decryptString(data['title']) ?? '';
        final current = enc.decryptDouble(data['currentAmount']);
        final target = enc.decryptDouble(data['targetAmount']);
        final isAchieved = data['isAchieved'] ?? false;

        DateTime deadline = now;
        if (data['deadline'] is Timestamp) {
          deadline = (data['deadline'] as Timestamp).toDate();
        }
        final dlStr =
            "${deadline.day.toString().padLeft(2, '0')}/${deadline.month.toString().padLeft(2, '0')}/${deadline.year}";

        savingsDetails.add(
          "- $title: Rp ${current.toStringAsFixed(0)} / Rp ${target.toStringAsFixed(0)} (Target: $dlStr) ${isAchieved ? '[Tercapai]' : ''}",
        );
      }
      String savingsStr = savingsDetails.isEmpty
          ? "Tidak ada data tabungan."
          : savingsDetails.join("\n");

      final debtSnapshot = await firestore
          .collection('users')
          .doc(userId)
          .collection('debts')
          .get();

      List<String> debtDetails = [];
      for (var doc in debtSnapshot.docs) {
        final data = doc.data();
        final debt = DebtEntity.fromMap(data, doc.id);
        final due = debt.dueDate;
        final dueStr =
            "${due.day.toString().padLeft(2, '0')}/${due.month.toString().padLeft(2, '0')}/${due.year}";
        final installmentNote = debt.hasInstallmentSchedule
            ? " (${debt.paidMonths}/${debt.totalMonths} bln, cicilan Rp ${debt.monthlyPayment.toStringAsFixed(0)}/bln)"
            : "";

        debtDetails.add(
          "- [${debt.type}] ${debt.personName}: Sudah dibayar Rp ${debt.effectivePaidAmount.toStringAsFixed(0)} dari Total Rp ${debt.effectiveTotalAmount.toStringAsFixed(0)}, Sisa Rp ${debt.remainingAmount.toStringAsFixed(0)}$installmentNote (Jatuh Tempo: $dueStr) ${debt.effectiveIsPaid ? '[Lunas]' : ''}",
        );
      }
      String debtStr = debtDetails.isEmpty
          ? "Tidak ada data hutang/piutang."
          : debtDetails.join("\n");

      return """
${profile.toPromptBlock()}

INFORMASI WAKTU SAAT INI:
Hari ini tanggal: ${now.day.toString().padLeft(2, '0')}/${now.month.toString().padLeft(2, '0')}/${now.year}

RANGKUMAN HARI INI:
- Pemasukan Hari Ini: Rp ${totalIncomeToday.toStringAsFixed(0)}
- Pengeluaran Hari Ini: Rp ${totalExpenseToday.toStringAsFixed(0)}

RINGKASAN BULAN INI (${now.month}/${now.year}):
- Total Pemasukan: Rp ${totalIncome.toStringAsFixed(0)}
- Total Pengeluaran: Rp ${totalExpense.toStringAsFixed(0)}
- Sisa Saldo Bulan Ini: Rp ${(totalIncome - totalExpense).toStringAsFixed(0)}

PENGELUARAN PER KATEGORI:
$categoryBreakdown

DATA ANGGARAN (BUDGET) BULAN INI:
$budgetStr

DATA TABUNGAN / SAVINGS GOALS:
$savingsStr

DATA HUTANG / PIUTANG:
$debtStr

DAFTAR TRANSAKSI BULAN INI (Termasuk Notes):
$recentTransactions
""";
    } catch (e) {
      return "Error fetching context: $e";
    }
  }

  void resetSession() {
    _conversationHistory.clear();
    _activeUserId = null;
    _activeTone = null;
  }
}
