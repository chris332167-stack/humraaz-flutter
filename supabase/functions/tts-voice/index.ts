import { serve } from "https://deno.land/std@0.190.0/http/server.ts"
import { createClient } from "https://esm.sh/@supabase/supabase-js@2.45.0"

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
}

const femaleVoices = ["ur-PK-UzmaNeural", "en-IN-NeerjaNeural"]
const maleVoices = ["ur-PK-AsadNeural", "en-IN-PrabhatNeural"]

function hash(value: string) {
  let result = 17
  for (const char of value) result = (Math.imul(result, 31) + char.charCodeAt(0)) >>> 0
  return result
}

function xmlEscape(value: string) {
  return value.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll(">", "&gt;").replaceAll('"', "&quot;").replaceAll("'", "&apos;")
}

serve(async (req) => {
  if (req.method === "OPTIONS") return new Response(null, { headers: corsHeaders })
  if (req.method !== "POST") return new Response("Method not allowed", { status: 405, headers: corsHeaders })

  const authorization = req.headers.get("Authorization")
  if (!authorization?.startsWith("Bearer ")) return new Response("Unauthorized", { status: 401, headers: corsHeaders })

  const supabase = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_ANON_KEY")!, {
    global: { headers: { Authorization: authorization } },
  })
  const { data: userData, error: userError } = await supabase.auth.getUser()
  if (userError || !userData.user) return new Response("Unauthorized", { status: 401, headers: corsHeaders })

  let payload: { text?: unknown; gender?: unknown; profile_id?: unknown; pitch?: unknown; rate?: unknown }
  try {
    payload = await req.json()
  } catch {
    return new Response("Invalid JSON body", { status: 400, headers: corsHeaders })
  }
  const text = typeof payload.text === "string" ? payload.text.trim() : ""
  const gender = typeof payload.gender === "string" ? payload.gender.toLowerCase() : ""
  const profileId = typeof payload.profile_id === "string" ? payload.profile_id : userData.user.id
  const pitch = typeof payload.pitch === "number" ? Math.min(1.12, Math.max(0.86, payload.pitch)) : 1
  const rate = typeof payload.rate === "number" ? Math.min(0.56, Math.max(0.42, payload.rate)) : 0.48
  if (!text || text.length > 2000 || !["male", "female"].includes(gender) || !profileId || profileId.length > 128) {
    return new Response("Provide text (up to 2000 characters), a valid gender, and profile_id", { status: 400, headers: corsHeaders })
  }

  const key = Deno.env.get("AZURE_SPEECH_KEY")
  const region = Deno.env.get("AZURE_SPEECH_REGION")
  if (!key || !region) return new Response("Azure neural speech is not configured", { status: 503, headers: corsHeaders })

  const voices = gender === "female" ? femaleVoices : maleVoices
  const voice = voices[hash(profileId) % voices.length]
  const language = voice.slice(0, 5)
  const pitchPercent = Math.round((pitch - 1) * 100)
  const ratePercent = Math.round((rate / 0.48 - 1) * 100)
  const pitchValue = `${pitchPercent >= 0 ? '+' : ''}${pitchPercent}%`
  const rateValue = `${ratePercent >= 0 ? '+' : ''}${ratePercent}%`
  const ssml = `<speak version="1.0" xml:lang="${language}" xmlns="http://www.w3.org/2001/10/synthesis"><voice name="${voice}"><prosody pitch="${pitchValue}" rate="${rateValue}">${xmlEscape(text)}</prosody></voice></speak>`
  const speechResponse = await fetch(`https://${region}.tts.speech.microsoft.com/cognitiveservices/v1`, {
    method: "POST",
    headers: {
      "Ocp-Apim-Subscription-Key": key,
      "X-Microsoft-OutputFormat": "audio-24khz-48kbitrate-mono-mp3",
      "Content-Type": "application/ssml+xml",
      "User-Agent": "HumraazFlutter",
    },
    body: ssml,
  })
  if (!speechResponse.ok) {
    const detail = await speechResponse.text()
    return new Response(detail || "Neural speech synthesis failed", { status: 502, headers: corsHeaders })
  }

  return new Response(await speechResponse.arrayBuffer(), {
    headers: { ...corsHeaders, "Content-Type": "audio/mpeg", "Cache-Control": "no-store" },
  })
})
