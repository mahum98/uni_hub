import 'package:flutter/material.dart';

///dummy page structure for event management page

class EventManagementPage extends StatefulWidget {
  final String clubID;
  const EventManagementPage({Key? key, required this.clubID}) : super(key: key);

  @override
  State<EventManagementPage> createState() {
    return EventManagementPageState();
  }
}

class EventManagementPageState extends State<EventManagementPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  String _filterOption = 'All'; // Filter options: All, Ongoing, Upcoming
  List<String> _filterOptions = ['All', 'Ongoing', 'Upcoming'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  void _showFilterDialog() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Filter Events'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: _filterOptions
                .map((option) => RadioListTile(
                      title: Text(option),
                      value: option,
                      groupValue: _filterOption,
                      onChanged: (value) {
                        setState(() {
                          _filterOption = value as String;
                        });
                        Navigator.of(context).pop();
                      },
                    ))
                .toList(),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Event Management'),
        actions: [
          IconButton(
            icon: const Icon(Icons.history),
            onPressed: () {
              // Navigate to event history page
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Events'),
            Tab(text: 'Registrations'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          // Events Tab
          Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(8.0),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('Filter: $_filterOption'),
                    IconButton(
                      icon: const Icon(Icons.filter_list),
                      onPressed: _showFilterDialog,
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView.builder(
                  itemCount: 10, // Replace with actual event list length
                  itemBuilder: (context, index) {
                    return ListTile(
                      title: Text('Event $index'),
                      subtitle: Text('Ongoing | Slots Available: 20'),
                      onTap: () {
                        // Navigate to event details page
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => EventDetailsPage(
                              eventId: 'event_$index',
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          ),

          // Registrations Tab
          ListView.builder(
            itemCount: 5, // Replace with actual registrations list length
            itemBuilder: (context, index) {
              return ListTile(
                title: Text('Upcoming Event $index'),
                subtitle: const Text('Tap to view registered students'),
                onTap: () {
                  // Navigate to registration details page
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => RegisteredStudentsPage(
                        eventId: 'event_$index',
                      ),
                    ),
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}

class EventDetailsPage extends StatelessWidget {
  final String eventId;
  const EventDetailsPage({Key? key, required this.eventId}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Event Details')),
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Event Name: Event X', style: TextStyle(fontSize: 18)),
            const SizedBox(height: 8),
            const Text('Date: 01-01-2025'),
            const SizedBox(height: 8),
            const Text('Available Slots: 20'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                // Navigate to tasks page
              },
              child: const Text('Manage Tasks'),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: () {
                // Edit event details
              },
              child: const Text('Edit Event'),
            ),
          ],
        ),
      ),
    );
  }
}

class RegisteredStudentsPage extends StatelessWidget {
  final String eventId;
  const RegisteredStudentsPage({Key? key, required this.eventId})
      : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Registered Students')),
      body: ListView.builder(
        itemCount: 10, // Replace with actual student list length
        itemBuilder: (context, index) {
          return ListTile(
            title: Text('Student $index'),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  icon: const Icon(Icons.check, color: Colors.green),
                  onPressed: () {
                    // Approve registration
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.red),
                  onPressed: () {
                    // Reject registration
                  },
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
