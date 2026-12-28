import type { ReactNode } from 'react';

type Props = { title: ReactNode; lead: string; updated?: string; children: ReactNode };

/** A page to read, with its title beside the text. */
export function Article({ title, lead, updated, children }: Props) {
  return (
    <article className="article wrap">
      <header>
        <h1>{title}</h1>
        <p className="lead">{lead}</p>
        {updated && <p className="small">Last updated on {updated}</p>}
      </header>
      <div className="text">{children}</div>
    </article>
  );
}
