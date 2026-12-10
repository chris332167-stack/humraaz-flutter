class MatchProfile {
  final String id, name, city, profession, sect, prompt, bio, image;
  final int age, compatibility;
  final bool verified, online, blurPhotos, matched;
  final Map<String, dynamic> details;
  final String? voiceSampleUrl;
  const MatchProfile({this.id = '', required this.name, required this.city, required this.profession, required this.sect, required this.prompt, required this.bio, required this.image, required this.age, required this.compatibility, this.verified = true, this.online = true, this.blurPhotos = false, this.matched = false, this.details = const {}, this.voiceSampleUrl});

  MatchProfile copyWith({bool? blurPhotos, bool? matched, String? voiceSampleUrl}) => MatchProfile(
        id: id, name: name, city: city, profession: profession, sect: sect, prompt: prompt, bio: bio, image: image,
        age: age, compatibility: compatibility, verified: verified, online: online,
        blurPhotos: blurPhotos ?? this.blurPhotos, matched: matched ?? this.matched, details: details, voiceSampleUrl: voiceSampleUrl ?? this.voiceSampleUrl,
      );
}

const profiles = [
  MatchProfile(id: 'seed-ayesha', name: 'Ayesha', age: 26, city: 'Lahore', profession: 'Product designer', sect: 'Sunni', compatibility: 92, prompt: 'A non-negotiable value in my home is kindness, always.', bio: 'I find joy in slow mornings, old Lahore streets, and making a home feel warm for everyone in it.', image: 'photo-1534528741775-53994a69daeb', verified: false, online: false, details: {'gender': 'female'}),
  MatchProfile(id: 'seed-mariam', name: 'Mariam', age: 25, city: 'Karachi', profession: 'Architect', sect: 'Sunni', compatibility: 88, prompt: 'My ideal Sunday is chai with family and a good book.', bio: 'Architect by day, enthusiastic home cook by evening. Hoping to meet someone grounded and curious.', image: 'photo-1524504388940-b1c1722653e1', verified: false, online: false, details: {'gender': 'female'}),
  MatchProfile(id: 'seed-zara', name: 'Zara', age: 27, city: 'Islamabad', profession: 'Doctor', sect: 'Shia', compatibility: 85, prompt: 'The little things that make me happy: rain and fresh parathas.', bio: 'Family is my anchor. I love the Margalla trails, meaningful conversation, and a little adventure.', image: 'photo-1531123897727-8f129e1688ce', verified: false, online: false, details: {'gender': 'female'}),
  MatchProfile(id: 'seed-hira', name: 'Hira', age: 24, city: 'London', profession: 'Teacher', sect: 'Sunni', compatibility: 81, prompt: 'A value I hope to pass on: generosity with your time.', bio: 'Pakistani roots, London life. I am happiest around loved ones and always planning my next trip.', image: 'photo-1529139574466-a303027c1d8b', verified: false, online: false, details: {'gender': 'female'}),
];

const cities = ['Lahore', 'Karachi', 'Islamabad', 'Rawalpindi', 'Faisalabad', 'Multan', 'Sialkot', 'Peshawar', 'UK', 'US', 'UAE', 'Canada'];
const demoThreads = [
  {'name': 'Ayesha Khan', 'message': 'Assalam-o-Alaikum! I loved your prompt…', 'time': 'Starter preview', 'image': 'photo-1534528741775-53994a69daeb', 'gender': 'female'},
  {'name': 'Sana Ahmed', 'message': 'That sounds like a lovely place.', 'time': 'Starter preview', 'image': 'photo-1524504388940-b1c1722653e1', 'gender': 'female'},
  {'name': 'Mariam Ali', 'message': 'JazakAllah, looking forward to it!', 'time': 'Starter preview', 'image': 'photo-1531123897727-8f129e1688ce', 'gender': 'female'},
];
