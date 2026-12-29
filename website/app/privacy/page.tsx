import type { Metadata } from 'next';
import Link from 'next/link';
import { Article } from '@/components/sections/Article';
import { AUTHOR, ISSUES_URL } from '@/lib/site';

export const metadata: Metadata = {
  title: 'Privacy',
  description: 'GlassEdge collects nothing about you. Only if you switch on lyrics, it looks up the name of the song.',
  alternates: { canonical: '/privacy' },
};

const LOOKS_AT = [
  ['Trackpad', 'Where your fingers are, to find slides, taps and swipes. The same for a Magic Mouse, if you switch that on.'],
  ['Pointer', 'Clicks, scrolling and movement, to swipe windows and to hold the pointer still while you slide.'],
  ['Keyboard', 'When you last pressed a key, so your palm changes nothing while you type, and whether Fn, ⇧ or ⌥ is held down. It doesn’t see what you type. If you switch on the window shortcuts, macOS tells it when you press one of those.'],
  ['Windows', 'Where windows and Dock icons are, how large they are, and which app they belong to. Not what is in them.'],
  ['Music and video', 'Which app is playing, how long the song or video is, and where it is now. If you switch on lyrics, also its name, artist, album and cover. For YouTube in Safari, it looks for the page’s own play and next buttons, and in other apps for the play item in their menu. While it runs, it remembers which app you listened to last.'],
  ['Sound and light', 'The volume, the brightness, the keyboard light, and whether the microphone is muted. It never listens to the microphone.'],
];

export default function Privacy() {
  return (
    <Article
      title={<>Your data <br />stays <i>yours</i></>}
      lead="GlassEdge collects nothing about you. What it needs to know stays on your Mac, unless you switch on lyrics. Then it looks up the name of the song."
      updated="29 December 2026"
    >
      <section>
        <h2>The app</h2>
        <p>
          GlassEdge has no account, no ads, no tracking and no crash reports. Nothing about you or what you do on your
          Mac is sent to us. It goes online for two things, and you decide about both.
        </p>
        <p>
          <b>Updates.</b> From version 1.1.0 on, once a day it asks GitHub if there is a newer GlassEdge, and it
          downloads that when you click <b>Update</b>. GitHub then sees your IP address and the versions of GlassEdge and
          macOS. You can switch this off in <b>Settings&nbsp;› General&nbsp;› Check for updates</b>.
        </p>
        <p>
          <b>Lyrics.</b> Versions after 1.1.2 can show the words of a song. This is off until you switch it on
          in <b>Settings&nbsp;› Lyrics</b>. While it’s on, GlassEdge sends the name of each song you play and who sings it
          to <a href="https://lrclib.net">lrclib.net</a>, a free collection of lyrics. LRCLIB also sees your IP address and
          the versions of GlassEdge and macOS, but not who you are. Videos that don’t look like a song are never sent.
          GlassEdge forgets the songs and their words when you quit it.
        </p>
      </section>
      <section>
        <h2>What the app looks at</h2>
        <p>To do its work, GlassEdge has to know a few things. It uses them in that moment and doesn’t keep them.</p>
        <dl className="pairs">
          {LOOKS_AT.map(([name, text]) => <div key={name}><dt>{name}</dt><dd>{text}</dd></div>)}
        </dl>
      </section>
      <section>
        <h2>What the app saves</h2>
        <p>
          Only your settings, in one small file on your Mac. You can delete it at any
          time: <Link href="/support#remove">how to remove GlassEdge</Link>.
        </p>
      </section>
      <section>
        <h2>Control of your Mac</h2>
        <p>
          GlassEdge needs your permission to press the volume and brightness keys for you and to move windows. This
          permission is wide: macOS warns that an app with it could control your whole Mac and read your data. GlassEdge
          uses it only for what you do on the trackpad or mouse and with its shortcuts. It doesn’t read your files,
          messages or photos, and on websites it only looks for the buttons of a video.
        </p>
        <p>
          You can take the permission back in <b>System Settings&nbsp;› Privacy &amp; Security&nbsp;› System &amp; App
          Protection Override</b>. Before macOS 27.3, it is called <b>Accessibility</b>.
        </p>
      </section>
      <section>
        <h2>This website</h2>
        <p>
          This website sets no cookies and has no ads and no visitor statistics. Its fonts, pictures and film come from
          the website itself.
        </p>
        <p>
          It is hosted by Vercel. To send you a page and to keep the website safe, Vercel’s servers handle your IP
          address, the page you ask for and basic facts about your browser. Read more in{' '}
          <a href="https://vercel.com/legal/privacy-notice">Vercel’s privacy notice</a>.
        </p>
      </section>
      <section>
        <h2>GitHub</h2>
        <p>
          The download, the code and the problem reports are on GitHub, which has
          its <a href="https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement">own privacy statement</a>.
          Everybody can read what you write in a report there, so leave out anything private.
        </p>
      </section>
      <section>
        <h2>Changes and questions</h2>
        <p>
          If GlassEdge ever handles data in another way, this page will say so first, with a new date at the top.
          GlassEdge and this website are made by <a href={AUTHOR.url}>{AUTHOR.name}</a>. If you have a
          question, <a href={ISSUES_URL}>ask it on GitHub</a>.
        </p>
      </section>
    </Article>
  );
}
