FROM nginxinc/nginx-unprivileged:stable-alpine

# Upgrade installed Alpine packages to pick up available security fixes.
USER root
RUN apk upgrade --no-cache

# Copy static website files.
COPY --chown=101:101 *.html /usr/share/nginx/html/
COPY --chown=101:101 assets/ /usr/share/nginx/html/assets/

# Nginx unprivileged listens on 8080.
EXPOSE 8080

# Health check.
HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
  CMD wget -q -O /dev/null http://127.0.0.1:8080/ || exit 1

# Run Nginx as its unprivileged user.
USER 101
