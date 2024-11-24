import 'package:flutter/material.dart';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';

class AboutSetupPage extends StatefulWidget {
  final String userId;
  final VoidCallback previousPage;
  final VoidCallback getStarted;

  const AboutSetupPage({
    Key? key,
    required this.userId,
    required this.previousPage,
    required this.getStarted,
  }) : super(key: key);

  @override
  _AboutSetupPageState createState() => _AboutSetupPageState();
}

class _AboutSetupPageState extends State<AboutSetupPage> {
  String? selectedDepartment;
  List<String> availableDepartments = [
    'Computer Science',
    'Art and Design',
    'Business Studies',
    'Electrical and Mechanical Engineering',
    'Physics',
    'Chemistry',
    'Biological and Environmental Sciences',
    'Psychology',
    'Mathematics',
    'Education'
  ];

  List<String> _searchResults = [];
  TextEditingController departmentController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _searchResults = availableDepartments; // Initially show all departments
  }

  void _onSearch(String query) {
    setState(() {
      _searchResults = availableDepartments
          .where((dept) => dept.toLowerCase().contains(query.toLowerCase()))
          .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const SizedBox(height: 110),
              const Text(
                "Write About You",
                style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 40),
              const Text(
                "Tell the community about yourself",
                style: TextStyle(fontSize: 18),
              ),
              const SizedBox(height: 10),
              const Text(
                "(You may change this later)",
                style: TextStyle(fontSize: 12),
              ),
              const SizedBox(height: 50),

              // Department Dropdown with ListView.builder
              const Text(
                "Select your Department",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              CupertinoTextField(
                controller: departmentController,
                onChanged: _onSearch,  // Update the list based on search input
                padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
                placeholder: "Search Departments...",
                decoration: BoxDecoration(
                  border: Border.all(
                    color: Colors.grey,
                    width: 1,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(height: 8),
              Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  constraints: BoxConstraints(maxHeight: 300), // Limit height
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _searchResults.length,
                    itemBuilder: (context, index) {
                      final department = _searchResults[index];
                      return ListTile(
                        title: Text(department, style: TextStyle(fontSize: 16)),
                        onTap: () {
                          setState(() {
                            selectedDepartment = department;
                            departmentController.text = department;
                          });
                        },
                      );
                    },
                  ),
                ),
              ),

              const SizedBox(height: 20),

              // About Text Field
              const Text(
                "Add About You",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              CupertinoTextField(
                maxLength: 100,
                maxLines: null,
                padding: const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onPrimary,
                ),
              ),
              const SizedBox(height: 30),

              // Save Button
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: () {
                      departmentController.clear();
                      setState(() {
                        selectedDepartment = null;
                      });
                    },
                    child: const Text("Clear All"),
                  ),
                  ElevatedButton(
                    onPressed: selectedDepartment != null
                        ? () {
                      // Call the methods for saving department and about info
                    }
                        : null,
                    child: const Text("Save"),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Navigation Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: widget.previousPage,
                  ),
                  ElevatedButton(
                    onPressed: selectedDepartment != null ? widget.getStarted : null,
                    child: const Text("Get Started"),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
