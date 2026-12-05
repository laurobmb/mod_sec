#!/bin/sh
set -eu

MODSEC_CONF="/etc/nginx/modsecurity/modsecurity.conf"
CRS_SETUP="/etc/nginx/modsecurity/crs-setup.conf"
AFTER_CRS="/etc/nginx/modsecurity/rules/RESPONSE-999-EXCLUSION-RULES-AFTER-CRS.conf"

# Configure SecRuleEngine (On | DetectionOnly | Off)
if [ -n "${MODSEC_RULE_ENGINE:-}" ]; then
    sed -i "s|^SecRuleEngine .*|SecRuleEngine ${MODSEC_RULE_ENGINE}|" "${MODSEC_CONF}"
fi

# Configure SecAuditEngine (On | RelevantOnly | Off)
if [ -n "${MODSEC_AUDIT_ENGINE:-}" ]; then
    sed -i "s|^SecAuditEngine .*|SecAuditEngine ${MODSEC_AUDIT_ENGINE}|" "${MODSEC_CONF}"
fi

# Configure SecAuditLog target (default: /dev/stderr)
if [ -n "${MODSEC_AUDIT_LOG:-}" ]; then
    sed -i "s|^SecAuditLog .*|SecAuditLog ${MODSEC_AUDIT_LOG}|" "${MODSEC_CONF}"
fi

# Configure SecAuditLogFormat (JSON | Native)
if [ -n "${MODSEC_AUDIT_LOG_FORMAT:-}" ]; then
    sed -i "s|^SecAuditLogFormat .*|SecAuditLogFormat ${MODSEC_AUDIT_LOG_FORMAT}|" "${MODSEC_CONF}"
fi

# Configure OWASP CRS Paranoia Level (1-4)
if [ -n "${MODSEC_PARANOIA:-}" ]; then
    cat <<EOF >> "${CRS_SETUP}"

# Paranoia level configured at container startup via MODSEC_PARANOIA
SecAction \\
    "id:900999,\\
    phase:1,\\
    pass,\\
    t:none,\\
    nolog,\\
    setvar:tx.blocking_paranoia_level=${MODSEC_PARANOIA}"
EOF
fi

# Disable specific CRS rule IDs via comma-separated list (e.g. "920350,941160")
if [ -n "${MODSEC_DISABLED_RULES:-}" ]; then
    echo "" >> "${AFTER_CRS}"
    echo "# Rules disabled at container startup via MODSEC_DISABLED_RULES" >> "${AFTER_CRS}"
    OLD_IFS="${IFS}"
    IFS=","
    for rule_id in ${MODSEC_DISABLED_RULES}; do
        clean_id=$(echo "${rule_id}" | tr -d '[:space:]')
        if [ -n "${clean_id}" ]; then
            echo "SecRuleRemoveById ${clean_id}" >> "${AFTER_CRS}"
        fi
    done
    IFS="${OLD_IFS}"
fi
