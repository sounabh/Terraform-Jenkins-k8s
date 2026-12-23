'use client';

import { useRef, useState } from 'react';

const LABELS = {
  keywords: 'Keywords',
  formatting: 'Formatting',
  sections: 'Sections',
  contact: 'Contact info',
  experience: 'Experience',
};

export default function Home() {
  const [file, setFile] = useState(null);
  const [loading, setLoading] = useState(false);
  const [result, setResult] = useState(null);
  const [error, setError] = useState('');
  const [dragging, setDragging] = useState(false);
  const inputRef = useRef(null);

  function pickFile(f) {
    if (!f) return;
    const valid =
      /\.(pdf|txt|md)$/i.test(f.name) || f.type === 'application/pdf' || f.type.startsWith('text/');
    if (!valid) {
      setError('Please upload a PDF or TXT file.');
      return;
    }
    setError('');
    setResult(null);
    setFile(f);
  }

  async function analyze() {
    if (!file) return;
    setLoading(true);
    setError('');
    setResult(null);
    try {
      const fd = new FormData();
      fd.append('resume', file);
      const res = await fetch('/api/analyze', { method: 'POST', body: fd });
      const data = await res.json();
      if (!res.ok) throw new Error(data.error || 'Analysis failed.');
      setResult(data);
    } catch (e) {
      setError(e.message);
    } finally {
      setLoading(false);
    }
  }

  function reset() {
    setFile(null);
    setResult(null);
    setError('');
    if (inputRef.current) inputRef.current.value = '';
  }

  // UI only: neo-brutalist colors
  const scoreColor = (s) => (s >= 75 ? '#00C853' : s >= 50 ? '#FFD600' : '#FF3B30');

  return (
    <main className="container">
      <h1>ATS Resume Checker </h1>
      <p className="subtitle">Upload your resume. No login, nothing stored.</p>

      {!result && (
        <>
          <div
            className={`dropzone ${dragging ? 'dragging' : ''}`}
            onClick={() => inputRef.current?.click()}
            onDragOver={(e) => {
              e.preventDefault();
              setDragging(true);
            }}
            onDragLeave={() => setDragging(false)}
            onDrop={(e) => {
              e.preventDefault();
              setDragging(false);
              pickFile(e.dataTransfer.files[0]);
            }}
          >
            <input
              ref={inputRef}
              type="file"
              accept=".pdf,.txt,.md"
              hidden
              onChange={(e) => pickFile(e.target.files[0])}
            />
            {file ? (
              <p>
                📄 <strong>{file.name}</strong>{' '}
                <span className="muted">({(file.size / 1024).toFixed(0)} KB)</span>
              </p>
            ) : (
              <p>Drag & drop your resume here, or <u>click to browse</u><br />
                <span className="muted">PDF or TXT, max 5 MB</span></p>
            )}
          </div>

          <div className="actions">
            <button onClick={analyze} disabled={!file || loading}>
              {loading ? 'Analyzing…' : 'Check my resume'}
            </button>
            {file && !loading && (
              <button className="ghost" onClick={reset}>Clear</button>
            )}
          </div>
        </>
      )}

      {loading && (
        <div className="loader">
          <div className="spinner" />
          <p>Reading your resume and scoring it…</p>
        </div>
      )}

      {error && <div className="error">{error}</div>}

      {result && (
        <section className="results">
          <div className="score-wrap">
            <div
              className="score-ring"
              style={{
                background: `conic-gradient(${scoreColor(result.score)} ${result.score * 3.6}deg, #e5e7eb 0)`,
              }}
            >
              <div className="score-inner">
                <span className="score-num">{result.score}</span>
                <span className="muted">/ 100</span>
              </div>
            </div>
            <p className="summary">{result.summary}</p>
          </div>

          <div className="card">
            <h2>Breakdown</h2>
            {Object.entries(result.breakdown).map(([key, val]) => (
              <div className="bar-row" key={key}>
                <span className="bar-label">{LABELS[key] || key}</span>
                <div className="bar-track">
                  <div
                    className="bar-fill"
                    style={{ width: `${val}%`, background: scoreColor(val) }}
                  />
                </div>
                <span className="bar-val">{val}</span>
              </div>
            ))}
          </div>

          <div className="grid">
            <ListCard title="✅ Strengths" items={result.strengths} />
            <ListCard title="⚠️ Issues" items={result.issues} />
            <ListCard title="💡 Suggestions" items={result.suggestions} />
            <ListCard title="🔑 Missing keywords" items={result.missingKeywords} chips />
          </div>

          <button onClick={reset}>Check another resume</button>
        </section>
      )}

      <footer className="footer">
        Made by <strong>sounabho</strong> | DevOps
      </footer>
    </main>
  );
}

function ListCard({ title, items, chips }) {
  if (!items?.length) return null;
  return (
    <div className="card">
      <h2>{title}</h2>
      {chips ? (
        <div className="chips">
          {items.map((i) => (
            <span className="chip" key={i}>{i}</span>
          ))}
        </div>
      ) : (
        <ul>
          {items.map((i) => (
            <li key={i}>{i}</li>
          ))}
        </ul>
      )}
    </div>
  );
}