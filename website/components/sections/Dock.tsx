import Image from 'next/image';
import dock from '@/assets/dock.webp';

export function Dock() {
  return (
    <section className="dock wrap" aria-labelledby="dock-title">
      <Image src={dock} alt="Two fingers swipe up on Safari in the Dock, and its three windows fan out above it" />
      <div>
        <h2 id="dock-title">Swipe apps <br />in the <i>Dock</i></h2>
        <p>Rest the pointer on an app and swipe with two fingers.</p>
        <dl className="pairs">
          <div><dt>Up</dt><dd>shows its windows</dd></div>
          <div><dt>Left or right</dt><dd>goes to its next window</dd></div>
          <div><dt>Down</dt><dd>hides the app</dd></div>
        </dl>
      </div>
    </section>
  );
}
