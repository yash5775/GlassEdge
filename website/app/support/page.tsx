import type { Metadata } from 'next';
import { Article } from '@/components/sections/Article';
import { Commands } from '@/components/sections/Commands';
import { DOWNLOAD_URL, ISSUES_URL } from '@/lib/site';

export const metadata: Metadata = {
  title: 'Support',
  description: 'Help with GlassEdge: when an edge does nothing, when you change things by accident, and how to remove the app.',
  alternates: { canonical: '/support' },
};

export default function Support() {
  return (
    <Article
      title={<>How can <br />we <i>help</i>?</>}
      lead="Most problems are quick to solve. Click the GlassEdge icon in the menu bar first: the top of the panel says how it is doing."
    >
      <section id="nothing">
        <h2>The edges do nothing</h2>
        <dl className="pairs">
          <div>
            <dt>Needs access</dt>
            <dd>
              <p>
                <b>macOS 27.3 or later:</b> Open <b>System Settings&nbsp;› Privacy &amp; Security&nbsp;› System &amp; App
                Protection Override</b>. Click <b>+</b>, choose GlassEdge, then click <b>Override System
                Protections</b>. Don’t click <b>Choose Apps</b>: GlassEdge would only work in the apps you pick, and
                without any it disappears from the list again.
              </p>
              <p>
                <b>Older macOS:</b> Open <b>System Settings&nbsp;› Privacy &amp; Security&nbsp;› Accessibility</b> and
                switch GlassEdge on. In macOS 27.0 to 27.2, the page is called <b>Device Control &amp; Data Access</b>.
              </p>
              <p>
                If GlassEdge is in the list already, select it, remove it with the minus button, and add it again. This
                can be needed after you put a new version in Applications.
              </p>
            </dd>
          </div>
          <div><dt>Paused</dt><dd>Click the button with three dots at the bottom of the panel and choose <b>Resume GlassEdge</b>.</dd></div>
          <div><dt>Ready</dt><dd>Look whether that edge is switched on in the panel. Then start your slide right at the rim of the trackpad.</dd></div>
        </dl>
      </section>
      <section id="accident">
        <h2>Things change by accident</h2>
        <p>
          Make <b>Edge width</b> smaller in the panel. If that isn’t enough, switch on <b>Slide with two fingers</b> or{' '}
          <b>Only with Fn or ⌥</b> in <b>Settings&nbsp;› Edges</b>.
        </p>
      </section>
      <section id="media">
        <h2>The song or video doesn’t move</h2>
        <p>
          Apps can only control the player that macOS calls active. Press play in the one you want to control, and
          pause the others. Live streams and some websites don’t let anybody move them.
        </p>
      </section>
      <section id="monitor">
        <h2>My other screen stays as bright as it was</h2>
        <p>
          The monitor has to support DDC/CI. Many have a switch for it in their own menu. In GlassEdge,{' '}
          <b>Settings&nbsp;› Displays&nbsp;› External monitors</b> has to be on, and the pointer has to be on that screen.
        </p>
      </section>
      <section id="update">
        <h2>Get a new version</h2>
        <p>
          When there is a new version, an <b>Update</b> button appears next to the settings button at the bottom of the
          panel. Click it, and GlassEdge replaces itself and opens again. Version 1.0.0 can’t do this yet, so{' '}
          <a href={DOWNLOAD_URL}>download the new version</a> once and drag it into Applications.
        </p>
      </section>
      <section id="remove">
        <h2>Remove GlassEdge</h2>
        <ol>
          <li>Switch off <b>Open at login</b> in <b>Settings&nbsp;› General</b>, then quit GlassEdge with the button at the bottom of the panel.</li>
          <li>Drag GlassEdge from Applications to the Trash.</li>
          <li>
            Remove it from the list in <b>System Settings&nbsp;› Privacy &amp; Security&nbsp;› System &amp; App Protection
            Override</b>. Before macOS 27.3, the list is called <b>Accessibility</b>.
          </li>
          <li>
            To delete your settings too, run this line in Terminal.
            <Commands lines={['defaults delete app.glassedge.mac']} />
          </li>
        </ol>
      </section>
      <section id="contact">
        <h2>Something else</h2>
        <p>
          Write to us on GitHub. Tell us your macOS version, which Mac you have, the version of GlassEdge (at the top of
          its settings), and what you did when it went wrong. Everybody can read it, so leave out anything private.
        </p>
        <p><a className="button main" href={`${ISSUES_URL}/new`}>Report a problem</a></p>
      </section>
    </Article>
  );
}
