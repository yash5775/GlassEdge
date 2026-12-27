import type { NextConfig } from 'next';

const config: NextConfig = {
  // Every page is a plain file, so any web server can serve the site. `npm run build` writes them to out/.
  output: 'export',
  // The pictures already have their final size and format.
  images: { unoptimized: true },
  // Keep `next dev` from writing its own notes into the project.
  agentRules: false,
  experimental: { agentUpgrade: false },
};

export default config;
