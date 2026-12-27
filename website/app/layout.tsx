import type { Metadata, Viewport } from 'next';
import localFont from 'next/font/local';
import type { ReactNode } from 'react';
import { Footer } from '@/components/sections/Footer';
import { Header } from '@/components/sections/Header';
import { SITE_URL } from '@/lib/site';
import './globals.css';

const inter = localFont({
  src: './fonts/inter-latin-opsz-normal.woff2',
  weight: '100 900',
  variable: '--font-inter',
});
const newsreader = localFont({
  src: './fonts/newsreader-latin-opsz-italic.woff2',
  weight: '200 800',
  style: 'italic',
  variable: '--font-newsreader',
  adjustFontFallback: 'Times New Roman',
});

export const metadata: Metadata = {
  metadataBase: new URL(SITE_URL),
  title: {
    default: 'GlassEdge: control your Mac from the edge of the trackpad',
    template: '%s · GlassEdge',
  },
  description:
    'Slide along the edges of your trackpad to change volume, brightness, keyboard light and music. Swipe windows into place with two fingers. For macOS 13 and later.',
  openGraph: {
    type: 'website',
    siteName: 'GlassEdge',
    title: 'GlassEdge: control your Mac from the edge',
    description: 'Volume, brightness, keyboard light and music on the edges of your trackpad.',
    url: '/',
  },
  twitter: { card: 'summary_large_image' },
};

export const viewport: Viewport = { themeColor: '#ebeae6', colorScheme: 'light', viewportFit: 'cover' };

/** Without JavaScript nobody moves the windows to their places. */
const STILL_WINDOWS = '.win.notes { inset: 8% 50.5% 2% 1%; } .win.photos { inset: 8% 1% 2% 50.5%; }';

export default function Layout({ children }: { children: ReactNode }) {
  return (
    <html lang="en" className={`${inter.variable} ${newsreader.variable}`} data-scroll-behavior="smooth">
      <head>
        <noscript><style dangerouslySetInnerHTML={{ __html: STILL_WINDOWS }} /></noscript>
      </head>
      <body>
        <a className="skip" href="#main">Skip to content</a>
        <Header />
        <main id="main">{children}</main>
        <Footer />
      </body>
    </html>
  );
}
