import { GITHUB_URL } from '@/lib/site';
import { Commands } from './Commands';

export function Install() {
  return (
    <section className="get wrap" id="install" aria-labelledby="get-title">
      <h2 id="get-title">Put it on <br />your <i>Mac</i></h2>
      <div className="how">
        <p className="lead">
          There is no ready-made download yet. You build GlassEdge yourself with Xcode, which is free in the App Store.
        </p>
        <ol>
          <li>
            <p>Open Terminal and run these three lines.</p>
            <Commands lines={[`git clone ${GITHUB_URL}.git`, 'cd GlassEdge', 'scripts/make-app.sh']} />
          </li>
          <li>
            <p>Move <b>GlassEdge.app</b> from the <b>build</b> folder to Applications and open it.</p>
          </li>
          <li>
            <p>
              Click <b>Continue</b> and allow GlassEdge in <b>Privacy &amp; Security › Accessibility</b>. It needs this
              to press the volume and brightness keys for you and to move windows.
            </p>
          </li>
          <li>
            <p>Slide one finger up the right edge of the trackpad.</p>
          </li>
        </ol>
        <p><a className="button main" href={GITHUB_URL}>Open GlassEdge on GitHub</a></p>
      </div>
      <div className="know">
        <h3>Good to know</h3>
        <p><b>It stays on your Mac.</b> GlassEdge never goes online. There is no account and no tracking.</p>
        <p>
          <b>It isn’t in the App Store.</b> GlassEdge reads the trackpad through private parts of macOS, and Apple
          doesn’t allow that in the store. A macOS update can break some of it.
        </p>
      </div>
    </section>
  );
}
