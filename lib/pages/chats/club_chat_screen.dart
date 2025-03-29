import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/notification_model.dart';
import 'package:uni_hub/pages/clubs/members_list_page.dart';
import 'package:uni_hub/services/fcm.dart';

import '../../components/chat.dart';
import '../../components/user.dart';
import 'base_chat_screen.dart';

class ClubChatScreen extends BaseChatScreen {
  final String clubName;

  const ClubChatScreen({
    super.key,
    required super.chatId,
    required this.clubName,
  });

  @override
  State<ClubChatScreen> createState() => _ClubGroupChatScreenState();
}

class _ClubGroupChatScreenState extends BaseChatScreenState<ClubChatScreen> {
  final String _currentUserId = FirebaseAuth.instance.currentUser!.uid;

  @override
  Future<void> sendNotification(String currentUserId, String text) async {
    try {
      final receiverIds =
          await ChatCollection().getReceiverIds(widget.chatId, currentUserId);
      if (receiverIds.isEmpty) return;

      // final senderName = await StudentUsersCollection().getUsername(currentUserId);
      final notificationTitle =
          'You have received a text message in ${widget.clubName} group';

      // Create notification entries for each receiver, excluding the sender
      final notificationTasks = <Future>[];
      for (final receiverId in receiverIds) {
        if (receiverId == currentUserId) continue; // Skip the sender
        final notificationDocRef =
            FirebaseFirestore.instance.collection('notifications').doc();
        notificationTasks.add(NotificationModel.addNotification(
          NotificationModel(
            notificationID: notificationDocRef.id,
            senderId: currentUserId,
            receiverId: receiverId,
            type: 'text_message',
            timestamp: DateFormat('MMM d, yyyy, h:mm a').format(DateTime.now()),
            message: notificationTitle,
            isRead: false,
            payload: {
              'chatId': widget.chatId,
              'senderName': widget.clubName,
              'isGroupChat': true,
            },
          ),
        ));
      }

      // Send notification to the topic (all members subscribed to this chatId)
      final fcmTask = FCMService().sendNotificationToTopic(
        widget.chatId,
        notificationTitle,
        text,
        {
          'type': 'text_message',
          'chatId': widget.chatId,
          'senderId': currentUserId,
        },
      );

      await Future.wait([...notificationTasks, fcmTask]);
    } catch (e) {
      debugPrint('Failed to send notification: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.clubName),
        actions: [
          IconButton(
            icon: const Icon(Icons.group),
            onPressed: () {
              Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) =>
                        MembersListPage(clubID: widget.chatId),
                  ));
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            buildMessageList(_currentUserId, showSenderName: true),
            buildMessageInput(true, () async {
              final senderName =
                  await StudentUsersCollection().getUsername(_currentUserId);
              sendMessage(_currentUserId, senderName);
            }),
          ],
        ),
      ),
    );
  }
}
