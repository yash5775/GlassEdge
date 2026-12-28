import type { Metadata } from 'next';
import { Windows } from '@/components/desk/Windows';
import { Film } from '@/components/film/Film';
import { Dock } from '@/components/sections/Dock';
import { Install } from '@/components/sections/Install';
import { Settings } from '@/components/sections/Settings';
import { Hero } from '@/components/trackpad/Hero';
import { DOWNLOAD_URL } from '@/lib/site';

export const metadata: Metadata = { alternates: { canonical: '/' } };

export default function Home() {
  return (
    <>
      <Hero>
        <h1>Control <br />your Mac <br />from the <i>edge</i></h1>
        <p className="lead">
          Slide a finger along the rim of your trackpad. Volume, brightness, keyboard light and music follow it.
        </p>
        <p className="go">
          <a className="button main" href={DOWNLOAD_URL}>Download for Mac</a>
          <a className="button" href="#film">Watch the film</a>
        </p>
        <p className="small">Free, for macOS 13 and later. Try the trackpad here, it works.</p>
      </Hero>
      <Film />
      <Windows />
      <Dock />
      <Settings />
      <Install />
    </>
  );
}
