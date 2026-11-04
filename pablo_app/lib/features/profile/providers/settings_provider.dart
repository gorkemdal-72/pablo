import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../../../core/network/api_client.dart';

final settingsProvider = NotifierProvider<SettingsNotifier, SettingsState>(SettingsNotifier.new);

class SettingsState {
  final bool notificationsEnabled;
  final bool isPrivateProfile;
  final String themeMode; // 'system', 'light', 'dark'

  SettingsState({
    this.notificationsEnabled = true,
    this.isPrivateProfile = false,
    this.themeMode = 'system',
  });

  SettingsState copyWith({
    bool? notificationsEnabled,
    bool? isPrivateProfile,
    String? themeMode,
  }) {
    return SettingsState(
      notificationsEnabled: notificationsEnabled ?? this.notificationsEnabled,
      isPrivateProfile: isPrivateProfile ?? this.isPrivateProfile,
      themeMode: themeMode ?? this.themeMode,
    );
  }
}

class SettingsNotifier extends Notifier<SettingsState> {
  final _storage = const FlutterSecureStorage();

  @override
  SettingsState build() {
    Future.microtask(() => _loadSettings());
    return SettingsState();
  }

  Future<void> _loadSettings() async {
    final notifs = await _storage.read(key: 'settings_notifications');
    final priv = await _storage.read(key: 'settings_private');
    final theme = await _storage.read(key: 'settings_theme');

    state = state.copyWith(
      notificationsEnabled: notifs != 'false', // Default true
      isPrivateProfile: priv == 'true', // Default false
      themeMode: theme ?? 'system',
    );
  }

  Future<void> updateNotifications(bool value) async {
    await _storage.write(key: 'settings_notifications', value: value.toString());
    state = state.copyWith(notificationsEnabled: value);
  }

  Future<void> updateIsPrivate(bool value) async {
    await _storage.write(key: 'settings_private', value: value.toString());
    state = state.copyWith(isPrivateProfile: value);
    try {
      await ApiClient.dio.put('/users/profile', data: {'isPrivate': value});
    } catch (e) {
      print('Failed to update private status on backend: $e');
    }
  }

  Future<void> updateTheme(String value) async {
    await _storage.write(key: 'settings_theme', value: value);
    state = state.copyWith(themeMode: value);
  }
}
