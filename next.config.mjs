/** @type {import('next').NextConfig} */
const nextConfig = {
  output: 'standalone',          // small Docker image
  serverExternalPackages: ['pdf-parse'],
};

export default nextConfig;