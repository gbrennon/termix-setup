FROM ghcr.io/termix-ssh/termix:latest

LABEL maintainer="gbrennon"
LABEL description="Self-hosted Termix server for mobile and desktop management"

ENV PORT=8080 \
    NODE_ENV=production

EXPOSE 8080

VOLUME ["/app/data"]

HEALTHCHECK --interval=30s --timeout=10s --start-period=60s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:30001/health || exit 1