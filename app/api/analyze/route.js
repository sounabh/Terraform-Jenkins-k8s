import { extractText } from '@/lib/extract';
import { analyzeResume } from '@/lib/llm';

export const runtime = 'nodejs';

const MAX_BYTES = 5 * 1024 * 1024; // 5 MB

export async function POST(req) {
  try {
    const form = await req.formData();
    const file = form.get('resume');

    if (!file || typeof file === 'string') {
      return Response.json({ error: 'No file uploaded.' }, { status: 400 });
    }
    if (file.size > MAX_BYTES) {
      return Response.json({ error: 'File too large (max 5 MB).' }, { status: 413 });
    }

    const raw = await extractText(file);
    const text = raw.replace(/[ \t]+/g, ' ').replace(/\n{3,}/g, '\n\n').trim();

    if (text.length < 50) {
      return Response.json(
        { error: 'Could not read text from this file. Scanned/image PDFs are not supported.' },
        { status: 422 }
      );
    }

    const result = await analyzeResume(text.slice(0, 15000));
    return Response.json(result);
  } catch (err) {
    console.error('[analyze]', err);
    return Response.json({ error: err.message || 'Something went wrong.' }, { status: 500 });
  }
}