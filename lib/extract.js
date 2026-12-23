import pdf from 'pdf-parse/lib/pdf-parse.js';

export async function extractText(file) {
  const buffer = Buffer.from(await file.arrayBuffer());
  const isPdf =
    file.type === 'application/pdf' || file.name.toLowerCase().endsWith('.pdf');

  if (isPdf) {
    const data = await pdf(buffer);
    return data.text;
  }
  return buffer.toString('utf8');
}