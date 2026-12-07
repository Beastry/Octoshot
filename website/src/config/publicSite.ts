/**
 * Official public URLs for Octoshot’s product site.
 *
 * GitHub Pages still serves the build at `/Octoshot` (capital O), so Astro
 * `base` must stay `/Octoshot` for asset paths. Canonical, Open Graph,
 * hreflang, robots, and sitemap URLs use the brand path `/octoshot` instead
 * of concatenating `site` + build `base` into `https://beastry.app/Octoshot/`.
 */
export const PUBLIC_SITE_ORIGIN = 'https://beastry.app';
export const PUBLIC_SITE_BASE = '/octoshot';
export const PUBLIC_SITE_URL = `${PUBLIC_SITE_ORIGIN}${PUBLIC_SITE_BASE}/`;

const PAGES_BASE = '/Octoshot';

/** Rewrite a URL that used the Pages build base onto the public canonical path. */
export function toPublicCanonicalUrl(url: string): string {
  const parsed = new URL(url);
  if (parsed.origin === PUBLIC_SITE_ORIGIN && parsed.pathname.startsWith(PAGES_BASE)) {
    const rest = parsed.pathname.slice(PAGES_BASE.length);
    parsed.pathname = `${PUBLIC_SITE_BASE}${rest}`;
  }
  return parsed.href;
}
