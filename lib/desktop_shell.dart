import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class DesktopShellSettings {
  final bool backgroundTray;
  final bool launchAtStartup;

  const DesktopShellSettings({
    this.backgroundTray = true,
    this.launchAtStartup = false,
  });
}

/// Bridge to the native Win32 system tray, startup registry, and desktop
/// notifications channel (`ypt/desktop_shell`). Safe no-op on non-Windows/tests.
class DesktopShellBridge {
  static const MethodChannel _channel = MethodChannel('ypt/desktop_shell');

  final bool? _supportedOverride;
  bool _handlerBound = false;
  void Function()? onNotificationClicked;

  DesktopShellBridge({bool? supportedOverride})
      : _supportedOverride = supportedOverride;

  bool get isSupported =>
      _supportedOverride ??
      (!kIsWeb && defaultTargetPlatform == TargetPlatform.windows);

  void ensureHandlerBound() {
    if (_handlerBound || !isSupported) return;
    try {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'onNotificationClicked') {
          onNotificationClicked?.call();
        }
      });
      _handlerBound = true;
    } catch (_) {
      // ServicesBinding may not be initialized in pure Dart unit tests.
    }
  }

  Future<DesktopShellSettings> getSettings() async {
    if (!isSupported) return const DesktopShellSettings();
    ensureHandlerBound();
    try {
      final raw = await _channel.invokeMapMethod<String, dynamic>('getSettings');
      if (raw == null) return const DesktopShellSettings();
      return DesktopShellSettings(
        backgroundTray: raw['backgroundTray'] != false,
        launchAtStartup: raw['launchAtStartup'] == true,
      );
    } on MissingPluginException {
      return const DesktopShellSettings();
    } catch (_) {
      return const DesktopShellSettings();
    }
  }

  Future<bool> setBackgroundTray(bool enabled) async {
    if (!isSupported) return enabled;
    ensureHandlerBound();
    try {
      final res = await _channel
          .invokeMethod<bool>('setBackgroundTray', {'enabled': enabled});
      return res ?? enabled;
    } on MissingPluginException {
      return enabled;
    } catch (_) {
      return enabled;
    }
  }

  Future<bool> setLaunchAtStartup(bool enabled) async {
    if (!isSupported) return false;
    ensureHandlerBound();
    try {
      final res = await _channel
          .invokeMethod<bool>('setLaunchAtStartup', {'enabled': enabled});
      return res ?? false;
    } on MissingPluginException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> updateTrayLabels({
    required String tooltip,
    required String showLabel,
    required String quitLabel,
  }) async {
    if (!isSupported) return;
    ensureHandlerBound();
    try {
      await _channel.invokeMethod<void>('updateTrayLabels', {
        'tooltip': tooltip,
        'showLabel': showLabel,
        'quitLabel': quitLabel,
      });
    } on MissingPluginException {
      // Ignore in widget tests where native runner isn't attached.
    } catch (_) {}
  }

  Future<void> showNotification({
    required String title,
    required String body,
  }) async {
    if (!isSupported || body.trim().isEmpty) return;
    ensureHandlerBound();
    try {
      await _channel.invokeMethod<void>('showNotification', {
        'title': title,
        'body': body,
      });
    } on MissingPluginException {
      // Ignore in widget tests.
    } catch (_) {}
  }
}
