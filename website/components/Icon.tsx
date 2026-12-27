import type { CSSProperties } from 'react';

const SHAPES = {
  previous: <path d="M12.4 6.6v10.8c0 .8-.9 1.3-1.6.8L3.2 12.8a1 1 0 0 1 0-1.6l7.6-5.4c.7-.5 1.6 0 1.6.8Zm9 0v10.8c0 .8-.9 1.3-1.6.8l-7.6-5.4a1 1 0 0 1 0-1.6l7.6-5.4c.7-.5 1.6 0 1.6.8Z" />,
  next: <path d="M11.6 6.6v10.8c0 .8.9 1.3 1.6.8l7.6-5.4a1 1 0 0 0 0-1.6l-7.6-5.4c-.7-.5-1.6 0-1.6.8Zm-9 0v10.8c0 .8.9 1.3 1.6.8l7.6-5.4a1 1 0 0 0 0-1.6L4.2 5.8c-.7-.5-1.6 0-1.6.8Z" />,
  play: <path d="M2.5 6.3v11.4c0 .8.9 1.3 1.6.9l8.6-5.7c.6-.4.6-1.4 0-1.8L4.1 5.4c-.7-.4-1.6.1-1.6.9ZM15 6.2h1.6c.4 0 .7.3.7.7v10.2c0 .4-.3.7-.7.7H15a.7.7 0 0 1-.7-.7V6.9c0-.4.3-.7.7-.7Zm4.5 0h1.6c.4 0 .7.3.7.7v10.2c0 .4-.3.7-.7.7h-1.6a.7.7 0 0 1-.7-.7V6.9c0-.4.3-.7.7-.7Z" />,
  mute: (
    <>
      <path d="M13.5 4.7v6.7L8.7 6.6l3-2.6c.7-.6 1.8-.1 1.8.7ZM6.3 8.2l7.2 7.2v3.9c0 .8-1.1 1.3-1.8.7L7.5 16.3H4.2c-.9 0-1.7-.8-1.7-1.7V9.4c0-.7.5-1.2 1.1-1.2h2.7Z" />
      <path d="M4 3.5 20.5 20" fill="none" stroke="currentColor" strokeWidth="1.9" strokeLinecap="round" />
      <path d="M16.8 9.2c.9 1.7 1 3.7.2 5.5M19.6 6.8c1.8 3 1.9 6.6.5 9.7" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
    </>
  ),
  sound: (
    <>
      <path d="M13.5 4.7v14.6c0 .8-1.1 1.3-1.8.7l-4.2-3.7H4.2c-.9 0-1.7-.8-1.7-1.7V9.4c0-.9.8-1.7 1.7-1.7h3.3L11.7 4c.7-.6 1.8-.1 1.8.7Z" />
      <path d="M16.8 9.2c.9 1.7 1 3.7.2 5.5M19.6 6.8c1.8 3 1.9 6.6.5 9.7" fill="none" stroke="currentColor" strokeWidth="1.8" strokeLinecap="round" />
    </>
  ),
  arrow: <path d="M12 19V5.5M6 11l6-6 6 6" fill="none" stroke="currentColor" strokeWidth="2.2" strokeLinecap="round" strokeLinejoin="round" />,
  copy: <path d="M9 8.5h8.5c.8 0 1.5.7 1.5 1.5v9c0 .8-.7 1.5-1.5 1.5H9c-.8 0-1.5-.7-1.5-1.5v-9c0-.8.7-1.5 1.5-1.5ZM15.5 5.5V5c0-.8-.7-1.5-1.5-1.5H6C5.2 3.5 4.5 4.2 4.5 5v9c0 .8.7 1.5 1.5 1.5h.5" fill="none" stroke="currentColor" strokeWidth="1.7" strokeLinecap="round" strokeLinejoin="round" transform="translate(.5)" />,
};

export type IconName = keyof typeof SHAPES;

/** An icon in the color of the text. Its size comes from the styles around it. */
export function Icon({ name, style }: { name: IconName; style?: CSSProperties }) {
  return <svg viewBox="0 0 24 24" aria-hidden="true" style={style}>{SHAPES[name]}</svg>;
}
