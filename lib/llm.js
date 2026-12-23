const PROMPT = `You are an expert ATS (Applicant Tracking System) resume analyst.
Analyze the resume text below and respond with ONLY valid JSON (no markdown, no prose) in exactly this shape:

{
  "score": <integer 0-100, overall ATS compatibility>,
  "summary": "<2-3 sentence overall assessment>",
  "breakdown": {
    "keywords": <0-100>,
    "formatting": <0-100>,
    "sections": <0-100>,
    "contact": <0-100>,
    "experience": <0-100>
  },
  "strengths": ["<short point>", "..."],
  "issues": ["<problem that hurts ATS parsing or ranking>", "..."],
  "suggestions": ["<actionable fix>", "..."],
  "missingKeywords": ["<commonly expected skill/keyword not found>", "..."]
}

Scoring guidance: penalize tables/columns/graphics-heavy layouts, missing standard
sections (experience, education, skills), missing contact info, vague bullet points
without metrics, and lack of role-relevant keywords. Keep lists to at most 6 items each.

RESUME:
`;

export async function analyzeResume(resumeText) {
  const provider = (process.env.LLM_PROVIDER || 'gemini').toLowerCase();
  const raw =
    provider === 'openai'
      ? await callOpenAICompatible(resumeText)
      : await callGemini(resumeText);

  return normalize(parseJson(raw));
}

async function callGemini(resumeText) {
  const key = process.env.GEMINI_API_KEY;
  if (!key) throw new Error('GEMINI_API_KEY is not set');
  const model = process.env.GEMINI_MODEL || 'gemini-2.0-flash';

  const res = await fetch(
    `https://generativelanguage.googleapis.com/v1beta/models/${model}:generateContent`,
    {
      method: 'POST',
      headers: {
        'Content-Type': 'application/json',
        'x-goog-api-key': key,
      },
      body: JSON.stringify({
        contents: [{ parts: [{ text: PROMPT + resumeText }] }],
        generationConfig: {
          temperature: 0.2,
          responseMimeType: 'application/json',
        },
      }),
    }
  );

  if (!res.ok) throw new Error(`Gemini error ${res.status}: ${await res.text()}`);
  const data = await res.json();
  return data.candidates?.[0]?.content?.parts?.[0]?.text ?? '';
}

async function callOpenAICompatible(resumeText) {
  const key = process.env.LLM_API_KEY;
  const base = (process.env.LLM_BASE_URL || 'https://api.openai.com/v1').replace(/\/$/, '');
  const model = process.env.LLM_MODEL;
  if (!key || !model) throw new Error('LLM_API_KEY and LLM_MODEL must be set');

  const res = await fetch(`${base}/chat/completions`, {
    method: 'POST',
    headers: {
      'Content-Type': 'application/json',
      Authorization: `Bearer ${key}`,
    },
    body: JSON.stringify({
      model,
      temperature: 0.2,
      messages: [
        { role: 'system', content: 'You output only valid JSON.' },
        { role: 'user', content: PROMPT + resumeText },
      ],
    }),
  });

  if (!res.ok) throw new Error(`LLM error ${res.status}: ${await res.text()}`);
  const data = await res.json();
  return data.choices?.[0]?.message?.content ?? '';
}

// Models sometimes wrap JSON in code fences; extract the object defensively.
function parseJson(text) {
  const cleaned = text.replace(/```json|```/g, '').trim();
  const start = cleaned.indexOf('{');
  const end = cleaned.lastIndexOf('}');
  if (start === -1 || end === -1) throw new Error('LLM returned no JSON');
  try {
    return JSON.parse(cleaned.slice(start, end + 1));
  } catch {
    throw new Error('LLM returned malformed JSON');
  }
}

const clamp = (n) => Math.max(0, Math.min(100, Math.round(Number(n) || 0)));
const list = (a) => (Array.isArray(a) ? a.map(String).slice(0, 8) : []);

function normalize(r) {
  return {
    score: clamp(r.score),
    summary: String(r.summary || ''),
    breakdown: {
      keywords: clamp(r.breakdown?.keywords),
      formatting: clamp(r.breakdown?.formatting),
      sections: clamp(r.breakdown?.sections),
      contact: clamp(r.breakdown?.contact),
      experience: clamp(r.breakdown?.experience),
    },
    strengths: list(r.strengths),
    issues: list(r.issues),
    suggestions: list(r.suggestions),
    missingKeywords: list(r.missingKeywords),
  };
}