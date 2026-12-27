import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:just_audio/just_audio.dart';
import '../core/demo_data.dart';
import '../core/supabase_config.dart';
import '../core/theme.dart';
import '../services/humraaz_backend.dart';
import 'likes_screen.dart';
import '../widgets/brand_logo.dart';
import '../widgets/discover_filter_sheet.dart';
import '../widgets/profile_photo.dart';

class DiscoverScreen extends StatefulWidget { const DiscoverScreen({super.key}); @override State<DiscoverScreen> createState() => _DiscoverScreenState(); }
class _DiscoverScreenState extends State<DiscoverScreen> {
  int index = 0, photo = 0, quickFilter = 0; int? previous; double swipeDistance = 0; RangeValues age = const RangeValues(18, 100); bool verified = false, loading = false, liking = false; String searchQuery = '', sectFilter = 'Any', ownCity = '', targetGender = ''; Set<String> selectedCities = {};
  List<MatchProfile> allProfiles = [];
  List<MatchProfile> visibleProfiles = [];
  String? loadError;
  AudioPlayer? _voiceIntroPlayer;
  MatchProfile get profile => visibleProfiles.isEmpty ? profiles.first : visibleProfiles[index % visibleProfiles.length];
  @override void initState() { super.initState(); _loadProfiles(); }
  @override void dispose() { _voiceIntroPlayer?.dispose(); super.dispose(); }
  Future<void> _loadProfiles() async {
    if (!hasSupabase || supabaseClient?.auth.currentUser == null) return;
    setState(() { loading = true; loadError = null; });
    try {
      final ownProfile = await humraazBackend.loadOwnProfile(refresh: true);
      var ownGender = '${ownProfile?['gender'] ?? ''}'.trim().toLowerCase();
      ownCity = '${ownProfile?['city'] ?? ''}'.trim();
      if (ownGender != 'male' && ownGender != 'female') {
        if (!mounted) return;
        final selected = await showDialog<String>(
          context: context,
          builder: (dialogContext) => SimpleDialog(
            title: const Text('Choose your gender'),
            children: [
              const Padding(padding: EdgeInsets.symmetric(horizontal: 24, vertical: 8), child: Text('We need this to show opposite-gender profiles. You can finish the rest of your profile later.')),
              for (final gender in ['male', 'female'])
                SimpleDialogOption(onPressed: () => Navigator.pop(dialogContext, gender), child: Text(gender == 'male' ? 'Male' : 'Female')),
            ],
          ),
        );
        if (selected == null) throw StateError('Choose your gender to discover opposite-gender members. Tap Retry to continue.');
        await humraazBackend.saveProfile({'gender': selected});
        ownGender = selected;
      }
      targetGender = ownGender == 'male' ? 'female' : 'male';
      final rows = await humraazBackend.discoverProfiles(gender: targetGender);
      var matchedIds = <String>{};
      try {
        matchedIds = await humraazBackend.loadMatchedProfileIds();
      } catch (error, stack) {
        debugPrint('Discover match lookup failed; private photos stay locked: ${humraazErrorMessage(error)}\n$stack');
      }
      if (!mounted) return;
      final liveProfiles = rows.where((row) => '${row['gender'] ?? ''}'.trim().toLowerCase() == targetGender).map((row) => _fromRow(row, matchedIds)).toList();
      allProfiles = liveProfiles;
      _applyFilters();
    } catch (error, stack) {
      debugPrint('Discover load failed: ${humraazErrorMessage(error)}\n$stack');
      if (mounted) {
        setState(() { loadError = humraazErrorMessage(error); allProfiles = []; visibleProfiles = []; });
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Live profiles could not refresh: ${humraazErrorMessage(error)}.')));
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }
  MatchProfile _fromRow(Map<String, dynamic> row, Set<String> matchedIds) {
    final photoUrl = row['photo_url'] ?? row['avatar_url'];
    final birth = DateTime.tryParse('${row['date_of_birth'] ?? ''}');
    final age = row['age'] is int && (row['age'] as int) > 0 ? row['age'] as int : birth == null ? 25 : DateTime.now().year - birth.year;
    final id = '${row['id'] ?? ''}';
    final rawName = '${row['first_name'] ?? row['display_name'] ?? row['name'] ?? ''}'.trim();
    final firstName = rawName.isEmpty ? 'New Humraaz member' : rawName;
    final fullName = row['last_name'] == null || '${row['last_name']}'.trim().isEmpty ? firstName : '$firstName ${row['last_name']}';
    final profileData = row['profile_data'];
    final voiceUrl = row['voice_sample_url'] as String?;
    final privatePhotos = row['private_photos'] == true || (profileData is Map && profileData['private_photos'] == true);
    return MatchProfile(id: id, name: fullName, age: age, city: '${row['city'] ?? 'South Asia'}', profession: '${row['profession'] ?? 'Getting to know each other'}', sect: '${row['sect'] ?? 'Muslim'}', compatibility: 88, prompt: '${row['prompt'] ?? (row['prompts'] is List && (row['prompts'] as List).isNotEmpty ? (row['prompts'] as List).first : 'Tell me about what matters most to you.')}', bio: '${row['bio'] ?? row['about'] ?? ''}', image: '${photoUrl ?? ''}', verified: row['verified'] == true, blurPhotos: privatePhotos, matched: matchedIds.contains(id), details: row, voiceSampleUrl: voiceUrl);
  }
  String _imageUrl(MatchProfile p) => p.image.isEmpty ? '' : p.image.startsWith('http') ? p.image : 'https://images.unsplash.com/${p.image}?auto=format&fit=crop&w=1000&q=85';
  Future<void> move(bool like) async {
    if (visibleProfiles.isEmpty || liking) return;
    HapticFeedback.mediumImpact();
    final current = profile;
    var mutual = false;
    if (like && current.id.isNotEmpty && !current.id.startsWith('seed-') && hasSupabase) {
      setState(() => liking = true);
      try {
        mutual = await humraazBackend.addLike(current.id);
      } catch (error) {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Like could not be sent: ${humraazErrorMessage(error)}'), action: SnackBarAction(label: 'Retry', onPressed: () { move(true); })));
        if (mounted) setState(() => liking = false);
        return;
      }
      if (mounted) setState(() => liking = false);
    }
    if (!mounted) return;
    final unlocked = current.copyWith(matched: mutual || current.matched);
    setState(() {
      if (mutual) {
        allProfiles = allProfiles.map((item) => item.id == current.id ? unlocked : item).toList();
        visibleProfiles = visibleProfiles.map((item) => item.id == current.id ? unlocked : item).toList();
      }
      previous = index;
      index = (index + 1) % visibleProfiles.length;
      photo = 0;
    });
    if (mutual) await showMatchCelebration(context, unlocked);
    else if (like) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(current.id.startsWith('seed-') ? 'Starter preview only—likes can be sent to live members.' : 'A thoughtful like has been sent.')));
  }
  void rewind() { if (previous != null) setState(() { index = previous!; previous = null; }); }
  @override
  Widget build(BuildContext context) => Column(children: [
    Padding(padding: const EdgeInsets.fromLTRB(20, 8, 16, 6), child: Row(children: [const BrandLogo(width: 164, height: 48), const Spacer(), IconButton(onPressed: _filters, icon: const Icon(Icons.tune_rounded, color: Palette.emerald))])),
    SizedBox(
      height: 42,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        children: List.generate(
          4,
          (i) => Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              label: Text(['All', 'Same City', 'Verified', 'Voice Intro'][i]),
              selected: quickFilter == i,
              onSelected: (_) {
                setState(() => quickFilter = i);
                _applyFilters();
              },
            ),
          ),
        ),
      ),
    ),
    if (loading) const LinearProgressIndicator(minHeight: 2),
    Expanded(child: loadError != null ? Center(child: Padding(padding: const EdgeInsets.all(24), child: Column(mainAxisSize: MainAxisSize.min, children: [Text('Discover could not load profiles: $loadError', textAlign: TextAlign.center), const SizedBox(height: 12), OutlinedButton.icon(onPressed: _loadProfiles, icon: const Icon(Icons.refresh), label: const Text('Retry'))]))) : visibleProfiles.isEmpty ? Center(child: Text(loading ? 'Loading profiles…' : quickFilter == 1 && ownCity.isEmpty ? 'Add your city in Profile to use Same City.' : 'No profiles match these filters.')) : PageView(scrollDirection: Axis.vertical, children: [_profileCard(profile), _details(profile)])),
  ]);
  Widget _profileCard(MatchProfile p) => GestureDetector(onHorizontalDragStart: (_) => swipeDistance = 0, onHorizontalDragUpdate: (details) => swipeDistance += details.delta.dx, onHorizontalDragEnd: (details) { final distance = swipeDistance; final velocity = details.primaryVelocity ?? 0; swipeDistance = 0; if (distance < -90 || velocity < -450) move(false); if (distance > 90 || velocity > 450) move(true); }, child: Padding(padding: const EdgeInsets.fromLTRB(14, 0, 14, 12), child: ClipRRect(borderRadius: BorderRadius.circular(24), child: LayoutBuilder(builder: (context, box) => Stack(fit: StackFit.expand, children: [ProfilePhoto(imageUrl: _imageUrl(p), blurred: p.blurPhotos && !p.matched), DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Colors.black.withValues(alpha: .22), Colors.transparent, Colors.black.withValues(alpha: .78)]))), Positioned(top: 14, left: 14, right: 14, child: Row(children: List.generate(3, (i) => Expanded(child: Container(height: 3, margin: const EdgeInsets.symmetric(horizontal: 2), decoration: BoxDecoration(color: i == photo ? Colors.white : Colors.white.withValues(alpha: .38), borderRadius: BorderRadius.circular(4))))))), Positioned.fill(child: Row(children: [Expanded(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => setState(() => photo = (photo + 2)))), Expanded(child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: () => setState(() => photo = (photo + 1))))])),  Positioned(top: 30, left: 16, child: Wrap(spacing: 7, children: [if (p.verified) const _Badge(Icons.verified, 'Identity verified', Palette.gold), const _Badge(Icons.circle, 'Active recently', Palette.emerald)])), Positioned(top: 30, right: 15, child: _Badge(Icons.favorite, '${p.compatibility}% match', Palette.ivory, dark: true)), Positioned(left: 20, right: 20, bottom: 99, child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text('${p.name}, ${p.age}', style: const TextStyle(color: Colors.white, fontSize: 31, fontWeight: FontWeight.w800)), const SizedBox(height: 5), Row(children: [const Icon(Icons.location_on, color: Colors.white, size: 15), Text(' ${p.city} · ${p.profession}', style: const TextStyle(color: Colors.white, fontSize: 13))]), const SizedBox(height: 12), Text('“${p.prompt}”', maxLines: 2, style: const TextStyle(color: Colors.white, fontSize: 15, fontStyle: FontStyle.italic))])), Positioned(left: 10, right: 10, bottom: 13, child: Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [_DockAction(icon: Icons.replay, label: 'Rewind', onTap: rewind), _DockAction(icon: Icons.close, label: 'Pass', onTap: () => move(false)), _DockAction(icon: Icons.chat_bubble_outline, label: 'Compliment', onTap: () => _compliment(p)), _DockAction(icon: Icons.favorite, label: liking ? 'Sending…' : 'Like', onTap: () => move(true))]))])))));
  Widget _details(MatchProfile p) {
    final data = p.details;
    final prompts = data['prompts'];
    final promptCards = prompts is List ? prompts.where((item) => item is String && item.trim().isNotEmpty).toList() : <dynamic>[];
    Widget fact(String label, Object? value) => value == null || '$value'.trim().isEmpty ? const SizedBox.shrink() : ListTile(dense: true, contentPadding: EdgeInsets.zero, title: Text(label, style: const TextStyle(color: Palette.muted, fontSize: 12)), subtitle: Text('$value', style: const TextStyle(fontWeight: FontWeight.w600)));
    return ListView(padding: const EdgeInsets.fromLTRB(20, 18, 20, 30), children: [
      Text('${p.name}, ${p.age}', style: const TextStyle(fontSize: 28, fontWeight: FontWeight.w800)),
      Text('${p.city} · ${p.profession}', style: const TextStyle(color: Palette.muted)),
      const SizedBox(height: 18),
      _DetailCard(title: 'A little about me', body: p.bio.isEmpty ? 'This member is still writing their introduction.' : p.bio),
      if (p.voiceSampleUrl != null && p.voiceSampleUrl!.isNotEmpty)
        _DetailCard(title: 'Voice introduction', body: 'Tap to hear ${p.name}\u2019s voice intro.', action: SizedBox(width: double.infinity, child: OutlinedButton.icon(onPressed: () => _playVoiceIntro(p), icon: const Icon(Icons.play_circle_outline), label: const Text('Play voice intro')))),
      _DetailCard(title: 'The details that matter', body: '', action: Column(children: [fact('Education', data['education']), fact('Marriage timeline', data['marriage_timeline']), fact('Family', data['family_type']), fact('Height', data['height_cm'] == null ? data['height'] : '${data['height_cm']} cm'), fact('Prayer', data['prayer_frequency']), fact('Religion', data['religion']), fact('Marital status', data['maritalStatus']), fact('Area', data['area']), fact('Looking for', data['lookingFor']), fact('Father / guardian occupation', data['fatherOccupation']), fact('Mother occupation', data['motherOccupation']), fact('Siblings', data['siblings']), fact('Biradari', data['caste'])])),
      for (var i = 0; i < promptCards.length; i++) _DetailCard(title: 'A little prompt', body: '${promptCards[i]}'),
      if (promptCards.isEmpty) _DetailCard(title: 'A little prompt', body: p.prompt),
      Wrap(spacing: 8, children: [Chip(label: Text(p.sect)), const Chip(label: Text('Family-minded')), const Chip(label: Text('Marriage focused'))]),
      const SizedBox(height: 12),
      Row(children: [Expanded(child: OutlinedButton.icon(onPressed: () => move(false), icon: const Icon(Icons.close), label: const Text('Pass'))), const SizedBox(width: 12), Expanded(child: FilledButton.icon(onPressed: () => move(true), icon: const Icon(Icons.favorite), label: const Text('Like')))]),
      TextButton.icon(onPressed: () => _compliment(p), icon: const Icon(Icons.reply), label: const Text('Send a thoughtful note')),
    ]);
  }
  Future<void> _compliment(MatchProfile p) async {
    final controller = TextEditingController();
    final note = await showModalBottomSheet<String>(context: context, isScrollControlled: true, showDragHandle: true, builder: (sheetContext) => Padding(padding: EdgeInsets.fromLTRB(24, 16, 24, 24 + MediaQuery.viewInsetsOf(sheetContext).bottom), child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Send a thoughtful note', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)), const SizedBox(height: 8), Text('Reply to ${p.name}’s prompt'), const SizedBox(height: 15), TextField(controller: controller, maxLength: 500, maxLines: 3, decoration: const InputDecoration(hintText: 'Write a kind, genuine message…')), const SizedBox(height: 14), SizedBox(width: double.infinity, child: FilledButton(onPressed: () => Navigator.pop(sheetContext, controller.text.trim()), child: const Text('Send compliment')))])));
    controller.dispose();
    if (note == null || note.isEmpty || !mounted) return;
    if (!hasSupabase || p.id.isEmpty || p.id.startsWith('seed-')) { ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Starter profiles are for browsing; compliments can be sent to live members.'))); return; }
    try {
      if (!await humraazBackend.consumeFreeCompliment()) {
        if (mounted) await showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(title: const Text('Compliment limit reached'), content: const Text('You’ve used your 10 free compliments. Explore an upgrade in your Profile to keep sending thoughtful notes.'), actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Maybe later'))]));
        return;
      }
      await humraazBackend.addLike(p.id);
      final threadId = await humraazBackend.getOrCreateThread(p.id);
      await humraazBackend.sendMessage(threadId: threadId, content: note);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your compliment was sent.')));
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not send compliment: ${humraazErrorMessage(error)}'), action: SnackBarAction(label: 'Retry', onPressed: () { _sendCompliment(p, note); })));
    }
  }
  Future<void> _sendCompliment(MatchProfile p, String note) async {
    try {
      await humraazBackend.addLike(p.id);
      final threadId = await humraazBackend.getOrCreateThread(p.id);
      await humraazBackend.sendMessage(threadId: threadId, content: note);
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Your compliment was sent.')));
    } catch (error) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not send compliment: ${humraazErrorMessage(error)}'))); }
  }

  Future<void> _playVoiceIntro(MatchProfile p) async {
    final sample = p.voiceSampleUrl?.trim();
    if (sample == null || sample.isEmpty) return;
    try {
      final url = await humraazBackend.resolveStorageUrl('voice-samples', sample);
      await _voiceIntroPlayer?.stop();
      _voiceIntroPlayer ??= AudioPlayer();
      await _voiceIntroPlayer!.setUrl(url);
      unawaited(_voiceIntroPlayer!.play());
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Could not play voice intro: ${humraazErrorMessage(error)}')));
    }
  }
  void _applyFilters() {
    final query = searchQuery.trim().toLowerCase();
    setState(() {
      visibleProfiles = allProfiles.where((p) {
        final text = '${p.name} ${p.city} ${p.profession} ${p.sect}'.toLowerCase();
        final gender = '${p.details['gender'] ?? ''}'.trim().toLowerCase();
        final city = p.city.trim().toLowerCase();
        final ageRestricted = age.start != 18 || age.end != 100;
        return gender == targetGender &&
            (!ageRestricted || (p.age >= age.start.round() && p.age <= age.end.round())) &&
            (selectedCities.isEmpty || selectedCities.any((value) => value.trim().toLowerCase() == city)) &&
            (sectFilter == 'Any' || sectFilter.trim().toLowerCase() == p.sect.trim().toLowerCase()) &&
            (!verified || p.verified) &&
            (query.isEmpty || text.contains(query)) &&
            (quickFilter != 1 || (ownCity.isNotEmpty && city == ownCity.toLowerCase())) &&
            (quickFilter != 2 || p.verified) &&
            (quickFilter != 3 || (p.voiceSampleUrl?.trim().isNotEmpty ?? false));
      }).toList();
      index = 0;
      previous = null;
      photo = 0;
    });
  }
  Future<void> _filters() async {
    final result = await showModalBottomSheet<DiscoverFilters>(context: context, isScrollControlled: true, builder: (_) => DiscoverFilterSheet(initial: DiscoverFilters(query: searchQuery, cities: selectedCities, age: age, sect: sectFilter, verifiedOnly: verified)));
    if (result == null || !mounted) return;
    age = result.age; selectedCities = result.cities; sectFilter = result.sect; verified = result.verifiedOnly; searchQuery = result.query; _applyFilters();
  }
}

class _Badge extends StatelessWidget { final IconData icon; final String label; final Color color; final bool dark; const _Badge(this.icon, this.label, this.color, {this.dark = false}); @override Widget build(BuildContext context) => Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6), decoration: BoxDecoration(color: color.withValues(alpha: .94), borderRadius: BorderRadius.circular(18)), child: Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: 12, color: dark ? Palette.emerald : Colors.white), const SizedBox(width: 4), Text(label, style: TextStyle(color: dark ? Palette.emerald : Colors.white, fontSize: 10, fontWeight: FontWeight.bold))])); }
class _DockAction extends StatelessWidget { final IconData icon; final String label; final VoidCallback onTap; const _DockAction({required this.icon, required this.label, required this.onTap}); @override Widget build(BuildContext context) => Column(mainAxisSize: MainAxisSize.min, children: [Material(color: Palette.ivory, elevation: 3, shape: const CircleBorder(), child: InkWell(customBorder: const CircleBorder(), onTap: onTap, child: Padding(padding: const EdgeInsets.all(13), child: Icon(icon, color: Palette.emerald, size: 22)))), const SizedBox(height: 4), Text(label, style: const TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold))]); }
class _DetailCard extends StatelessWidget { final String title, body; final Widget? action; const _DetailCard({required this.title, required this.body, this.action}); @override Widget build(BuildContext context) => Card(color: Colors.white, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)), child: Padding(padding: const EdgeInsets.all(17), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 8), Text(body), if (action != null) action!]))); }
