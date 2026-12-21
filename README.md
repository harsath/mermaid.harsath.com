# mermaid.harsath.com

A mermaid editor with live side-by-side preview, export to SVG / PNG / JPEG / PDF, and share links that expire after 1 to 180 days. No account, no paywall.

## From the command line

```
curl -F f=@mer.txt -F days=30 https://vakzpjtoqvzxmilqnbwr.supabase.co/functions/v1/mermaid
```

It prints the link. `days` is 1 to 180, 7 if left out. `f=@-` reads from stdin.

As a shell function (`mer mer.txt 30`):

```
mer() { curl -sS -F "f=@$1" -F "days=${2:-7}" https://vakzpjtoqvzxmilqnbwr.supabase.co/functions/v1/mermaid; }
```

## How it works

```
 browser                                         Supabase (free tier)
 ───────                                         ────────────────────
 type ─► mermaid.render() ─► preview
 export ─► SVG ─► canvas (PNG/JPEG) or svg2pdf (vector PDF)
 share ── rpc create_share(code, days) ─────────────────► Postgres: shares(id, code, expires_at)
 open #<id> ── rpc get_share(id) ───────────────────────► diagram if not expired

 curl ─► Edge Function `mermaid` ── create_share ───────► same table
                                                 pg_cron hourly ─► delete expired rows
```

- **Rendering:** [mermaid](https://github.com/mermaid-js/mermaid) runs in the browser. Your work-in-progress is autosaved to `localStorage`. Syntax highlighting is [Prism](https://prismjs.com)'s mermaid grammar, drawn in a `<pre>` behind a transparent `<textarea>`, so the editor is still a plain textarea.
- **Export:** diagrams are re-rendered with plain SVG text labels (no `<foreignObject>`), so they can be drawn to a canvas for PNG/JPEG and converted to a real vector PDF (selectable text) with jsPDF + svg2pdf.js. PNG has a transparent background, JPEG a white one.
- **Sharing:** the link is `/#<12-char random id>`. Diagrams are stored as plain text: anyone with the link can read one, and so can anyone with access to the Supabase project.
- **Database:** one table, `shares`. Clients can't read or list it; the only way in is `create_share` and `get_share` (needs the id). Shares are capped at 100 KB of source, and at 500 new shares per hour across everyone, so a script can't fill the database.
- **Opening a share** shows it read-only. **Edit a copy** forks it into your own local draft (after asking, if that would replace a diagram you were working on) and drops the id from the URL. Nothing is uploaded until you press **Get link**, which shares your version as a new link; the original link is untouched.
- **Hosting:** static files on GitHub Pages; no build step.

## Files

| Path | Purpose |
|---|---|
| `index.html` | layout and styles |
| `app.js` | editor, preview, export, share, fork |
| `supabase/migrations/0001_init.sql` | `shares` table, cleanup cron job, `ping` |
| `supabase/migrations/0002_encrypt.sql` | (undone by 0003) switched shares to ciphertext |
| `supabase/migrations/0003_plaintext.sql` | back to plain text, any lifetime from 1 to 180 days; current `create_share` / `get_share` |
| `supabase/functions/mermaid/index.ts` | Edge Function behind the curl command |
| `.github/workflows/keepalive.yml` | daily ping so the free project doesn't pause |

## Setup (one time)

It uses the same Supabase project as airdrop.harsath.com (the `shares` table doesn't touch anything airdrop uses).

1. **Database:** paste `supabase/migrations/0001_init.sql`, then `0002_encrypt.sql`, then `0003_plaintext.sql`, into **SQL Editor** and run each. Only `0003` is safe to re-run afterwards; re-running `0002` deletes every share.
2. **Edge Function (for curl):** `supabase functions deploy mermaid --no-verify-jwt --project-ref vakzpjtoqvzxmilqnbwr`. Or in the dashboard, as with airdrop's `cleanup`: deploy `supabase/functions/mermaid/index.ts` via the editor, named `mermaid`, and turn **Verify JWT** off.
3. To use a different project instead, change `SUPABASE_URL` / `SUPABASE_KEY` at the top of `app.js`, `SUPABASE_KEY` in `supabase/functions/mermaid/index.ts`, and the project URL and key in `.github/workflows/keepalive.yml`.

## Free-tier limits

- The project pauses after about a week of no activity. `.github/workflows/keepalive.yml` calls `ping` once a day to prevent that (airdrop's copy pings the same project at a different hour, so either one alone is enough). GitHub disables scheduled workflows in repos with no commits for 60 days; re-enable it in the Actions tab if that happens.

## Run locally

```
python3 -m http.server 8000
```

## Deploy

Push to the default branch; GitHub Pages serves it. Keep the `CNAME` file for the custom domain, and add a `CNAME` DNS record `mermaid` → `harsath.github.io`.
