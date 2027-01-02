// ignore_for_file: deprecated_member_use

import 'dart:async';
import 'dart:convert';
import 'package:cuan_track/features/category/presentation/bloc/category_bloc.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_event.dart';
import 'package:cuan_track/features/category/presentation/bloc/category_state.dart';
import 'package:cuan_track/features/home/domain/entities/transaction_entity.dart';
import 'package:cuan_track/features/payment_method/presentation/bloc/payment_method_bloc.dart';
import 'package:cuan_track/features/payment_method/presentation/bloc/payment_method_event.dart';
import 'package:cuan_track/features/payment_method/presentation/bloc/payment_method_state.dart';
import 'package:cuan_track/features/transaction/presentation/bloc/add_transaction_bloc.dart';
import 'package:cuan_track/features/transaction/presentation/bloc/add_transaction_event.dart';
import 'package:cuan_track/features/transaction/presentation/bloc/add_transaction_state.dart';
import 'package:cuan_track/features/transaction/presentation/pages/add_transaction_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_markdown/flutter_markdown.dart';
import 'package:flutter_spinkit/flutter_spinkit.dart';

import '../../../../core/constants/app_dimens.dart';
import '../../../../core/services/ad_service.dart';
import '../../../../core/services/ai_tone_service.dart';
import '../../../../core/services/remote_config_service.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_motion.dart';
import '../../../../core/theme/app_styles.dart';
import '../../../../core/utils/app_helpers.dart';
import '../../../../core/widgets/app_canvas_background.dart';
import '../../../../core/widgets/assistant_avatar.dart';
import '../../../../core/widgets/batik_pattern_background.dart';
import '../../../../core/widgets/cuan_banner_ad_widget.dart';
import '../../../../core/widgets/fintech_components.dart';
import '../../../../injection_container.dart';
import '../../data/services/assistant_tts_service.dart';
import '../bloc/ai_chat_bloc.dart';
import '../bloc/ai_chat_state.dart';

class AIChatScreen extends StatefulWidget {
  final bool autoLoad;
  final bool showBannerAd;
  final String? userIdOverride;
  final AssistantTtsService? ttsServiceOverride;
  final bool? enableTtsOverride;

  const AIChatScreen({
    super.key,
    this.autoLoad = true,
    this.showBannerAd = true,
    this.userIdOverride,
    this.ttsServiceOverride,
    this.enableTtsOverride,
  });

  @override
  State<AIChatScreen> createState() => _AIChatScreenState();
}

class _AIChatScreenState extends State<AIChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final FocusNode _inputFocusNode = FocusNode();
  late final AssistantTtsService _ttsService;
  bool _ownsTtsService = false;
  double _lastKeyboardInset = 0;

  static const List<String> _welcomePrompts = [
    'Analisis pengeluaran bulan ini',
    'Saran budget hemat',
    'Ringkasan kategori terbesar',
    'Tips menabung dari data saya',
  ];

  bool get _isTtsEnabled {
    if (widget.enableTtsOverride != null) return widget.enableTtsOverride!;
    if (widget.ttsServiceOverride != null) {
      return widget.ttsServiceOverride!.isEnabled;
    }
    if (sl.isRegistered<RemoteConfigService>()) {
      return sl<RemoteConfigService>().enableAiTts;
    }
    return true;
  }

  @override
  void initState() {
    super.initState();
    if (widget.ttsServiceOverride != null) {
      _ttsService = widget.ttsServiceOverride!;
    } else if (sl.isRegistered<AssistantTtsService>()) {
      _ttsService = sl<AssistantTtsService>();
    } else {
      _ttsService = AssistantTtsService();
      _ownsTtsService = true;
    }
    _inputFocusNode.addListener(() {
      if (_inputFocusNode.hasFocus) {
        _scrollToBottom();
      }
    });
    if (widget.autoLoad) {
      final user = FirebaseAuth.instance.currentUser;
      if (user != null) {
        context.read<CategoryBloc>().add(LoadCategories(user.uid));
        context.read<PaymentMethodBloc>().add(LoadPaymentMethods(user.uid));
      }
    }
  }

  @override
  void dispose() {
    if (_ownsTtsService) {
      unawaited(_ttsService.dispose());
    } else {
      unawaited(_ttsService.stop());
    }
    _messageController.dispose();
    _scrollController.dispose();
    _inputFocusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: AppDimens.durationEnter,
        curve: AppDimens.motionCurve,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    Theme.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    if (bottomInset > _lastKeyboardInset) {
      _scrollToBottom();
    }
    _lastKeyboardInset = bottomInset;

    return AppCanvasBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        resizeToAvoidBottomInset: true,
        appBar: _buildAppBar(context),
        body: BatikPatternBackground(
          child: MultiBlocListener(
            listeners: [
              BlocListener<AIChatBloc, AIChatState>(
                listener: (context, state) {
                  if (state is AIChatLoaded || state is AIChatLoading) {
                    _scrollToBottom();
                  }
                },
              ),
              BlocListener<AddTransactionBloc, AddTransactionState>(
                listener: (context, state) {
                  if (state is AddTransactionSuccess) {
                    AppHelpers.showSnackBar(
                      context,
                      'Transaksi berhasil disimpan',
                    );
                  } else if (state is AddTransactionFailure) {
                    AppHelpers.showSnackBar(
                      context,
                      'Gagal menyimpan: ${state.message}',
                      isError: true,
                    );
                  }
                },
              ),
            ],
            child: BlocBuilder<AIChatBloc, AIChatState>(
              builder: (context, state) {
                final bool isEmpty =
                    state.messages.isEmpty && state is! AIChatLoading;

                return Column(
                  children: [
                    Expanded(
                      child: isEmpty
                          ? _buildWelcomeState()
                          : ListView.builder(
                              controller: _scrollController,
                              keyboardDismissBehavior:
                                  ScrollViewKeyboardDismissBehavior.onDrag,
                              padding: const EdgeInsets.fromLTRB(
                                AppDimens.screenHorizontal,
                                AppDimens.md,
                                AppDimens.screenHorizontal,
                                AppDimens.lg,
                              ),
                              itemCount:
                                  state.messages.length +
                                  (state is AIChatLoading ? 1 : 0),
                              itemBuilder: (context, index) {
                                if (index == state.messages.length) {
                                  return _buildTypingIndicator();
                                }
                                return _buildMessageBubble(
                                  state.messages[index],
                                  index,
                                );
                              },
                            ),
                    ),
                    if (state is AIChatError) _buildErrorBanner(state.error),
                    if (!isEmpty) _buildQuickActions(),
                    if (widget.showBannerAd)
                      CuanBannerAdWidget(
                        adUnitId: AdService.chatBannerAdUnitId,
                        showCloseButton: true,
                      ),
                    _buildInputSection(isLoading: state is AIChatLoading),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar(BuildContext context) {
    return AppBar(
      backgroundColor: Colors.transparent,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      titleSpacing: 0,
      leading: IconButton(
        icon: Icon(
          Icons.arrow_back_ios_new_rounded,
          color: AppColors.textPrimary,
          size: AppDimens.iconM,
        ),
        onPressed: () => Navigator.pop(context),
      ),
      title: Row(
        children: [
          const AssistantAvatar(size: 38),
          const SizedBox(width: AppDimens.s12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Asisten Keuangan',
                  style: AppStyles.cardTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 1),
                ValueListenableBuilder<CuanAiTone>(
                  valueListenable: AIToneService.instance.toneNotifier,
                  builder: (context, tone, _) {
                    return Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: AppColors.positive,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Aktif · ${tone.label}',
                            style: AppStyles.caption.copyWith(fontSize: 11),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ),
      actions: [
        BlocBuilder<AIChatBloc, AIChatState>(
          builder: (context, state) {
            if (state.messages.isEmpty) return const SizedBox.shrink();
            return IconButton(
              tooltip: 'Mulai percakapan baru',
              icon: Icon(
                Icons.refresh_rounded,
                color: AppColors.textSecondary,
                size: 20,
              ),
              onPressed: () {
                unawaited(_ttsService.stop());
                context.read<AIChatBloc>().add(ResetChatEvent());
              },
            );
          },
        ),
        const SizedBox(width: AppDimens.xs),
      ],
    );
  }

  Widget _buildWelcomeState() {
    return SingleChildScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: const EdgeInsets.fromLTRB(
        AppDimens.screenHorizontal,
        AppDimens.lg,
        AppDimens.screenHorizontal,
        AppDimens.lg,
      ),
      child: Column(
        children: [
          const SizedBox(height: AppDimens.sm),
          const AssistantAvatar(size: 76, showGlow: true),
          const SizedBox(height: AppDimens.lg),
          FintechCard(
            gradient: AppColors.aiAccentGradient,
            borderColor: AppColors.emeraldBorder,
            padding: const EdgeInsets.all(AppDimens.s20),
            child: Column(
              children: [
                Text(
                  'Halo! Saya Asisten Keuangan',
                  style: AppStyles.heading3.copyWith(
                    color: AppColors.textPrimary,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppDimens.sm),
                Text(
                  'Siap membantu menganalisis transaksi asli, memantau saldo, tabungan, anggaran, serta mencatat keuanganmu lewat pesan.',
                  textAlign: TextAlign.center,
                  style: AppStyles.bodyTextSecondary.copyWith(height: 1.45),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppDimens.lg),
          for (int i = 0; i < _welcomePrompts.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 10),
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _buildPromptTile(_welcomePrompts[i])),
                  const SizedBox(width: 10),
                  Expanded(
                    child: i + 1 < _welcomePrompts.length
                        ? _buildPromptTile(_welcomePrompts[i + 1])
                        : const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildPromptTile(String prompt) {
    return FintechCard(
      radius: AppDimens.radiusL,
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.s12,
        vertical: AppDimens.s12,
      ),
      onTap: () {
        context.read<AIChatBloc>().add(SendMessageEvent(prompt));
      },
      child: Align(
        alignment: Alignment.centerLeft,
        child: Text(
          prompt,
          style: AppStyles.caption.copyWith(
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w500,
            height: 1.35,
          ),
          softWrap: true,
        ),
      ),
    );
  }

  Widget _buildErrorBanner(String error) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppDimens.screenHorizontal,
        AppDimens.xs,
        AppDimens.screenHorizontal,
        AppDimens.sm,
      ),
      child: FintechCard(
        padding: const EdgeInsets.symmetric(
          horizontal: AppDimens.md,
          vertical: AppDimens.s12,
        ),
        radius: AppDimens.radiusM,
        borderColor: AppColors.negative.withValues(alpha: 0.45),
        color: AppColors.negativeTint,
        child: Row(
          children: [
            Icon(
              Icons.error_outline_rounded,
              color: AppColors.negative,
              size: 18,
            ),
            const SizedBox(width: AppDimens.sm),
            Expanded(
              child: Text(
                error,
                style: AppStyles.caption.copyWith(color: AppColors.textPrimary),
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(ChatMessage message, int index) {
    final isUser = message.isUser;
    final maxBubbleWidth = MediaQuery.sizeOf(context).width * 0.78;
    final messageId = '${index}_${message.timestamp.microsecondsSinceEpoch}';
    final cleanReplyText = _getMessageText(message.text);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppDimens.s12),
      child: Row(
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!isUser) ...[
            const AssistantAvatar(size: 32),
            const SizedBox(width: AppDimens.sm),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxBubbleWidth),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.md,
                  vertical: AppDimens.s12,
                ),
                decoration: BoxDecoration(
                  gradient: isUser ? AppColors.primaryButtonGradient : null,
                  color: isUser ? null : AppColors.surfaceCard,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(isUser ? AppDimens.radiusCard : 4),
                    topRight: Radius.circular(
                      isUser ? 4 : AppDimens.radiusCard,
                    ),
                    bottomLeft: const Radius.circular(AppDimens.radiusCard),
                    bottomRight: const Radius.circular(AppDimens.radiusCard),
                  ),
                  border: isUser ? null : Border.all(color: AppColors.hairline),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    MarkdownBody(
                      data: cleanReplyText,
                      shrinkWrap: true,
                      softLineBreak: true,
                      styleSheet:
                          MarkdownStyleSheet.fromTheme(
                            Theme.of(context),
                          ).copyWith(
                            p: AppStyles.bodyText.copyWith(
                              color: isUser
                                  ? AppColors.onPrimary
                                  : AppColors.textPrimary,
                            ),
                            listBullet: AppStyles.bodyText.copyWith(
                              color: isUser
                                  ? AppColors.onPrimary
                                  : AppColors.textPrimary,
                            ),
                            strong: AppStyles.bodyMedium.copyWith(
                              fontWeight: FontWeight.w600,
                              color: isUser
                                  ? AppColors.onPrimary
                                  : AppColors.emeraldBright,
                            ),
                            em: AppStyles.bodyText.copyWith(
                              color: isUser
                                  ? AppColors.onPrimary
                                  : AppColors.textSecondary,
                            ),
                            code: AppStyles.metaMono.copyWith(
                              color: isUser
                                  ? AppColors.onPrimary
                                  : AppColors.emeraldBright,
                              backgroundColor: isUser
                                  ? Colors.black.withValues(alpha: 0.12)
                                  : AppColors.surfaceElevated,
                            ),
                          ),
                    ),
                    if (!isUser && _hasAction(message.text)) ...[
                      const SizedBox(height: AppDimens.s12),
                      _buildActionButton(message.text),
                    ],
                    if (!isUser &&
                        _isTtsEnabled &&
                        cleanReplyText.trim().isNotEmpty) ...[
                      const SizedBox(height: AppDimens.sm),
                      _buildListenButton(
                        messageId: messageId,
                        text: cleanReplyText,
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          if (isUser) ...[
            const SizedBox(width: AppDimens.sm),
            _buildUserAvatar(),
          ],
        ],
      ),
    );
  }

  Widget _buildListenButton({required String messageId, required String text}) {
    return ValueListenableBuilder<AssistantTtsState>(
      valueListenable: _ttsService.stateNotifier,
      builder: (context, ttsState, _) {
        final isLoading = ttsState.isLoadingFor(messageId);
        final isPlaying = ttsState.isPlayingFor(messageId);
        final Color fgColor = isPlaying
            ? AppColors.primary
            : AppColors.textSecondary;
        final Color bgColor = isPlaying
            ? AppColors.primary.withValues(alpha: 0.12)
            : AppColors.surfaceElevated;
        final Color borderColor = isPlaying
            ? AppColors.primary.withValues(alpha: 0.35)
            : AppColors.hairline;

        return Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: () => _handleToggleSpeak(messageId: messageId, text: text),
            borderRadius: BorderRadius.circular(AppDimens.radiusPill),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                border: Border.all(color: borderColor),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isLoading)
                    SizedBox(
                      width: 13,
                      height: 13,
                      child: CircularProgressIndicator(
                        strokeWidth: 1.8,
                        color: AppColors.primary,
                      ),
                    )
                  else
                    Icon(
                      isPlaying
                          ? Icons.stop_circle_rounded
                          : Icons.volume_up_rounded,
                      size: 15,
                      color: fgColor,
                    ),
                  const SizedBox(width: 5),
                  Flexible(
                    child: Text(
                      isLoading
                          ? 'Memuat suara...'
                          : (isPlaying ? 'Berhenti' : 'Dengarkan'),
                      style: AppStyles.caption.copyWith(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: fgColor,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleToggleSpeak({
    required String messageId,
    required String text,
  }) async {
    try {
      await _ttsService.toggleSpeak(messageId: messageId, rawText: text);
    } on AssistantTtsException catch (e) {
      if (!mounted) return;
      AppHelpers.showSnackBar(context, e.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      AppHelpers.showSnackBar(
        context,
        'Gagal memutar suara Asisten saat ini.',
        isError: true,
      );
    }
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.only(bottom: AppDimens.s12),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.start,
        children: [
          const AssistantAvatar(size: 32),
          const SizedBox(width: AppDimens.sm),
          Flexible(
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: AppDimens.md,
                vertical: AppDimens.s12,
              ),
              decoration: BoxDecoration(
                color: AppColors.surfaceCard,
                borderRadius: BorderRadius.circular(AppDimens.radiusCard),
                border: Border.all(color: AppColors.hairline),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SpinKitThreeBounce(
                    color: AppColors.emeraldBright,
                    size: 14.0,
                  ),
                  const SizedBox(width: AppDimens.sm),
                  Flexible(
                    child: Text(
                      'Sedang mengetik...',
                      style: AppStyles.caption,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserAvatar() {
    return Container(
      width: 32,
      height: 32,
      decoration: BoxDecoration(
        color: AppColors.surfaceElevated,
        shape: BoxShape.circle,
        border: Border.all(color: AppColors.hairline),
      ),
      alignment: Alignment.center,
      child: Icon(
        Icons.person_outline_rounded,
        size: 16,
        color: AppColors.textSecondary,
      ),
    );
  }

  Widget _buildQuickActions() {
    const actions = [
      'Pengeluaran bulan ini',
      'Ringkasan kategori terbesar',
      'Sisa anggaran saat ini',
    ];

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(
        horizontal: AppDimens.screenHorizontal,
        vertical: AppDimens.xs,
      ),
      child: Row(
        children: [
          for (int i = 0; i < actions.length; i++) ...[
            if (i > 0) const SizedBox(width: AppDimens.sm),
            FintechFilterChip(
              label: actions[i],
              selected: false,
              onTap: () {
                context.read<AIChatBloc>().add(SendMessageEvent(actions[i]));
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildInputSection({required bool isLoading}) {
    return Container(
      padding: const EdgeInsets.fromLTRB(
        AppDimens.screenHorizontal,
        AppDimens.sm,
        AppDimens.screenHorizontal,
        AppDimens.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surfaceDeep,
        border: Border(top: BorderSide(color: AppColors.hairline)),
      ),
      child: SafeArea(
        top: false,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Material(
              color: AppColors.surfaceCard,
              borderRadius: BorderRadius.circular(AppDimens.radiusPill),
              child: InkWell(
                onTap: () {
                  Navigator.push(
                    context,
                    AppMotion.route(const AddTransactionScreen()),
                  );
                },
                borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.hairline),
                  ),
                  child: Icon(
                    Icons.add_rounded,
                    color: AppColors.textSecondary,
                    size: 20,
                  ),
                ),
              ),
            ),
            const SizedBox(width: AppDimens.sm),
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppDimens.md,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceCard,
                  borderRadius: BorderRadius.circular(AppDimens.radiusXL),
                  border: Border.all(color: AppColors.hairline),
                ),
                child: TextField(
                  controller: _messageController,
                  focusNode: _inputFocusNode,
                  enabled: !isLoading,
                  minLines: 1,
                  maxLines: 4,
                  textInputAction: TextInputAction.send,
                  style: AppStyles.bodyText,
                  cursorColor: AppColors.primary,
                  decoration: InputDecoration(
                    hintText: 'Tulis pesan...',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 10),
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    hintStyle: AppStyles.bodyTextSecondary.copyWith(
                      color: AppColors.textMuted,
                    ),
                  ),
                  onSubmitted: (_) => _sendMessage(),
                ),
              ),
            ),
            const SizedBox(width: AppDimens.sm),
            Material(
              color: Colors.transparent,
              child: InkWell(
                onTap: isLoading ? null : _sendMessage,
                borderRadius: BorderRadius.circular(AppDimens.radiusPill),
                child: Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    gradient: isLoading
                        ? null
                        : AppColors.primaryButtonGradient,
                    color: isLoading ? AppColors.surfaceElevated : null,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.send_rounded,
                    color: isLoading
                        ? AppColors.textMuted
                        : AppColors.onPrimary,
                    size: 19,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isNotEmpty) {
      context.read<AIChatBloc>().add(SendMessageEvent(text));
      _messageController.clear();
    }
  }

  bool _hasAction(String text) {
    return text.contains('[ACTION:');
  }

  String _getMessageText(String text) {
    if (!_hasAction(text)) return text;
    final actionIndex = text.indexOf('[ACTION:');
    return text.substring(0, actionIndex).trim();
  }

  Map<String, dynamic>? _parseAction(String text) {
    try {
      final regExp = RegExp(r"\[ACTION:(.*)\]");
      final match = regExp.firstMatch(text);
      if (match != null && match.groupCount >= 1) {
        final jsonStr = match.group(1)!;
        return json.decode(jsonStr) as Map<String, dynamic>;
      }
    } catch (e) {
      debugPrint("Error parsing action tag: $e");
    }
    return null;
  }

  Widget _buildActionButton(String fullText) {
    final action = _parseAction(fullText);
    if (action == null) return const SizedBox.shrink();

    final String type = action['type'] ?? 'expense';
    final double amount = (action['amount'] ?? 0).toDouble();
    final String note = action['note'] ?? '';
    final bool isIncome = type == 'income';
    final Color accent = isIncome ? AppColors.positive : AppColors.warning;

    return FintechCard(
      color: AppColors.surfaceElevated,
      radius: AppDimens.radiusM,
      padding: const EdgeInsets.all(AppDimens.s12),
      borderColor: accent.withValues(alpha: 0.35),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Konfirmasi Transaksi',
                  style: AppStyles.caption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: AppDimens.sm),
              FintechStatusBadge(
                label: isIncome ? 'Pemasukan' : 'Pengeluaran',
                color: accent,
              ),
            ],
          ),
          const SizedBox(height: AppDimens.sm),
          Text(
            AppHelpers.formatCurrencyIdr(amount),
            style: AppStyles.figureLarge.copyWith(color: accent),
          ),
          if (note.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(
              note,
              style: AppStyles.caption.copyWith(color: AppColors.textSecondary),
            ),
          ],
          const SizedBox(height: AppDimens.s12),
          Row(
            children: [
              Expanded(
                child: BlocBuilder<AddTransactionBloc, AddTransactionState>(
                  builder: (context, state) {
                    final isLoading = state is AddTransactionLoading;
                    return ElevatedButton(
                      onPressed: isLoading
                          ? null
                          : () => _submitTransactionDirectly(
                              isIncome,
                              amount,
                              note,
                            ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.onPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppDimens.radiusPill,
                          ),
                        ),
                      ),
                      child: isLoading
                          ? SizedBox(
                              height: 16,
                              width: 16,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.onPrimary,
                              ),
                            )
                          : Text(
                              'Kirim ke Catatan',
                              style: AppStyles.buttonText.copyWith(
                                fontSize: 12.5,
                              ),
                            ),
                    );
                  },
                ),
              ),
              const SizedBox(width: AppDimens.sm),
              IconButton(
                onPressed: () {
                  Navigator.push(
                    context,
                    AppMotion.route(
                      AddTransactionScreen(
                        isIncome: isIncome,
                        initialAmount: amount,
                        initialNote: note,
                      ),
                    ),
                  );
                },
                icon: Icon(
                  Icons.edit_note_rounded,
                  color: AppColors.textSecondary,
                ),
                tooltip: 'Edit detail',
              ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _submitTransactionDirectly(
    bool isIncome,
    double amount,
    String note,
  ) async {
    final userId =
        widget.userIdOverride ?? FirebaseAuth.instance.currentUser?.uid;
    if (userId == null) return;

    final catState = context.read<CategoryBloc>().state;
    String categoryId = '';
    String categoryName = '';

    if (catState is CategoryLoaded) {
      final relevantCats = catState.categories
          .where((c) => c.type == (isIncome ? 'income' : 'expense'))
          .toList();
      if (relevantCats.isNotEmpty) {
        final defaultCat = relevantCats.firstWhere(
          (c) => c.name.toLowerCase().contains('lainnya'),
          orElse: () => relevantCats.first,
        );
        categoryId = defaultCat.id;
        categoryName = defaultCat.name;
      }
    }

    final pmState = context.read<PaymentMethodBloc>().state;
    String? paymentMethodId;
    if (pmState is PaymentMethodLoaded && pmState.paymentMethods.isNotEmpty) {
      paymentMethodId = pmState.paymentMethods.first.id;
    }

    final entity = TransactionEntity(
      id: '',
      userId: userId,
      title: isIncome ? 'Pemasukan Catatan' : 'Pengeluaran Catatan',
      amount: amount,
      type: isIncome ? 'income' : 'expense',
      categoryId: categoryId,
      categoryName: categoryName,
      paymentMethodId: paymentMethodId,
      date: DateTime.now(),
      notes: note,
    );

    context.read<AddTransactionBloc>().add(SubmitTransaction(entity));
  }
}
