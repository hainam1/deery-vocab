# deeryvocab.com

The web app is a static Flutter build served by Cloudflare Workers. DNS records
and certificates for both addresses are created by the `custom_domain` routes.

Publish only after the production database has every migration in
`supabase/migrations`: `SOCIAL_PRODUCTION=true` opens Friends, Groups and Chat.

```sh
bash deploy/cloudflare/build.sh                           # into build/web_new
mv build/web_production build/web_live_until_<date>_<name>
mv build/web_new build/web_production

npx wrangler login                                        # once, in the browser
npx wrangler deploy -c deploy/cloudflare/wrangler.jsonc
npx wrangler deploy -c deploy/cloudflare/www.jsonc        # once
```

`--wasm` gives Chrome and Android the faster WebAssembly version; Safari gets the
JavaScript version from the same build. Before publishing check that
`build/web_production` holds `main.dart.js`, `main.dart.mjs`, `main.dart.wasm` and
`index.html`. Build last: a later `flutter test`, or a build without `--wasm`,
deletes some of these files without a message.

## Open tabs update themselves

`build.sh` gives every build a number: compiled in as `WEB_BUILD`, and in
`version.json` as `build_number`. An open tab reads `version.json` every five
minutes and when someone comes back to it (`lib/core/services/web_update/`).
Another number, older ones included, is loaded after one minute, because the
servers of Cloudflare do not change at the same moment. It happens when

- the tab was hidden for 30 seconds, or
- the person goes to Home, Library, Shop or Friends,

and only on these four pages, with no page or dialog on top, no typing, no open
chat, album, selection or match invitation (`HoldWebUpdate`), and no photo still
to be sent. Whoever stays on such a page sees "Có bản mới · Cập nhật".

Each number is loaded once per tab, so a server that still sends old files
cannot make a loop. A build without a number neither checks nor updates others.
Tabs opened before 2026-12-26 have no such check and need one manual reload. A
page that would lose something on loading needs `HoldWebUpdate` around it.

Roll back with `npx wrangler rollback -c deploy/cloudflare/wrangler.jsonc`.

`web/_headers` holds the security headers. `web/privacy.html` names
`support@deeryvocab.com`; Cloudflare Email Routing forwards it to the account owner
(set up on 2026-12-24).
