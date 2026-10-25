"""Add the reviewed photo set to the bundled iOS learning catalog."""

from __future__ import annotations

import json
import shutil
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
CURATED = Path(__file__).resolve().parent
RESOURCES = ROOT / "native/SignBySignCore/Sources/SignBySignContent/Resources"
ORIGINAL_COUNT = 21


def content_rows() -> dict[str, tuple[str, str, str, str]]:
    rows = {}
    for line in (CURATED / "app-content.tsv").read_text().splitlines():
        if not line or line.startswith("#"):
            continue
        image_id, en_meaning, en_context, ja_meaning, ja_context = line.split("|")
        assert image_id not in rows
        assert all([en_meaning, en_context, ja_meaning, ja_context])
        rows[image_id] = (en_meaning, en_context, ja_meaning, ja_context)
    return rows


def category_for(item: dict) -> str:
    category = item["category"]
    image_id = item["key"].split(":", 1)[1]
    if category == "교통":
        return "transport"
    if category in {"안전·건강", "안전·규칙"}:
        return "health" if image_id in {"emergency-room", "clinic", "aed"} else "safety"
    if category == "편의시설":
        return "restroom" if image_id == "accessible-toilet" else "amenities"
    if category in {"음식", "음식·카페"}:
        return "cafe" if image_id in {"cafe", "bakery", "bingsu"} else "restaurant"
    if category in {"쇼핑", "쇼핑·서비스"}:
        return "shopping"
    if category == "관광":
        return "sights"
    raise ValueError(f"Unknown category: {category}")


PLACE = {
    "transport": ("Transit area in Korea", "韓国の交通施設"),
    "restroom": ("Public facility in Korea", "韓国の公共施設"),
    "safety": ("Public area in Korea", "韓国の公共エリア"),
    "health": ("Health facility in Korea", "韓国の医療・公共施設"),
    "amenities": ("Visitor facility in Korea", "韓国の公共・観光施設"),
    "restaurant": ("Food venue in Korea", "韓国の飲食店・市場"),
    "cafe": ("Cafe or dessert shop in Korea", "韓国のカフェ・菓子店"),
    "shopping": ("Shopping area in Korea", "韓国の商業施設"),
    "sights": ("Visitor site in Korea", "韓国の観光地"),
}


def main() -> None:
    manifest = json.loads((CURATED / "manifest.json").read_text())
    assert len(manifest) == 145
    existing = json.loads((RESOURCES / "cards.json").read_text())
    original = existing["cards"][:ORIGINAL_COUNT]
    assert [f"base:{card['id']}" for card in original] == [item["key"] for item in manifest[:ORIGINAL_COUNT]]
    localized = {
        language: json.loads((RESOURCES / f"{language}.json").read_text())
        for language in ("en", "ja")
    }
    for language in localized:
        localized[language]["cards"] = {
            card["id"]: localized[language]["cards"][card["id"]] for card in original
        }
    content = content_rows()
    additions = manifest[ORIGINAL_COUNT:]
    assert {item["key"].split(":", 1)[1] for item in additions} == set(content)

    cards = list(original)
    for ordinal, item in enumerate(additions, start=ORIGINAL_COUNT + 1):
        image_id = item["key"].split(":", 1)[1]
        assert image_id not in {card["id"] for card in cards}
        category = category_for(item)
        en_meaning, en_context, ja_meaning, ja_context = content[image_id]
        source = CURATED / "jpg" / item["file"]
        target = RESOURCES / "signs" / f"{image_id}.jpg"
        assert source.is_file() and not (target.exists() and ordinal > ORIGINAL_COUNT and image_id in {card['id'] for card in original})
        shutil.copy2(source, target)
        cards.append({
            "id": image_id,
            "categoryID": category,
            "korean": item["label"],
            "photo": target.name,
            "audio": None,
            "ordinal": ordinal,
        })
        localized["en"]["cards"][image_id] = {
            "meaning": en_meaning, "context": en_context, "place": PLACE[category][0]
        }
        localized["ja"]["cards"][image_id] = {
            "meaning": ja_meaning, "context": ja_context, "place": PLACE[category][1]
        }

    assert len(cards) == len({card["id"] for card in cards}) == 145
    (RESOURCES / "cards.json").write_text(
        json.dumps({"schemaVersion": 1, "cards": cards}, ensure_ascii=False, indent=2) + "\n"
    )
    for language in ("en", "ja"):
        (RESOURCES / f"{language}.json").write_text(
            json.dumps(localized[language], ensure_ascii=False, indent=2) + "\n"
        )
    print("Exported 124 new cards; bundled catalog now has 145 cards and photos.")


if __name__ == "__main__":
    main()
