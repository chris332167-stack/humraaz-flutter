import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'core/supabase_config.dart';
import 'core/theme.dart';
import 'screens/admin_screen.dart';
import 'screens/auth_screen.dart';
import 'screens/chat_screen.dart';
import 'screens/discover_screen.dart';
import 'screens/inbox_screen.dart';
import 'screens/likes_screen.dart';
import 'screens/onboarding_screen.dart';
import 'screens/profile_screen.dart';
import 'services/humraaz_backend.dart';
import 'services/update_checker.dart';

final routerProvider = Provider<GoRouter>((ref) => GoRouter(
  initialLocation: humraazBackend.hasRestoredSession ? '/home' : '/',
  routes: [
    GoRoute(path: '/', builder: (_, __) => const AuthScreen()),
    GoRoute(path: '/onboarding', builder: (_, __) => const OnboardingScreen()),
    GoRoute(path: '/home', builder: (_, __) => const AppShell()),
    GoRoute(path: '/chat/:name', builder: (_, state) => ChatScreen(name: state.pathParameters['name'] ?? 'Your match', threadId: state.uri.queryParameters['threadId'], otherUserId: state.uri.queryParameters['profileId'], profileGender: state.uri.queryParameters['gender'], voiceSampleUrl: state.uri.queryParameters['voiceSampleUrl'])),
    GoRoute(path: '/admin', builder: (_, __) => const AdminScreen()),
  ],
));

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initializeSupabase();
  if (hasSupabase) await humraazBackend.initializeSessionPersistence();
  runApp(const ProviderScope(child: HumraazApp()));
}

class HumraazApp extends ConsumerStatefulWidget {
  const HumraazApp({super.key});
  @override
  ConsumerState<HumraazApp> createState() => _HumraazAppState();
}

class _HumraazAppState extends ConsumerState<HumraazApp> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => checkForAppUpdate(context));
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
        title: 'Humraaz',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        routerConfig: ref.watch(routerProvider),
      );
}

class AppShell extends StatefulWidget {
  const AppShell({super.key});
  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int index = 0;
  final screens = const [DiscoverScreen(), LikesScreen(), InboxScreen(), ProfileScreen()];
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(child: IndexedStack(index: index, children: screens)),
    bottomNavigationBar: SafeArea(top: false, child: NavigationBar(
      height: 68, selectedIndex: index, backgroundColor: Palette.ivory, indicatorColor: Palette.sage,
      onDestinationSelected: (value) => setState(() => index = value),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Discover'),
        NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: 'Likes / Requests'),
        NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Matches & Chat'),
        NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
      ],
    )),
  );
}
