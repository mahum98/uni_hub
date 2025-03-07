// lib/utils/deep_link_handler.dart
import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:uni_hub/main.dart';

class DeepLinkHandler {
  static final AppLinks _appLinks = AppLinks();
  static StreamSubscription<Uri?>? _sub;

  static Future<void> initDeepLinks() async {
    // Handle initial link (app opened via deep link)
    final initialUri = await _appLinks.getInitialLink();
    if (initialUri != null) {
      _handleDeepLink(initialUri);
    }

    // Handle incoming links while app is running
    _sub = _appLinks.uriLinkStream.listen(_handleDeepLink, onError: (err) {
      debugPrint('Deep link error: $err');
    });
  }

  static void _handleDeepLink(Uri? uri) {
    if (uri != null && uri.scheme == 'unihub' && uri.host == 'event') {
      final eventId = uri.pathSegments.isNotEmpty ? uri.pathSegments.last : '';
      if (eventId.isNotEmpty && navigatorKey.currentState != null) {
        navigatorKey.currentState!.pushNamed('/event', arguments: eventId);
      } else {
        debugPrint('No valid event ID or navigator state unavailable');
      }
    } else {
      debugPrint('Invalid or unhandled deep link: $uri');
    }
  }

  static void dispose() {
    _sub?.cancel();
    _sub = null;
  }
}