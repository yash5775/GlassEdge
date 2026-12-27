import Image from 'next/image';
import panel from '@/assets/panel.webp';

const SETTINGS = [
  ['Edges', 'Turn each one on or off. Swap left and right, or top and bottom.'],
  ['Corners', 'Give each corner one of eleven actions, from Mission Control to Lock Screen.'],
  ['Feel', 'Set the speed, the width of the edges and the strength of the taps you feel.'],
  ['Small steps', 'Hold ⇧⌥ while you slide to move in quarter steps.'],
  ['Other screens', 'Changes the brightness of external monitors too, if they support DDC/CI.'],
];

export function Settings() {
  return (
    <section className="ways wrap" aria-labelledby="ways-title">
      <div>
        <h2 id="ways-title">Every edge, <br />your <i>way</i></h2>
        <p>Click the icon in the menu bar. Everything you can change is in there.</p>
        <dl className="list">
          {SETTINGS.map(([name, text]) => <div key={name}><dt>{name}</dt><dd>{text}</dd></div>)}
        </dl>
      </div>
      <div className="panel">
        <Image
          src={panel}
          alt="The GlassEdge panel: a map of the trackpad with a value on each edge, buttons for brightness, volume, media, key light, haptics and corners, and sliders for sensitivity and edge width"
        />
      </div>
    </section>
  );
}
