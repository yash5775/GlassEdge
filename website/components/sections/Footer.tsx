import Link from 'next/link';
import { GITHUB_URL } from '@/lib/site';

export function Footer() {
  return (
    <footer className="wrap">
      <p>
        <Link href="/support">Support</Link>
        <Link href="/privacy">Privacy</Link>
        <Link href="/terms">Terms</Link>
        <a href={GITHUB_URL}>GitHub</a>
      </p>
      <p>
        Satellite photos: NASA and USGS. Keyboard photo: Mikhail Nilov, Pexels. Song in the film: “Cat Walk” by Arulo,
        Mixkit. Fonts: Inter and Newsreader. The songs on the trackpad are made up.
      </p>
      <p>GlassEdge isn’t made by Apple. Mac, MacBook, macOS and Safari are trademarks of Apple Inc.</p>
    </footer>
  );
}
