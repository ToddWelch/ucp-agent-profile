# Tiny static host for the UCP agent profile.
# Caddy official image, version-pinned for reproducible builds.
FROM caddy:2.8-alpine

# Server config and the single static asset.
COPY Caddyfile /etc/caddy/Caddyfile
COPY agent-profile.json /srv/agent-profile.json

# Railway provides $PORT at runtime; the Caddyfile binds to it.
# No EXPOSE needed for Railway, but declare the default for local runs.
EXPOSE 8080

# Run Caddy with our config. --adapter caddyfile is the default for a
# Caddyfile-named file but we pass it explicitly for clarity.
CMD ["caddy", "run", "--config", "/etc/caddy/Caddyfile", "--adapter", "caddyfile"]
