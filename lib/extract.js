import { PDFParse } from 'pdf-parse';

export async function extractText(file) {
  const buffer = Buffer.from(await file.arrayBuffer());

  const isPdf =
    file.type === 'application/pdf' ||
    file.name.toLowerCase().endsWith('.pdf');

  if (isPdf) {
    const parser = new PDFParse({ data: buffer });

    try {
      const result = await parser.getText();
      return result.text;
    } finally {
      await parser.destroy();
    }
  }

  return buffer.toString('utf8');
}