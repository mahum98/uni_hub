// import 'package:cloud_firestore/cloud_firestore.dart';
// import 'package:firebase_auth/firebase_auth.dart';
// import 'package:flutter/material.dart';
// import 'package:fluttertoast/fluttertoast.dart';
// import 'package:intl/intl.dart';
// import 'package:uni_hub/components/chat.dart';
// import 'package:uni_hub/components/club.dart';
// import 'package:uni_hub/components/event.dart';
// import 'package:uni_hub/components/user.dart';
// import 'package:uni_hub/pages/events/engagement.dart';
// import 'package:uni_hub/pages/events/event_creation_page.dart';
// import 'package:uni_hub/pages/events/registered_users_page.dart';
//
// import '../tasks/manage_tasks_page.dart';
//
// class EventPage extends StatefulWidget {
//   final Event event;
//   final bool isAdmin;
//   const EventPage({Key? key, required this.event, required this.isAdmin})
//       : super(key: key);
//
//   @override
//   State<EventPage> createState() => _EventPageState();
// }
//
// class _EventPageState extends State<EventPage> {
//   int registeredUsersCount = 0;
//   final String userId = FirebaseAuth.instance.currentUser?.uid ?? '';
//   bool isButtonDisabled = false;
//   bool isPast = false;
//
//   @override
//   void initState() {
//     super.initState();
//     _initializePage();
//     isPast = widget.event.eventDate.toDate().isBefore(DateTime.now());
//   }
//
//   Future<void> _initializePage() async {
//     await _fetchRegisteredUsersCount();
//     await _checkUserRegistrationStatus();
//   }
//
//   // ... (previous methods remain the same)
//
//   @override
//   Widget build(BuildContext context) {
//     DateTime eventDateTime = widget.event.eventDate.toDate();
//     String formattedDate = DateFormat('MMMM dd, yyyy').format(eventDateTime);
//     String formattedTime = widget.event.isAllDay
//         ? "All Day"
//         : DateFormat('h:mm a').format(eventDateTime);
//
//     return Scaffold(
//       body: CustomScrollView(
//         slivers: [
//           SliverAppBar(
//             expandedHeight: 250.0,
//             floating: false,
//             pinned: true,
//             flexibleSpace: FlexibleSpaceBar(
//               title: Text(
//                 widget.event.eventName,
//                 style: TextStyle(
//                   color: Colors.white,
//                   fontSize: 18,
//                   fontWeight: FontWeight.bold,
//                 ),
//                 maxLines: 2,
//                 overflow: TextOverflow.ellipsis,
//               ),
//               background: Stack(
//                 fit: StackFit.expand,
//                 children: [
//                   widget.event.eventImgUrl.isNotEmpty
//                       ? Image.network(
//                     widget.event.eventImgUrl,
//                     fit: BoxFit.cover,
//                     errorBuilder: (context, error, stackTrace) {
//                       return Center(
//                         child: Icon(
//                           Icons.broken_image,
//                           size: 50,
//                           color: Colors.white54,
//                         ),
//                       );
//                     },
//                   )
//                       : Image.asset(
//                     'assets/pink_circle.png',
//                     fit: BoxFit.cover,
//                   ),
//                   // Gradient overlay
//                   DecoratedBox(
//                     decoration: BoxDecoration(
//                       gradient: LinearGradient(
//                         begin: Alignment.topCenter,
//                         end: Alignment.bottomCenter,
//                         colors: [
//                           Colors.black12,
//                           Colors.black87,
//                         ],
//                       ),
//                     ),
//                   ),
//                 ],
//               ),
//               centerTitle: true,
//             ),
//           ),
//           SliverPadding(
//             padding: EdgeInsets.symmetric(horizontal: 16, vertical: 16),
//             sliver: SliverList(
//               delegate: SliverChildListDelegate([
//                 // Event Details Section
//                 _buildEventDetailsCard(formattedDate, formattedTime, context),
//
//                 SizedBox(height: 16),
//
//                 // Engagement and Registration Section
//                 _buildEngagementSection(context),
//
//                 SizedBox(height: 16),
//
//                 // Admin Section (if applicable)
//                 if (widget.isAdmin) _buildAdminSection(context),
//
//                 SizedBox(height: 16),
//
//                 // Registration Button
//                 _buildRegistrationButton(context),
//               ]),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
//
//   Widget _buildEventDetailsCard(String formattedDate, String formattedTime, BuildContext context) {
//     return Card(
//       elevation: 4,
//       shape: RoundedRectangleBorder(
//         borderRadius: BorderRadius.circular(15),
//       ),
//       child: Padding(
//         padding: const EdgeInsets.all(16.0),
//         child: Column(
//           crossAxisAlignment: CrossAxisAlignment.start,
//           children: [
//             _buildDetailRow(Icons.calendar_today, "Date", formattedDate),
//             Divider(height: 24, color: Colors.grey.shade300),
//             _buildDetailRow(Icons.access_time, "Time", formattedTime),
//             Divider(height: 24, color: Colors.grey.shade300),
//             _buildDetailRow(Icons.category, "Type", widget.event.eventType),
//             Divider(height: 24, color: Colors.grey.shade300),
//             _buildDetailRow(Icons.location_on, "Location", widget.event.location),
//             Divider(height: 24, color: Colors.grey.shade300),
//             _buildDetailRow(
//               Icons.groups,
//               "Registrations",
//               widget.event.registrationLimit != null
//                   ? "$registeredUsersCount / ${widget.event.registrationLimit}"
//                   : "$registeredUsersCount (No Limit)",
//             ),
//           ],
//         ),
//       ),
//     );
//   }
//
//   Widget _buildEngagementSection(BuildContext context) {
//     return Card(
//       elevation: 4,
//       shape: RoundedRectangleBorder(
//         borderRadius: BorderRadius.circular(15),
//       ),
//       child: Padding(
//         padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
//         child: Row(
//           mainAxisAlignment: MainAxisAlignment.spaceBetween,
//           children: [
//             // Like Section
//             _buildLikeSection(),
//
//             // Share Button
//             IconButton(
//               icon: Icon(
//                 Icons.share_outlined,
//                 color: Theme.of(context).colorScheme.primary,
//                 size: 28,
//               ),
//               onPressed: () => _showShareDialog(context),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
//
//   Widget _buildLikeSection() {
//     return FutureBuilder<bool>(
//       future: EngagementsCollection().isLikedByUser(
//         eventID: widget.event.eventID,
//         userID: userId,
//       ),
//       builder: (context, snapshot) {
//         bool isLiked = snapshot.data ?? false;
//         return Row(
//           children: [
//             IconButton(
//               icon: Icon(
//                 isLiked ? Icons.favorite : Icons.favorite_border,
//                 color: isLiked ? Colors.pink : Colors.grey,
//                 size: 28,
//               ),
//               onPressed: () async {
//                 await EngagementsCollection().toggleLike(
//                   eventID: widget.event.eventID,
//                   userID: userId,
//                 );
//                 setState(() {});
//               },
//             ),
//             FutureBuilder<int>(
//               future: EngagementsCollection().countEngagementsByType(
//                 eventID: widget.event.eventID,
//                 engagementType: 'like',
//               ),
//               builder: (context, snapshot) {
//                 int likesCount = snapshot.data ?? 0;
//                 return Text(
//                   "$likesCount Likes",
//                   style: TextStyle(
//                     color: Colors.grey[700],
//                     fontSize: 16,
//                   ),
//                 );
//               },
//             ),
//           ],
//         );
//       },
//     );
//   }
//
//   Widget _buildAdminSection(BuildContext context) {
//     return Card(
//       elevation: 4,
//       shape: RoundedRectangleBorder(
//         borderRadius: BorderRadius.circular(15),
//       ),
//       child: Padding(
//         padding: const EdgeInsets.all(12.0),
//         child: _buildRegisteredUsersSection(),
//       ),
//     );
//   }
//
//   Widget _buildRegistrationButton(BuildContext context) {
//     return ElevatedButton(
//       onPressed: isButtonDisabled || isPast
//           ? null
//           : () async {
//         await _handleRegistration();
//       },
//       style: ElevatedButton.styleFrom(
//         minimumSize: Size(double.infinity, 50),
//         shape: RoundedRectangleBorder(
//           borderRadius: BorderRadius.circular(10),
//         ),
//       ),
//       child: Text(
//         isPast ? "Event Passed" : "Register Now",
//         style: TextStyle(
//           fontSize: 18,
//           fontWeight: FontWeight.bold,
//         ),
//       ),
//     );
//   }
//
// // Existing helper methods like _detailRow, _handleRegistration, etc. remain the same
// }
//
// // RegistrationFormDialog remains unchanged