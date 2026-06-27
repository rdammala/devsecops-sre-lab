from app import app


def client():
    app.testing = True
    return app.test_client()


def test_health():
    r = client().get("/healthz")
    assert r.status_code == 200
    assert r.get_json()["status"] == "ok"


def test_agreements():
    r = client().get("/agreements")
    assert r.status_code == 200
    assert r.get_json()["items"][0]["state"] == "signed"


def test_metrics_exposed():
    r = client().get("/metrics")
    assert r.status_code == 200
    assert b"agreements_requests_total" in r.data
