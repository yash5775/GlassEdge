import { GITHUB_URL } from '@/lib/site';

export function Footer() {
  return (
    <footer className="wrap">
      <p><a href={GITHUB_URL}>Code</a> <a href={`${GITHUB_URL}/issues`}>Report a problem</a></p>
      <p>
        Satellite photos: NASA and USGS. Keyboard photo: Mikhail Nilov, Pexels. Song in the film: “Cat Walk” by Arulo,
        Mixkit. Fonts: Inter and Newsreader. The songs on the trackpad are made up.
      </p>
      <p>GlassEdge isn’t made by Apple. Mac, MacBook, macOS and Safari are trademarks of Apple Inc.</p>
    </footer>
  );
}
