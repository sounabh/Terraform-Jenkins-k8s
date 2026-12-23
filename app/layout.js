import './globals.css';

export const metadata = {
  title: 'ATS Resume Checker',
  description: 'Upload your resume, get an ATS score and suggestions.',
};

export default function RootLayout({ children }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}