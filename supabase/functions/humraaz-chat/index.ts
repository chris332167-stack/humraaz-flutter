import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.45.0'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

const clean = (value: unknown, max = 700) => typeof value === 'string' ? value.trim().slice(0, max) : typeof value === 'number' && Number.isFinite(value) ? String(value).slice(0, max) : ''
const isBoundaryRequest = (text: string) => {
  const message = text.toLowerCase()
  if (/\b(selfie|photo|pictures?|pics?)\b/.test(message) && /\b(send|share|show|see|bhejo|bhejdo|dikhao|dikha)\b/.test(message)) {
    return 'Maazrat, main selfie ya personal photos share/request nahi karta. Humraaz par guftagu respectful aur platform ke andar rakhein; selfie sirf private verification ke liye hoti hai.'
  }
  if (/\b(whatsapp|whats app|phone number|mobile number|contact number|instagram|snapchat|facebook|telegram|social handle)\b/.test(message)) {
    return 'Maazrat, main WhatsApp, phone number, ya social handles exchange nahi karta. Pehle Humraaz par baat aur family involvement ko tarjeeh dein.'
  }
  if (/\b(meet|meetup|meet up|date|coffee|dinner|milna|milo|mulaqat)\b/.test(message)) {
    return 'Maazrat, main private one-to-one meetup arrange nahi karta. Agar dono families comfortable hon, to Humraaz ke safe tareeqe aur family involvement ke saath agla qadam discuss karein.'
  }
  return ''
}

function replyFor(message: string, profile: Record<string, unknown>, history: Array<Record<string, unknown>>) {
  const text = message.toLowerCase().trim()
  const city = clean(profile.city, 100)
  const profession = clean(profile.profession, 100)
  const bio = clean(profile.bio, 220)
  const feminine = clean(profile.gender, 20).toLowerCase() === 'female'
  const previous = history.filter((item) => item.role === 'assistant').map((item) => clean(item.content, 1000).toLowerCase())
  const fresh = (options: string[]) => options.find((option) => !previous.includes(option.toLowerCase())) ?? options[0]
  const boundary = isBoundaryRequest(message)
  if (boundary) return boundary

  if (/^(hi|hello|hey|salam|salaam|assalam.?o.?alaikum|assalamu.?alaikum)[!.?,\s]*$/.test(text)) {
    return fresh(['Walaikum Assalam! Hello, kesy ho?', 'Hey! Main theek hoon, aap sunao kesy ho?', 'Wa Alaikum Assalam 😊 Aap ka din kaisa ja raha hai?'])
  }
  if (/\b(kahan se ho|kidhar se ho|where are you from|which city|aap kahan rehte)\b/.test(text)) {
    if (city && profession) return `Main ${city} se hoon, yahan ${profession.toLowerCase()} ke taur par kaam ${feminine ? 'karti' : 'karta'} hoon. Aap kahan se hain?`
    if (city) return `Main ${city} se hoon. Aap kahan se hain?`
    return 'Main Pakistan se hoon. Aap kis shehar se hain?'
  }
  if (/\b(family|family values|values|ghar|khandan|parents|home|peaceful|happy home)\b/.test(text)) {
    const detail = bio ? ` Meri profile mein bhi ${bio}.` : ''
    return `Mere liye family ka matlab ek doosre ki izzat, mushkil waqt mein saath, aur khul kar baat karna hai.${detail} Aap ke ghar mein kaunsi value sab se zyada important hai?`
  }
  if (/\b(how are you|kesy ho|kaise ho|theek ho)\b/.test(text)) return fresh(['Alhamdulillah, main theek hoon. Aap sunayein, aaj ka din kaisa raha?', 'Main bilkul theek, shukriya 😊 Aap ka kya haal hai?'])
  if (/\b(what do you do|profession|job|work|kaam kya|kya karte)\b/.test(text) && profession) {
    return `Main ${profession.toLowerCase()} hoon${city ? ` aur ${city} mein` : ''} kaam ${feminine ? 'karti' : 'karta'} hoon. Aap apne kaam mein sab se zyada kya enjoy karte hain?`
  }
  return fresh(['Achha, samajh rahi hoon. Aap is bare mein thora aur batayein?', 'Yeh interesting hai. Aap ke liye is mein sab se important baat kya hai?', 'Haan, bilkul. Aap ki apni soch is bare mein kya hai?'])
}

Deno.serve(async (req) => {
  if (req.method === 'OPTIONS') return new Response(null, { headers: corsHeaders })
  if (req.method !== 'POST') return Response.json({ error: 'Method not allowed' }, { status: 405, headers: corsHeaders })
  const authorization = req.headers.get('Authorization')
  if (!authorization?.startsWith('Bearer ')) return Response.json({ error: 'Unauthorized' }, { status: 401, headers: corsHeaders })

  const client = createClient(Deno.env.get('SUPABASE_URL')!, Deno.env.get('SUPABASE_ANON_KEY')!, { global: { headers: { Authorization: authorization } } })
  const { data: { user }, error: authError } = await client.auth.getUser()
  if (authError || !user) return Response.json({ error: 'Unauthorized' }, { status: 401, headers: corsHeaders })

  try {
    const body = await req.json()
    const message = clean(body.message, 2000)
    if (!message) return Response.json({ error: 'A message is required.' }, { status: 400, headers: corsHeaders })
    const history = Array.isArray(body.history) ? body.history.slice(-20).filter((item): item is Record<string, unknown> => item !== null && typeof item === 'object').map((item) => ({ role: item.role === 'assistant' ? 'assistant' : 'user', content: clean(item.content, 1000) })) : []
    const rawProfile = body.profile && typeof body.profile === 'object' ? body.profile : {}
    const profile = {
      name: clean(rawProfile.name, 100),
      age: clean(rawProfile.age, 10),
      city: clean(rawProfile.city, 100),
      profession: clean(rawProfile.profession, 100),
      education: clean(rawProfile.education, 120),
      bio: clean(rawProfile.bio, 700),
      sect: clean(rawProfile.sect, 80),
      gender: clean(rawProfile.gender, 20),
    }
    return Response.json({ reply: replyFor(message, profile, history) }, { headers: corsHeaders })
  } catch {
    return Response.json({ error: 'Invalid chat request.' }, { status: 400, headers: corsHeaders })
  }
})
