import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/providers/auth_provider.dart';
import '../providers/settings_provider.dart';
import '../../trackers/presentation/tracker_settings_screen.dart';
import 'edit_profile_screen.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settingsState = ref.watch(settingsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Ayarlar'),
        elevation: 0,
        backgroundColor: Colors.transparent,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16.0),
        children: [
          const Text('Hesap', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('Profili Düzenle'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const EditProfileScreen()));
            },
          ),
          ListTile(
            leading: const Icon(Icons.tune),
            title: const Text('Takipler ve Zorluk'),
            subtitle: const Text('Neleri takip edeceğini, hedeflerini ve zorluk modunu seç'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.push(context, MaterialPageRoute(builder: (_) => const TrackerSettingsScreen()));
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.notifications),
            title: const Text('Bildirimler'),
            value: settingsState.notificationsEnabled,
            onChanged: (bool value) {
              ref.read(settingsProvider.notifier).updateNotifications(value);
            },
          ),
          SwitchListTile(
            secondary: const Icon(Icons.lock),
            title: const Text('Gizli Profil'),
            subtitle: const Text('Sadece arkadaşların statlarını görebilir'),
            value: settingsState.isPrivateProfile,
            onChanged: (bool value) {
              ref.read(settingsProvider.notifier).updateIsPrivate(value);
              // İdealde burada backend'e de bir istek atılır
            },
          ),
          const Divider(height: 32),
          const Text('Uygulama', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          const SizedBox(height: 16),
          ListTile(
            leading: const Icon(Icons.color_lens),
            title: const Text('Tema Görünümü'),
            trailing: DropdownButton<String>(
              value: settingsState.themeMode,
              underline: const SizedBox(),
              items: const [
                DropdownMenuItem(value: 'system', child: Text('Sistem')),
                DropdownMenuItem(value: 'light', child: Text('Açık')),
                DropdownMenuItem(value: 'dark', child: Text('Koyu')),
              ],
              onChanged: (String? newValue) {
                if (newValue != null) {
                  ref.read(settingsProvider.notifier).updateTheme(newValue);
                }
              },
            ),
          ),
          ListTile(
            leading: const Icon(Icons.help),
            title: const Text('Yardım ve Destek'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Yardım'),
                  content: const Text('Herhangi bir sorunda destek@pabloapp.com adresine yazabilirsiniz.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(context), child: const Text('Kapat'))
                  ],
                ),
              );
            },
          ),
          const Divider(height: 32),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.redAccent),
            title: const Text('Çıkış Yap', style: TextStyle(color: Colors.redAccent, fontWeight: FontWeight.bold)),
            onTap: () async {
              showDialog(
                context: context,
                builder: (context) => AlertDialog(
                  title: const Text('Çıkış Yap'),
                  content: const Text('Hesabınızdan çıkış yapmak istediğinize emin misiniz?'),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('İptal'),
                    ),
                    TextButton(
                      onPressed: () async {
                        Navigator.pop(context); // Dialog'u kapat
                        Navigator.pop(context); // Ayarlar'ı kapat
                        await ref.read(authProvider.notifier).logout();
                      },
                      child: const Text('Çıkış', style: TextStyle(color: Colors.redAccent)),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}
