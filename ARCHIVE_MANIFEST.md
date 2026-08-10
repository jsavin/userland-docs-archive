# UserLand Documentation Archive — Manifest

Preservation mirror of the three still-live UserLand documentation sites.

**Mirror date:** 2026-08-09 (UTC)
**Contact:** me@jakesav.in
**Status:** COMPLETE — all three sites mirrored, 118 MB total, spot checks 9/9 pass

These sites run **UserLand Frontier 9.5 on Windows NT** (per `Server:` response
header), are HTTP-only with no TLS, and are the last live copies of this
documentation. They are mirrored here because that infrastructure is
old enough that its continued availability cannot be assumed.

---

## Sites

| Site | Purpose | HTML pages | All files | Size | Status |
|------|---------|-----------:|----------:|-----:|--------|
| `frontier.userland.com` | Frontier kernel docs, User's Guide, reference | 2,166 | 2,499 | 68 MB | Complete (37 URLs abandoned, see below) |
| `docserver.userland.com` | UserTalk verb reference, by category + alphabetical | 2,422 | 2,433 | 44 MB | Complete |
| `manila.userland.com` | Manila web publishing system | 67 | 103 | 2.0 MB | Complete (site is genuinely this small, see below) |
| **Total** | | **4,655** | **5,035** | **118 MB** | |

Zero empty or truncated files across all three mirrors.

Crawl timings (UTC, 2026-08-09): frontier finished 09:37:06, docserver
09:37:07-10:34:30, manila 10:34:30-10:36:44.

wget exit codes were 4 (network failure) on frontier and 8 (server error
response) on docserver and manila. Both are expected here and do **not**
indicate a failed mirror: exit 8 is triggered by the ordinary 404s and 302s
enumerated below, and exit 4 by the transient timeouts discussed under
"Server pushback". Content completeness was verified independently by the
spot checks rather than inferred from exit status.

### Is manila.userland.com really only 67 pages?

Yes — verified, not truncated. The crawl ran to natural completion in 2m14s
with zero connection failures and zero rejected URLs. Manila is a small
product/marketing site: pricing, license, support, press quotes, plus
`userGuide/siteAdministration`, `reference/callbacks/manila`, `enterprise/`,
`academic/`, and `changes/`.

The reason it *feels* small is that **Manila's substantive User's Guide is not
hosted on manila.userland.com.** It is the 308 KB `usersGuide.html` served from
frontier.userland.com — see the title-anomaly finding below. Five 302 redirects
were followed during the crawl (`/academic/`, `/changes/`, `/discuss/`,
`/store`); of these only `/discuss/` was not captured, per the forum exclusion.

---

## Exact wget invocation

Each site was mirrored with the following, run **sequentially** (never in
parallel) by `mirror_userland_docs.sh`:

```
wget \
	--mirror \
	--convert-links \
	--page-requisites \
	--adjust-extension \
	--no-parent \
	--no-host-directories \
	--directory-prefix="<site-dir>" \
	--span-hosts \
	--domains="<site>,static.userland.com" \
	--reject-regex='.*(/stats/referers|/discuss/|msgReader|[?&]mode=|[?&]d=[0-9]|/edit/|signUp).*' \
	--wait=1 \
	--random-wait \
	--tries=3 \
	--timeout=30 \
	--waitretry=10 \
	--user-agent="userland-docs-archive mirror (preservation; contact me@jakesav.in)" \
	--append-output="logs/<site>.log" \
	"http://<site>/"
```

Notes on non-obvious flags:

- `--span-hosts` + `--domains` allows exactly one extra host,
  `static.userland.com`, which serves the shared CSS background images and
  graphics. Without it the mirrored pages render unstyled. The domain list
  keeps the crawl from escaping to the wider web.
- `--no-host-directories` + `--directory-prefix` puts each site at
  `<site>/` rather than `<site>/<site>/`.
- `--wait=1 --random-wait` is the politeness floor: one request at a time,
  averaging ~1.5s apart.

---

## robots.txt findings

**robots.txt was honored. `-e robots=off` was NOT used.**

All three sites serve a robots.txt that disallows only referrer-statistics
pages — nothing documentation-related is blocked, so honoring robots.txt cost
the archive nothing.

```
frontier.userland.com   Disallow: /stats/referers
docserver.userland.com  Disallow: /stats/referers
manila.userland.com     Disallow: /stats/referers
                        Disallow: /enterprise/stats/referers
                        Disallow: /academic/stats/referers
```

Those paths are additionally listed in `--reject-regex` as a second layer.

---

## Server pushback

These servers historically rate-limited aggressive crawlers ("Your crawler is
hitting our servers too hard"). They still push back, and this archive hit that
limit twice. Recorded honestly because anyone re-running this needs to expect it.

**No HTTP 429 or 503 was ever returned.** The servers do not signal rate
limiting with a status code — they degrade at the TCP layer instead, refusing
connections or resetting them mid-header. A crawl that only watches for 429/503
will conclude everything is fine while pages are silently being lost.

Totals across the full run:

| Site | Conn refused | Conn reset | Retries | Gave up | 404s | Files saved |
|------|-------------:|-----------:|--------:|--------:|-----:|------------:|
| frontier | 51 | 108 | 76 | 37 | 196 | 2,584 |
| docserver | 24 | 1 | 1 | 0 | 6 | 2,483 |
| manila | 0 | 0 | 0 | 0 | 2 | 103 |

**Incident 1 — during the frontier crawl.** A sustained stretch of crawling
degraded the server enough that 37 URLs exhausted all three retries and were
abandoned (listed in `incomplete-urls.txt`). The failures cluster tightly in one
contiguous date range of `/news/1998/02`-`/news/1998/04` pages, which is the
signature of server degradation rather than of individually broken URLs.

Of those 37: **6 are dead links** (`betty/overview`, `manua/`,
`topics/{agents,desktopScripts,suites}`, `year2000` — all confirmed HTTP 404
when probed later, so nothing was lost). The other **31 are genuine gaps** —
`/news/1998/{02,03,04}/*` daily archive pages that exist on the server but are
absent from this mirror. 636 other `/news/` pages were captured, so the section
is well represented; the gap is a ~6-week window in early 1998.

**Incident 2 — the recovery attempt, self-inflicted.** An attempt to re-fetch
those 31 news pages, at 4-second spacing with curl retries, tripped the rate
limiter. Two URLs that had returned HTTP 200 seconds earlier began returning
connection failures, and within ~31 requests **both frontier.userland.com and
docserver.userland.com stopped answering this host entirely.** No further
requests were made; the servers were left alone to recover.

The operative lesson: **4-second spacing was still too aggressive for a burst.**
The bulk crawl succeeded at ~1.5s/request precisely because wget interleaved
parsing and disk writes between requests; a tight curl loop has no such natural
pacing. Any recovery pass should use much longer spacing (30s+), run in small
batches, and stop at the first connection failure rather than continuing.

**Do not retry the 31 missing news pages without a long cool-off first.** They
are low-value relative to the risk of knocking these servers over — they are
1998 daily news blurbs, not documentation.

---

## Scope limit: discussion forums excluded

`/discuss/` on frontier.userland.com was **excluded from this crawl** — a
deliberate scope decision, approved before completion, not a crawl failure.

**Why.** The forum is an effectively unbounded URL space:

- Message IDs run sequentially from `msgReader$1` to roughly `msgReader$15350`.
- Each message is reachable under several `?mode=` variants (`day`, `topic`, …),
  multiplying the real page count several-fold.
- Per-day calendar navigation (`/discuss/$YYYY/MM/DD?mode=topic&y=…&m=…&d=…`)
  generates date URLs indefinitely in both directions.

At the mandated polite rate, crawling that space would run for weeks, would
never reach the documentation (the observed fetch mix was forum-dominated
before exclusion and became 66 stories / 25 directory / 21 reference pages
after), and would send far more requests to fragile 25-year-old hardware than
preservation requires.

**No documentation was orphaned.** This was verified before excluding: the
User's Guide table of contents links from top-level site navigation, not
through the forum. The only unresolved links anywhere in the mirror are
`/discuss/` itself.

**The forum content still has preservation value** — it is primary-source
UserLand history from the same era as the docs. It was scoped out on crawl
feasibility grounds, not because it lacks value. A recipe for capturing it
separately is below.

---

## Forum crawl (not run)

Held pending a decision. This section exists so it can be green-lit later
without re-deriving any of the parameters.

**Critical gotcha — the server returns HTTP 200 for messages that do not
exist.** A nonexistent ID returns a 533-byte empty shell with status 200; a
real message returns roughly 9 KB. Any crawl of this space must therefore
detect the end by **response body size**, not by status code. Measured:

```
msgReader$15320  ->  9330 bytes  (real message)
msgReader$15400  ->   533 bytes  (empty shell, still HTTP 200)
msgReader$50000  ->   533 bytes  (empty shell, still HTTP 200)
```

**Bounds** (established by probing, 2026-08-09): IDs are dense and continuous
from `$1`; the last real message falls between `$15320` and `$15400`.

**Proposed recipe.** Iterate message IDs directly at one canonical rendering,
skipping the `?mode=` variants and the calendar navigation entirely:

```bash
for id in $(seq 1 15400); do
	out="discuss/msgReader-${id}.html"
	[ -s "$out" ] && continue                    # resumable
	curl -s --max-time 30 \
		--user-agent "userland-docs-archive mirror (preservation; contact me@jakesav.in)" \
		"http://frontier.userland.com/discuss/msgReader\$${id}" -o "$out"
	# 533-byte shell == nonexistent message; discard it
	[ "$(wc -c < "$out")" -lt 1000 ] && rm -f "$out"
	sleep 1.5
done
```

- **Canonical mode:** no `?mode=` parameter at all. The bare URL returns the
  message; the mode variants are alternate renderings of the same content.
- **Politeness:** one request at a time, 1.5s apart — same floor as the
  documentation crawl. Do not parallelize.
- **Estimated cost:** ~15,400 requests, ~6.5 hours wall clock, ~140 MB
  (15,350 messages x ~9 KB).
- **Resumable:** the `[ -s "$out" ] && continue` guard means an interrupted
  run can be restarted without re-fetching.

---

## Spot checks — offline browsability

Verified with `spot_check.sh`, which resolves each page's `href`/`src`
references against files **actually present on disk**. This is the meaningful
test: a mirror whose links still point at the live server is not an archive.

**Result: 9 of 9 passed, 0 failed.** Run `./spot_check.sh` to reproduce.

| Page | Title | Local refs resolved |
|------|-------|--------------------:|
| Frontier home | Frontier: The UserLand Kernel | 43/43 |
| Frontier User's Guide TOC | User's Guide, Table of Contents | 33/33 |
| Frontier User's Guide | Manila User's Guide | 459/461 |
| DocServer verb index | DocServer: UserTalk Verbs by Category | 84/84 |
| DocServer alphabetical index | DocServer: UserTalk Alphabetical Index | 79/79 |
| DocServer string category | DocServer: String Verbs | 84/84 |
| DocServer verb leaf page | DocServer: string.addCommas | 13/13 |
| Manila home | Manila: Web Publishing System | 22/22 |
| UserTalk manual | The UserTalk Language | 23/23 |

Every required spot-check target from the task is covered: the Frontier docs
TOC, the DocServer verb index ("UserTalk Verbs by Category"), the UserTalk
manual page, and Manila. The two unresolved references on the User's Guide are
`?print-friendly=true` query-string variants of a page already captured at its
canonical URL.

Link resolution is effectively total because `--convert-links` rewrites every
absolute URL to a relative path at the end of each crawl. The archive is
genuinely browsable offline with no network access.

### Finding: usersGuide.html serves Manila's guide

`frontier.userland.com/usersGuide.html` has the `<title>` **"Manila User's
Guide"**, not a Frontier guide. The Frontier site serves Manila's User's Guide
at that path. The genuine Frontier User's Guide table of contents is at
`frontier.userland.com/directory/7708/usersGuideTableOfContents.html`.

Anyone searching this archive for the Frontier User's Guide should start from
the `directory/7708/` TOC, not from `usersGuide.html`.

---

## Link rot found on the live sites

These URLs were linked from live pages but returned **HTTP 404 at mirror
time** — they were already broken upstream and are not mirror failures. Recorded
because "what was already lost by 2026" is itself preservation data.

**201 distinct URLs returned HTTP 404.** Full list in `link-rot-404s.txt`.

| Host | Dead links |
|------|-----------:|
| frontier.userland.com | 189 |
| static.userland.com | 5 |
| docserver.userland.com | 5 |
| manila.userland.com | 2 |

**Notable: five UserTalk `search` verbs are documented in the index but their
pages are gone** — `search.find`, `search.findNext`, `search.replace`,
`search.replaceAll`, `search.globalReplace` all 404 from
docserver.userland.com. This is a real gap in the surviving UserTalk reference
and is directly relevant to Frontier work: if those verbs need documenting,
this archive will not have it and another source is required.

The rest is ordinary rot — `howtos/` pages, `bugs/` entries, and missing
spacer images, all already broken upstream before this mirror was taken.

---

## Repository note

This directory is intended to become the root of a future git repo
(`jsavin/userland-docs-archive`). **No git repository was initialized and
nothing was pushed to GitHub** — repo creation is held for Jake.

## Files

| File | Purpose |
|------|---------|
| `mirror_userland_docs.sh` | The mirror script (all three sites, sequential) |
| `spot_check.sh` | Offline browsability verification (9/9 pass) |
| `link-rot-404s.txt` | 201 URLs that were already dead upstream at mirror time |
| `incomplete-urls.txt` | 37 URLs abandoned after retries (6 dead, 31 real gaps) |
| `logs/<site>.log` | Full wget output per site |
| `logs/sequence.log` | Per-site completion milestones |
| `ARCHIVE_MANIFEST.md` | This file |

## Monitoring note

A background monitor watched the crawl logs for rate-limit signals and for any
site exceeding 5 GB. It was stopped after the crawls completed. Its final
readings are the pushback totals recorded above; an earlier version of that
monitor under-reported the problem because it matched on HTTP status codes and
the word "Retry" rather than on the TCP-level failures these servers actually
produce.

## Known gaps, in one place

1. **31 news pages** — `/news/1998/{02,03,04}/*` on frontier. Real content,
   absent from the mirror. See "Server pushback"; do not retry without a long
   cool-off.
2. **Discussion forums** — excluded by design. See "Scope limit" and the
   held recipe above.
3. **201 dead links** — already broken upstream; not recoverable from any
   crawl. See "Link rot", notably the five missing `search.*` verb pages.
