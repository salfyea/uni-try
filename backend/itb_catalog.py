import json
from functools import cache
from pathlib import Path
from urllib.parse import urlsplit


@cache
def load_catalog():
    path = Path(__file__).with_name("data") / "itb" / "dataset_organisasi_itb.min.json"
    return json.loads(path.read_text(encoding="utf-8-sig"))


def https_links(values):
    return [value for value in values
            if urlsplit(value).scheme == "https" and urlsplit(value).hostname]


def catalog_results(query):
    catalog = load_catalog()
    terms = query.casefold().split()
    result = {}
    for section in ("organizations", "committees"):
        matches = []
        for entry in catalog[section]:
            searchable = [
                entry["name"], entry["summary"],
                entry.get("type", ""), entry.get("group", ""),
                entry.get("organizer", ""), entry.get("category", ""),
                *entry.get("aliases", []), *entry.get("topics", []),
                *entry.get("campuses", []), *entry.get("prodi", []),
            ]
            text = " ".join(searchable).casefold()
            if all(term in text for term in terms):
                matches.append(entry)
        result[section] = matches
    guide_ids = {entry["guide_id"] for entries in result.values() for entry in entries}
    result["onboarding_guides"] = {
        key: guide for key, guide in catalog["onboarding_guides"].items()
        if key in guide_ids
    }
    return result
