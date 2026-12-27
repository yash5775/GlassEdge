'use client';

import { useEffect, useRef, useState } from 'react';
import { Icon } from '../Icon';

/** Lines for Terminal with a button that copies them. */
export function Commands({ lines }: { lines: string[] }) {
  const [label, setLabel] = useState('Copy');
  const code = useRef<HTMLElement>(null);
  const text = lines.join('\n');

  useEffect(() => {
    if (label === 'Copy') return;
    const timer = setTimeout(() => setLabel('Copy'), 1800);
    return () => clearTimeout(timer);
  }, [label]);

  const copy = async () => {
    try {
      await navigator.clipboard.writeText(text);
      setLabel('Copied');
    } catch {
      if (code.current) getSelection()?.selectAllChildren(code.current);
      setLabel('Press ⌘C');
    }
  };

  return (
    <div className="code">
      <pre tabIndex={0} aria-label="Commands"><code ref={code}>{text}</code></pre>
      <button type="button" onClick={copy}><Icon name="copy" /><span>{label}</span></button>
    </div>
  );
}
