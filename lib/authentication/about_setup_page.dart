import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:dropdown_button2/dropdown_button2.dart';
import '../components/user.dart';

class AboutSetupPage extends StatefulWidget {
  final String userId;
  final Function getStarted;
  final Function previousPage;

  const AboutSetupPage({
    Key? key,
    required this.userId,
    required this.getStarted,
    required this.previousPage,
  }) : super(key: key);

  @override
  _AboutSetupPageState createState() => _AboutSetupPageState();
}

class _AboutSetupPageState extends State<AboutSetupPage> {
  String? selectedDepartment;
  String about = '';
  bool isAboutSaved = false; // Tracks if "About" is saved
  bool isDepartmentSaved = false; // Tracks if "Department" is saved

  final UsersCollection _userService = UsersCollection();
  final TextEditingController aboutController = TextEditingController();
final List<String> availableDepartments = Data.availableDepartments;

  @override
  void dispose() {
    aboutController.dispose();
    super.dispose();
  }

  Future<void> _goBack() async {
    widget.previousPage();
  }

  Future<void> _goNext() async {
    widget.getStarted();
  }

  Future<void> _updateAbout() async {
    try {
      await _userService.updateUserAbout(
        userId: widget.userId,
        about: aboutController.text.trim(),
      );

      setState(() {
        isAboutSaved = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("About updated successfully")),
      );
    } catch (e) {
      debugPrint("Error updating about: $e");
    }
  }

  Future<void> _updateDepartment() async {
    try {
      await _userService.updateUserDepartment(
        userId: widget.userId,
        department: selectedDepartment!,
      );

      setState(() {
        isDepartmentSaved = true;
      });

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Department updated successfully")),
      );
    } catch (e) {
      debugPrint("Error updating department: $e");
    }
  }

  Future<void> _updateData() async {
    try {
      if (selectedDepartment != null) {
        await _userService.updateUserDepartment(
          userId: widget.userId,
          department: selectedDepartment!,
        );
      }
      if (aboutController.text.trim().isNotEmpty) {
        await _userService.updateUserAbout(
          userId: widget.userId,
          about: aboutController.text.trim(),
        );
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("Data saved successfully")),
      );
    } catch (e) {
      debugPrint("Error saving data: $e");
    }
  }

  void _clearFields() {
    setState(() {
      selectedDepartment = null;
      aboutController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Padding(
        padding: const EdgeInsets.all(16.0),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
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

              // Dropdown for Departments
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    "Select your Department",
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonHideUnderline(
                    child: DropdownButton2(
                      value: selectedDepartment,
                      items: availableDepartments
                          .map(
                            (dept) => DropdownMenuItem<String>(
                              value: dept,
                              child: Text(
                                dept,
                                style: const TextStyle(fontSize: 14),
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        setState(() {
                          selectedDepartment = value as String?;
                        });
                      },
                      buttonStyleData: ButtonStyleData(
                        height: 50,
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          //border: Border.all(color: Theme.of(context).colorScheme.primary),
                          color: Theme.of(context).colorScheme.surface,
                        ),
                      ),
                      dropdownStyleData: DropdownStyleData(
                        maxHeight: MediaQuery.of(context).size.height * 0.3,
                        width: MediaQuery.of(context).size.width* 0.92,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(8),
                          color: Theme.of(context).colorScheme.surface,
                        ),
                        offset: const Offset(0, 5),
                        elevation: 4,
                      ),
                      menuItemStyleData: const MenuItemStyleData(
                        padding: EdgeInsets.symmetric(horizontal: 16),
                        height: 40,
                      ),
                      iconStyleData: const IconStyleData(
                        icon: Icon(Icons.arrow_drop_down, color: Colors.grey),
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 20),

              // About Text Field
              const Text(
                "Add About You",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              CupertinoTextField(
                controller: aboutController,
                maxLength: 100,
                maxLines: null,
                padding:
                    const EdgeInsets.symmetric(vertical: 36, horizontal: 16),
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.surface,
                  borderRadius: BorderRadius.circular(8),
                 // border: Border.all(color: Theme.of(context).colorScheme.primary),
                ),
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 30),

              // Save and Clear Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  TextButton(
                    onPressed: _clearFields,
                    child: const Text(
                      "Clear All",
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                  ElevatedButton(
                    onPressed: selectedDepartment != null ? _updateData : null,
                    child: const Text(
                      "Save",
                      style:
                          TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 50),

              // Navigation Buttons
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.arrow_back),
                    onPressed: _goBack,
                  ),
                  ElevatedButton(
                    onPressed: selectedDepartment != null &&
                            aboutController.text.trim().isNotEmpty
                        ? _goNext
                        : null,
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
