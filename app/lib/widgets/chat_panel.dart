import 'dart:io';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/project_provider.dart';
import '../services/ai_service.dart';
import '../services/claude_code_service.dart';
import '../services/gemini_service.dart';

enum AiProvider { claude, gemini }

extension AiProviderExtension on AiProvider {
  String get displayName => name[0].toUpperCase() + name.substring(1);

  AiService get service {
    switch (this) {
      case AiProvider.claude:
        return _claudeService;
      case AiProvider.gemini:
        return _geminiService;
    }
  }

  String get description {
    switch (this) {
      case AiProvider.claude:
        return 'Claude Code not found or not logged in.\n'
            'Make sure Claude Code is installed, then click Login.';
      case AiProvider.gemini:
        return 'Enter your Google AI API key. '
            'Get one at aistudio.google.com/app/apikey.';
    }
  }

  String get apiKeyHint {
    switch (this) {
      case AiProvider.claude:
        return ''; // Claude uses CLI auth, not an API key
      case AiProvider.gemini:
        return 'AIza...';
    }
  }

  String get connectPrompt {
    switch (this) {
      case AiProvider.claude:
        return 'Connect Claude Code to ask questions\nabout this project';
      case AiProvider.gemini:
        return 'Connect Gemini to ask questions\nabout this project';
    }
  }

  String get hintText {
    switch (this) {
      case AiProvider.claude:
        return 'Ask Claude about your project…';
      case AiProvider.gemini:
        return 'Ask Gemini about your project…';
    }
  }

  IconData get icon {
    switch (this) {
      case AiProvider.claude:
        return Icons.smart_toy;
      case AiProvider.gemini:
        return Icons.auto_awesome;
    }
  }
}

// Singleton instances shared across the app
final _claudeService = ClaudeCodeService();
final _geminiService = GeminiService();

class ChatMessage {
  final String text;
  final bool isUser;
  ChatMessage({required this.text, required this.isUser});
}

class ChatPanel extends StatefulWidget {
  const ChatPanel({super.key});

  @override
  State<ChatPanel> createState() => _ChatPanelState();
}

class _ChatPanelState extends State<ChatPanel> {
  final _controller = TextEditingController();
  final _scrollController = ScrollController();
  final List<ChatMessage> _messages = [];
  AiProvider _selectedProvider = AiProvider.claude;
  bool _isSending = false;
  bool _isReady = false;
  final _apiKeyController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    await _claudeService.isAuthenticated;
    await _geminiService.isAuthenticated;
    if (mounted) {
      setState(() {
        _isReady = true;
        if (_geminiService.isAuthenticatedSync) {
          _selectedProvider = AiProvider.gemini;
        }
      });
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _scrollController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  AiService get _activeService => _selectedProvider.service;

  bool get _isAuthenticated => _activeService.isAuthenticatedSync;

  Future<void> _showApiKeyDialog() async {
    _apiKeyController.clear();
    final provider = _selectedProvider;
    await showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Connect to ${provider.displayName}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(provider.description, style: const TextStyle(fontSize: 13)),
            const SizedBox(height: 12),
            TextField(
              controller: _apiKeyController,
              obscureText: true,
              decoration: InputDecoration(
                labelText: 'API Key',
                hintText: provider.apiKeyHint,
                border: const OutlineInputBorder(),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => provider.service.openApiKeyPage(),
            child: const Text('Get Key'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final key = _apiKeyController.text.trim();
              if (key.isNotEmpty) {
                await provider.service.saveApiKey(key);
                if (ctx.mounted) {
                  Navigator.pop(ctx);
                  if (mounted) setState(() {});
                }
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  Future<void> _disconnect() async {
    await _activeService.clearApiKey();
    setState(() {
      _messages.clear();
    });
  }

  Future<void> _send() async {
    final text = _controller.text.trim();
    if (text.isEmpty || _isSending) return;

    final provider = context.read<ProjectProvider>();
    final systemContext = AiService.buildContext(
      projectName: provider.currentProject?.name ?? 'Project',
      windowStart: provider.filterWindowStart,
      windowEnd: provider.filterWindowEnd,
      tasks: provider.filteredTasks,
      members: provider.currentResources,
    );

    setState(() {
      _messages.add(ChatMessage(text: text, isUser: true));
      _isSending = true;
    });
    _controller.clear();
    _scrollToBottom();

    try {
      final reply = await _activeService.sendMessage(
        userMessage: text,
        systemContext: systemContext,
      );
      if (mounted) {
        setState(() {
          _messages.add(ChatMessage(text: reply, isUser: false));
        });
        _scrollToBottom();
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _messages.add(
              ChatMessage(text: 'Error: ${e.toString()}', isUser: false));
        });
      }
    } finally {
      if (mounted) setState(() => _isSending = false);
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 300,
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: Theme.of(context).dividerColor),
        ),
        color: Theme.of(context).colorScheme.surface,
      ),
      child: Column(
        children: [
          _buildHeader(),
          if (!_isReady)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (!_isAuthenticated)
            _buildConnectPrompt()
          else ...[
            Expanded(child: _buildMessageList()),
            _buildInput(),
          ],
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      height: 48,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerHighest,
        border:
            Border(bottom: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Row(
        children: [
          Icon(_selectedProvider.icon,
              size: 18, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 8),
          PopupMenuButton<AiProvider>(
            initialValue: _selectedProvider,
            onSelected: (p) => setState(() => _selectedProvider = p),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_selectedProvider.displayName,
                    style:
                        const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                const Icon(Icons.arrow_drop_down, size: 16),
              ],
            ),
            itemBuilder: (_) => [
              _providerMenuItem(AiProvider.claude),
              _providerMenuItem(AiProvider.gemini),
            ],
          ),
          const Spacer(),
          if (_isAuthenticated && _selectedProvider != AiProvider.claude)
            IconButton(
              icon: const Icon(Icons.logout, size: 16),
              onPressed: _disconnect,
              tooltip: 'Disconnect',
            ),
        ],
      ),
    );
  }

  PopupMenuItem<AiProvider> _providerMenuItem(AiProvider provider) {
    final authenticated = provider.service.isAuthenticatedSync;
    return PopupMenuItem(
      value: provider,
      child: Row(
        children: [
          Icon(provider.icon, size: 16),
          const SizedBox(width: 8),
          Text(provider.displayName),
          if (authenticated)
            const Padding(
              padding: EdgeInsets.only(left: 6),
              child: Icon(Icons.check, size: 14, color: Colors.green),
            ),
        ],
      ),
    );
  }

  Widget _buildConnectPrompt() {
    final isClaude = _selectedProvider == AiProvider.claude;
    return Expanded(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.link_off,
                  size: 48, color: Theme.of(context).colorScheme.outline),
              const SizedBox(height: 16),
              Text(
                _selectedProvider.connectPrompt,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 13),
              ),
              const SizedBox(height: 16),
              if (isClaude) ...[
                FilledButton.icon(
                  onPressed: _launchClaudeLogin,
                  icon: const Icon(Icons.open_in_browser, size: 16),
                  label: const Text('Login'),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: _retryAuth,
                  child: const Text('Retry'),
                ),
              ] else
                FilledButton.icon(
                  onPressed: _showApiKeyDialog,
                  icon: const Icon(Icons.key, size: 16),
                  label: const Text('Connect'),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _launchClaudeLogin() async {
    bool started = false;
    try {
      await Process.run('claude', ['login']);
      started = true;
    } catch (_) {
      try {
        await Process.run('claude.cmd', ['login']);
        started = true;
      } catch (_) {}
    }
    if (!started && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Claude Code not found. Please install it first.'),
        ),
      );
    }
  }

  Future<void> _retryAuth() async {
    setState(() => _isReady = false);
    await _claudeService.isAuthenticated;
    await _geminiService.isAuthenticated;
    if (!mounted) return;
    setState(() => _isReady = true);
    if (!_isAuthenticated) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Not authenticated. Complete browser login and retry.'),
        ),
      );
    }
  }

  Widget _buildMessageList() {
    if (_messages.isEmpty) {
      return Center(
        child: Text(
          _selectedProvider.hintText,
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
      );
    }
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.all(8),
      itemCount: _messages.length,
      itemBuilder: (_, i) => _MessageBubble(message: _messages[i]),
    );
  }

  Widget _buildInput() {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Theme.of(context).dividerColor)),
      ),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _controller,
              minLines: 1,
              maxLines: 3,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: _selectedProvider.hintText,
                hintStyle: const TextStyle(fontSize: 13),
                border: const OutlineInputBorder(),
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                isDense: true,
              ),
              onSubmitted: (_) => _send(),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: _isSending
                ? const SizedBox(
                    width: 16, height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.send, size: 18),
            onPressed: _isSending ? null : _send,
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  const _MessageBubble({required this.message});

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment:
          message.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 3),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
        constraints: const BoxConstraints(maxWidth: 240),
        decoration: BoxDecoration(
          color: message.isUser
              ? Theme.of(context).colorScheme.primaryContainer
              : Theme.of(context).colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(message.text, style: const TextStyle(fontSize: 12)),
      ),
    );
  }
}
