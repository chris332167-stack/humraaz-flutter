String? humraazBoundaryReply(String message) {
  final text = message.toLowerCase();
  final asksForPhoto = RegExp(r'\b(selfie|photo|photos|picture|pictures|pics|pic)\b').hasMatch(text) &&
      RegExp(r'\b(send|share|show|see|view|bhejo|bhejdo|dikhao|dikha|forward|snap)\b').hasMatch(text);
  if (asksForPhoto) {
    return 'Maazrat, main selfie ya personal photos share/request nahi karta. Humraaz par guftagu respectful aur platform ke andar rakhein; selfie sirf private verification ke liye hoti hai. I can’t request or share personal pictures.';
  }
  if (RegExp(r'\b(whatsapp|whats app|phone number|mobile number|contact number|instagram|snapchat|facebook|telegram|social handle|social media|handle)\b').hasMatch(text)) {
    return 'Maazrat, main WhatsApp, phone number, ya social handles exchange nahi karta. Pehle Humraaz par baat aur family involvement ko tarjeeh dein. I can’t move this conversation off-platform.';
  }
  if (RegExp(r'\b(meet|meetup|meet up|date|coffee|dinner|milna|milo|mulaqat|bahar chalein|bahar chalo)\b').hasMatch(text)) {
    return 'Maazrat, main private one-to-one meetup arrange nahi karta. Agar dono families comfortable hon, to Humraaz ke safe tareeqe aur family involvement ke saath agla qadam discuss karein. I can’t arrange a casual private meetup.';
  }
  return null;
}

String humraazKnowledgeReply(
  String message, {
  Map<String, dynamic> profile = const {},
  List<Map<String, dynamic>> history = const [],
}) {
  final boundary = humraazBoundaryReply(message);
  if (boundary != null) return boundary;
  final text = message.toLowerCase().trim();
  final city = '${profile['city'] ?? ''}'.trim();
  final profession = '${profile['profession'] ?? ''}'.trim();
  final bio = '${profile['bio'] ?? ''}'.trim();
  final feminine = '${profile['gender'] ?? ''}'.trim().toLowerCase() == 'female';
  final previousReplies = history.reversed
      .where((item) => item['role'] == 'assistant')
      .map((item) => '${item['content'] ?? ''}'.toLowerCase())
      .toList();
  final lastReply = previousReplies.isEmpty ? '' : previousReplies.first;
  String fresh(List<String> options) {
    final unused = options.where((option) => option.toLowerCase() != lastReply).toList();
    return unused.isEmpty ? options.first : unused.first;
  }

  if (RegExp(r'^(hi|hello|hey|salam|salaam|assalam.?o.?alaikum|assalamu.?alaikum)[!.?,\s]*$').hasMatch(text)) {
    return fresh([
      'Walaikum Assalam! Hello, kesy ho?',
      'Hey! Main theek hoon, aap sunao kesy ho?',
      'Wa Alaikum Assalam 😊 Aap ka din kaisa ja raha hai?',
    ]);
  }
  if (RegExp(r'\b(kahan se ho|kidhar se ho|where are you from|which city|aap kahan rehte)\b').hasMatch(text)) {
    if (city.isNotEmpty && profession.isNotEmpty) {
      return 'Main $city se hoon, yahan ${profession.toLowerCase()} ke taur par kaam ${feminine ? 'karti' : 'karta'} hoon. Aap kahan se hain?';
    }
    if (city.isNotEmpty) return 'Main $city se hoon. Aap kahan se hain?';
    return 'Main Pakistan se hoon. Aap kis shehar se hain?';
  }
  if (RegExp(r'\b(family|family values|values|ghar|khandan|parents|home|peaceful|happy home)\b').hasMatch(text)) {
    final bioDetail = bio.isEmpty ? '' : ' Meri profile mein bhi ${bio.length > 100 ? '${bio.substring(0, 97)}…' : bio}';
    return 'Mere liye family ka matlab ek doosre ki izzat, mushkil waqt mein saath, aur khul kar baat karna hai.$bioDetail Aap ke ghar mein kaunsi value sab se zyada important hai?';
  }
  if (RegExp(r'\b(privacy|photo|selfie|data)\b').hasMatch(text)) {
    return 'Aap ki privacy important hai. Main personal photos, contact details ya off-platform baat share nahi karta; Humraaz par respectful guftagu hi behtar hai.';
  }
  if (RegExp(r'\b(how are you|kesy ho|kaise ho|theek ho)\b').hasMatch(text)) {
    return fresh(['Alhamdulillah, main theek hoon. Aap sunayein, aaj ka din kaisa raha?', 'Main bilkul theek, shukriya 😊 Aap ka kya haal hai?']);
  }
  if (RegExp(r'\b(what do you do|profession|job|work|kaam kya|kya karte)\b').hasMatch(text) && profession.isNotEmpty) {
    return 'Main ${profession.toLowerCase()} hoon${city.isEmpty ? '' : ' aur $city mein kaam ${feminine ? 'karti' : 'karta'} hoon'}. Aap apne kaam mein sab se zyada kya enjoy karte hain?';
  }
  if (text.contains('privacy') || text.contains('photo') || text.contains('selfie') || text.contains('data')) {
    return 'Aap ki privacy bohat important hai. Profile tab mein Privacy & Security se apne controls dekh sakte hain.';
  }
  if (text.contains('wali') || text.contains('guardian') || text.contains('family')) {
    return 'Family ki involvement har ghar mein mukhtalif hoti hai. Aap apni expectations araam se share karein; izzat aur khuli guftagu achi shuruat hoti hai.';
  }
  if (text.contains('safety') || text.contains('report') || text.contains('block')) {
    return 'Agar kisi baat se discomfort ho, chat ke menu se profile block ya report karein. Apni personal ya financial details kabhi share na karein.';
  }
  if (text.contains('like') || text.contains('match') || text.contains('message') || text.contains('chat')) {
    return 'Discover mein mutual like hone par match ban jata hai, phir aap araam se baat shuru kar sakte hain.';
  }
  if (text.contains('profile') || text.contains('bio') || text.contains('prompt')) {
    return 'Mujhe apni profile mein sachchi aur meaningful baatein likhna pasand hai. Aap ke liye partner mein sab se important quality kya hai?';
  }
  return fresh([
    'Achha, samajh rahi hoon. Aap is bare mein thora aur batayein?',
    'Yeh interesting hai. Aap ke liye is mein sab se important baat kya hai?',
    'Haan, bilkul. Aap ki apni soch is bare mein kya hai?',
  ]);
}

int humraazVoiceSeed(String profileId) => profileId.codeUnits.fold(17, (value, unit) => (value * 31 + unit) & 0x7fffffff);

Map<String, double> humraazVoiceTuning(String profileId, String gender) {
  final seed = humraazVoiceSeed(profileId);
  final female = gender.toLowerCase() == 'female';
  return {
    'pitch': (female ? 1.04 : 0.88) + (seed % 7) / 100,
    'rate': (female ? 0.46 : 0.44) + ((seed ~/ 13) % 9) / 100,
  };
}

bool humraazVoiceNameMatchesGender(String name, String gender) {
  final lower = name.toLowerCase();
  final female = lower.contains('female') || lower.contains('woman') || lower.contains('samantha') || lower.contains('zira') || lower.contains('susan') || lower.contains('sara') || lower.contains('heera') || lower.contains('karen') || lower.contains('uzma') || lower.contains('neerja') || lower.contains('sonia') || lower.contains('jenny');
  final male = lower.contains('male') || lower.contains('man') || lower.contains('david') || lower.contains('mark') || lower.contains('daniel') || lower.contains('james') || lower.contains('ravi') || lower.contains('asad') || lower.contains('prabhat');
  return gender.toLowerCase() == 'female' ? female && !male : male && !female;
}
