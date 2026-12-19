import 'dart:io';
import 'package:flutter/services.dart';

class PermissionStatus {
  final bool allFiles;
  final bool notifications;
  final bool overlay;
  final bool battery;
  final bool backgroundRunning;

  const PermissionStatus({
    required this.allFiles,
    required this.notifications,
    required this.overlay,
    required this.battery,
    required this.backgroundRunning,
  });
}

class NativeBridge {
  static const MethodChannel _channel = MethodChannel('organizer/native');
  static final Map<String, String> _memorySettings = {};

  static bool get isAndroid => Platform.isAndroid;

  static String get defaultDownloadsPath {
    if (Platform.isAndroid) return '/storage/emulated/0/Download';
    if (Platform.isWindows) {
      final home = Platform.environment['USERPROFILE'] ?? r'C:\Users\Public';
      return '$home\\Downloads';
    }
    final home = Platform.environment['HOME'] ?? '';
    return '$home/Downloads';
  }

  static Future<PermissionStatus> permissionStatus() async {
    if (!isAndroid) {
      return const PermissionStatus(
        allFiles: true,
        notifications: true,
        overlay: true,
        battery: true,
        backgroundRunning: false,
      );
    }
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>(
        'getPermissionStatus',
      );
      return PermissionStatus(
        allFiles: map?['allFiles'] == true,
        notifications: map?['notifications'] == true,
        overlay: map?['overlay'] == true,
        battery: map?['battery'] == true,
        backgroundRunning: map?['backgroundRunning'] == true,
      );
    } catch (_) {
      return const PermissionStatus(
        allFiles: false,
        notifications: false,
        overlay: false,
        battery: false,
        backgroundRunning: false,
      );
    }
  }

  static Future<bool> _invokeBool(
    String method, [
    Map<String, dynamic>? arguments,
  ]) async {
    if (!isAndroid) return false;
    try {
      return await _channel.invokeMethod<bool>(method, arguments) ?? false;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> requestAllFiles() => _invokeBool('requestAllFiles');
  static Future<bool> requestNotifications() =>
      _invokeBool('requestNotifications');
  static Future<bool> requestOverlay() => _invokeBool('requestOverlay');
  static Future<bool> requestBattery() => _invokeBool('requestBattery');
  static Future<bool> openAppSettings() => _invokeBool('openAppSettings');

  static Future<String?> getSetting(String key) async {
    if (!isAndroid) return _memorySettings[key];
    try {
      return await _channel.invokeMethod<String>('getSetting', {'key': key});
    } catch (_) {
      return null;
    }
  }

  static Future<bool> setSetting(String key, String value) async {
    _memorySettings[key] = value;
    if (!isAndroid) return true;
    return _invokeBool('setSetting', {'key': key, 'value': value});
  }

  static Future<bool> openFile(String path) async {
    if (isAndroid) return _invokeBool('openFile', {'path': path});
    try {
      if (Platform.isWindows) {
        await Process.start('explorer', [path]);
      } else if (Platform.isMacOS) {
        await Process.start('open', [path]);
      } else {
        await Process.start('xdg-open', [path]);
      }
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<bool> startBackgroundWatcher(String folder) {
    return _invokeBool('startBackgroundWatcher', {'folder': folder});
  }

  static Future<bool> stopBackgroundWatcher() {
    return _invokeBool('stopBackgroundWatcher');
  }
}
