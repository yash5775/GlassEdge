import type { Metadata } from 'next';

export const metadata: Metadata = { title: 'Page not found' };

export default function NotFound() {
  return (
    <section className="lost wrap">
      <h1>This page isn’t <i>here</i></h1>
      <p className="lead">The link may be old, or there is a small mistake in the address.</p>
      <p><a className="button main" href="/">Go to the start</a></p>
    </section>
  );
}
