import 'dart:math' as math;
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/app_notice.dart';
import '../../../shared/widgets/chatbot_icon.dart';
import '../controllers/chatbot_controller.dart';
import '../models/chat_message.dart';
import '../data/chatbot_repository.dart';
import '../data/chat_history_store.dart';
import 'chat_image_page.dart';

class ChatbotPage extends StatefulWidget {
  const ChatbotPage({
    super.key,
    this.repository,
    this.history,
    this.initialMessage,
  });

  final ChatbotGateway? repository;
  final ChatHistoryStore? history;
  final String? initialMessage;

  @override
  State<ChatbotPage> createState() => _ChatbotPageState();
}

class _ChatbotPageState extends State<ChatbotPage> with WidgetsBindingObserver {
  late final ChatbotController _chatbotController = ChatbotController(
    repository: widget.repository,
    history: widget.history,
  );
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  late final Future<List<ChatSuggestion>> _suggestions = _chatbotController
      .loadSuggestions();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      WidgetsBinding.instance.addObserver(this);
      if (!mounted) return;
      final message = widget.initialMessage?.trim() ?? '';
      if (message.isNotEmpty) {
        _messageController.text = message;
        _handleMessageChanged(message);
        unawaited(_sendMessage());
      } else {
        unawaited(
          _chatbotController.restoreHistory().then((_) {
            if (mounted) _scrollToEnd();
          }),
        );
      }
    });
  }

  @override
  void dispose() {
    _chatbotController.dispose();
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _handleMessageChanged(String value) {
    _chatbotController.updateDraft(value);
  }

  void _sendSuggestedQuestion(String question) {
    if (_chatbotController.isSending) return;
    _messageController.text = question;
    _handleMessageChanged(question);
    unawaited(_sendMessage());
  }

  Future<void> _sendMessage() async {
    final message = _messageController.text.trim();
    if (message.isEmpty || _chatbotController.isSending) return;
    if (message.length > 2000) {
      AppNotice.show(
        context,
        'Pesan maksimal 2000 karakter.',
        type: AppNoticeType.error,
      );
      return;
    }
    final pending = _chatbotController.sendMessage(message);
    _messageController.clear();
    await _handleReply(pending);
  }

  Future<void> _handleReply(Future<bool> pending) async {
    _scrollToEnd();
    final sent = await pending;
    if (mounted && sent) {
      _scrollToEnd();
      if (_chatbotController.messages.isNotEmpty &&
          _chatbotController.messages.last.failed) {
        AppNotice.show(
          context,
          'Boo belum bisa menjawab. Ketuk Coba lagi untuk mengulang.',
          type: AppNoticeType.error,
        );
      }
    }
  }

  Future<void> _copyMessage(ChatMessage message) async {
    await Clipboard.setData(ClipboardData(text: message.content));
    if (mounted) AppNotice.show(context, 'Teks disalin.');
  }

  Future<void> _editMessage(ChatMessage message) async {
    final formKey = GlobalKey<FormState>();
    var draft = message.content;
    final edited = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Edit pesan'),
        content: Form(
          key: formKey,
          child: TextFormField(
            initialValue: message.content,
            autofocus: true,
            minLines: 1,
            maxLines: 5,
            maxLength: 2000,
            onChanged: (value) => draft = value.trim(),
            validator: (value) => value == null || value.trim().isEmpty
                ? 'Isi pesan terlebih dahulu.'
                : null,
            decoration: const InputDecoration(labelText: 'Pesan'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Batal'),
          ),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, draft);
              }
            },
            child: const Text('Kirim ulang'),
          ),
        ],
      ),
    );
    if (mounted && edited != null) {
      await _handleReply(_chatbotController.editMessage(message, edited));
    }
  }

  void _retryMessage(ChatMessage message) {
    unawaited(_handleReply(_chatbotController.retryMessage(message)));
  }

  void _scrollToEnd() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _chatbotController,
      builder: (context, _) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.dark,
          systemNavigationBarColor: Colors.white,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
        child: Scaffold(
          resizeToAvoidBottomInset: true,
          backgroundColor: Colors.white,
          body: SafeArea(
            child: Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Column(
                  children: [
                    const _ChatbotHeader(),
                    Expanded(
                      child: _chatbotController.messages.isEmpty
                          ? const _ChatbotWelcome()
                          : _MessageList(
                              controller: _scrollController,
                              messages: _chatbotController.messages,
                              isSending: _chatbotController.isSending,
                              latestUserMessage:
                                  _chatbotController.latestUserMessage,
                              onCopy: _copyMessage,
                              onEdit: _editMessage,
                              onRetry: _retryMessage,
                            ),
                    ),
                    if (_chatbotController.faqNextPage != null)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: _chatbotController.isSending
                              ? null
                              : () => _sendSuggestedQuestion(
                                  'FAQ halaman ${_chatbotController.faqNextPage}',
                                ),
                          child: const Text('FAQ lainnya'),
                        ),
                      ),
                    if (_chatbotController.historyUnavailable)
                      const Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          'Riwayat belum dapat disimpan atau dimuat di perangkat ini.',
                        ),
                      ),
                    FutureBuilder<List<ChatSuggestion>>(
                      future: _suggestions,
                      builder: (context, snapshot) {
                        final items =
                            (snapshot.hasData && snapshot.data!.isNotEmpty)
                            ? snapshot.data!
                            : const [
                                ChatSuggestion(
                                  question: 'FAQ',
                                  source: 'faq-menu',
                                ),
                                ChatSuggestion(
                                  question: 'Apa saja layanan CleanGo?',
                                  source: 'knowledge',
                                ),
                                ChatSuggestion(
                                  question: 'Bagaimana cara booking?',
                                  source: 'knowledge',
                                ),
                                ChatSuggestion(
                                  question: 'Bagaimana cara pembayaran?',
                                  source: 'knowledge',
                                ),
                                ChatSuggestion(
                                  question: 'Cek status pesanan',
                                  source: 'knowledge',
                                ),
                              ];
                        return _HorizontalSuggestionChips(
                          suggestions: items,
                          onSelected: _sendSuggestedQuestion,
                        );
                      },
                    ),
                    _ChatInput(
                      controller: _messageController,
                      hasMessage:
                          _chatbotController.hasMessage &&
                          !_chatbotController.isSending,
                      onChanged: _handleMessageChanged,
                      onSend: _sendMessage,
                      onImage: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const ChatImagePage(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _ChatbotHeader extends StatelessWidget {
  const _ChatbotHeader();

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
      child: SizedBox(
        height: 48,
        child: Row(
          children: [
            _HeaderBackButton(onTap: () => Navigator.maybePop(context)),
            const Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ChatbotIcon(size: 32),
                  SizedBox(width: 9),
                  Text(
                    'Boo · CS AI',
                    style: TextStyle(
                      color: AppColors.heading,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      height: 1.3,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox.square(dimension: 40),
          ],
        ),
      ),
    );
  }
}

class _HeaderBackButton extends StatelessWidget {
  const _HeaderBackButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Kembali',
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 1,
        shadowColor: const Color(0x14000000),
        child: InkWell(
          onTap: onTap,
          customBorder: const CircleBorder(),
          child: SizedBox.square(
            dimension: 40,
            child: Center(
              child: SvgPicture.asset(
                'assets/icons/back.svg',
                width: 16,
                height: 16,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HorizontalSuggestionChips extends StatelessWidget {
  const _HorizontalSuggestionChips({
    required this.suggestions,
    required this.onSelected,
  });
  final List<ChatSuggestion> suggestions;
  final ValueChanged<String> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 48,
    child: ListView.separated(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      scrollDirection: Axis.horizontal,
      itemCount: suggestions.length,
      separatorBuilder: (_, _) => const SizedBox(width: 8),
      itemBuilder: (context, index) {
        final item = suggestions[index];
        return ActionChip(
          label: Text(
            item.question,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          onPressed: () => onSelected(item.question),
        );
      },
    ),
  );
}

class _ChatbotWelcome extends StatelessWidget {
  const _ChatbotWelcome();

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final topSpace = math.max(50.0, constraints.maxHeight * 0.17);
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              children: [
                SizedBox(height: topSpace),
                const ChatbotIcon(size: 80),
                const SizedBox(height: 30),
                ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 310),
                  child: const Text.rich(
                    TextSpan(
                      text: 'Hai, saya Boo, Customer Service AI dari ',
                      children: [
                        TextSpan(
                          text: 'CleanGo',
                          style: TextStyle(
                            color: AppColors.primaryAction,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextSpan(
                          text: '. Saya siap membantu layanan, booking, dan kendala Anda. Ada yang bisa saya bantu?',
                        ),
                      ],
                    ),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: AppColors.slate600,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                      height: 1.55,
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _MessageList extends StatelessWidget {
  const _MessageList({
    required this.controller,
    required this.messages,
    required this.isSending,
    required this.latestUserMessage,
    required this.onCopy,
    required this.onEdit,
    required this.onRetry,
  });

  final ScrollController controller;
  final List<ChatMessage> messages;
  final bool isSending;
  final ChatMessage? latestUserMessage;
  final ValueChanged<ChatMessage> onCopy;
  final ValueChanged<ChatMessage> onEdit;
  final ValueChanged<ChatMessage> onRetry;

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      controller: controller,
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(18, 22, 18, 18),
      itemCount: messages.length + (isSending ? 1 : 0),
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (context, index) {
        if (index == messages.length) {
          return const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'Boo sedang mengetik…',
              semanticsLabel: 'Boo sedang menyiapkan jawaban',
            ),
          );
        }
        final message = messages[index];
        final canEdit = !isSending && message == latestUserMessage;
        final retryTarget =
            !isSending &&
                index > 0 &&
                index == messages.length - 1 &&
                !message.isUser &&
                messages[index - 1] == latestUserMessage
            ? latestUserMessage
            : null;
        return Align(
          alignment: message.isUser
              ? Alignment.centerRight
              : Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.76,
            ),
            child: Column(
              crossAxisAlignment: message.isUser
                  ? CrossAxisAlignment.end
                  : CrossAxisAlignment.start,
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: message.isUser
                        ? AppColors.primaryAction
                        : AppColors.slate100,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(18),
                      topRight: Radius.circular(18),
                      bottomLeft: Radius.circular(18),
                      bottomRight: Radius.circular(5),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 15,
                      vertical: 11,
                    ),
                    child: Text(
                      message.content,
                      style: TextStyle(
                        color: message.isUser
                            ? Colors.white
                            : AppColors.slate900,
                        fontSize: 14,
                        fontWeight: FontWeight.w500,
                        height: 1.45,
                      ),
                    ),
                  ),
                ),
                Wrap(
                  alignment: message.isUser
                      ? WrapAlignment.end
                      : WrapAlignment.start,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    IconButton(
                      tooltip: 'Salin teks',
                      icon: const Icon(Icons.content_copy),
                      iconSize: 18,
                      color: AppColors.slate600,
                      onPressed: () => onCopy(message),
                    ),
                    if (canEdit)
                      IconButton(
                        tooltip: 'Edit pesan',
                        icon: const Icon(Icons.edit),
                        iconSize: 18,
                        color: AppColors.slate600,
                        onPressed: () => onEdit(message),
                      ),
                    if (retryTarget != null && message.failed)
                      TextButton.icon(
                        onPressed: () => onRetry(retryTarget),
                        icon: const Icon(Icons.loop, size: 18),
                        label: const Text('Coba lagi'),
                      )
                    else if (retryTarget != null)
                      IconButton(
                        tooltip: 'Coba lagi',
                        icon: const Icon(Icons.loop),
                        iconSize: 18,
                        color: AppColors.slate600,
                        onPressed: () => onRetry(retryTarget),
                      ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _ChatInput extends StatelessWidget {
  const _ChatInput({
    required this.controller,
    required this.hasMessage,
    required this.onChanged,
    required this.onSend,
    required this.onImage,
  });

  final TextEditingController controller;
  final bool hasMessage;
  final ValueChanged<String> onChanged;
  final VoidCallback onSend;
  final VoidCallback onImage;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        padding: const EdgeInsets.fromLTRB(16, 5, 6, 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: AppColors.slate200),
          boxShadow: const [
            BoxShadow(
              color: Color(0x14000000),
              offset: Offset(0, 4),
              blurRadius: 12,
            ),
          ],
        ),
        child: Row(
          children: [
            IconButton(
              tooltip: 'Analisis foto dengan Boo',
              onPressed: onImage,
              icon: const Icon(Icons.image_outlined),
            ),
            Expanded(
              child: TextField(
                controller: controller,
                onChanged: onChanged,
                onSubmitted: (_) => onSend(),
                textInputAction: TextInputAction.send,
                style: const TextStyle(
                  color: AppColors.slate900,
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                ),
                decoration: const InputDecoration(
                  isDense: true,
                  border: InputBorder.none,
                  hintText: 'Masukkan pesan ....',
                  hintStyle: TextStyle(
                    color: AppColors.slate400,
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Semantics(
              button: true,
              label: 'Kirim pesan',
              child: Material(
                color: AppColors.primaryAction,
                shape: const CircleBorder(),
                child: InkWell(
                  onTap: hasMessage ? onSend : null,
                  customBorder: const CircleBorder(),
                  child: SizedBox.square(
                    dimension: 40,
                    child: Icon(
                      Icons.send_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
