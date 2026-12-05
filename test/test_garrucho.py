from locust import HttpUser, task, between


class WAFUser(HttpUser):
    wait_time = between(1, 2.5)

    @task(2)
    def healthcheck(self):
        self.client.get("/_v/healthcheck")

    @task(3)
    def normal_traffic(self):
        self.client.get("/")

    @task(5)
    def attack_vectors(self):
        attacks = [
            "/?exec=/bin/bash",
            '/?q="><script>alert(1)</script>"',
            "/?id=3 or 'a'='a'",
        ]
        for payload in attacks:
            with self.client.get(payload, catch_response=True) as resp:
                if resp.status_code == 403:
                    resp.success()
                else:
                    resp.failure(f"Expected 403 Forbidden, got {resp.status_code}")
