import type { Metadata } from 'next';
import Link from 'next/link';
import { Article } from '@/components/sections/Article';
import { AUTHOR, GITHUB_URL, ISSUES_URL } from '@/lib/site';

export const metadata: Metadata = {
  title: 'Terms',
  description: 'The terms for using GlassEdge and this website, in plain words.',
  alternates: { canonical: '/terms' },
};

export default function Terms() {
  return (
    <Article
      title={<>Terms, in <br />plain <i>words</i></>}
      lead="By using GlassEdge or this website, you agree to what is on this page. If you don’t agree, please don’t use them."
      updated="28 December 2026"
    >
      <section>
        <h2>What you may do</h2>
        <p>
          GlassEdge is free. You may use it on as many Macs as you like, at home and at work, and you may read its code
          and build it yourself from <a href={GITHUB_URL}>GitHub</a>.
        </p>
      </section>
      <section>
        <h2>What needs our permission</h2>
        <p>
          Please ask before you sell GlassEdge, offer it for download somewhere else, or publish an app made from its
          code. Don’t use the name or the icon of GlassEdge for something else.
        </p>
      </section>
      <section>
        <h2>What you should know first</h2>
        <p>
          GlassEdge reads the trackpad through private parts of macOS. A macOS update can break some of it, and we
          can’t promise that it will be repaired. It isn’t made, checked or recommended by Apple.
        </p>
        <p>
          It changes things on your Mac when you slide, tap or swipe: the sound, the light, what is playing, and where
          your windows are. You can switch off every edge and every swipe.
        </p>
      </section>
      <section>
        <h2>No warranty</h2>
        <p>
          You get GlassEdge and this website as they are, without a warranty of any kind. We don’t promise that they
          are free of mistakes, always work, or suit what you want to do with them.
        </p>
      </section>
      <section>
        <h2>If something goes wrong</h2>
        <p>
          As far as the law allows, we aren’t liable for damage that comes from using GlassEdge or this website, or from
          not being able to use them. This includes lost data and lost work. Rights that the law gives you, and that
          nobody can take away, stay as they are.
        </p>
      </section>
      <section>
        <h2>Names, music and pictures</h2>
        <p>
          Mac, MacBook, macOS and Safari are trademarks of Apple Inc. The song in the film and some of the pictures
          belong to other people, who are named at the bottom of every page. Please don’t take them from here.
        </p>
      </section>
      <section>
        <h2>Changes and questions</h2>
        <p>
          We may change these terms. The date at the top shows when that last happened. GlassEdge and this website are
          made by <a href={AUTHOR.url}>{AUTHOR.name}</a>. If you have a
          question, <a href={ISSUES_URL}>ask it on GitHub</a>. What happens with your data is on
          the <Link href="/privacy">privacy page</Link>.
        </p>
      </section>
    </Article>
  );
}
