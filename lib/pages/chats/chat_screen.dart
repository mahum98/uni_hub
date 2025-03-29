import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/chat.dart';
import 'package:uni_hub/components/notification_model.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/services/fcm.dart';

import 'base_chat_screen.dart';

class ChatScreen extends BaseChatScreen {
  final String otherUsername;
  final String otherUserId;

  const ChatScreen({
    super.key,
    required super.chatId,
    required this.otherUsername,
    required this.otherUserId,
  });

  @override
  State<ChatScreen> createState() => _IndividualChatScreenState();
}

class _IndividualChatScreenState extends BaseChatScreenState<ChatScreen> {
  final String _currentUserId = FirebaseAuth.instance.currentUser!.uid;
  bool _canSendMessage = true;

  @override
  void initializeChat() {
    super.initializeChat();
    _checkCanSendMessage();
    _markAsRead();
  }

  Future<void> _checkCanSendMessage() async {
    try {
      final chatDoc =
          await ChatCollection().chatCollection.doc(widget.chatId).get();
      if (!chatDoc.exists) return;

      final appManagersSnapshot =
          await FirebaseFirestore.instance.collection('appManagers').get();
      final appManagerIds =
          appManagersSnapshot.docs.map((doc) => doc.id).toSet();

      setState(
          () => _canSendMessage = !appManagerIds.contains(widget.otherUserId));
    } catch (e) {
      debugPrint('Error checking send permission: $e');
    }
  }

  Future<void> _markAsRead() async {
    try {
      await NotificationModel.deleteMessageNotifications(
          _currentUserId, widget.otherUserId);
    } catch (e) {
      debugPrint('Error marking as read: $e');
    }
  }

  @override
  Future<void> sendNotification(String currentUserId, String text) async {
    if (!_canSendMessage) return;
    try {
      final senderName =
          await StudentUsersCollection().getUsername(currentUserId);
      final notificationTitle = 'Message from $senderName';
      final receiverToken =
          await StudentUsersCollection().getFcmToken(widget.otherUserId);

      await Future.wait([
        NotificationModel.addNotification(
          NotificationModel(
            notificationID:
                FirebaseFirestore.instance.collection('notifications').doc().id,
            senderId: currentUserId,
            receiverId: widget.otherUserId,
            type: 'text_message',
            timestamp: DateFormat('MMM d, yyyy, h:mm a').format(DateTime.now()),
            message: notificationTitle,
            isRead: false,
            payload: {
              'chatId': widget.chatId,
              'senderName': senderName,
              'isGroupChat': false,
            },
          ),
        ),
        if (receiverToken.isNotEmpty)
          FCMService().sendNotificationViaFCM(
            receiverToken,
            notificationTitle,
            text,
            {
              'type': 'text_message',
              'chatId': widget.chatId,
              'senderId': currentUserId,
            },
          ),
      ]);
    } catch (e) {
      debugPrint('Failed to send notification: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.otherUsername)),
      body: SafeArea(
        child: Column(
          children: [
            buildMessageList(_currentUserId, showSenderName: false),
            buildMessageInput(_canSendMessage, () async {
              final senderName =
                  await StudentUsersCollection().getUsername(_currentUserId);
              sendMessage(_currentUserId, senderName);
            }),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _markAsRead();
    super.dispose();
  }
}
