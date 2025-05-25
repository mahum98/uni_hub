import 'dart:async';
import 'dart:math';

import 'package:app_links/app_links.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:csv/csv.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:uni_hub/components/club.dart';
import 'package:uni_hub/pages/events/event_page_loader.dart';
import 'package:uni_hub/themes/theme_data.dart';

import 'authentication/start_page.dart';

final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
    FlutterLocalNotificationsPlugin();

void setupNotificationChannels() async {
  const AndroidNotificationChannel chatChannel = AndroidNotificationChannel(
    'chat_notifications',
    'Chat Notifications',
    description: 'Notifications for new chat messages.',
    importance: Importance.high,
  );

  const AndroidNotificationChannel generalChannel = AndroidNotificationChannel(
    'general_notifications',
    'General Notifications',
    description: 'Notifications for general app updates.',
    importance: Importance.defaultImportance,
  );

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(chatChannel);

  await flutterLocalNotificationsPlugin
      .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()
      ?.createNotificationChannel(generalChannel);

  print('Notification channels created!');
}

void checkConnectivity() {
  Connectivity().onConnectivityChanged.listen((result) {
    if (result == ConnectivityResult.none) {
      Fluttertoast.showToast(msg: 'No internet connection!');
    } else {
      Fluttertoast.showToast(msg: 'Internet connection restored!');
    }
  });
}

final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await Firebase.initializeApp();
  await dotenv.load(fileName: ".env");
  await FirebaseAppCheck.instance.activate(
    androidProvider: AndroidProvider.debug,
  );
  //checkConnectivity();
  // await createClubsFromCSV();
  //await ClubsCollection().addClubsToUsersArray();
  //await ClubsCollection().updateAllClubMemberCounts();
//  await ClubsCollection().autoAssignUsersToClubs();
  await updatePopularityScores();
  runApp(MyApp());
}

Future<void> updatePopularityScores() async {
  try {
    // Check if scores need updating
    final flagDoc = await FirebaseFirestore.instance
        .collection('metadata')
        .doc('popularityUpdated')
        .get();
    if (flagDoc.exists && flagDoc.data()!['updated'] == true) {
      print('Popularity scores already updated, skipping...');
      return;
    }

    final usersSnapshot =
        await FirebaseFirestore.instance.collection('users').get();
    print('Updating popularity scores for ${usersSnapshot.docs.length} users');

    final batch = FirebaseFirestore.instance.batch();
    for (var userDoc in usersSnapshot.docs) {
      final userId = userDoc.id;
      final userData = userDoc.data();
      final friendCount = userData['friendCount'] ?? 0;

      // Fetch engagement count (requires index)
      final engagementsSnapshot = await FirebaseFirestore.instance
          .collectionGroup('engagements')
          .where('userID', isEqualTo: userId)
          .get();
      final engagementCount = engagementsSnapshot.docs.length;

      final popularityScore = (friendCount * 2) + engagementCount;
      batch.update(
        FirebaseFirestore.instance.collection('users').doc(userId),
        {'popularityScore': popularityScore},
      );
    }

    await batch.commit();
    print('Popularity scores updated successfully');

    await FirebaseFirestore.instance
        .collection('metadata')
        .doc('popularityUpdated')
        .set({'updated': true});
  } catch (e) {
    print('Error updating popularity scores: $e');
  }
}

Future<void> seedDummyData() async {
  final firestore = FirebaseFirestore.instance;
  final random = Random();

  final interests = [
    'Sports',
    'Music',
    'Photography',
    'Tech',
    'Art',
    'Gaming',
    'Travel',
    'Food',
    'Literature',
  ];

  final departments = [
    'Computer Science',
    'Art and Design',
    'Business Studies',
    'Electrical and Mechanical Engineering',
    'Physics',
    'Chemistry',
    'Biological and Environmental Sciences',
    'Psychology',
    'Mathematics',
    'Education',
  ];

  final eventTypes = [
    'Workshop',
    'Seminar',
    'Meetup',
    'Fair',
    'Competition',
    'Activity',
    'Other',
  ];

  // Create 5 Clubs
  List<String> clubIDs = [];
  for (int i = 0; i < 5; i++) {
    final clubRef = firestore.collection('clubs').doc();
    await clubRef.set({
      'clubID': clubRef.id,
      'clubName': 'Club $i',
      'clubCreatorId': 'admin$i',
      'clubDescription': 'This is club number $i',
      'createdAt': DateTime.now(),
      'memberCount': random.nextInt(100),
      'clubImageUrl': 'https://via.placeholder.com/150',
      'isPublic': true,
      'status': 'active',
      'rejectionReason': null,
    });
    clubIDs.add(clubRef.id);
  }

  // Create 15 Users
  List<String> userIDs = [];
  for (int i = 0; i < 15; i++) {
    final userRef = firestore.collection('users').doc();
    await userRef.set({
      'userID': userRef.id,
      'email': 'user$i@email.com',
      'username': 'user$i',
      'profilePicture': 'https://via.placeholder.com/100',
      'friendCount': random.nextInt(50),
      'department': departments[random.nextInt(departments.length)],
      'about': 'About user $i',
      'interests':
          List.generate(3, (_) => interests[random.nextInt(interests.length)]),
    });
    userIDs.add(userRef.id);
  }

  // Create 10 Events
  for (int i = 0; i < 10; i++) {
    final eventRef = firestore.collection('events').doc();
    final clubID = clubIDs[random.nextInt(clubIDs.length)];
    await eventRef.set({
      'eventID': eventRef.id,
      'clubID': clubID,
      'eventName': 'Event $i',
      'eventType': eventTypes[random.nextInt(eventTypes.length)],
      'description': 'Description for event $i',
      'tags': ['fun', 'tech', '2025'],
      'location': 'Hall ${i + 1}',
      'eventDate':
          Timestamp.fromDate(DateTime.now().add(Duration(days: i + 1))),
      'endDate': Timestamp.fromDate(
          DateTime.now().add(Duration(days: i + 1, hours: 2))),
      'isAllDay': false,
      'isPublic': true,
      'postedBy': 'user${random.nextInt(15)}',
      'postedAt': Timestamp.now(),
      'link': null,
      'happened': false,
      'eventImgUrl': 'https://via.placeholder.com/200',
      'registrationForm': [],
      'registrationLimit': 100,
      'qrCode': null,
      'duration': 2,
      'isIndoor': random.nextBool(),
      'attendance': 0,
    });

    // Add 5 Engagements per Event
    for (int j = 0; j < 5; j++) {
      final engagementRef = firestore
          .collection('events')
          .doc(eventRef.id)
          .collection('engagements')
          .doc();

      await engagementRef.set({
        'time': Timestamp.now(),
        'type': random.nextBool() ? 'like' : 'share',
        'userID': userIDs[random.nextInt(userIDs.length)],
      });
    }
  }

  print("🎉 Dummy data added successfully.");
}

Future<void> createClubsFromCSV() async {
  try {
    final rawData = await rootBundle.loadString('assets/dummy_clubs.csv');
    final fields = const CsvToListConverter().convert(rawData);

    // Loop through each row (skip header)
    for (int i = 1; i < fields.length; i++) {
      final row = fields[i];
      try {
        final clubId = row[0].toString();
        final clubCreatorId = row[1].toString();
        final clubDescription = row[2].toString();
        final clubImageUrl = row[3].toString();
        final clubName = row[4].toString();
        //final clubNameLower = row[5].toString();
        final isPublic = row[7].toString().toLowerCase() == 'true';
        //final memberCount = /*int.tryParse(row[7].toString()) ??*/ 0;
        // final status = row[8].toString();

        /* // Parse realistic DateTime from CSV (e.g., "2025-03-04 21:37:24")
        final createdAtStr = row[9].toString();
        final createdAt = DateFormat("yyyy-MM-dd HH:mm:ss").parse(createdAtStr);
*/
        await ClubsCollection().createNewClub(
          clubId: clubId,
          clubCreatorId: clubCreatorId,
          clubName: clubName,
          clubDescription: clubDescription,
          clubImageUrl: clubImageUrl,
          isPublic: isPublic,
        );
      } catch (e) {
        print('Error on row $i: $e');
      }
    }
  } catch (e) {
    print('Error reading CSV: $e');
  }
}

class MyApp extends StatefulWidget {
  MyApp({super.key});

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final AppLinks _appLinks = AppLinks();

  @override
  void initState() {
    super.initState();
    _initDeepLinks();
  }

  Future<void> _initDeepLinks() async {
    // Handle initial deep link (app opened via link)
    final initialUri = await _appLinks.getInitialLink();
    if (initialUri != null) {
      _handleDeepLink(initialUri);
    }

    // Listen for deep links while app is running
    _appLinks.uriLinkStream.listen(_handleDeepLink, onError: (err) {
      debugPrint('Error handling deep link: $err');
    });
  }

  void _handleDeepLink(Uri uri) {
    if (uri.scheme == 'unihub' && uri.host == 'event') {
      final eventId =
          uri.pathSegments.isNotEmpty ? uri.pathSegments.last : null;
      if (eventId != null && navigatorKey.currentState != null) {
        navigatorKey.currentState!.push(
          MaterialPageRoute(
            builder: (context) => EventPageLoader(eventId: eventId),
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      // For normal date format
      supportedLocales: const [
        Locale('en', 'GB'),
        Locale('en', 'US'),
        Locale('en', 'IN'),
      ],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      localeResolutionCallback: (locale, supportedLocales) {
        for (var supportedLocale in supportedLocales) {
          if (supportedLocale.languageCode == locale?.languageCode &&
              supportedLocale.countryCode == locale?.countryCode) {
            return supportedLocale;
          }
        }
        return supportedLocales.first;
      },
      locale: const Locale('en', 'IN'),
      navigatorKey: navigatorKey,
      debugShowCheckedModeBanner: false,
      title: 'University Hub',
      theme: lightMode,
      darkTheme: darkMode,
      themeMode: ThemeMode.system,
      initialRoute: '/',
      routes: {
        '/': (context) => StartPage(),
      },
      onGenerateRoute: (settings) {
        if (settings.name?.startsWith('/event') ?? false) {
          final uri = Uri.parse(settings.name!);
          final eventId = uri.pathSegments.last;
          return MaterialPageRoute(
            builder: (context) => EventPageLoader(eventId: eventId),
          );
        }
        return null;
      },
      onGenerateInitialRoutes: (initialRoute) {
        //DeepLinkHandler handled by _initDeepLinks
        return [MaterialPageRoute(builder: (_) => StartPage())];
      },
    );
  }
}
