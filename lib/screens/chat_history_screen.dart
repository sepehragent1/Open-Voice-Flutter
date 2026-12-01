import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/signaling_service.dart';

class ChatHistoryScreen extends StatelessWidget {
  const ChatHistoryScreen({required this.roomName, required this.isHost, required this.onRehost, super.key});
  final String roomName;
  final bool isHost;
  final VoidCallback onRehost;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: Text('$roomName (offline)')),
      body: FutureBuilder<List<ChatMessage>>(
        future: context.read<SignalingService>().loadRoomHistorySnapshot(roomName),
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) return const Center(child: CircularProgressIndicator());
          final messages = snapshot.data ?? const <ChatMessage>[];
          return Column(
            children: [
              MaterialBanner(
                backgroundColor: colorScheme.surfaceContainerHighest,
                content: const Text('Waiting for the host to come online. History is read-only.'),
                leading: Icon(Icons.wifi_off_rounded, color: colorScheme.onSurfaceVariant),
                actions: [if (isHost) TextButton(onPressed: onRehost, child: const Text('Re-host'))],
              ),
              Expanded(
                child: messages.isEmpty
                    ? const Center(child: Text('No history available'))
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: messages.length,
                        itemBuilder: (context, index) {
                          final message = messages[index];
                          return ListTile(
                            leading: const Icon(Icons.lock_outline_rounded, size: 18),
                            title: Text(message.senderName),
                            subtitle: Text(message.text),
                          );
                        },
                      ),
              ),
            ],
          );
        },
      ),
    );
  }
}
