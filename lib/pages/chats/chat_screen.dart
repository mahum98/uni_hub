import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/notification_model.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/components/chat.dart';
import 'package:uni_hub/services/fcm.dart';
import '../events/event_page_loader.dart';

class ChatScreen extends StatefulWidget {
  final String chatId;
  final String otherUsername;
  final String? otherUserId;
  const ChatScreen({
    Key? key,
    required this.chatId,
    required this.otherUsername,
    this.otherUserId,
  }) : super(key: key);

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _messageController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<bool> _isLoading = ValueNotifier(false);
  final String currentUserId = FirebaseAuth.instance.currentUser!.uid;
  final ChatCollection chatCollection = ChatCollection();

  bool _canSendMessage = true; // Flag to determine if user can send messages

  @override
  void initState() {
    super.initState();
    _checkCanSendMessage(); // Check if user can send messages in this chat
    _markAsRead();
  }

  Future<void> _checkCanSendMessage() async {
    // Fetch the chat to check participants
    final chatDoc =
        await chatCollection.chatCollection.doc(widget.chatId).get();
    if (!chatDoc.exists) return;

    final participants = List<String>.from(chatDoc['participants'])..sort();
    final otherUserId = participants.firstWhere((id) => id != currentUserId);

    // Query appManagers to check if the other participant is an App Manager
    final appManagersSnapshot =
        await FirebaseFirestore.instance.collection('appManagers').get();
    final appManagerIds = appManagersSnapshot.docs.map((doc) => doc.id).toSet();

    setState(() {
      _canSendMessage = !appManagerIds.contains(
          otherUserId); // Disable sending if otherUserId is an App Manager
    });
  }

// room for DRY
  void _sendNotification(String text) async {
    if (!_canSendMessage) return; // Prevent notifications if user can’t send
    try {
      final receiverId =
          await chatCollection.getReceiverId(widget.chatId, currentUserId);
      final currentUserName =
          await StudentUsersCollection().getUsername(currentUserId);

      final notificationDocRef =
          FirebaseFirestore.instance.collection('notifications').doc();
      NotificationModel.addNotification(
        NotificationModel(
          notificationID: notificationDocRef.id,
          senderId: currentUserId,
          receiverId: receiverId,
          type: 'text_message',
          timestamp: DateFormat('MMM d, yyyy, h:mm a').format(DateTime.now()),
          message: 'Message from $currentUserName',
          isRead: false,
        ),
      );

      final receiverToken = await chatCollection.getReceiverFcmToken(
          widget.chatId, currentUserId);
      if (receiverToken.isNotEmpty) {
        await FCMService().sendNotificationViaFCM(
          receiverToken,
          'Message from $currentUserName',
          text,
          {
            'type': 'text_message',
            'chatId': widget.chatId,
            'senderId': currentUserId,
          },
        );
      }
    } catch (e) {
      print('Failed to send notification: $e');
    }
  }

  void _sendMessage() async {
    if (!_canSendMessage ||
        _messageController.text.trim().isEmpty ||
        _isLoading.value) return;

    _isLoading.value = true;
    try {
      final text = _messageController.text.trim();
      _messageController.clear();
      final senderName =
          await StudentUsersCollection().getUsername(currentUserId);
      await chatCollection.sendMessage(
        chatId: widget.chatId,
        senderId: currentUserId,
        senderName: senderName,
        text: text,
      );
      _sendNotification(text);
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.minScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    } catch (e) {
      _showErrorMessage('Failed to send message');
    } finally {
      _isLoading.value = false;
    }
  }

  void _showErrorMessage(String message) {
    Fluttertoast.showToast(
      msg: message,
      backgroundColor: Theme.of(context).colorScheme.errorContainer,
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    _isLoading.dispose();
    _markAsRead();
    super.dispose();
  }

  Future<void> _markAsRead() async {
    await NotificationModel.deleteMessageNotifications(
        currentUserId, widget.otherUserId ?? '');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.otherUsername),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: StreamBuilder<List<TextMessage>>(
                stream: chatCollection.getMessages(widget.chatId),
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return const Center(child: CircularProgressIndicator());
                  }

                  final messages = snapshot.data ?? [];
                  String? lastDate;

                  return ListView.builder(
                    reverse: true,
                    controller: _scrollController,
                    itemCount: messages.length,
                    itemBuilder: (context, index) {
                      final message = messages[index];
                      final isMe = message.senderId == currentUserId;
                      final messageDate =
                          DateFormat('MMM dd, yyyy').format(message.timestamp);
                      bool showDateHeader = lastDate != messageDate;
                      lastDate = messageDate;

                      return Column(
                        children: [
                          if (showDateHeader)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10),
                                  decoration: BoxDecoration(
                                    color:
                                        Theme.of(context).colorScheme.surface,
                                    borderRadius: const BorderRadius.all(
                                        Radius.circular(10)),
                                    boxShadow: [
                                      BoxShadow(
                                        color: Colors.black.withOpacity(0.1),
                                        blurRadius: 4,
                                        offset: const Offset(2, 2),
                                      ),
                                    ],
                                  ),
                                  child: Text(
                                    messageDate,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.grey,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          _buildMessageBubble(
                            context,
                            message.text,
                            message.timestamp,
                            isMe,
                            message.msgId,
                            message.senderName,
                          ),
                        ],
                      );
                    },
                  );
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(10.0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _messageController,
                      minLines: 1,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: _canSendMessage
                            ? "Type a message..."
                            : "Cannot send messages to App Manager",
                        hintStyle: const TextStyle(fontSize: 16),
                        filled: true,
                        fillColor: Theme.of(context).colorScheme.surface,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 16, vertical: 10),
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
                    builder: (context, isLoading, child) {
                      return CircleAvatar(
                        backgroundColor: isLoading
                            ? Colors.grey
                            : _canSendMessage
                                ? Theme.of(context).colorScheme.primary
                                : Colors.grey,
                        child: IconButton(
                          icon: const Icon(Icons.send),
                          color: Theme.of(context).colorScheme.onPrimary,
                          onPressed: _canSendMessage && !isLoading
                              ? _sendMessage
                              : null,
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMessageBubble(BuildContext context, String text,
      DateTime? timestamp, bool isMe, String msgId, String? senderName) {
    final displayName =
        senderName?.replaceFirst('App Manager-', '') ?? senderName ?? 'Unknown';
    final isAppManager = senderName?.startsWith('App Manager-') ?? false;

    // Regex to detect unihub://event/[eventID]
    final linkPattern = RegExp(r'unihub://event/[^\s]+');
    final linkMatch = linkPattern.firstMatch(text);

    Widget messageContent;
    if (linkMatch != null) {
      final beforeLink = text.substring(0, linkMatch.start);
      final linkText = text.substring(linkMatch.start, linkMatch.end);
      final afterLink = text.substring(linkMatch.end);

      messageContent = RichText(
        text: TextSpan(
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                color: isMe
                    ? Theme.of(context).colorScheme.onPrimary
                    : Theme.of(context).colorScheme.onSurface,
              ),
          children: [
            TextSpan(text: beforeLink),
            TextSpan(
              text: linkText,
              style: TextStyle(
                color: isMe
                    ? Theme.of(context).colorScheme.onPrimary.withOpacity(0.8)
                    : Theme.of(context).colorScheme.onSurface.withOpacity(0.8),
                decoration: TextDecoration.underline,
              ),
              recognizer: TapGestureRecognizer()
                ..onTap = () {
                  final uri = Uri.parse(linkText);
                  final eventId = uri.pathSegments.isNotEmpty
                      ? uri.pathSegments.last
                      : null;
                  if (eventId != null) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => EventPageLoader(eventId: eventId),
                      ),
                    );
                  }
                },
            ),
            TextSpan(text: afterLink),
          ],
        ),
      );
    } else {
      messageContent = Text(
        text,
        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: isMe
                  ? Theme.of(context).colorScheme.onPrimary
                  : Theme.of(context).colorScheme.onSurface,
            ),
      );
    }

    Widget msgBubble = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.75,
          ),
          child: Container(
            padding: const EdgeInsets.all(12.0),
            decoration: BoxDecoration(
              color: isMe
                  ? Theme.of(context).colorScheme.primary
                  : isAppManager
                      ? Colors.orange[100]!
                      : Theme.of(context).colorScheme.secondary,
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
                      color: isAppManager
                          ? Colors.orange
                          : Theme.of(context).disabledColor,
                    ),
                  ),
                messageContent, // Use the RichText or Text widget here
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
            onDismissed: (_) {},
            child: msgBubble,
          )
        : msgBubble;
  }

  Future<bool?> _showDeleteConfirmation(BuildContext context, String msgId) {
    return showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          title: const Text("Delete Message"),
          content: const Text("Are you sure you want to delete this message?"),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false), // Cancel
              child: const Text("Cancel"),
            ),
            TextButton(
              onPressed: () async {
                Navigator.of(context).pop(true); // Close the dialog
                await chatCollection.deleteMessage(
                    chatId: widget.chatId, messageId: msgId);
                print('msg deleted');
              },
              child: const Text("Delete"),
            ),
          ],
        );
      },
    );
  }
}
