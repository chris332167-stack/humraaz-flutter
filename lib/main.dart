import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

const ivory = Color(0xFFFAF8F4);
const emerald = Color(0xFF0F5132);
const sage = Color(0xFFE9F2EC);
const ink = Color(0xFF181C19);
const gold = Color(0xFFC59B27);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const key = String.fromEnvironment('SUPABASE_ANON_KEY');
  if (key.isNotEmpty) {
    await Supabase.initialize(url: 'https://mtxsxvoteuguqgwhqifn.supabase.co', anonKey: key);
  }
  runApp(const HumraazApp());
}

class HumraazApp extends StatelessWidget {
  const HumraazApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Humraaz',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          scaffoldBackgroundColor: ivory,
          colorScheme: ColorScheme.fromSeed(seedColor: emerald, surface: ivory),
          appBarTheme: const AppBarTheme(backgroundColor: ivory, foregroundColor: ink, elevation: 0),
          fontFamily: 'Arial',
          textTheme: const TextTheme(
            headlineMedium: TextStyle(color: ink, fontWeight: FontWeight.w700, letterSpacing: -1),
            titleLarge: TextStyle(color: ink, fontWeight: FontWeight.w700),
            bodyMedium: TextStyle(color: ink, height: 1.45),
          ),
        ),
        home: const HomeShell(),
      );
}

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});
  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int tab = 0;
  final pages = const [DiscoverScreen(), LikesScreen(), InboxScreen(), ProfileScreen()];
  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(child: IndexedStack(index: tab, children: pages)),
        bottomNavigationBar: SafeArea(
          top: false,
          child: NavigationBar(
            height: 68,
            selectedIndex: tab,
            backgroundColor: ivory,
            indicatorColor: sage,
            onDestinationSelected: (value) { HapticFeedback.selectionClick(); setState(() => tab = value); },
            destinations: const [
              NavigationDestination(icon: Icon(Icons.explore_outlined), selectedIcon: Icon(Icons.explore), label: 'Discover'),
              NavigationDestination(icon: Icon(Icons.favorite_border), selectedIcon: Icon(Icons.favorite), label: 'Likes'),
              NavigationDestination(icon: Icon(Icons.chat_bubble_outline), selectedIcon: Icon(Icons.chat_bubble), label: 'Inbox'),
              NavigationDestination(icon: Icon(Icons.person_outline), selectedIcon: Icon(Icons.person), label: 'Profile'),
            ],
          ),
        ),
      );
}

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});
  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  int index = 0;
  final names = ['Ayesha, 26', 'Mariam, 25', 'Zara, 27'];
  final photos = ['photo-1534528741775-53994a69daeb', 'photo-1524504388940-b1c1722653e1', 'photo-1531123897727-8f129e1688ce'];
  void next() { HapticFeedback.mediumImpact(); setState(() => index = (index + 1) % names.length); }
  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(20, 8, 20, 14), child: Row(children: [
      const Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Humraaz', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: emerald)), Text('A thoughtful way to meet', style: TextStyle(color: Colors.black54, fontSize: 12))]),
      const Spacer(), IconButton(onPressed: () => showModalBottomSheet(context: context, isScrollControlled: true, builder: (_) => const FilterSheet()), icon: const Icon(Icons.tune_rounded, color: emerald)),
    ])),
    Expanded(child: Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: ClipRRect(borderRadius: BorderRadius.circular(24), child: Stack(fit: StackFit.expand, children: [
      Image.network('https://images.unsplash.com/${photos[index]}?auto=format&fit=crop&w=1000&q=85', fit: BoxFit.cover, errorBuilder: (_, __, ___) => Container(color: sage, child: const Icon(Icons.person, size: 100, color: emerald))),
      DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: .18), Colors.transparent, Colors.black.withValues(alpha: .78)]))),
      Positioned(top: 18, left: 18, child: Wrap(spacing: 8, children: [const _Pill(icon: Icons.verified, label: 'Identity verified', color: gold), _Pill(icon: Icons.location_on, label: 'Lahore · 4 km', color: Colors.white.withValues(alpha: .25))])),
      Positioned(top: 76, right: 18, child: Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: ivory, borderRadius: BorderRadius.circular(20)), child: const Text('92% match', style: TextStyle(color: emerald, fontWeight: FontWeight.bold))),
      Positioned(left: 22, right: 22, bottom: 116, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(names[index], style: const TextStyle(fontSize: 31, fontWeight: FontWeight.w800, color: Colors.white)), const SizedBox(height: 5), const Text('Product designer · University of Lahore', style: TextStyle(color: Colors.white, fontSize: 14)), const SizedBox(height: 14), const Text('“A non-negotiable value in my home is kindness, always.”', style: TextStyle(color: Colors.white, fontSize: 16, fontStyle: FontStyle.italic))])),
      Positioned(left: 18, right: 18, bottom: 22, child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [ _Action(icon: Icons.replay, color: gold, onTap: next), _Action(icon: Icons.close, color: Colors.white, onTap: next), _Action(icon: Icons.chat_bubble_outline, color: Colors.white, onTap: () => _toast(context, 'Send a thoughtful compliment')), _Action(icon: Icons.favorite, color: const Color(0xFFE98076), onTap: next)])),
    ])))),
  ]);
}

class LikesScreen extends StatelessWidget {
  const LikesScreen({super.key});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const _PageTitle(title: 'Likes & matches', subtitle: 'Meaningful connections start here'), const SizedBox(height: 8), SizedBox(height: 46, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: const [_TabChip('Liked You', true), _TabChip('Your Likes', false), _TabChip('Mutual Matches', false), _TabChip('Visitors', false)])), Expanded(child: GridView.count(padding: const EdgeInsets.all(16), crossAxisCount: 2, crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: .69, children: const [_PersonTile(name: 'Sana, 27', city: 'Islamabad'), _PersonTile(name: 'Hira, 24', city: 'Karachi'), _PersonTile(name: 'Amna, 28', city: 'Lahore'), _PersonTile(name: 'Noor, 26', city: 'London')]))]);
}

class InboxScreen extends StatelessWidget {
  const InboxScreen({super.key});
  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const _PageTitle(title: 'Your conversations', subtitle: 'A little hello can mean a lot'), const SizedBox(height: 16), SizedBox(height: 90, child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: const [_Avatar(name: 'Ayesha', color: emerald), _Avatar(name: 'Sana', color: gold), _Avatar(name: 'Hira', color: Color(0xFFB98370)), _Avatar(name: 'Mariam', color: Color(0xFF79927C))])), Padding(padding: const EdgeInsets.all(16), child: Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: emerald, borderRadius: BorderRadius.circular(20)), child: const Row(children: [Icon(Icons.auto_awesome, color: Color(0xFFE8CD81)), SizedBox(width: 12), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Humraaz Concierge', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16)), Text('Your private guide to a thoughtful introduction', style: TextStyle(color: Colors.white70, fontSize: 12))])), Icon(Icons.arrow_forward_ios, size: 15, color: Colors.white)]))), const _ChatRow(name: 'Ayesha Khan', message: 'Assalam-o-Alaikum! I loved your prompt…', time: '2m', color: emerald), const _ChatRow(name: 'Sana Ahmed', message: 'That sounds like a lovely place.', time: '1h', color: gold)]);
}

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});
  @override
  Widget build(BuildContext context) => ListView(padding: const EdgeInsets.fromLTRB(20, 14, 20, 24), children: [const Text('Your profile', style: TextStyle(fontSize: 28, fontWeight: FontWeight.w800)), const Text('A little more about you goes a long way.', style: TextStyle(color: Colors.black54)), const SizedBox(height: 22), Container(padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: sage, borderRadius: BorderRadius.circular(22)), child: Row(children: [SizedBox(width: 68, height: 68, child: CircularProgressIndicator(value: .78, strokeWidth: 6, backgroundColor: Colors.white, color: emerald, child: const Text('78%', style: TextStyle(color: emerald, fontWeight: FontWeight.bold)))), const SizedBox(width: 16), const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('Your story is taking shape', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)), Text('Add a voice intro to stand out', style: TextStyle(fontSize: 13))]))])), const SizedBox(height: 18), const _ProfileOption(Icons.photo_library_outlined, 'Photos & verification', 'Manage photos and identity badge'), const _ProfileOption(Icons.visibility_outlined, 'Privacy & photo blur', 'Choose who can see your photos'), const _ProfileOption(Icons.workspace_premium_outlined, 'Your plan', 'Explore Humraaz Plus'), const _ProfileOption(Icons.shield_outlined, 'Safety & blocked users', 'Your comfort comes first'), const _ProfileOption(Icons.settings_outlined, 'Settings', 'Account, notifications and more'), const SizedBox(height: 12), OutlinedButton.icon(onPressed: () async { if (Supabase.instance.isInitialized) await Supabase.instance.client.auth.signOut(); }, icon: const Icon(Icons.logout), label: const Text('Log out'), style: OutlinedButton.styleFrom(foregroundColor: emerald, padding: const EdgeInsets.all(14))) ]);
}

class FilterSheet extends StatefulWidget { const FilterSheet({super.key}); @override State<FilterSheet> createState() => _FilterSheetState(); }
class _FilterSheetState extends State<FilterSheet> {
  RangeValues age = const RangeValues(21, 35);
  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(expand: false, initialChildSize: .88, maxChildSize: .95, builder: (context, scroll) => Column(children: [Padding(padding: const EdgeInsets.all(20), child: Row(children: [const Expanded(child: Text('Your preferences', style: TextStyle(fontSize: 23, fontWeight: FontWeight.bold))), IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close))])), Expanded(child: ListView(controller: scroll, padding: const EdgeInsets.symmetric(horizontal: 20), children: [const Text('Age range', style: TextStyle(fontWeight: FontWeight.bold)), RangeSlider(values: age, min: 18, max: 60, divisions: 42, activeColor: emerald, labels: RangeLabels('${age.start.round()}', '${age.end.round()}'), onChanged: (v) => setState(() => age = v)), const _FilterField(title: 'Cities', value: 'Lahore, Islamabad'), const _FilterField(title: 'Sect', value: 'Any'), const _FilterField(title: 'Education', value: 'Any'), const _FilterField(title: 'Marriage timeline', value: 'Any'), SwitchListTile(contentPadding: EdgeInsets.zero, activeColor: emerald, title: const Text('Verified profiles only'), value: false, onChanged: (_) {})])), SafeArea(top: false, child: Padding(padding: const EdgeInsets.all(16), child: Row(children: [TextButton(onPressed: () => setState(() => age = const RangeValues(18, 60)), child: const Text('Reset filters', style: TextStyle(color: emerald))), const Spacer(), FilledButton(onPressed: () => Navigator.pop(context), style: FilledButton.styleFrom(backgroundColor: emerald), child: const Text('Apply filters'))])))]));
}

class _PageTitle extends StatelessWidget { final String title, subtitle; const _PageTitle({required this.title, required this.subtitle}); @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.fromLTRB(20, 14, 20, 0), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontSize: 27, fontWeight: FontWeight.w800)), const SizedBox(height: 4), Text(subtitle, style: const TextStyle(color: Colors.black54))])); }
class _TabChip extends StatelessWidget { final String text; final bool selected; const _TabChip(this.text, this.selected); @override Widget build(BuildContext context) => Container(margin: const EdgeInsets.only(right: 8), padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12), decoration: BoxDecoration(color: selected ? emerald : Colors.white, borderRadius: BorderRadius.circular(24)), child: Text(text, style: TextStyle(color: selected ? Colors.white : ink, fontSize: 13, fontWeight: FontWeight.w600))); }
class _PersonTile extends StatelessWidget { final String name, city; const _PersonTile({required this.name, required this.city}); @override Widget build(BuildContext context) => ClipRRect(borderRadius: BorderRadius.circular(20), child: Stack(fit: StackFit.expand, children: [Image.network('https://images.unsplash.com/photo-1534528741775-53994a69daeb?auto=format&fit=crop&w=500&q=80', fit: BoxFit.cover), const DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.center, end: Alignment.bottomCenter, colors: [Colors.transparent, Colors.black87]))), Positioned(left: 12, bottom: 12, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(name, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 17)), Text(city, style: const TextStyle(color: Colors.white70))]))])); }
class _Avatar extends StatelessWidget { final String name; final Color color; const _Avatar({required this.name, required this.color}); @override Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(right: 16), child: Column(children: [CircleAvatar(radius: 27, backgroundColor: color, child: Text(name[0], style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold))), const SizedBox(height: 5), Text(name, style: const TextStyle(fontSize: 11))])); }
class _ChatRow extends StatelessWidget { final String name, message, time; final Color color; const _ChatRow({required this.name, required this.message, required this.time, required this.color}); @override Widget build(BuildContext context) => ListTile(leading: CircleAvatar(backgroundColor: color, child: Text(name[0], style: const TextStyle(color: Colors.white))), title: Text(name, style: const TextStyle(fontWeight: FontWeight.bold)), subtitle: Text(message, maxLines: 1, overflow: TextOverflow.ellipsis), trailing: Text(time, style: const TextStyle(color: Colors.black45, fontSize: 12))); }
class _ProfileOption extends StatelessWidget { final IconData icon; final String title, subtitle; const _ProfileOption(this.icon, this.title, this.subtitle); @override Widget build(BuildContext context) => ListTile(contentPadding: EdgeInsets.zero, leading: Icon(icon, color: emerald), title: Text(title, style: const TextStyle(fontWeight: FontWeight.w600)), subtitle: Text(subtitle), trailing: const Icon(Icons.chevron_right)); }
class _FilterField extends StatelessWidget { final String title, value; const _FilterField({required this.title, required this.value}); @override Widget build(BuildContext context) => ListTile(contentPadding: EdgeInsets.zero, title: Text(title), trailing: Text(value, style: const TextStyle(color: emerald))); }
class _Pill extends StatelessWidget { final IconData icon; final String label; final Color color; const _Pill({required this.icon, required this.label, required this.color}); @override Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7), decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(20)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 14, color: icon == Icons.verified ? gold : Colors.white), const SizedBox(width: 4), Text(label, style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.w600))])); }
class _Action extends StatelessWidget { final IconData icon; final Color color; final VoidCallback onTap; const _Action({required this.icon, required this.color, required this.onTap}); @override Widget build(BuildContext context) => Material(color: ivory, shape: const CircleBorder(), elevation: 3, child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: Padding(padding: const EdgeInsets.all(13), child: Icon(icon, color: color == Colors.white ? emerald : color, size: 24)))); }
void _toast(BuildContext context, String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), behavior: SnackBarBehavior.floating));
