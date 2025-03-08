import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

// Base widget for shared input field styling
class _InputField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hintText;
  final bool? enabled;
  final TextInputType? keyboardType;
  final bool obscureText;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;
  final int? maxLength;

  const _InputField({
    required this.controller,
    required this.label,
    required this.hintText,
    this.enabled,
    this.keyboardType,
    this.obscureText = false,
    this.suffixIcon,
    this.validator,
    this.maxLength,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      child: Column(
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
            enabled: enabled ?? true,
            controller: controller,
            decoration: InputDecoration(
              filled: true,
              fillColor:
                  Theme.of(context).colorScheme.primary.withOpacity(0.08),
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
              errorStyle: const TextStyle(fontSize: 12),
              errorMaxLines: 2,
            ),
            keyboardType: keyboardType,
            obscureText: obscureText,
            validator: validator,
            maxLength: maxLength,
            autovalidateMode: AutovalidateMode.onUserInteraction,
          ),
        ],
      ),
    );
  }
}

class UsernameField extends StatelessWidget {
  final TextEditingController usernameController;
  final String? Function(String?)? validator;
  final bool? enabled;

  const UsernameField({
    super.key,
    required this.usernameController,
    this.validator,
    this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    return _InputField(
      controller: usernameController,
      label: 'Username',
      hintText: 'Enter username',
      validator: validator ??
          (value) {
            if (value == null || value.isEmpty) return 'Username is required';
            if (value.length < 3)
              return 'Username must be at least 3 characters';
            return null;
          },
      enabled: enabled ?? true,
      maxLength: 20,
    );
  }
}

class EmailField extends StatelessWidget {
  final TextEditingController emailController;
  final String? Function(String?)? validator;
  final bool? enabled;

  const EmailField({
    super.key,
    required this.emailController,
    this.validator,
    this.enabled,
  });

  @override
  Widget build(BuildContext context) {
    return _InputField(
      controller: emailController,
      label: 'Email',
      hintText: 'Enter email',
      keyboardType: TextInputType.emailAddress,
      validator: validator ??
          (value) {
            if (value == null || value.isEmpty) return 'Email is required';
            final emailRegex = RegExp(r'^[\w-\.]+@uni\.com$');
            if (!emailRegex.hasMatch(value)) return 'Must use a @uni.com email';
            return null;
          },
      enabled: enabled ?? true,
      maxLength: 50,
    );
  }
}

class PasswordField extends StatefulWidget {
  final TextEditingController passwordController;
  final String? Function(String?)? validator;
  final bool? enabled;

  const PasswordField({
    super.key,
    required this.passwordController,
    this.validator,
    this.enabled,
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
      enabled: widget.enabled ?? true,
      label: 'Password',
      hintText: 'Enter password',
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
      validator: widget.validator ??
          (value) {
            if (value == null || value.isEmpty) return 'Password is required';
            return null;
          },
      maxLength: 20,
    );
  }
}
