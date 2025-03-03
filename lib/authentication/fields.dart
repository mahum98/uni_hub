import 'package:flutter/material.dart';

// Base widget for shared input field styling
class _InputField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hintText;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;

  const _InputField({
    required this.controller,
    required this.label,
    required this.hintText,
    this.keyboardType,
    this.obscureText = false,
    this.suffixIcon,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            color: Theme.of(context).colorScheme.onSurface,
            fontWeight: FontWeight.normal,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 10),
        TextFormField(
          controller: controller,
          decoration: InputDecoration(
            filled: true,
            fillColor: Theme.of(context).colorScheme.primary.withOpacity(0.08),
            contentPadding:
                const EdgeInsets.symmetric(vertical: 16.0, horizontal: 12.0),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8.0),
              borderSide: BorderSide.none,
            ),
            hintText: hintText,
            hintStyle: TextStyle(
              color: Theme.of(context).colorScheme.onSurface.withOpacity(0.6),
              fontSize: 14,
            ),
            suffixIcon: suffixIcon,
          ),
          keyboardType: keyboardType,
          obscureText: obscureText,
          validator: validator,
        ),
      ],
    );
  }
}

class UsernameField extends StatelessWidget {
  final TextEditingController usernameController;
  final String? Function(String?)? validator;

  const UsernameField({
    super.key,
    required this.usernameController,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return _InputField(
      controller: usernameController,
      label: 'Username',
      hintText: 'Enter username',
      validator: validator,
    );
  }
}

class EmailField extends StatelessWidget {
  final TextEditingController emailController;
  final String? Function(String?)? validator;

  const EmailField({
    super.key,
    required this.emailController,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return _InputField(
      controller: emailController,
      label: 'Email',
      hintText: 'Enter email',
      keyboardType: TextInputType.emailAddress,
      validator: validator,
    );
  }
}

class PasswordField extends StatefulWidget {
  final TextEditingController passwordController;
  final String? Function(String?)? validator;

  const PasswordField({
    super.key,
    required this.passwordController,
    this.validator,
  });

  @override
  _PasswordFieldState createState() => _PasswordFieldState();
}

class _PasswordFieldState extends State<PasswordField> {
  bool _isPasswordVisible = false;

  @override
  Widget build(BuildContext context) {
    return _InputField(
      controller: widget.passwordController,
      label: 'Password',
      hintText: '******',
      obscureText: !_isPasswordVisible,
      suffixIcon: IconButton(
        icon: Icon(
          _isPasswordVisible ? Icons.visibility : Icons.visibility_off,
          color: Theme.of(context).iconTheme.color,
        ),
        onPressed: () {
          setState(() {
            _isPasswordVisible = !_isPasswordVisible;
          });
        },
      ),
      validator: widget.validator,
    );
  }
}
