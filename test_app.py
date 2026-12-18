from app import GREETING, app


def client():
    app.config.update(TESTING=True)
    return app.test_client()


def test_home_shows_greeting():
    response = client().get("/")
    assert response.status_code == 200
    assert GREETING in response.get_data(as_text=True)


def test_greeting_is_not_empty():
    assert GREETING.strip()


def test_health_check_reports_ok():
    response = client().get("/healthz")
    assert response.status_code == 200
    assert response.get_json()["status"] == "ok"


def test_home_shows_nafeer_picture():
    assert "/static/nafeer.svg" in client().get("/").get_data(as_text=True)
