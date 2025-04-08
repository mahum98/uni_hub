import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_rating_bar/flutter_rating_bar.dart';
import 'package:fluttertoast/fluttertoast.dart';

class EventRatingPage extends StatefulWidget {
  final String eventId;

  const EventRatingPage({Key? key, required this.eventId}) : super(key: key);

  @override
  State<EventRatingPage> createState() {
    return EventRatingPageState();
  }
}

class EventRatingPageState extends State<EventRatingPage> {
  Map<String, int> _ratingsCount = {"5": 0, "4": 0, "3": 0, "2": 0, "1": 0};
  double _userRating = 0.0;
  double _overallRating = 0.0;
  int _totalRatings = 0;
  bool _isLoading = true;
  String? _currentUserId = FirebaseAuth.instance.currentUser?.uid;

  @override
  void initState() {
    super.initState();
    _fetchRatingSummary();
  }

  Future<void> _fetchRatingSummary() async {
    setState(() => _isLoading = true);
    try {
      final summaryDoc = await FirebaseFirestore.instance
          .collection('events')
          .doc(widget.eventId)
          .collection('ratingSummary')
          .doc('summary')
          .get();

      if (summaryDoc.exists) {
        final data = summaryDoc.data()!;
        setState(() {
          _ratingsCount = Map<String, int>.from(
              data['ratingsCount'] ?? {"5": 0, "4": 0, "3": 0, "2": 0, "1": 0});
          _totalRatings = data['totalRatings'] ?? 0;
          _overallRating = (data['overallRating'] ?? 0.0).toDouble();
        });
      }

      // Check if the user has already rated
      final userRatingDoc = await FirebaseFirestore.instance
          .collection('events')
          .doc(widget.eventId)
          .collection('ratings')
          .doc(_currentUserId)
          .get();
      if (userRatingDoc.exists) {
        setState(() {
          _userRating = (userRatingDoc.data()!['rating'] ?? 0).toDouble();
        });
      }
    } catch (e) {
      Fluttertoast.showToast(
          msg: 'Error fetching ratings', toastLength: Toast.LENGTH_LONG);
      print('Error fetching ratings: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // Submit the user's rating and update Firestore
  Future<void> _submitRating() async {
    if (_userRating == 0.0) {
      Fluttertoast.showToast(msg: 'Please select a rating');
      return;
    }

    setState(() => _isLoading = true);
    try {
      final ratingStr = _userRating.toInt().toString();
      final batch = FirebaseFirestore.instance.batch();

      // Update the user's rating
      final userRatingRef = FirebaseFirestore.instance
          .collection('events')
          .doc(widget.eventId)
          .collection('ratings')
          .doc(_currentUserId);
      batch.set(userRatingRef, {'rating': _userRating.toInt()});

      // Update the rating summary
      final summaryRef = FirebaseFirestore.instance
          .collection('events')
          .doc(widget.eventId)
          .collection('ratingSummary')
          .doc('summary');

      // Fetch the current summary to update it
      final summaryDoc = await summaryRef.get();
      Map<String, int> updatedRatingsCount = Map.from(_ratingsCount);
      int updatedTotalRatings = _totalRatings;
      double updatedOverallRating = _overallRating;

      if (summaryDoc.exists) {
        // If the user previously rated, adjust the counts
        final userRatingDoc = await userRatingRef.get();
        if (userRatingDoc.exists) {
          final oldRating = userRatingDoc.data()!['rating'].toString();
          updatedRatingsCount[oldRating] =
              (updatedRatingsCount[oldRating] ?? 1) - 1;
        } else {
          updatedTotalRatings++;
        }
      } else {
        updatedTotalRatings++;
      }

      updatedRatingsCount[ratingStr] =
          (updatedRatingsCount[ratingStr] ?? 0) + 1;

      // Recalculate overall rating
      int totalScore = 0;
      updatedRatingsCount.forEach((stars, count) {
        totalScore += int.parse(stars) * count;
      });
      updatedOverallRating =
          updatedTotalRatings > 0 ? totalScore / updatedTotalRatings : 0.0;

      // Update the summary document
      batch.set(summaryRef, {
        'ratingsCount': updatedRatingsCount,
        'totalRatings': updatedTotalRatings,
        'overallRating': updatedOverallRating,
      });

      await batch.commit();

      setState(() {
        _ratingsCount = updatedRatingsCount;
        _totalRatings = updatedTotalRatings;
        _overallRating = updatedOverallRating;
      });

      Fluttertoast.showToast(msg: 'Rating submitted!');
    } catch (e) {
      Fluttertoast.showToast(msg: 'Error submitting rating: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Event Rating'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              child: Padding(
                padding: const EdgeInsets.all(16.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Ratings Summary Card
                    Card(
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Display Overall Rating
                            Container(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 8.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Overall Rating',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Wrap(
                                    alignment: WrapAlignment.start,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(
                                        _overallRating.toStringAsFixed(1),
                                        style: const TextStyle(
                                          fontSize: 24,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      RatingBarIndicator(
                                        rating: _overallRating,
                                        itemBuilder: (context, _) => const Icon(
                                          Icons.star,
                                          color: Colors.amber,
                                        ),
                                        itemCount: 5,
                                        itemSize: 24.0,
                                        unratedColor: Colors.grey[300],
                                      ),
                                      const SizedBox(width: 8),
                                      Text(
                                        '($_totalRatings ratings)',
                                        style: TextStyle(
                                          color: Colors.grey[600],
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            const Divider(),
                            // Display Ratings Summary
                            Container(
                              padding:
                                  const EdgeInsets.symmetric(vertical: 8.0),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Ratings Summary',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  ...List.generate(5, (index) {
                                    final stars = 5 - index;
                                    final count =
                                        _ratingsCount[stars.toString()] ?? 0;
                                    final percentage = _totalRatings > 0
                                        ? (count / _totalRatings) * 100
                                        : 0.0;
                                    return Padding(
                                      padding: const EdgeInsets.symmetric(
                                          vertical: 4.0),
                                      child: Row(
                                        children: [
                                          SizedBox(
                                            width: 60,
                                            child: Text('$stars stars'),
                                          ),
                                          const SizedBox(width: 8),
                                          Expanded(
                                            child: LinearProgressIndicator(
                                              value: percentage / 100,
                                              backgroundColor: Colors.grey[200],
                                              color: Colors.amber,
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          SizedBox(
                                            width: 50,
                                            child: Text(
                                              '${percentage.toStringAsFixed(1)}%',
                                              textAlign: TextAlign.right,
                                            ),
                                          ),
                                        ],
                                      ),
                                    );
                                  }),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    // Rate Event Card
                    Card(
                      elevation: 4,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16.0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Rate This Event',
                              style: TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 16),
                            RatingBar.builder(
                              initialRating: _userRating,
                              minRating: 1,
                              direction: Axis.horizontal,
                              allowHalfRating: false,
                              itemCount: 5,
                              itemPadding:
                                  const EdgeInsets.symmetric(horizontal: 4.0),
                              itemBuilder: (context, _) => const Icon(
                                Icons.star,
                                color: Colors.amber,
                              ),
                              onRatingUpdate: (rating) {
                                setState(() {
                                  _userRating = rating;
                                });
                              },
                            ),
                            const SizedBox(height: 16),
                            // Submit Rating Button
                            Center(
                              child: ElevatedButton(
                                onPressed: _submitRating,
                                style: ElevatedButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 24, vertical: 12),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                child: const Text(
                                  'Submit Rating',
                                  style: TextStyle(fontSize: 16),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
    );
  }
}
