import { readdir, readFile, writeFile } from 'node:fs/promises';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { defineConfig } from 'astro/config';
import sitemap from '@astrojs/sitemap';
import tailwindcss from '@tailwindcss/vite';
import { PUBLIC_SITE_ORIGIN, toPublicCanonicalUrl } from './src/config/publicSite.ts';

function rewriteSitemapItem(item) {
  item.url = toPublicCanonicalUrl(item.url);
  if (item.links) {
    item.links = item.links.map((link) => ({
      ...link,
      url: toPublicCanonicalUrl(link.url),
    }));
  }
  return item;
}

/**
 * @astrojs/sitemap builds index loc values from `site` + build `base` (`/Octoshot`),
 * which would publish `https://beastry.app/Octoshot/…`. Rewrite those files after
 * the sitemap integration writes them. Hook order: this integration is registered
 * after `@astrojs/sitemap`, so `astro:build:done` runs second.
 */
function rewriteSitemapIndexCanonicalUrls() {
  return {
    name: 'rewrite-sitemap-index-canonical-urls',
    hooks: {
      'astro:build:done': async ({ dir }) => {
        const dest = fileURLToPath(dir);
        const files = (await readdir(dest)).filter((name) => /^sitemap.*\.xml$/.test(name));
        for (const name of files) {
          const filePath = join(dest, name);
          const original = await readFile(filePath, 'utf8');
          const updated = original.replaceAll(
            `${PUBLIC_SITE_ORIGIN}/Octoshot`,
            `${PUBLIC_SITE_ORIGIN}/octoshot`,
          );
          if (updated !== original) {
            await writeFile(filePath, updated);
          }
        }
      },
    },
  };
}

export default defineConfig({
  // `site` is the public origin. Keep `base` as `/Octoshot` so GitHub Pages
  // asset paths stay valid; sitemap URLs are rewritten to `/octoshot`.
  site: PUBLIC_SITE_ORIGIN,
  base: '/Octoshot',
  trailingSlash: 'always',
  compressHTML: true,
  integrations: [
    sitemap({
      i18n: {
        defaultLocale: 'en',
        locales: { en: 'en', zh: 'zh-CN' },
      },
      serialize: rewriteSitemapItem,
    }),
    rewriteSitemapIndexCanonicalUrls(),
  ],
  vite: {
    plugins: [tailwindcss()],
  },
});
