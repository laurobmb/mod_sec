# Nginx Reverse Proxy with OWASP ModSecurity v3 & CRS v4

[![Docker Repository on Quay](https://quay.io/repository/laurobmb/mod_sec/status "Docker Repository on Quay")](https://quay.io/repository/laurobmb/mod_sec)

Open-source Web Application Firewall (WAF) reverse proxy built on **Nginx**, **OWASP ModSecurity v3**, and the **OWASP Core Rule Set (CRS) v4** running on Alpine Linux.

## Stack

| Component | Version |
| --- | --- |
| Nginx | `1.30.8-alpine` |
| OWASP ModSecurity | `v3.0.17` |
| ModSecurity-nginx Connector | `v1.0.4` |
| OWASP Core Rule Set (CRS) | `v4.31.0` |

## Quick Start

### Build & Run with Docker / Podman

```bash
docker build -t modsec-waf:latest .

docker run --rm -p 8080:8080 \
  -e FRONTEND="localhost" \
  -e BACKEND="https://example.com" \
  --name waf \
  modsec-waf:latest
```

### Docker Compose

```bash
BACKEND="https://example.com" docker compose up --build
```

## Environment Variables

| Variable | Default | Description |
| --- | --- | --- |
| `FRONTEND` | `_` | Nginx `server_name` virtual host |
| `BACKEND` | `http://example.com` | Upstream backend URL (`http://` or `https://`) |
| `RESOLVER` | `1.1.1.1 8.8.8.8 valid=30s ipv6=off` | DNS resolver for dynamic upstream resolution |
| `MODSEC_RULE_ENGINE` | `On` | ModSecurity engine mode: `On`, `DetectionOnly`, or `Off` |
| `MODSEC_AUDIT_ENGINE` | `RelevantOnly` | Audit logging mode: `On`, `RelevantOnly`, or `Off` |
| `MODSEC_PARANOIA` | `1` | OWASP CRS blocking paranoia level (`1` to `4`) |
| `MODSEC_DISABLED_RULES` | `""` | Comma-separated list of CRS rule IDs to disable (e.g. `920350,941160`) |

## Custom Rules & IP Blacklist

- **IP Blacklist**: Add IPs or CIDRs (one per line) to [conf/blacklist.txt](conf/blacklist.txt). Enforced by [rules/REMOTE_ADDR-1000-BLACKLIST.conf](rules/REMOTE_ADDR-1000-BLACKLIST.conf).
- **Before-CRS Exclusions**: Add custom exclusion rules to [rules/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf](rules/REQUEST-900-EXCLUSION-RULES-BEFORE-CRS.conf).
- **Disable Rules by ID**: Pass `MODSEC_DISABLED_RULES="920350,941160"` at runtime — no image rebuild required.

## Healthcheck

```bash
curl http://localhost:8080/_v/healthcheck
# up!
```

## Testing Attack Blocking

```bash
# RCE (403 Forbidden)
curl -i "http://localhost:8080/?exec=/bin/bash"

# XSS (403 Forbidden)
curl -i 'http://localhost:8080/?q="><script>alert(1)</script>"'

# SQLi (403 Forbidden)
curl -i "http://localhost:8080/?id=3%20or%20'a'='a'"
```

See [test/README.md](test/README.md) for automated `pytest` and `locust` suites.

## Kubernetes

Update `FRONTEND`, `BACKEND`, and `image` in [kubernetes.yml](kubernetes.yml), then apply:

```bash
kubectl apply -f kubernetes.yml
```

## References

- [OWASP Core Rule Set (CRS)](https://coreruleset.org/)
- [OWASP ModSecurity](https://github.com/owasp-modsecurity/ModSecurity)
- [ModSecurity-nginx Connector](https://github.com/owasp-modsecurity/ModSecurity-nginx)
