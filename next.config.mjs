const nextConfig = {
  output: 'standalone',

  serverExternalPackages: [
    'pdf-parse',
    'pdfjs-dist',
    '@napi-rs/canvas',
  ],

  outputFileTracingIncludes: {
    '/api/analyze': [
      './node_modules/pdf-parse/**/*',
      './node_modules/pdfjs-dist/**/*',
      './node_modules/@napi-rs/canvas/**/*',
      './node_modules/@napi-rs/canvas-linux-x64-musl/**/*',
    ],
  },
};

export default nextConfig;