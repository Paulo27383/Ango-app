from app.osint import PublicEvidence, analyze_evidence


def evidence(url, value):
    return PublicEvidence(
        source_url=url,
        source_name="Public source",
        claim_key="event_date",
        claim_value=value,
        observed_at="2026-12-16",
    )


def test_osint_flags_conflicting_values_without_claiming_truth():
    result = analyze_evidence([
        evidence("https://news-one.example/report", "2026-12-01"),
        evidence("https://news-two.example/report", "2026-12-02"),
    ])
    claim = result["claim_groups"][0]
    assert claim["conflict_detected"] is True
    assert claim["independent_domains"] == 2
    assert "does not prove" in claim["assessment"] or "manual verification" in claim["assessment"]


def test_osint_counts_domains_not_pages_as_independent_sources():
    result = analyze_evidence([
        evidence("https://same.example/a", "yes"),
        evidence("https://same.example/b", "yes"),
        evidence("https://same.example/c", "yes"),
    ])
    claim = result["claim_groups"][0]
    assert claim["observations"] == 3
    assert claim["independent_domains"] == 1
    assert claim["coverage"] == "limited"


def test_osint_rejects_non_https_and_local_sources():
    import pytest
    with pytest.raises(ValueError):
        evidence("http://public.example/report", "yes")
    with pytest.raises(ValueError):
        evidence("https://localhost/private", "yes")
