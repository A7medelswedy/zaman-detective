extends GutTest
## V13.4: which backend a web build talks to.


func test_public_page_without_backend_stays_offline() -> void:
	assert_eq(AIClient.web_base_url("", "zaman.itch.io", ""), "")


func test_url_parameter_wins_and_is_trimmed() -> void:
	assert_eq(AIClient.web_base_url("https://a.example/", "x.app", "https://b.example"), "https://a.example")


func test_configured_backend_is_the_default() -> void:
	assert_eq(AIClient.web_base_url("", "x.app", "https://b.example/"), "https://b.example")


func test_plain_http_only_for_loopback() -> void:
	assert_eq(AIClient.web_base_url("http://evil.example", "x.app", ""), "")
	assert_eq(AIClient.web_base_url("http://127.0.0.1:8000", "x.app", ""), "http://127.0.0.1:8000")
	assert_eq(AIClient.web_base_url("", "localhost", ""), AIClient.DEFAULT_URL)
