# WAF Tests

## Install

```bash
pip install -r requirements.txt
```

## Functional WAF Tests (pytest)

```bash
TARGET_URL=http://localhost:8080 pytest -v test_waf.py
```

## Load Tests (Locust)

```bash
locust -f test_garrucho.py --host http://localhost:8080 --users 50 --spawn-rate 10
```

Access the Locust UI at `http://127.0.0.1:8089`.
