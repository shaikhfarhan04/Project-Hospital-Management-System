FROM nginx/nginx-unprivileged:stable-alpine3.24

# Upgrade Alpine packages to their latest available security fixes.
USER root
RUN apk update && \
    apk upgrade --no-cache && \
    rm -rf /var/cache/apk/*

# Copy website files with correct ownership.
COPY --chown=101:101 *.html /usr/share/nginx/html/
COPY --chown=101:101 assets/ /usr/share/nginx/html/assets/

# Nginx unprivileged listens on 8080.
EXPOSE 8080

# Container health check.
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD wget -q -O /dev/null http://127.0.0.1:8080/ || exit 1

# Run as non-root.
USER 101
