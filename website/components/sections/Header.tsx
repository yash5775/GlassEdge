import Image from 'next/image';
import Link from 'next/link';
import icon from '@/app/icon.png';
import { GITHUB_URL } from '@/lib/site';

export function Header() {
  return (
    <header className="top wrap">
      <Link className="brand" href="/">
        <Image src={icon} width={34} height={34} alt="" loading="eager" />GlassEdge
      </Link>
      <nav aria-label="Main">
        <a href="/#film">Film</a>
        <a href="/#install">Install</a>
        <a href={GITHUB_URL}>GitHub</a>
      </nav>
    </header>
  );
}
