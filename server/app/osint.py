"""Evidence-first OSINT analysis contracts.

This module never fetches URLs, identifies private people, or treats similarity
as proof. It groups user-supplied public-source observations and flags conflicts.
"""
from collections import defaultdict
from urllib.parse import urlparse
from pydantic import BaseModel, Field, field_validator


class PublicEvidence(BaseModel):
    source_url: str = Field(min_length=8, max_length=2048)
    source_name: str = Field(min_length=1, max_length=160)
    claim_key: str = Field(min_length=1, max_length=120)
    claim_value: str = Field(min_length=1, max_length=500)
    observed_at: str = Field(min_length=10, max_length=40)

    @field_validator("source_url")
    @classmethod
    def require_public_https_url(cls, value: str) -> str:
        parsed = urlparse(value)
        if parsed.scheme != "https" or not parsed.hostname:
            raise ValueError("Evidence sources must use public HTTPS URLs.")
        host = parsed.hostname.lower()
        if host in {"localhost", "127.0.0.1", "::1"} or host.endswith(".local"):
            raise ValueError("Private or local network sources are not accepted.")
        return value


class OSINTAnalysisRequest(BaseModel):
    evidence: list[PublicEvidence] = Field(min_length=1, max_length=50)


def analyze_evidence(evidence: list[PublicEvidence]) -> dict:
    groups: dict[str, list[PublicEvidence]] = defaultdict(list)
    for item in evidence:
        groups[item.claim_key.strip().casefold()].append(item)

    claims = []
    for key, items in sorted(groups.items()):
        values: dict[str, list[PublicEvidence]] = defaultdict(list)
        for item in items:
            values[item.claim_value.strip().casefold()].append(item)
        domains = {
            (urlparse(item.source_url).hostname or "").lower()
            for item in items
        }
        independent_sources = len(domains)
        conflict = len(values) > 1
        # This is evidence coverage, not a probability that a claim is true.
        coverage = "limited"
        if independent_sources >= 3 and not conflict:
            coverage = "broader"
        elif independent_sources >= 2:
            coverage = "some"
        claims.append({
            "claim_key": key,
            "observations": len(items),
            "independent_domains": independent_sources,
            "conflicting_values": [
                {"value": value, "sources": len(records)}
                for value, records in sorted(values.items())
            ],
            "conflict_detected": conflict,
            "coverage": coverage,
            "assessment": (
                "Conflicting public observations; manual verification required."
                if conflict else
                "No conflict found in the supplied sample; this does not prove the claim."
            ),
        })

    return {
        "evidence_count": len(evidence),
        "claim_groups": claims,
        "limitations": [
            "Only user-supplied source metadata was compared; URLs were not opened.",
            "Different pages may copy the same original source.",
            "No identity attribution, private data collection, or truth guarantee is performed.",
            "A conflict is a lead for review, not proof of deception.",
        ],
    }
