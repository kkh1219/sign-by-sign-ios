"""Build a deduplicated preview collection without altering source photos."""

from __future__ import annotations

import json
import re
import shutil
import subprocess
import zipfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[2]
OUT = Path(__file__).resolve().parent
JPEG_DIR = OUT / "jpg"

# Keep the existing app card when its lesson overlaps with a generated candidate.
# Each key is source set + photo ID; the second value names the retained lesson.
EXCLUSIONS = {
    "batch30:checkout-counter": ("앱 기본 카드와 문구가 같은 계산대 사진", "base:checkout"),
    "batch59:ticket-window": ("매표소와 같은 발권 창구 학습", "base:ticket"),
    "batch59:admission-ticket": ("기본 매표소 카드와 궁궐 매표 장면이 매우 비슷함", "base:ticket"),
    "batch59:info-desk": ("관광안내소와 안내 창구의 기능이 겹침", "sample:tourist-information"),
    "batch40:laundry-room": ("코인 세탁 사진과 세탁 시설 학습이 겹침", "batch59:coin-laundry"),
    "batch40:water-dispenser": ("음수대 사진과 물을 마시는 시설 학습이 겹침", "batch59:drinking-water"),
    "batch59:scenic-view": ("전망대와 전망 장면 및 학습 목적이 비슷함", "batch30:observation-deck"),
    "batch59:historic-site": ("문화재 사진과 궁궐 유적 장면이 비슷함", "batch40:cultural-heritage"),
}


def entry(group: str, image_id: str, label: str, category: str, source: Path) -> dict:
    key = f"{group}:{image_id}"
    return {
        "key": key,
        "label": label,
        "category": category,
        "source": str(source.relative_to(ROOT)),
        "file": f"{group}-{image_id}.jpg",
    }


def collect() -> list[dict]:
    result = []
    cards_path = ROOT / "native/SignBySignCore/Sources/SignBySignContent/Resources/cards.json"
    card_categories = {
        "transport": "교통", "safety": "안전·규칙", "health": "건강",
        "restroom": "편의시설", "shopping": "쇼핑·서비스", "stay": "숙박",
        "restaurant": "음식·카페", "cafe": "음식·카페", "sights": "관광",
    }
    # The bundled catalog now includes the generated set; only its original cards
    # belong in the base source group when rebuilding this collection.
    for card in json.loads(cards_path.read_text())["cards"][:21]:
        source = cards_path.parent / "signs" / card["photo"]
        result.append(entry("base", card["id"], card["korean"],
                            card_categories[card["categoryID"]], source))

    samples = [
        ("duty-free-shop", "면세점", "쇼핑·서비스"),
        ("luggage-lockers", "물품 보관함", "편의시설"),
        ("tourist-information", "관광안내소", "관광"),
    ]
    for image_id, label, category in samples:
        result.append(entry("sample", image_id, label, category,
                            ROOT / "assets/sign-preview" / f"{image_id}.png"))

    for count, directory in [(30, "sign-expansion-preview"),
                             (40, "sign-expansion-40-preview")]:
        page = (ROOT / "assets" / directory / "index.html").read_text()
        groups = re.findall(r"\['([^']+)', \[(.*?)\]\]", page, re.S)
        for category, body in groups:
            for image_id, label in re.findall(r"\['([^']+)', '([^']+)'\]", body):
                source = ROOT / "assets" / directory / "jpg" / f"{image_id}.jpg"
                result.append(entry(f"batch{count}", image_id, label, category, source))

    for photo in json.loads((ROOT / "assets/sign-expansion-59-preview/manifest.json").read_text()):
        source = ROOT / "assets/sign-expansion-59-preview/jpg" / f"{photo['id']}.jpg"
        result.append(entry("batch59", photo["id"], photo["label"],
                            photo["category"], source))
    return result


def gallery(entries: list[dict]) -> str:
    data = json.dumps(entries, ensure_ascii=False).replace("</", "<\\/")
    return """<!doctype html>
<html lang="ko"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1">
<title>Sign by Sign · 중복 정리한 간판 사진</title>
<style>
:root{color-scheme:light;font-family:system-ui,-apple-system,sans-serif;background:#fbf6f4;color:#31252b}
body{max-width:1440px;margin:auto;padding:28px 20px 56px}h1{margin:0 0 8px;font-size:clamp(24px,4vw,36px)}
p{color:#715e68;margin:0 0 26px}section{margin-top:38px}h2{font-size:20px}
.grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(190px,1fr));gap:16px}
figure{margin:0;background:white;border:1px solid #f1dfe5;border-radius:18px;overflow:hidden;box-shadow:0 8px 20px #49202c0d}
img{display:block;width:100%;aspect-ratio:3/4;object-fit:cover}figcaption{padding:11px 13px;font-size:15px;font-weight:700}
small{display:block;color:#9a7885;font-size:11px;font-weight:500;margin-top:3px}
</style></head><body>
<h1>중복 정리한 간판 사진</h1><p id="summary"></p><main id="gallery"></main>
<script>
const photos = """ + data + """;
const categories = [...new Set(photos.map(photo => photo.category))];
document.querySelector('#summary').textContent = `원본 153장 중 중복·유사 8장 제외 · 최종 ${photos.length}장 · 앱 학습 카드에 연결되었습니다.`;
const gallery = document.querySelector('#gallery');
for (const category of categories) {
  const items = photos.filter(photo => photo.category === category);
  const section = document.createElement('section');
  const heading = document.createElement('h2'); heading.textContent = `${category} · ${items.length}장`;
  const grid = document.createElement('div'); grid.className = 'grid';
  for (const photo of items) {
    const figure = document.createElement('figure');
    const image = document.createElement('img'); image.src = `jpg/${photo.file}`;
    image.alt = `${photo.label} 간판 사진`; image.loading = 'lazy';
    const caption = document.createElement('figcaption'); caption.textContent = photo.label;
    const source = document.createElement('small'); source.textContent = photo.key;
    caption.append(source); figure.append(image, caption); grid.append(figure);
  }
  section.append(heading, grid); gallery.append(section);
}
</script></body></html>
"""


def main() -> None:
    all_entries = collect()
    keys = [item["key"] for item in all_entries]
    assert len(all_entries) == len(set(keys)) == 153
    assert set(EXCLUSIONS) <= set(keys)
    kept = [item for item in all_entries if item["key"] not in EXCLUSIONS]
    excluded = []
    for item in all_entries:
        if item["key"] in EXCLUSIONS:
            reason, retained_key = EXCLUSIONS[item["key"]]
            assert retained_key in keys and retained_key not in EXCLUSIONS
            excluded.append({**item, "reason": reason, "retainedKey": retained_key})
    assert len(kept) == 145 and len(excluded) == 8

    JPEG_DIR.mkdir(exist_ok=True)
    for item in kept:
        source = ROOT / item["source"]
        target = JPEG_DIR / item["file"]
        assert source.is_file(), source
        if source.suffix.lower() == ".png":
            subprocess.run(["sips", "-s", "format", "jpeg", "-s", "formatOptions", "82",
                            "-z", "1200", "900", str(source), "--out", str(target)],
                           check=True, stdout=subprocess.DEVNULL)
        else:
            shutil.copy2(source, target)
    (OUT / "manifest.json").write_text(json.dumps(kept, ensure_ascii=False, indent=2) + "\n")
    (OUT / "excluded.json").write_text(json.dumps(excluded, ensure_ascii=False, indent=2) + "\n")
    (OUT / "index.html").write_text(gallery(kept))
    with zipfile.ZipFile(OUT / "sign-curated-145-jpg.zip", "w", zipfile.ZIP_DEFLATED) as bundle:
        for name in ["index.html", "manifest.json", "excluded.json"]:
            bundle.write(OUT / name, name)
        for item in kept:
            bundle.write(JPEG_DIR / item["file"], "jpg/" + item["file"])
    print(f"{len(all_entries)} candidates - {len(excluded)} similar = {len(kept)} kept")


if __name__ == "__main__":
    main()
