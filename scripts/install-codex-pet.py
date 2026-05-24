#!/usr/bin/env python3
import json
import re
import sys
import time
import urllib.parse
import urllib.request
from pathlib import Path


BASE_URL = "https://codex-pets.net"
PET_ID_RE = re.compile(r"^[a-z0-9][a-z0-9-]{0,80}$")
MAX_JSON_BYTES = 2 * 1024 * 1024
MAX_ASSET_BYTES = 25 * 1024 * 1024


def fail(message, code=1):
    print(message, file=sys.stderr)
    return code


def pet_id_from_input(value):
    text = value.strip()
    if not text:
        raise ValueError("请输入 Codex Pets 链接或 pet id。")

    if "://" not in text and PET_ID_RE.match(text):
        return text

    parsed = urllib.parse.urlparse(text)
    route = parsed.fragment or parsed.path
    match = re.search(r"(?:^|/)pets/([^/?#]+)", route)
    if not match:
        raise ValueError("无法从链接中识别 pet id。")

    pet_id = urllib.parse.unquote(match.group(1)).strip()
    if not PET_ID_RE.match(pet_id):
        raise ValueError("pet id 格式不合法。")
    return pet_id


def read_url(url, timeout, max_bytes):
    last_error = None
    for attempt in range(3):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "cut-pet/1.0"})
            with urllib.request.urlopen(req, timeout=timeout) as response:
                length = response.headers.get("Content-Length")
                if length and int(length) > max_bytes:
                    raise ValueError(f"下载过大：{url}")
                data = bytearray()
                while True:
                    chunk = response.read(64 * 1024)
                    if not chunk:
                        break
                    data.extend(chunk)
                    if len(data) > max_bytes:
                        raise ValueError(f"下载过大：{url}")
                return bytes(data)
        except Exception as error:
            last_error = error
            if attempt < 2:
                time.sleep(0.7 * (attempt + 1))
    raise last_error


def fetch_json(url):
    return json.loads(read_url(url, 30, MAX_JSON_BYTES).decode("utf-8"))


def normalize_asset_url(url):
    text = str(url or "").strip()
    if not text:
        raise ValueError("资源 URL 为空。")
    if text.startswith("/"):
        return BASE_URL + text
    parsed = urllib.parse.urlparse(text)
    if not parsed.scheme and not parsed.netloc:
        return BASE_URL + "/" + text.lstrip("/")
    base = urllib.parse.urlparse(BASE_URL)
    if parsed.scheme != "https" or parsed.netloc != base.netloc:
        raise ValueError("Codex Pets 资源 URL 不可信。")
    return text


def download(url, path):
    url = normalize_asset_url(url)
    data = read_url(url, 60, MAX_ASSET_BYTES)
    if not data:
        raise ValueError(f"下载为空：{url}")
    path.write_bytes(data)


def load_manifest(path):
    if not path.exists():
        return {"version": 1, "pets": []}
    try:
        data = json.loads(path.read_text(encoding="utf-8"))
    except Exception:
        return {"version": 1, "pets": []}
    if not isinstance(data, dict):
        return {"version": 1, "pets": []}
    pets = data.get("pets")
    if not isinstance(pets, list):
        data["pets"] = []
    data["version"] = 1
    return data


def save_manifest(path, manifest, entry):
    pets = [pet for pet in manifest.get("pets", []) if pet.get("id") != entry["id"]]
    pets.append(entry)
    pets.sort(key=lambda pet: str(pet.get("displayName") or pet.get("id") or "").lower())
    manifest["pets"] = pets
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_suffix(path.suffix + ".tmp")
    tmp.write_text(json.dumps(manifest, ensure_ascii=False, indent=2), encoding="utf-8")
    tmp.replace(path)


def main(argv):
    if len(argv) != 3:
        return fail("用法：install-codex-pet.py <codex-url-or-id> <config-dir>", 2)

    try:
        pet_id = pet_id_from_input(argv[1])
        config_dir = Path(argv[2]).expanduser()
        metadata = fetch_json(f"{BASE_URL}/api/pets/{urllib.parse.quote(pet_id)}")
        pet = metadata.get("pet") or {}
        if pet.get("id") != pet_id:
            raise ValueError("Codex Pets 返回的数据不匹配。")

        spritesheet_url = pet.get("spritesheetUrl")
        poster_url = pet.get("posterUrl")
        if not spritesheet_url or not poster_url:
            raise ValueError("Codex Pets 缺少 spritesheet 或 poster。")

        pet_dir = config_dir / "codex-pets" / pet_id
        pet_dir.mkdir(parents=True, exist_ok=True)
        spritesheet_path = pet_dir / "spritesheet.webp"
        poster_path = pet_dir / "poster.webp"
        download(spritesheet_url, spritesheet_path)
        download(poster_url, poster_path)

        entry = {
            "id": pet_id,
            "displayName": str(pet.get("displayName") or pet_id),
            "description": str(pet.get("description") or ""),
            "kind": str(pet.get("kind") or "object"),
            "spritesheetPath": str(spritesheet_path),
            "posterPath": str(poster_path),
            "sourceUrl": f"{BASE_URL}/#/pets/{pet_id}",
        }
        manifest_path = config_dir / "codex-pets.json"
        manifest = load_manifest(manifest_path)
        save_manifest(manifest_path, manifest, entry)
        print(json.dumps({"ok": True, "id": pet_id, "displayName": entry["displayName"]}, ensure_ascii=False))
        return 0
    except Exception as error:
        return fail(f"Codex Pet 添加失败：{error}")


if __name__ == "__main__":
    raise SystemExit(main(sys.argv))
