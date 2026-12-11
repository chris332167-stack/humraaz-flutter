import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import '../core/demo_data.dart';
import '../core/theme.dart';
import '../core/supabase_config.dart';
import '../services/humraaz_backend.dart';
import '../widgets/local_photo.dart';

class OnboardingScreen extends StatefulWidget { const OnboardingScreen({super.key}); @override State<OnboardingScreen> createState() => _OnboardingScreenState(); }
class _OnboardingScreenState extends State<OnboardingScreen> {
  final page = PageController(); final fields = List.generate(18, (_) => TextEditingController());
  final prompts = ['My ideal Sunday in Lahore is…', 'A non-negotiable value in my home…', 'A little thing that makes me happy…'];
  int step = 0; String gender = ''; String city = cities.first; DateTime? dob; bool wali = false, halal = true, saving = false, pickingMedia = false; XFile? selfie; String? existingSelfiePath, selfieStatus; List<XFile> photos = []; List<String> existingGalleryPaths = []; final answers = <String, dynamic>{};
  final titles = ['What should we call you?', 'When is your birthday?', 'Where do your roots lead?', 'What keeps you grounded?', 'What does a future look like?', 'Share a little of your story', 'Bring your profile to life'];
  @override void initState() { super.initState(); final value = supabaseClient?.auth.currentUser?.userMetadata?['full_name']; if (value is String && value.trim().isNotEmpty) { final parts = value.trim().split(RegExp(r'\s+')); fields[0].text = parts.first; if (parts.length > 1) fields[1].text = parts.skip(1).join(' '); } _loadExistingProfile(); }

  Future<void> _loadExistingProfile() async {
    if (!hasSupabase || supabaseClient?.auth.currentUser == null) return;
    try {
      final value = await humraazBackend.loadOwnProfile();
      if (!mounted || value == null) return;
      setState(() {
        fields[0].text = '${value['first_name'] ?? fields[0].text}';
        fields[1].text = '${value['last_name'] ?? fields[1].text}';
        fields[2].text = '${value['height_cm'] ?? ''}';
        fields[3].text = '${value['caste'] ?? ''}';
        fields[4].text = '${value['profession'] ?? ''}';
        fields[11].text = '${value['religion'] ?? ''}';
        fields[12].text = '${value['maritalStatus'] ?? ''}';
        fields[13].text = '${value['area'] ?? ''}';
        fields[14].text = '${value['lookingFor'] ?? ''}';
        fields[15].text = '${value['fatherOccupation'] ?? ''}';
        fields[16].text = '${value['motherOccupation'] ?? ''}';
        fields[17].text = '${value['siblings'] ?? ''}';
        fields[8].text = '${value['bio'] ?? ''}';
        final promptsValue = value['prompts'];
        if (promptsValue is List) { for (var i = 0; i < 3 && i < promptsValue.length; i++) { fields[5 + i].text = '${promptsValue[i]}'; } }
        gender = '${value['gender'] ?? ''}'.replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase());
        final cityValue = '${value['city'] ?? city}';
        if (cities.contains(cityValue)) city = cityValue;
        dob = DateTime.tryParse('${value['date_of_birth'] ?? ''}');
        for (final key in ['sect', 'prayer_frequency', 'education', 'marriage_timeline', 'family_type']) { if (value[key] != null) answers[key] = value[key]; }
        wali = value['wali_mode'] == true;
        halal = value['halal_habits'] != false;
        final rawGallery = value['gallery_paths'];
        if (rawGallery is List) existingGalleryPaths = rawGallery.whereType<String>().toList();
        existingSelfiePath = value['selfie_path']?.toString();
        selfieStatus = '${value['selfie_status'] ?? ''}';
      });
    } catch (error) {
      if (mounted) _error('Could not load your saved profile: ${humraazErrorMessage(error)}');
    }
  }
  Future<void> next() async {
    if (step == 0 && (fields[0].text.trim().isEmpty || fields[1].text.trim().isEmpty || gender.isEmpty)) return _error('Add your name and choose a gender.');
    if (step == 1 && (dob == null || DateTime.now().difference(dob!).inDays < 6574)) return _error('Please choose a date confirming you are 18 or older.');
    if (step == 5 && fields[8].text.trim().length < 45) return _error('Your bio needs at least 45 characters.');
    if (step < 6) {
      setState(() => step++);
      await page.nextPage(duration: const Duration(milliseconds: 300), curve: Curves.easeOutCubic);
      return;
    }
    if (photos.length + existingGalleryPaths.length < 3) return _error('Add at least 3 photos to continue.');
    if (!hasSupabase) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: const Text('Humraaz is offline. Your profile and selected photos have not been saved.'),
        action: SnackBarAction(label: 'Retry', onPressed: () { next(); }),
      ));
      return;
    }
    if (hasSupabase) {
      setState(() => saving = true);
      try {
        await humraazBackend.saveOnboardingProfile(
          values: {
            'first_name': fields[0].text.trim(),
            'last_name': fields[1].text.trim(),
            'gender': gender.toLowerCase(),
            'date_of_birth': DateFormat('yyyy-MM-dd').format(dob!),
            'city': city,
            'height_cm': int.tryParse(fields[2].text) ?? ((int.tryParse(fields[9].text) ?? 0) * 30.48 + (int.tryParse(fields[10].text) ?? 0) * 2.54).round(),
            'caste': fields[3].text.trim(),
            'profession': fields[4].text.trim(),
            'religion': fields[11].text.trim(),
            'maritalStatus': fields[12].text.trim(),
            'area': fields[13].text.trim(),
            'lookingFor': fields[14].text.trim(),
            'fatherOccupation': fields[15].text.trim(),
            'motherOccupation': fields[16].text.trim(),
            'siblings': fields[17].text.trim(),
            'bio': fields[8].text.trim(),
            'prompts': [fields[5].text, fields[6].text, fields[7].text],
            'sect': answers['sect'],
            'prayer_frequency': answers['prayer_frequency'],
            'halal_habits': halal,
            'education': answers['education'],
            'marriage_timeline': answers['marriage_timeline'],
            'family_type': answers['family_type'],
            'wali_mode': wali,
            'onboardingComplete': true,
            'profileVisible': true,
          },
          existingPhotoPaths: existingGalleryPaths,
          photos: photos,
          selfie: selfie,
        );
      } catch (error) {
        if (mounted) {
          final message = _errorMessage(error);
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(
            content: Text(message),
            duration: const Duration(seconds: 10),
            action: SnackBarAction(label: 'Retry', onPressed: () { next(); }),
          ));
        }
        return;
      } finally {
        if (mounted) setState(() => saving = false);
      }
    }
    if (mounted) context.go('/home');
  }
  void _error(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  String _errorMessage(Object error) {
    final dynamic failure = error;
    try {
      final dynamic message = failure.message;
      if (message is String && message.trim().isNotEmpty) {
        final details = <String>[message.trim()];
        try { final dynamic value = failure.details; if (value is String && value.trim().isNotEmpty) details.add(value.trim()); } catch (_) {}
        try { final dynamic value = failure.hint; if (value is String && value.trim().isNotEmpty) details.add(value.trim()); } catch (_) {}
        return details.join('\n');
      }
    } catch (_) {}
    return error.toString();
  }
  Future<void> pickPhotos() async { if (pickingMedia) return; setState(() => pickingMedia = true); try { final picked = await ImagePicker().pickMultiImage(imageQuality: 82); if (picked.isNotEmpty && mounted) { final available = (6 - existingGalleryPaths.length - photos.length).clamp(0, 6).toInt(); setState(() => photos = [...photos, ...picked.take(available)]); } } catch (error) { if (mounted) _error(_errorMessage(error)); } finally { if (mounted) setState(() => pickingMedia = false); } }
  Future<void> captureSelfie() async { if (pickingMedia) return; setState(() => pickingMedia = true); try { final image = await ImagePicker().pickImage(source: ImageSource.camera, preferredCameraDevice: CameraDevice.front, imageQuality: 88); if (image != null && mounted) setState(() => selfie = image); } catch (error) { if (mounted) _error(_errorMessage(error)); } finally { if (mounted) setState(() => pickingMedia = false); } }
  @override void dispose() { page.dispose(); for (final field in fields) { field.dispose(); } super.dispose(); }
  @override Widget build(BuildContext context) => Scaffold(body: SafeArea(child: Column(children: [Padding(padding: const EdgeInsets.fromLTRB(12, 8, 22, 8), child: Row(children: [IconButton(onPressed: step == 0 ? () => context.pop() : () { setState(() => step--); page.previousPage(duration: const Duration(milliseconds: 240), curve: Curves.easeOut); }, icon: const Icon(Icons.arrow_back)), Expanded(child: ClipRRect(borderRadius: BorderRadius.circular(8), child: LinearProgressIndicator(value: (step + 1) / 7, minHeight: 5, color: Palette.emerald, backgroundColor: Palette.sage))), const SizedBox(width: 12), Text('${step + 1}/7', style: const TextStyle(color: Palette.muted))])), Expanded(child: PageView(controller: page, physics: const NeverScrollableScrollPhysics(), children: List.generate(7, _buildStep))), Padding(padding: const EdgeInsets.fromLTRB(22, 8, 22, 18), child: SizedBox(width: double.infinity, height: 54, child: FilledButton(onPressed: saving ? null : next, style: FilledButton.styleFrom(backgroundColor: Palette.emerald, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))), child: saving ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)) : Text(step == 6 ? 'Finish my profile' : 'Continue'))))])));
  Widget _buildStep(int index) => SingleChildScrollView(padding: const EdgeInsets.fromLTRB(24, 26, 24, 30), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(titles[index], style: const TextStyle(fontSize: 29, fontWeight: FontWeight.w800, height: 1.2)), const SizedBox(height: 8), Text(['We’ll use your first name on your profile.', 'You must be 18 or older to join.', 'Help us find the right community for you.', 'Share only what feels comfortable.', 'A few thoughtful details help with compatibility.', 'Let people see the person behind your profile.', 'Choose photos that feel like you.'][index], style: const TextStyle(color: Palette.muted)), const SizedBox(height: 27), ..._content(index)]));
  List<Widget> _content(int i) => switch (i) {
    0 => [TextField(controller: fields[0], textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'First name')), const SizedBox(height: 12), TextField(controller: fields[1], textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Last name')), const SizedBox(height: 20), const Text('I am', style: TextStyle(fontWeight: FontWeight.bold)), const SizedBox(height: 10), Wrap(spacing: 10, children: ['Male', 'Female'].map((v) => ChoiceChip(label: Text(v), selected: gender == v, onSelected: (_) => setState(() => gender = v))).toList())],
    1 => [Container(padding: const EdgeInsets.all(15), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)), child: CalendarDatePicker(initialDate: dob ?? DateTime(1998, 1, 1), firstDate: DateTime(1940), lastDate: DateTime.now(), onDateChanged: (v) => setState(() => dob = v))), const SizedBox(height: 12), OutlinedButton.icon(onPressed: () async { final picked = await showDatePicker(context: context, firstDate: DateTime(1940), lastDate: DateTime.now(), initialDate: dob ?? DateTime(1998)); if (picked != null) setState(() => dob = picked); }, icon: const Icon(Icons.edit_calendar), label: Text(dob == null ? 'Choose date · DD/MM/YYYY' : DateFormat('dd/MM/yyyy').format(dob!)))],
    2 => [DropdownButtonFormField<String>(value: city, decoration: const InputDecoration(labelText: 'City'), items: cities.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setState(() => city = v ?? city)), const SizedBox(height: 12), TextField(controller: fields[13], decoration: const InputDecoration(labelText: 'Area / neighborhood (optional)')), const SizedBox(height: 14), const Text('Height', style: TextStyle(fontWeight: FontWeight.w600)), const SizedBox(height: 8), Row(children: [Expanded(child: TextField(controller: fields[9], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Feet'))), const SizedBox(width: 10), Expanded(child: TextField(controller: fields[10], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Inches')))]), const SizedBox(height: 8), TextField(controller: fields[2], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Height in cm', hintText: 'e.g. 165'))],
    3 => [DropdownButtonFormField<String>(value: answers['sect'] as String?, decoration: const InputDecoration(labelText: 'Sect'), items: ['Sunni', 'Shia', 'Other'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setState(() => answers['sect'] = v)), const SizedBox(height: 12), TextField(controller: fields[11], decoration: const InputDecoration(labelText: 'Religion / school of thought')), const SizedBox(height: 12), TextField(controller: fields[12], decoration: const InputDecoration(labelText: 'Marital status')), const SizedBox(height: 12), TextField(controller: fields[3], decoration: const InputDecoration(labelText: 'Caste / Biradari (optional)')), const SizedBox(height: 12), DropdownButtonFormField<String>(value: answers['prayer_frequency'] as String?, decoration: const InputDecoration(labelText: 'Prayer frequency'), items: ['Five times a day', 'Most prayers', 'Learning / building consistency', 'Prefer not to say'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setState(() => answers['prayer_frequency'] = v)), const SizedBox(height: 12), SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('I follow halal food habits'), value: halal, onChanged: (v) => setState(() => halal = v))],
    4 => [DropdownButtonFormField<String>(value: answers['education'] as String?, decoration: const InputDecoration(labelText: 'Education level'), items: ['High school', 'Bachelor’s', 'Master’s', 'Doctorate', 'Other'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setState(() => answers['education'] = v)), const SizedBox(height: 12), TextField(controller: fields[4], decoration: const InputDecoration(labelText: 'Profession')), const SizedBox(height: 12), TextField(controller: fields[14], maxLines: 2, decoration: const InputDecoration(labelText: 'What are you looking for?')), const SizedBox(height: 12), TextField(controller: fields[15], decoration: const InputDecoration(labelText: 'Father / guardian occupation (optional)')), const SizedBox(height: 12), TextField(controller: fields[16], decoration: const InputDecoration(labelText: 'Mother occupation (optional)')), const SizedBox(height: 12), TextField(controller: fields[17], keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'Siblings (optional)')), const SizedBox(height: 12), DropdownButtonFormField<String>(value: answers['marriage_timeline'] as String?, decoration: const InputDecoration(labelText: 'Marriage timeline'), items: ['Within 6 months', '1–2 years', 'Not sure yet'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setState(() => answers['marriage_timeline'] = v)), const SizedBox(height: 12), DropdownButtonFormField<String>(value: answers['family_type'] as String?, decoration: const InputDecoration(labelText: 'Family type'), items: ['Nuclear', 'Joint'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(), onChanged: (v) => setState(() => answers['family_type'] = v)), SwitchListTile(contentPadding: EdgeInsets.zero, title: const Text('Wali / chaperone mode'), value: wali, onChanged: (v) => setState(() => wali = v))],
    5 => [for (var j = 0; j < 3; j++) Padding(padding: const EdgeInsets.only(bottom: 10), child: TextField(controller: fields[5 + j], maxLines: 2, decoration: InputDecoration(labelText: prompts[j], hintText: 'Your answer…'))), const SizedBox(height: 8), TextField(controller: fields[8], minLines: 3, maxLines: 5, maxLength: 300, decoration: const InputDecoration(labelText: 'About me · at least 45 characters', hintText: 'A few sentences about what matters to you'))],
    _ => [Container(width: double.infinity, padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Palette.sage, borderRadius: BorderRadius.circular(18)), child: Column(children: [const Icon(Icons.add_a_photo_outlined, color: Palette.emerald, size: 35), const SizedBox(height: 8), Text('${photos.length + existingGalleryPaths.length} photos selected · add 3 to 6', style: const TextStyle(fontWeight: FontWeight.w600)), TextButton(onPressed: pickingMedia ? null : pickPhotos, child: Text(pickingMedia ? 'Opening…' : 'Choose from gallery'))])), const SizedBox(height: 12), if (photos.isNotEmpty) ReorderableWrap(photos: photos, onReorder: (a, b) => setState(() { final item = photos.removeAt(a); photos.insert(b, item); })), const SizedBox(height: 10), Container(padding: const EdgeInsets.all(16), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18)), child: Column(children: [Row(children: [if (selfie == null) const CircleAvatar(radius: 25, backgroundColor: Palette.sage, child: Icon(Icons.face_retouching_natural, color: Palette.emerald)) else ClipOval(child: LocalPhoto(file: selfie!, width: 50, height: 50)), const SizedBox(width: 12), Expanded(child: Text(selfieStatus?.toLowerCase() == 'pending' ? 'Selfie submitted — pending admin review' : selfie != null ? 'Selfie captured · pending review' : existingSelfiePath != null ? 'Selfie submitted · pending review' : 'Live selfie verification', style: const TextStyle(fontWeight: FontWeight.w600))), if (selfieStatus?.toLowerCase() != 'pending') TextButton(onPressed: pickingMedia ? null : captureSelfie, child: Text(pickingMedia ? 'Opening…' : selfie == null && existingSelfiePath == null ? 'Verify' : 'Retake'))]), const SizedBox(height: 8), const Text('Center your face in good lighting. Your camera will open for a live capture.', style: TextStyle(fontSize: 12, color: Palette.muted))]))]
  };
}

class ReorderableWrap extends StatelessWidget {
  final List<XFile> photos; final void Function(int, int) onReorder;
  const ReorderableWrap({super.key, required this.photos, required this.onReorder});
  @override Widget build(BuildContext context) => Wrap(spacing: 8, runSpacing: 8, children: List.generate(photos.length, (i) => Draggable<int>(data: i, feedback: Material(child: LocalPhoto(file: photos[i], width: 70, height: 80)), childWhenDragging: const SizedBox(width: 70, height: 80), child: DragTarget<int>(onAcceptWithDetails: (details) => onReorder(details.data, i), builder: (_, __, ___) => ClipRRect(borderRadius: BorderRadius.circular(12), child: LocalPhoto(file: photos[i], width: 70, height: 80))))));
}
