// Stub implementation for web platform
// This file is used when window_manager is not available

import 'dart:async';

class WindowManager {
  WindowManager._();
  
  static Future<void> ensureInitialized() async {
    // No-op on web
  }

  Future<void> show() async {
    // No-op on web
  }

  Future<void> focus() async {
    // No-op on web
  }

  void waitUntilReadyToShow(WindowOptions options, Function() callback) {
    // No-op on web
  }
}

class WindowOptions {
  const WindowOptions({
    this.size,
    this.center,
    this.backgroundColor,
    this.skipTaskbar,
    this.titleBarStyle,
    this.title,
  });

  final dynamic size;
  final dynamic center;
  final dynamic backgroundColor;
  final dynamic skipTaskbar;
  final dynamic titleBarStyle;
  final dynamic title;
}

class TitleBarStyle {
  static const normal = null;
}

final windowManager = WindowManager._();
