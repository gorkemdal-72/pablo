import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../home/presentation/home_screen.dart';
import '../../social/presentation/social_screen.dart';
import '../../quests/presentation/quests_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../quests/providers/quests_provider.dart';
import '../../store/providers/store_provider.dart';

class MainScreen extends ConsumerStatefulWidget {
  const MainScreen({super.key});

  @override
  ConsumerState<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends ConsumerState<MainScreen> {
  int _currentIndex = 0;

  final List<Widget> _pages = [
    const HomeScreen(key: PageStorageKey('home')),
    const QuestsScreen(key: PageStorageKey('quests')),
    const SocialScreen(key: PageStorageKey('social')),
    const ProfileScreen(key: PageStorageKey('profile')),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: _pages[_currentIndex], // Kaldırdık IndexedStack'i, artık her geçişte ekran yeniden build olur
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        type: BottomNavigationBarType.fixed, // 4 sekme olunca yazılar kaybolmasın diye
        onTap: (index) {
          setState(() {
            _currentIndex = index;
          });
          // Ekran geçişlerinde verileri yenile
          if (index == 0) {
            ref.read(storeProvider.notifier).fetchStoreData();
          } else if (index == 1) {
            ref.read(questsProvider.notifier).fetchQuests();
          }
        },
        items: const [
          BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: 'Ev',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.star_outline),
            activeIcon: Icon(Icons.star),
            label: 'Görevler',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.people_outline),
            activeIcon: Icon(Icons.people),
            label: 'Sosyal',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: 'Profil',
          ),
        ],
      ),
    );
  }
}
