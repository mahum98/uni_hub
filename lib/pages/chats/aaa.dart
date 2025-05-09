import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/chat.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/pages/events/event_page.dart';

abstract class BaseChatScreen extends StatefulWidget {
  final String chatId;

  const BaseChatScreen({super.key, required this.chatId});
}

abstract class BaseChatScreenState<T extends BaseChatScreen> extends State<T> {
  final TextEditingController _messageController = TextEditingController();

  @override
  void initState() {
    super.initState();
    initializeChat();
  }

  void initializeChat() {}

  Future<void> sendMessage(String senderId, String senderName) async {
    if (_messageController.text.trim().isEmpty) return;

    final text = _messageController.text.trim();
    await ChatCollection().sendMessage(
      chatId: widget.chatId,
      senderId: senderId,
      senderName: senderName,
      text: text,
    );

    await sendNotification(senderId, text);
    _messageController.clear();
  }

  Future<void> sendNotification(String currentUserId, String text) async {}

  Widget buildMessageList(String currentUserId, {required bool showSenderName}) {
    return Expanded(
      child: StreamBuilder<List<TextMessage>>(
        stream: ChatCollection().getMessages(widget.chatId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return const Center(child: Text('Error loading messages'));
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final messages = snapshot.data!;

          return ListView.builder(
            reverse: true,
            itemCount: messages.length,
            itemBuilder: (context, index) {
              final message = messages[index];
              final isMe = message.senderId == currentUserId;
              final messageText = message.text;

              // Check if the text is a deep link (e.g., unihub://event/{eventID})
              if (messageText.startsWith('unihub://event/')) {
                final eventId = messageText.split('/').last; // Extract eventID
                return _buildEventCardFromDeepLink(eventId, isMe);
              }

              // Handle regular text messages
              return _buildTextMessage(
                messageText,
                message.senderName ?? '',
                message.timestamp,
                isMe,
                showSenderName,
              );
            },
          );
        },
      ),
    );
  }

  // Build event card by fetching event data from Firestore
  Widget _buildEventCardFromDeepLink(String eventId, bool isMe) {
    return FutureBuilder<DocumentSnapshot>(
      future: FirebaseFirestore.instance.collection('events').doc(eventId).get(),
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return _buildErrorMessage('Failed to load event');
        }
        if (!snapshot.hasData) {
          return _buildLoadingIndicator();
        }

        final event = Event.fromFirestore(snapshot.data!); // Use fromFirestore

        return Align(
          alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
          child: Container(
            margin: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
            width: MediaQuery.of(context).size.width * 0.7,
            child: GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => EventPage(
                      event: event,
                      isAdmin: event.postedBy == FirebaseAuth.instance.currentUser!.uid,
                    ),
                  ),
                );
              },
              child: Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (event.eventImgUrl.isNotEmpty && event.eventImgUrl != 'no image')
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
                        child: Image.network(
                          event.eventImgUrl,
                          height: 150,
                          width: double.infinity,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) => Container(
                            height: 150,
                            color: Colors.grey.shade200,
                            child: const Icon(Icons.image_not_supported, size: 50),
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(12.0),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            event.eventName,
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 8),
                          Row(
                            children: [
                              const Icon(Icons.calendar_today, size: 16, color: Colors.grey),
                              const SizedBox(width: 4),
                              Text(
                                DateFormat('MMM d, yyyy').format(event.eventDate.toDate()),
                                style: const TextStyle(fontSize: 14, color: Colors.grey),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            children: [
                              const Icon(Icons.location_on, size: 16, color: Colors.grey),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  event.location,
                                  style: const TextStyle(fontSize: 14, color: Colors.grey),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }

  // Helper for error message
  Widget _buildErrorMessage(String error) {
    return Align(
      alignment: Alignment.center,
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: Text(error, style: const TextStyle(color: Colors.red)),
      ),
    );
  }

  // Helper for loading indicator
  Widget _buildLoadingIndicator() {
    return const Align(
      alignment: Alignment.center,
      child: Padding(
        padding: const EdgeInsets.all(8.0),
        child: CircularProgressIndicator(),
      ),
    );
  }

  // Build regular text message
  Widget _buildTextMessage(
      String text,
      String senderName,
      DateTime timestamp,
      bool isMe,
      bool showSenderName,
      ) {
    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 4, horizontal: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isMe ? Colors.blue.shade100 : Colors.grey.shade200,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          crossAxisAlignment: isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            if (showSenderName && !isMe)
              Text(
                senderName,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
              ),
            Text(text, style: const TextStyle(fontSize: 16)),
            const SizedBox(height: 4),
            Text(
              DateFormat('h:mm a').format(timestamp),
              style: const TextStyle(fontSize: 12, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }

  Widget buildMessageInput(bool canSendMessage, Future<void> Function() onSend) {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _messageController,
              decoration: const InputDecoration(
                hintText: 'Type a message...',
                border: OutlineInputBorder(),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            icon: const Icon(Icons.send),
            onPressed: canSendMessage ? onSend : null,
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }
}