import { DOWNLOAD_URL, GITHUB_URL } from '@/lib/site';

export function Install() {
  return (
    <section className="get wrap" id="install" aria-labelledby="get-title">
      <h2 id="get-title">Put it on <br />your <i>Mac</i></h2>
      <div className="how">
        <p className="lead">
          GlassEdge is free and needs macOS 13 or later. Apple has scanned it for malicious software.
        </p>
        <p className="go"><a className="button main" href={DOWNLOAD_URL}>Download GlassEdge</a></p>
        <ol>
          <li>
            <p>Open the downloaded file and drag GlassEdge into Applications.</p>
          </li>
          <li>
            <p>Open GlassEdge from Applications. macOS asks once if you are sure. Click <b>Open</b>.</p>
          </li>
          <li>
            <p>
              Let GlassEdge control your Mac. It needs this to press the volume and brightness keys for you and to move
              windows. In <b>Privacy &amp; Security › System &amp; App Protection Override</b>, click <b>+</b>, choose
              GlassEdge, then click <b>Override System Protections</b>. Before macOS 27.3, switch it on
              in <b>Privacy &amp; Security › Accessibility</b>.
            </p>
          </li>
          <li>
            <p>Slide one finger up the right edge of the trackpad.</p>
          </li>
        </ol>
        <p className="small">You can also <a href={GITHUB_URL}>read the code on GitHub</a> and build it yourself.</p>
      </div>
      <div className="know">
        <h3>Good to know</h3>
        <p><b>It stays on your Mac.</b> GlassEdge goes online only to look for a new version, and for lyrics if you switch them on. There is no account and no tracking.</p>
        <p>
          <b>It isn’t in the App Store.</b> GlassEdge reads the trackpad through private parts of macOS, and Apple
          doesn’t allow that in the store. A macOS update can break some of it.
        </p>
      </div>
    </section>
  );
}
