from flask import Flask, jsonify
from prometheus_client import Counter, generate_latest, CONTENT_TYPE_LATEST

app = Flask(__name__)
REQS = Counter("agreements_requests_total", "Total requests", ["endpoint"])


@app.get("/healthz")
def health():
    return jsonify(status="ok")


@app.get("/agreements")
def agreements():
    REQS.labels("/agreements").inc()
    return jsonify(items=[{"id": 1, "state": "signed"}])


@app.get("/metrics")
def metrics():
    return generate_latest(), 200, {"Content-Type": CONTENT_TYPE_LATEST}


if __name__ == "__main__":
    app.run(host="0.0.0.0", port=8000)
