# ucp-agent-profile

A standalone static host for a **public, read-only UCP agent profile**. The
profile declares which Universal Commerce Protocol (UCP) capabilities an AI
agent (Claude Code and claude.ai) is allowed to use when calling Shopify's
Global Catalog endpoint at `https://catalog.shopify.com/api/ucp/mcp`.

This service does one thing: serve `agent-profile.json` at a stable public
HTTPS URL with the exact cache and content-type headers the UCP spec requires.
Shopify fetches that URL server-side on every catalog call (the URL is passed
per-call as `meta.ucp-agent.profile`) and rejects the call if the profile is
missing, unreachable, or improperly served.

## What this profile authorizes (read-only intent)

The profile declares **exactly three** capabilities, all read-only catalog
discovery, at UCP version `2026-04-08`:

| Capability | Purpose |
|---|---|
| `dev.ucp.shopping.catalog.search` | Free-text product search across the catalog |
| `dev.ucp.shopping.catalog.lookup` | Batch lookup of products/variants by identifier |
| `dev.shopify.catalog.global` | Shopify's cross-merchant global catalog (clusters offers by Universal Product ID across merchants); `extends` the two capabilities above |

It declares **no** cart, checkout, payment, fulfillment, discount, or order
capability, and **no** `signing_keys`. There is nothing in this profile that
can transact, mutate state, or move money. The catalog endpoint enforces
read-only access server-side based on the declared capabilities; this profile
is the client half of that contract.

The capability identifiers, versions, `spec`, and `schema` values are copied
verbatim from Shopify's own published capability declaration at
`https://catalog.shopify.com/.well-known/ucp` and the UCP spec at
`https://ucp.dev/2026-04-08/`.

## Files

- `agent-profile.json` — the profile document (the only thing served).
- `Caddyfile` — static server config; sets the required headers, zero redirects.
- `Dockerfile` — version-pinned Caddy image that bakes in the config + file.
- `railway.json` — Railway build/deploy config (Dockerfile builder).

## Hosting requirements (why a custom static host, not GitHub Pages)

The UCP spec (`https://ucp.dev/2026-04-08/specification/overview`,
"Profile Requirements") mandates that a profile:

- MUST be served over HTTPS.
- MUST NOT use redirects (3xx) on the profile URL.
- MUST include `Cache-Control` with `public` and `max-age` of at least 60s.
- MUST NOT be served with `private`, `no-store`, or `no-cache`.

GitHub Pages cannot satisfy these (it issues redirects and does not let you set
`Cache-Control`), which is why this is a standalone Caddy service on Railway.
This host emits `Cache-Control: public, max-age=300` and
`Content-Type: application/json`, and serves the file with **zero** redirect
hops on the canonical URL.

## Version pinning (`2026-04-08`)

The profile is pinned to UCP version `2026-04-08`. This version string appears
in `ucp.version` and on every service and capability entry. **Do not bump it
casually.** A version bump is a deliberate act: re-verify the new version's
capability identifiers, `spec`, and `schema` URLs against the live
`https://catalog.shopify.com/.well-known/ucp` and the corresponding
`https://ucp.dev/<version>/` spec before changing anything here, then redeploy.
Mismatched versions between this profile and what the endpoint negotiates will
cause capability-negotiation failures.

## Edit propagation note (caching)

The profile is served with `max-age=300`, so Shopify (and any intermediary
CDN, including Railway's edge) may cache a fetched copy for up to 5 minutes.
After you edit `agent-profile.json` and redeploy, **allow up to ~5 minutes**
for the change to propagate before testing. A redeploy replaces the origin
file immediately, but cached copies expire on the `max-age` clock. If you need
a change to take effect faster during testing, you can temporarily lower
`max-age` (keeping it `>= 60` to stay spec-compliant) and redeploy, then raise
it back to `300` afterward.

## Deploy

This repo is built as a Docker image by Railway. See the deploy handoff notes
for the exact "new service from repo" steps. The public URL Railway assigns is
the value that goes into `meta.ucp-agent.profile` on every catalog call.

## Cost

This is a tiny static file server (Caddy serving one ~1KB JSON file). It fits
Railway's smallest footprint. The Shopify Global Catalog endpoint is used on
the free anonymous tier (no API key, no paid catalog tier). Nothing in this
design meters usage beyond Railway's standard per-service compute.
