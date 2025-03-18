import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/chat.dart';
import 'package:uni_hub/components/notification_model.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/services/fcm.dart';

import '../events/event_page_loader.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String otherUsername;
  final String? otherUserId;

  const ChatScreen({
    super.key,
    required this.chatId,
    required this.otherUsername,
    this.otherUserId,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  late final TextEditingController _messageController;
  late final ScrollController _scrollController;
  late final ValueNotifier<bool> _isLoading;
  final String _currentUserId = FirebaseAuth.instance.currentUser!.uid;
  final ChatCollection _chatCollection = ChatCollection();
  bool _canSendMessage = true;
  List<Map<String, dynamic>> _messages = [];
  static const int _batchSize = 20;
  bool _isFetchingMore = false;
  DocumentSnapshot? _lastDoc;

  @override
  void initState() {
    super.initState();
    _messageController = TextEditingController();
    _scrollController = ScrollController();
    _isLoading = ValueNotifier(false);
    _scrollController.addListener(_scrollListener);
    _initializeChat();
  }

  void _initializeChat() {
    _checkCanSendMessage();
    _markAsRead();
    _scrollToBottom();
  }

  void _scrollListener() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 200 &&
        !_isFetchingMore) {
      _fetchMoreMessages();
    }
  }

  Future<void> _checkCanSendMessage() async {
    try {
      final chatDoc =
          await _chatCollection.chatCollection.doc(widget.chatId).get();
      if (!chatDoc.exists) return;

      final participants = List<String>.from(chatDoc['participants'])..sort();
      final otherUserId = participants.firstWhere((id) => id != _currentUserId);

      final appManagersSnapshot =
          await FirebaseFirestore.instance.collection('appManagers').get();
      final appManagerIds =
          appManagersSnapshot.docs.map((doc) => doc.id).toSet();

      setState(() => _canSendMessage = !appManagerIds.contains(otherUserId));
    } catch (e) {
      debugPrint('Error checking send permission: $e');
    }
  }

  Future<void> _sendMessage() async {
    final text = _messageController.text.trim();
    if (!_canSendMessage || text.isEmpty || _isLoading.value) return;

    _isLoading.value = true;
    try {
      _messageController.clear();
      final senderName =
          await StudentUsersCollection().getUsername(_currentUserId);
      await _chatCollection.sendMessage(
        chatId: widget.chatId,
        senderId: _currentUserId,
        senderName: senderName,
        text: text,
      );
      await _sendNotification(text);
      _scrollToBottom();
    } catch (e) {
      _showErrorMessage('Failed to send message');
    } finally {
      _isLoading.value = false;
    }
  }

  Future<void> _sendNotification(String text) async {
    if (!_canSendMessage) return;
    try {
      final receiverIds =
          await _chatCollection.getReceiverIds(widget.chatId, _currentUserId);
      if (receiverIds.isEmpty) return;

      final clubDoc = await FirebaseFirestore.instance
          .collection('clubs')
          .doc(widget.chatId)
          .get();
      final isGroupChat = clubDoc.exists;
      final notificationTitle = isGroupChat
          ? 'You have received a text message in ${clubDoc.data()?['clubName'] ?? 'Unknown Club'} group'
          : 'Message from ${await StudentUsersCollection().getUsername(_currentUserId)}';

      final notificationTasks = <Future>[];
      final fcmTasks = <Future>[];
      final receiverTokens = await _chatCollection.getReceiverFcmTokens(
          widget.chatId, _currentUserId);

      for (final receiverId in receiverIds) {
        final notificationDocRef =
            FirebaseFirestore.instance.collection('notifications').doc();
        notificationTasks.add(NotificationModel.addNotification(
          NotificationModel(
            notificationID: notificationDocRef.id,
            senderId: _currentUserId,
            receiverId: receiverId,
            type: 'text_message',
            timestamp: DateFormat('MMM d, yyyy, h:mm a').format(DateTime.now()),
            message: notificationTitle,
            isRead: false,
          ),
        ));

        if (receiverTokens.containsKey(receiverId)) {
          fcmTasks.add(FCMService().sendNotificationViaFCM(
            receiverTokens[receiverId]!,
            notificationTitle,
            text,
            {
              'type': 'text_message',
              'chatId': widget.chatId,
              'senderId': _currentUserId
            },
          ));
        }
      }

      await Future.wait([...notificationTasks, ...fcmTasks]);
    } catch (e) {
      debugPrint('Failed to send notification: $e');
    }
  }

  void _showErrorMessage(String message) {
    Fluttertoast.showToast(
      msg: message,
      backgroundColor: Theme.of(context).colorScheme.errorContainer,
    );
  }

  Future<void> _markAsRead() async {
    try {
      await NotificationModel.deleteMessageNotifications(
          _currentUserId, widget.otherUserId ?? '');
    } catch (e) {
      debugPrint('Error marking as read: $e');
    }
  }

  void _scrollToBottom() {
    if (_scrollController.hasClients) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _scrollController.animateTo(
          0.0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      });
    }
  }

  Future<void> _fetchMoreMessages() async {
    if (_isFetchingMore || _lastDoc == null) return;
    _isFetchingMore = true;

    try {
      final query = _chatCollection.chatCollection
          .doc(widget.chatId)
          .collection('messages')
          .orderBy('timestamp', descending: true)
          .startAfterDocument(_lastDoc!)
          .limit(_batchSize);

      final snapshot = await query.get();
      final newDocs = snapshot.docs;

      if (newDocs.isNotEmpty) {
        final newMessages = newDocs.map((doc) {
          final data = doc.data();
          data['msgId'] = doc.id;
          return data;
        }).toList();

        setState(() {
          _messages.addAll(newMessages);
          _lastDoc = newDocs.last;
        });
      }
    } catch (e) {
      debugPrint('Error fetching more messages: $e');
    } finally {
      _isFetchingMore = false;
    }
  }

  void _updateMessages(List<QueryDocumentSnapshot> newDocs) {
    final newMessages = newDocs.map((doc) {
      final data = doc.data() as Map<String, dynamic>;
      data['msgId'] = doc.id;
      return data;
    }).toList();

    final uniqueMessages = newMessages
        .where((msg) => !_messages.any((m) => m['msgId'] == msg['msgId']))
        .toList();
    if (uniqueMessages.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        setState(() {
          _messages = [...uniqueMessages, ..._messages]..sort((a, b) =>
              (b['timestamp'] as Timestamp)
                  .compareTo(a['timestamp'] as Timestamp));
          _lastDoc = newDocs.last; // Update _lastDoc for pagination
        });
      });
    }
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.removeListener(_scrollListener);
    _scrollController.dispose();
    _isLoading.dispose();
    _markAsRead();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.otherUsername)),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<QuerySnapshot>(
                stream: _chatCollection.chatCollection
                    .doc(widget.chatId)
                    .collection('messages')
                    .orderBy('timestamp', descending: true)
                    .limit(_batchSize)
                    .snapshots(),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting &&
                      _messages.isEmpty) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (!snapshot.hasData || snapshot.data!.docs.isEmpty) {
                    return const Center(child: Text('No messages yet'));
                  }

                  if (snapshot.hasData) {
                    if (_messages.isEmpty) {
                      _messages = snapshot.data!.docs.map((doc) {
                        final data = doc.data() as Map<String, dynamic>;
                        data['msgId'] = doc.id;
                        return data;
                      }).toList();
                      _lastDoc = snapshot.data!.docs.last;
                    } else {
                      _updateMessages(snapshot.data!.docs);
                    }
                  }

                  return ListView.builder(
                    reverse: true,
                    controller: _scrollController,
                    itemCount: _messages.length + (_isFetchingMore ? 1 : 0),
                    itemBuilder: (context, index) {
                      if (index == _messages.length) {
                        return const Padding(
                          padding: EdgeInsets.all(8.0),
                          child: Center(child: CircularProgressIndicator()),
                        );
                      }

                      final message = _messages[index];
                      final isMe = message['senderId'] == _currentUserId;
                      final timestamp =
                          (message['timestamp'] as Timestamp?)?.toDate();
                      final text = message['text'] ?? '';
                      final senderName = message['senderName'] ?? 'Unknown';
                      final msgId = message['msgId'] as String;

                      // Determine if date header should be shown (like WhatsApp)
                      bool showDateHeader = false;
                      if (index == _messages.length - 1) {
                        showDateHeader =
                            true; // Always show for the oldest message in view
                      } else {
                        final prevMessage = _messages[index + 1];
                        final prevTimestamp =
                            (prevMessage['timestamp'] as Timestamp?)?.toDate();
                        if (timestamp != null && prevTimestamp != null) {
                          final currentDate =
                              DateFormat('MMM dd, yyyy').format(timestamp);
                          final prevDate =
                              DateFormat('MMM dd, yyyy').format(prevTimestamp);
                          showDateHeader = currentDate != prevDate;
                        }
                      }

                      return Column(
                        children: [
                          if (showDateHeader && timestamp != null)
                            Padding(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 8.0),
                              child: Text(
                                DateFormat('MMM dd, yyyy').format(timestamp),
                                style: TextStyle(
                                  fontSize: 12,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ),
                          _buildMessageBubble(context, text, timestamp, isMe,
                              msgId, senderName),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            _buildMessageInput(),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageInput() {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(
                hintText: _canSendMessage
                    ? 'Type a message...'
                    : 'Cannot send messages to App Managers',
                hintStyle: const TextStyle(fontSize: 16),
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(20),
                  borderSide: BorderSide.none,
                ),
                enabled: _canSendMessage,
              ),
              enabled: _canSendMessage,
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<bool>(
            valueListenable: _isLoading,
            builder: (context, isLoading, _) => IconButton(
              icon: const Icon(Icons.send),
              hoverColor: Colors.blueGrey,
              color: isLoading || !_canSendMessage
                  ? Colors.grey
                  : Theme.of(context).colorScheme.primary,
              onPressed: _canSendMessage && !isLoading ? _sendMessage : null,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMessageBubble(
    BuildContext context,
    String text,
    DateTime? timestamp,
    bool isMe,
    String msgId,
    String senderName,
  ) {
    final displayName = senderName.replaceFirst('App Manager-', '');
    final isAppManager = senderName.startsWith('App Manager-');
    final linkPattern = RegExp(r'unihub://event/[^\s]+');
    final linkMatch = linkPattern.firstMatch(text);

    Widget messageContent = linkMatch != null
        ? _buildRichText(context, text, linkMatch, isMe)
        : Text(
            text,
            style: TextStyle(color: isMe ? Colors.white : Colors.black87),
          );

    Widget bubble = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.75),
          child: Container(
            padding: const EdgeInsets.all(12.0),
            decoration: BoxDecoration(
              color: isMe
                  ? Theme.of(context).colorScheme.primary
                  : isAppManager
                      ? Colors.orange[100]!
                      : Colors.grey[300]!,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(12),
                topRight: const Radius.circular(12),
                bottomLeft: Radius.circular(isMe ? 12 : 0),
                bottomRight: Radius.circular(isMe ? 0 : 12),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(2, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment:
                  isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (!isMe)
                  Text(
                    displayName,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isAppManager ? Colors.orange : Colors.black54,
                    ),
                  ),
                messageContent,
                const SizedBox(height: 4),
                if (timestamp != null)
                  Text(
                    DateFormat('hh:mm a').format(timestamp),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: isMe
                              ? Theme.of(context)
                                  .colorScheme
                                  .onPrimary
                                  .withOpacity(0.7)
                              : Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withOpacity(0.7),
                        ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );

    return isMe
        ? Dismissible(
            key: Key(msgId),
            direction: DismissDirection.endToStart,
            background: Container(
              color: Colors.red,
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.symmetric(horizontal: 16.0),
              child: const Icon(Icons.delete, color: Colors.white),
            ),
            confirmDismiss: (_) => _showDeleteConfirmation(context, msgId),
            onDismissed: (_) {
              setState(() {
                _messages.removeWhere((msg) => msg['msgId'] == msgId);
              });
            },
            child: bubble,
          )
        : bubble;
  }

// Add this method to _ChatScreenState if not already present
  Future<bool?> _showDeleteConfirmation(BuildContext context, String msgId) {
    return showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text("Delete Message"),
        content: const Text("Are you sure you want to delete this message?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text("Cancel"),
          ),
          TextButton(
            onPressed: () async {
              try {
                await _chatCollection.deleteMessage(
                    chatId: widget.chatId, messageId: msgId);
                debugPrint('Message deleted: $msgId');
              } catch (e) {
                debugPrint('Error deleting message: $e');
                _showErrorMessage('Failed to delete message');
              }
              Navigator.pop(context, true);
            },
            child: const Text("Delete", style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  Widget _buildRichText(
      BuildContext context, String text, RegExpMatch linkMatch, bool isMe) {
    final beforeLink = text.substring(0, linkMatch.start);
    final linkText = text.substring(linkMatch.start, linkMatch.end);
    final afterLink = text.substring(linkMatch.end);

    return RichText(
      text: TextSpan(
        style: TextStyle(color: isMe ? Colors.white : Colors.black87),
        children: [
          TextSpan(text: beforeLink),
          TextSpan(
            text: linkText,
            style: const TextStyle(
                color: Colors.blue, decoration: TextDecoration.underline),
            recognizer: TapGestureRecognizer()
              ..onTap = () {
                final uri = Uri.parse(linkText);
                final eventId = uri.pathSegments.lastOrNull;
                if (eventId != null) {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                        builder: (_) => EventPageLoader(eventId: eventId)),
                  );
                }
              },
          ),
          TextSpan(text: afterLink),
        ],
      ),
    );
  }
}
