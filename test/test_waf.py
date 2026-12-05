import os
import pytest
import requests

TARGET_URL = os.getenv("TARGET_URL", "http://localhost:8080").rstrip("/")


def test_healthcheck():
    resp = requests.get(f"{TARGET_URL}/_v/healthcheck", timeout=10)
    assert resp.status_code == 200
    assert resp.text.strip() == "up!"


def test_security_headers():
    resp = requests.get(f"{TARGET_URL}/_v/healthcheck", timeout=10)
    assert resp.headers.get("X-Frame-Options") == "SAMEORIGIN"
    assert resp.headers.get("X-Content-Type-Options") == "nosniff"
    assert "Referrer-Policy" in resp.headers
    assert "Permissions-Policy" in resp.headers


@pytest.mark.parametrize(
    "name,payload",
    [
        ("RCE", "/?exec=/bin/bash"),
        ("XSS", '/?q="><script>alert(1)</script>"'),
        ("SQLi", "/?id=3 or 'a'='a'"),
        ("PathTraversal", "/?file=../../../../etc/passwd"),
    ],
)
def test_waf_blocks_attacks(name, payload):
    resp = requests.get(f"{TARGET_URL}{payload}", timeout=10)
    assert resp.status_code == 403, f"Expected 403 for {name}, got {resp.status_code}"
