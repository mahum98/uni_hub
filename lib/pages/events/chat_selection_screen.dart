// lib/screens/chat_selection_screen.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:uni_hub/components/chat.dart';
import 'package:uni_hub/components/user.dart';
import 'package:uni_hub/components/friendship.dart'; // Add this import
import 'package:fluttertoast/fluttertoast.dart';

class ChatSelectionScreen extends StatefulWidget {
  final String deepLink;

  const ChatSelectionScreen({Key? key, required this.deepLink}) : super(key: key);

  @override
  _ChatSelectionScreenState createState() => _ChatSelectionScreenState();
}

class _ChatSelectionScreenState extends State<ChatSelectionScreen> {
  final ChatCollection _chatCollection = ChatCollection();
  final FriendshipsCollection _friendshipsCollection = FriendshipsCollection();
  final StudentUsersCollection _usersCollection = StudentUsersCollection();
  final String currentUserId = FirebaseAuth.instance.currentUser?.uid ?? '';

  @override
  Widget build(BuildContext context) {
    if (currentUserId.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text('Select Friend')),
        body: Center(child: Text('Please log in to share events')),
      );
    }

    return Scaffold(
      appBar: AppBar(
        title: Text('Select Friend to Share With'),
        leading: IconButton(
          icon: Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: FutureBuilder<List<DocumentSnapshot>>(
        future: _friendshipsCollection.getFriends(currentUserId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(child: Text('No friends found to share with'));
          }

          final friends = snapshot.data!;
          return ListView.builder(
            itemCount: friends.length,
            itemBuilder: (context, index) {
              final friendDoc = friends[index];
              final friendId = friendDoc.id;
              final friendName = friendDoc['username'] ?? 'Unknown User';

              return ListTile(
                leading: CircleAvatar(
                  child: Text(friendName[0].toUpperCase()),
                ),
                title: Text(friendName),
                subtitle: Text('Tap to share event'),
                onTap: () => _shareWithFriend(context, friendId, friendName),
              );
            },
          );
        },
      ),
    );
  }

//
//   Future<void> _shareWithFriend(BuildContext context, String friendId, String friendName) async {
//     try {
//       // Check if a chat already exists between the current user and the friend
//       final existingChats = await _chatCollection.getChats(currentUserId);
//       String? chatId;
//
//       for (var chat in existingChats) {
//         final participants = chat['participants'] as List<dynamic>;
//         if (participants.contains(currentUserId) && participants.contains(friendId)) {
//           chatId = chat.id;
//           break;
//         }
//       }
//
//       // If no chat exists, create a new one
//       if (chatId == null) {
//         chatId = await _chatCollection.createChat([currentUserId, friendId]);
//       }
//
//       // Send the deep link message
//       final message = 'Check out this event: ${widget.deepLink}';
//       await _chatCollection.sendMessage(
//         chatId: chatId,
//         senderId: currentUserId,
//         senderName: await _usersCollection.getUsername(currentUserId),
//         text: message,
//       );
//
//       Fluttertoast.showToast(
//         msg: 'Event shared with $friendName!',
//         toastLength: Toast.LENGTH_LONG,
//       );
//       Navigator.pop(context); // Return to EventPage
//     } catch (e) {
//       Fluttertoast.showToast(
//         msg: 'Failed to share event: $e',
//         toastLength: Toast.LENGTH_LONG,
//       );
//     }
//   }
// }
  Future<void> _shareWithFriend(BuildContext context, String friendId,
      String friendName) async {
    try {
      final chatCollection = ChatCollection();
      final currentUserId = FirebaseAuth.instance.currentUser!.uid;

      // Check if a chat exists
      final existingChats = await chatCollection.getChats(currentUserId);
      String? chatId;

      for (var chat in existingChats) {
        final participants = chat['participants'] as List<dynamic>;
        if (participants.contains(currentUserId) &&
            participants.contains(friendId)) {
          chatId = chat.id;
          break;
        }
      }

      // Create a new chat if none exists
      if (chatId == null) {
        chatId = await chatCollection.createChat([currentUserId, friendId]);
      }

      // Send the deep link as the message text
      await chatCollection.sendMessage(
        chatId: chatId,
        senderId: currentUserId,
        senderName: await StudentUsersCollection().getUsername(currentUserId),
        text: widget.deepLink, // Store deep link in text field
      );

      Fluttertoast.showToast(
        msg: 'Event shared with $friendName!',
        toastLength: Toast.LENGTH_LONG,
      );
      Navigator.pop(context);
    } catch (e) {
      Fluttertoast.showToast(
        msg: 'Failed to share event: $e',
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }
}