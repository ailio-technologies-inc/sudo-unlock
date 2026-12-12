# site/: https://sudo-unlock.ailio.dev

The landing page: hand-written static HTML on the shared ailio.dev template (as gitgate.ailio.dev uses it), no build step. Files in `public/`, served by the
Cloudflare Pages project `sudo-unlock-site`.

## Update it

1. Edit `public/` (the page is `public/index.html`). `public/assets/` is the design kit, copied unchanged from gitgate: do
   not edit it. The page's own CSS is `public/css/page.css` (the shared page styles plus sudo-unlock's lines at the end);
   the fonts are self-hosted in `public/fonts/`, since the CSP allows no other origin. The kit gives each section one
   screen at 1280 and wider (708px of content at 1440x900): content that doesn't fit runs into the next section.
2. `node site/check.mjs`: every file and `#anchor` the page names exists, the SEO tags (canonical, description, Open Graph,
   Twitter, JSON-LD) are in place for https://sudo-unlock.ailio.dev, `share.jpg` is 1200x630, no page has inline CSS, and
   the CSP in `public/_headers` allows exactly the page's inline scripts (two: the moment loader and the hero entrance). It
   prints the hashes to use if they change.
3. `sh site/llms-full.sh` after changing `public/llms.txt` or the README: it rebuilds `public/llms-full.txt` (llms.txt, then
   the README) for agents. `--check` fails when the committed file is stale; the workflow runs it.
4. Preview: `python3 -m http.server 8793 --bind 127.0.0.1 --directory site/public`, then http://127.0.0.1:8793/.
5. Merge to main. `.github/workflows/site.yml` runs the checks on pull requests and, on every push to main that touches
   `site/` or the README, `wrangler pages deploy`.

The terminals on the page are real output: `sudo-unlock help` and `sudo-unlock status`, and the setup and `install.sh`
lines are the script's own messages. If those messages change, re-capture them rather than editing the text. The menu bar
pictures, `img/locked.png` and `unlocked.png`, are drawn by the same script (copy them to the README's `screenshots/`); `img/icon.png` is `assets/AppIcon.icns` at 256px
(`sips -s format png -z 256 256`); `img/menu.png`, the open menu, is drawn by `swift site/render-images.swift` (run from the
repository root) with the app's SF Symbols and menu items, so redraw it when the menu changes. `share.jpg` is the hero at
1440x756, scaled to 1200x630.

## Motion

The hero enters once on load, the statement's letters assemble as it scrolls in, and the kit's hover layer runs; all are
off with `prefers-reduced-motion`, and without JavaScript everything shows at once.

## Setting it up (once, by the owner)

1. Create a Cloudflare Pages project named `sudo-unlock-site` (direct upload), and add the custom domain
   `sudo-unlock.ailio.dev` (a proxied CNAME to `sudo-unlock-site.pages.dev`).
2. Create a token that holds Pages Write only, and set two secrets on the Actions environment `site` (which only `main` may
   deploy from): `CLOUDFLARE_ACCOUNT_ID` and `CLOUDFLARE_PAGES_TOKEN`. Pull requests run the check and never see them.
3. `public/_headers` sends a CSP, `nosniff`, `X-Frame-Options: DENY`, a referrer and a permissions policy, and
   `X-Robots-Tag: noindex` on the `*.pages.dev` names only. HSTS is the zone's. Make sure no zone rule adds `noindex` to
   sudo-unlock.ailio.dev: it is meant to be indexed.

A manual deploy: `npx wrangler@4.162.0 pages deploy site/public --project-name sudo-unlock-site --branch main`.
