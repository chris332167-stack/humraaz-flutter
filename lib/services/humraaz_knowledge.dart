String humraazKnowledgeReply(String message) {
  final text = message.toLowerCase();
  if (text.contains('privacy') || text.contains('photo') || text.contains('selfie') || text.contains('data')) {
    return 'Aap ki privacy bohat important hai. Humraaz par selfie private review ke liye hoti hai, aur photo visibility aap ke settings aur mutual connection ke mutabiq hoti hai. Profile tab mein Privacy & Security khol kar controls dekh sakte hain.';
  }
  if (text.contains('wali') || text.contains('guardian') || text.contains('family')) {
    return 'Bilkul, family ki involvement har ghar mein mukhtalif hoti hai. Aap chat mein Wali mode on kar sakte hain, aur apni expectations profile par araam se share karein. Behtareen rishta khuli aur izzat-daar guftagu se shuru hota hai.';
  }
  if (text.contains('safety') || text.contains('report') || text.contains('block')) {
    return 'Agar kisi baat se discomfort ho, chat ke menu se profile block ya report karein. Report Humraaz review ke liye bheji jati hai; apni personal ya financial details kabhi share na karein.';
  }
  if (text.contains('like') || text.contains('match') || text.contains('message') || text.contains('chat')) {
    return 'Discover mein kisi profile ko like karein; jab dono taraf se like ho, mutual match ban jata hai. Phir Matches & Chat se baat shuru kar sakte hain—Assalam-o-Alaikum ek pyara start hai.';
  }
  if (text.contains('profile') || text.contains('bio') || text.contains('prompt')) {
    return 'Achi profile mein clear photos, mukhtasar magar sachcha bio, aur aap ki values nazar aati hain. Profile tab se details complete karein; prompts mein apni asli pasand aur family expectations likhein.';
  }
  if (text.contains('plan') || text.contains('payment') || text.contains('subscription')) {
    return 'Aap ka Basic plan profile aur introductions ke liye hai. Paid membership/payment options app mein enable hon to Your Plan section se details dekhein; kisi shakhs ko direct payment na bhejein.';
  }
  if (text.contains('assalam') || text.contains('salaam') || text.contains('hello') || text.contains('hi ')) {
    return 'Wa-Alaikum-Salaam! Khush aamdeed. Main Humraaz Concierge hoon—profile, privacy, family involvement, ya thoughtful introductions ke hawale se kya maloom karna chahenge?';
  }
  return 'Samajh gaya. Humraaz par hum izzat, sachchai, family values, aur safe introductions ko ahmiyat dete hain. Aap apni priorities thori aur detail se batayein, main relevant guidance share karta hoon.';
}

int humraazVoiceSeed(String profileId) => profileId.codeUnits.fold(17, (value, unit) => (value * 31 + unit) & 0x7fffffff);

Map<String, double> humraazVoiceTuning(String profileId, String gender) {
  final seed = humraazVoiceSeed(profileId);
  final female = gender.toLowerCase() == 'female';
  return {
    'pitch': (female ? 1.04 : 0.91) + (seed % 13) / 100,
    'rate': (female ? 0.46 : 0.44) + ((seed ~/ 13) % 9) / 100,
  };
}

bool humraazVoiceNameMatchesGender(String name, String gender) {
  final lower = name.toLowerCase();
  final female = lower.contains('female') || lower.contains('woman') || lower.contains('samantha') || lower.contains('zira') || lower.contains('susan') || lower.contains('sara') || lower.contains('heera') || lower.contains('karen');
  final male = lower.contains('male') || lower.contains('man') || lower.contains('david') || lower.contains('mark') || lower.contains('daniel') || lower.contains('james') || lower.contains('ravi');
  return gender.toLowerCase() == 'female' ? female && !male : male && !female;
}
