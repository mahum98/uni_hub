import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:intl/intl.dart';
import 'package:uni_hub/components/chat.dart';
import 'package:uni_hub/components/event.dart';
import 'package:uni_hub/pages/events/event_page.dart';

import '../events/event_page_loader.dart';

abstract class BaseChatScreen extends StatefulWidget {
  final String chatId;

  const BaseChatScreen({super.key, required this.chatId});
}

abstract class BaseChatScreenState<T extends BaseChatScreen> extends State<T> {
  late final TextEditingController _messageController;
  late final ScrollController _scrollController;
  late final ValueNotifier<bool> _isLoading;
  final ChatCollection _chatCollection = ChatCollection();
  List<Map<String, dynamic>> _messages = [];
  static const int _batchSize = 20;
  bool _isFetchingMore = false;
  DocumentSnapshot? _lastDoc;

  // Cache to store fetched event data
  final Map<String, Event> _eventCache = {};

  @override
  void initState() {
    super.initState();
    _messageController = TextEditingController();
    _scrollController = ScrollController();
    _isLoading = ValueNotifier(false);
    _scrollController.addListener(_scrollListener);
    initializeChat();
  }

  void initializeChat() {
    _scrollToBottom();
  }

  void _scrollListener() {
    if (_scrollController.position.pixels >=
            _scrollController.position.maxScrollExtent - 200 &&
        !_isFetchingMore) {
      _fetchMoreMessages();
    }
  }

  Future<void> sendMessage(String currentUserId, String senderName) async {
    final text = _messageController.text.trim();
    if (text.isEmpty || _isLoading.value) return;

    _isLoading.value = true;
    try {
      _messageController.clear();
      await _chatCollection.sendMessage(
        chatId: widget.chatId,
        senderId: currentUserId,
        senderName: senderName,
        text: text,
      );
      // Send notifications in the background without awaiting
      sendNotification(currentUserId, text).catchError((e) {
        debugPrint('Background notification error: $e');
      });
      _scrollToBottom();
    } catch (e) {
      _showErrorMessage('Failed to send message');
    } finally {
      _isLoading.value = false;
    }
  }

  Future<void> sendNotification(String currentUserId, String text);

  void _showErrorMessage(String message) {
    Fluttertoast.showToast(
      msg: message,
      backgroundColor: Theme.of(context).colorScheme.errorContainer,
    );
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
          _lastDoc = newDocs.last;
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
    super.dispose();
  }

  Widget buildMessageList(String currentUserId, {bool showSenderName = false}) {
    return Expanded(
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
              final isMe = message['senderId'] == currentUserId;
              final timestamp = (message['timestamp'] as Timestamp?)?.toDate();
              final text = message['text'] ?? '';
              final senderName = message['senderName'] ?? 'Unknown';
              final msgId = message['msgId'] as String;

              bool showDateHeader = false;
              if (index == _messages.length - 1) {
                showDateHeader = true;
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
                      padding: const EdgeInsets.symmetric(vertical: 8.0),
                      child: Text(
                        DateFormat('MMM dd, yyyy').format(timestamp),
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                    ),
                  _buildMessageBubble(
                      context, text, timestamp, isMe, msgId, senderName,
                      showSenderName: showSenderName),
                ],
              );
            },
          );
        },
      ),
    );
  }

  Widget buildMessageInput(bool canSendMessage, Function() onSend) {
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
                hintText: canSendMessage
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
                enabled: canSendMessage,
              ),
              enabled: canSendMessage,
            ),
          ),
          const SizedBox(width: 8),
          ValueListenableBuilder<bool>(
            valueListenable: _isLoading,
            builder: (context, isLoading, _) => IconButton(
              icon: const Icon(Icons.send),
              hoverColor: Colors.blueGrey,
              color: isLoading || !canSendMessage
                  ? Colors.grey
                  : Theme.of(context).colorScheme.primary,
              onPressed: canSendMessage && !isLoading ? onSend : null,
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
    String senderName, {
    bool showSenderName = false,
  }) {
    final displayName = senderName.replaceFirst('App Manager-', '');
    final isAppManager = senderName.startsWith('App Manager-');

    // Check if the text is an event deep link
    if (text.startsWith('unihub://event/')) {
      final eventId = text.split('/').last; // Extract eventID
      return _buildEventCard(
        context,
        eventId,
        isMe,
        timestamp,
        displayName,
        isAppManager,
        showSenderName,
        msgId,
      );
    }

    // Existing logic for regular messages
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
                  color: Colors.black.withValues(alpha: 0.1),
                  blurRadius: 4,
                  offset: const Offset(2, 2),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment:
                  isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
              children: [
                if (showSenderName && !isMe)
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
                                  .withValues(alpha: 0.7)
                              : Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.7),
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

  Widget _buildEventCard(
    BuildContext context,
    String eventId,
    bool isMe,
    DateTime? timestamp,
    String displayName,
    bool isAppManager,
    bool showSenderName,
    String msgId,
  ) {
    Widget card = Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12.0, vertical: 4.0),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints:
              BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.75),
          child: Column(
            crossAxisAlignment:
                isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
            children: [
              if (showSenderName && !isMe)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4.0),
                  child: Text(
                    displayName,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: isAppManager ? Colors.orange : Colors.black54,
                    ),
                  ),
                ),
              // Check cache first, then use FutureBuilder if not cached
              _eventCache.containsKey(eventId)
                  ? _buildEventCardContent(context, _eventCache[eventId]!, isMe)
                  : FutureBuilder<DocumentSnapshot>(
                      future: FirebaseFirestore.instance
                          .collection('events')
                          .doc(eventId)
                          .get(),
                      builder: (context, snapshot) {
                        if (snapshot.hasError) {
                          return _buildErrorMessage('Failed to load event');
                        }
                        if (!snapshot.hasData) {
                          return _buildLoadingIndicator();
                        }

                        final event = Event.fromFirestore(snapshot.data!);
                        // Cache the event
                        _eventCache[eventId] = event;

                        return _buildEventCardContent(context, event, isMe);
                      },
                    ),
              if (timestamp != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4.0),
                  child: Text(
                    DateFormat('hh:mm a').format(timestamp),
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: isMe
                              ? Theme.of(context)
                                  .colorScheme
                                  .onPrimary
                                  .withValues(alpha: 0.7)
                              : Theme.of(context)
                                  .colorScheme
                                  .onSurface
                                  .withValues(alpha: 0.7),
                        ),
                  ),
                ),
            ],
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
            child: card,
          )
        : card;
  }

  Widget _buildEventCardContent(BuildContext context, Event event, bool isMe) {
    return GestureDetector(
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
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(12)),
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
                      const Icon(Icons.calendar_today,
                          size: 16, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text(
                        DateFormat('MMM d, yyyy')
                            .format(event.eventDate.toDate()),
                        style:
                            const TextStyle(fontSize: 14, color: Colors.grey),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.location_on,
                          size: 16, color: Colors.grey),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          event.location,
                          style:
                              const TextStyle(fontSize: 14, color: Colors.grey),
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
    );
  }

  Widget _buildErrorMessage(String message) {
    return Container(
      padding: const EdgeInsets.all(12.0),
      color: Colors.red[100],
      child: Text(
        message,
        style: const TextStyle(color: Colors.red),
      ),
    );
  }

  Widget _buildLoadingIndicator() {
    return const Padding(
      padding: EdgeInsets.all(12.0),
      child: CircularProgressIndicator(),
    );
  }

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
