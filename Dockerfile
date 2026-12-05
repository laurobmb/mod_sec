ARG NGINX_VERSION=1.30.8

FROM nginx:${NGINX_VERSION}-alpine AS builder

ARG MODSECURITY_VERSION=v3.0.17
ARG MODSECURITY_CONNECTOR_VERSION=v1.0.4
ARG CRS_VERSION=4.31.0

RUN apk add --no-cache \
        autoconf \
        automake \
        byacc \
        curl-dev \
        flex \
        g++ \
        gcc \
        geoip-dev \
        git \
        libc-dev \
        libmaxminddb-dev \
        libstdc++ \
        libtool \
        libxml2-dev \
        linux-headers \
        lmdb-dev \
        make \
        openssl-dev \
        pcre2-dev \
        wget \
        yajl-dev \
        zlib-dev

# Build libmodsecurity v3
RUN cd /opt \
    && git clone --depth 1 -b "${MODSECURITY_VERSION}" --single-branch https://github.com/owasp-modsecurity/ModSecurity.git \
    && cd ModSecurity \
    && git submodule update --init --recursive --depth 1 \
    && ./build.sh \
    && ./configure --with-pcre2 --with-lmdb --with-yajl --with-libxml --with-maxmind \
    && make -j"$(nproc)" \
    && make install

# Build ModSecurity-nginx dynamic module
RUN cd /opt \
    && git clone --depth 1 -b "${MODSECURITY_CONNECTOR_VERSION}" --single-branch https://github.com/owasp-modsecurity/ModSecurity-nginx.git \
    && wget -qO- "https://nginx.org/download/nginx-${NGINX_VERSION}.tar.gz" | tar zxf - \
    && mv "/opt/nginx-${NGINX_VERSION}" /opt/nginx \
    && cd /opt/nginx \
    && ./configure --with-compat --add-dynamic-module=/opt/ModSecurity-nginx \
    && make -j"$(nproc)" modules

# Download OWASP Core Rule Set (CRS) v4
RUN cd /opt \
    && wget -qO- "https://github.com/coreruleset/coreruleset/archive/refs/tags/v${CRS_VERSION}.tar.gz" | tar zxf - \
    && mv "/opt/coreruleset-${CRS_VERSION}" /opt/coreruleset

# -----------------------------------------------------------------------------
# Runtime Stage (Non-root)
# -----------------------------------------------------------------------------
FROM nginx:${NGINX_VERSION}-alpine

LABEL org.opencontainers.image.title="Nginx ModSecurity WAF" \
      org.opencontainers.image.description="Non-root Nginx reverse proxy with OWASP ModSecurity v3 and OWASP CRS v4" \
      org.opencontainers.image.source="https://github.com/laurobmb/mod_sec"

# Copy compiled module, libmodsecurity, and OWASP CRS
COPY --from=builder /opt/nginx/objs/ngx_http_modsecurity_module.so /usr/lib/nginx/modules/
COPY --from=builder /usr/local/modsecurity/ /usr/local/modsecurity/
COPY --from=builder /opt/ModSecurity/modsecurity.conf-recommended /etc/nginx/modsecurity/modsecurity.conf
COPY --from=builder /opt/ModSecurity/unicode.mapping /etc/nginx/modsecurity/unicode.mapping
COPY --from=builder /opt/coreruleset/crs-setup.conf.example /etc/nginx/modsecurity/crs-setup.conf
COPY --from=builder /opt/coreruleset/rules/ /etc/nginx/modsecurity/rules/
COPY --from=builder /opt/coreruleset/plugins/ /etc/nginx/modsecurity/plugins/

# Install runtime dependencies for libmodsecurity
RUN apk add --no-cache \
        curl \
        geoip \
        libcurl \
        libmaxminddb \
        libstdc++ \
        libxml2 \
        lmdb \
        pcre2 \
        yajl \
    && chmod 755 /usr/lib/nginx/modules/ngx_http_modsecurity_module.so \
    && chmod 755 /etc/nginx/modsecurity /etc/nginx/modsecurity/rules /etc/nginx/modsecurity/plugins \
    && chmod 644 /etc/nginx/modsecurity/modsecurity.conf /etc/nginx/modsecurity/crs-setup.conf /etc/nginx/modsecurity/rules/* \
    && mv /etc/nginx/modsecurity/rules/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf.example \
          /etc/nginx/modsecurity/rules/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf \
    && mv /etc/nginx/modsecurity/rules/RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf.example \
          /etc/nginx/modsecurity/rules/RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf \
    && sed -i 's/SecRuleEngine DetectionOnly/SecRuleEngine On/' /etc/nginx/modsecurity/modsecurity.conf \
    && sed -i 's|^SecAuditLog .*|SecAuditLog /dev/stderr|' /etc/nginx/modsecurity/modsecurity.conf \
    && printf '\nSecAuditLogFormat JSON\n' >> /etc/nginx/modsecurity/modsecurity.conf \
    && printf '%s\n' \
        'Include "/etc/nginx/modsecurity/modsecurity.conf"' \
        'Include "/etc/nginx/modsecurity/crs-setup.conf"' \
        'Include "/etc/nginx/modsecurity/plugins/*-config.conf"' \
        'Include "/etc/nginx/modsecurity/plugins/*-before.conf"' \
        'Include "/etc/nginx/modsecurity/rules/*.conf"' \
        'Include "/etc/nginx/modsecurity/plugins/*-after.conf"' \
        > /etc/nginx/modsecurity/main.conf \
    && rm -f /etc/nginx/conf.d/default.conf

# Copy Nginx & custom WAF configuration
COPY ./conf/nginx.conf /etc/nginx/nginx.conf
COPY ./conf/templates/default.conf.template /etc/nginx/templates/default.conf.template
COPY ./conf/blacklist.txt /etc/nginx/blacklist.txt
COPY ./rules/ /etc/nginx/modsecurity/rules/
COPY ./scripts/90-modsecurity-custom.sh /docker-entrypoint.d/90-modsecurity-custom.sh

# Prepare non-root permissions for nginx user (UID 101)
RUN chmod +x /docker-entrypoint.d/90-modsecurity-custom.sh \
    && mkdir -p /var/cache/nginx /var/log/nginx /tmp/nginx \
    && chown -R nginx:nginx \
        /etc/nginx/conf.d \
        /etc/nginx/modsecurity \
        /var/cache/nginx \
        /var/log/nginx \
        /tmp/nginx

# Default environment variables
ENV FRONTEND="_" \
    BACKEND="http://example.com" \
    RESOLVER="1.1.1.1 8.8.8.8 valid=30s ipv6=off" \
    MODSEC_RULE_ENGINE="On" \
    MODSEC_AUDIT_ENGINE="RelevantOnly" \
    MODSEC_AUDIT_LOG="/dev/stderr" \
    MODSEC_AUDIT_LOG_FORMAT="JSON" \
    MODSEC_PARANOIA="1" \
    MODSEC_DISABLED_RULES="" \
    NGINX_ENVSUBST_FILTER="^(FRONTEND|BACKEND|RESOLVER)$"

USER nginx

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=5s --start-period=10s --retries=3 \
    CMD curl -fsS http://127.0.0.1:8080/_v/healthcheck || exit 1
