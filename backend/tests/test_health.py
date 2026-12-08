from fastapi.testclient import TestClient

from app import main


def test_health_reports_every_layer(monkeypatch):
    for k in ("GEMINI_API_KEY", "OPENAI_API_KEY", "OPENAI_COMPAT_PROVIDERS", "LOCAL_LLM_URL"):
        monkeypatch.delenv(k, raising=False)
    monkeypatch.setenv("GEMINI_API_KEYS", "secret-one,secret-two")
    monkeypatch.setattr(main, "service", None)
    r = TestClient(main.app).get("/health")
    body = r.json()
    assert r.status_code == 200 and body["status"] == "ok"  # the game reads exactly this
    assert body["layers"]["gemini"] == {"keys": 2, "keys_alive": 2, "keys_rejected": 0}
    assert body["layers"]["local"] == {"configured": False, "alive": False}
    assert body["layers"]["offline_bank"]["alive"] is True
    assert "secret" not in r.text
