# Publishing the sigdetect pub

Everything in this directory is served by **freeloadr** from the user's own NAS.
Cloudflare fronts the origin with a long-lived immutable cache, so an origin blip does
not take the page down at the edge.

## Publish

```sh
freeloadr push
```

That is the whole runbook.

## Where the pieces live

| Path | Becomes | Why it matters |
|---|---|---|
| `website/pages/index.html` | `/sigdetect/` | The landing page. |
| `website/pages/privacy.html` | `/sigdetect/privacy.html` | **Store submission gate.** Required, and read, not just pinged. |
| `website/pages/assets/` | `/sigdetect/assets/` | The mark and the screenshots. |
| `website/functions/latest_announcement/` | `/sigdetect/fn/latest_announcement` | In-app announcements. |
| `assets/icon/` | — | The mark's master and its exports. `bin/generate_icon.py` writes every artefact from one geometry. |

## The layout

`website/` is the **binding root** — the `.freeloadr/config.json` binding named `sigdetect`
maps it to `/sigdetect` on the site. A binding workspace is a different code path from the
older `freeloadr/<site>/pubs/<pub>/` tree: the binding's `functions/` is what `push`
deploys from, and the older tree is not read at all. (The sibling onyx-tasks checkout
carries both, and its older tree is a stale duplicate of the live one.)

## The announcement function

`website/functions/latest_announcement/` is a Go function that embeds
`announcements/*.html` and serves the newest one strictly newer than `?newer_than`.

- **Authoring:** drop a `YYYY-MM-DD.html` fragment into `announcements/` and redeploy.
- **Fragment, not a document.** The app injects the body inside its own dark shell, so a
  nested `<html>`/`<head>` carrying a `body{background:...}` rule repaints the page. Style
  hooks the shell provides: `h2`, `p`, `ul`, `li`, `b`, `a`, `.divider`.
- **At least one `*.html` must exist** or the `//go:embed` fails to compile. Retiring the
  last announcement means replacing it, not emptying the directory.
- **The SDK path is relative** and therefore a property of where the file lives:
  `../../../../freeloadr/sdk` from `website/functions/latest_announcement/`. It resolves
  only while freeloadr and sigdetect are sibling checkouts under one parent (`~/src/`).

## The protocol

Speaks freeloadr ADR-001. `GET /sites/{site}/p/{pub}/fn/latest_announcement` and
`GET /{alias}/fn/latest_announcement` both reach it. `newer_than` is a **date**
(`YYYY-MM-DD`), never a full timestamp.

Returns `200` with the fragment and the headers `X-Announcement-Date` and
`X-Announcement-Persistent`, or `204` when nothing is newer.
