"""Plans finished Reels on Instagram through server/instagram.

Usage:  python tools/instagram.py list
        python tools/instagram.py add ACCOUNT VIDEO "2027-01-12 20:00"
                                  --caption-file F [--cover IMAGE] (--ai | --no-ai)
        python tools/instagram.py edit POST [--at TIME] [--caption-file F]
        python tools/instagram.py cancel POST

Times are Turkey time. The server sends the video to Instagram half an hour
early and publishes it at the planned minute; nothing has to stay open.

Rule for Claude: plan only a video that Erdem has approved in his own words,
with the account and the time he agreed to.

--ai adds Instagram's "AI info" label. Use it for videos with an AI voice
or AI images: Meta asks for a label on realistic AI sound and pictures.

The key comes from KABACA_INSTAGRAM_KEY (the server's PLANNER_KEY). Without
it a placeholder is sent, which a cloud environment's network secret for
yayin.kabaca.app replaces (header Authorization, value "Bearer <key>").
Accounts are connected by Erdem in the panel, https://yayin.kabaca.app.
"""

from __future__ import annotations

import argparse
import json
import os
import subprocess
import sys
import tempfile
import urllib.error
import urllib.request
from datetime import datetime, timedelta, timezone
from pathlib import Path

API = os.environ.get("KABACA_INSTAGRAM_API", "https://yayin.kabaca.app/api/")
TURKEY = timezone(timedelta(hours=3))
MAX_BYTES = 100_000_000
STATUS = {
    "planned": "planlandı",
    "processing": "Instagram hazırlıyor",
    "ready": "hazır, saatini bekliyor",
    "publishing": "yayınlanıyor",
    "published": "yayınlandı",
    "failed": "YAYINLANAMADI",
    "cancelled": "iptal",
    "unknown": "BELİRSİZ, profile bak",
}


def call(path: str, body: dict | None = None, file: tuple[Path, str] | None = None) -> dict:
    key = os.environ.get("KABACA_INSTAGRAM_KEY", "network-secret")
    headers = {"Authorization": f"Bearer {key}", "User-Agent": "kabaca-instagram"}
    data = None
    if file:
        data, headers["Content-Type"] = file[0].read_bytes(), file[1]
    elif body is not None:
        data, headers["Content-Type"] = json.dumps(body).encode(), "application/json"
    request = urllib.request.Request(API + path, data=data, headers=headers)
    try:
        with urllib.request.urlopen(request, timeout=300) as response:
            return json.load(response)
    except urllib.error.HTTPError as e:
        text = e.read().decode(errors="replace")
        try:
            text = json.loads(text)["error"]
        except (ValueError, KeyError, TypeError):
            pass
        sys.exit(f"{e.code}: {text}")


def moment(text: str) -> str:
    return datetime.strptime(text, "%Y-%m-%d %H:%M").replace(tzinfo=TURKEY).isoformat()


def video_problems(video: dict, audio: dict | None, seconds: float, head: bytes, size: int) -> list[str]:
    """What Instagram would refuse, by its published Reels limits."""
    problems = []
    if size > MAX_BYTES:
        problems.append("100 MB'tan büyük")
    if not 3 <= seconds <= 900:
        problems.append("süre 3 saniye ile 15 dakika arasında olmalı")
    if video.get("codec_name") not in ("h264", "hevc"):
        problems.append("görüntü H.264 ya da HEVC olmalı")
    if video.get("pix_fmt") not in ("yuv420p", "yuvj420p"):
        problems.append("renk biçimi yuv420p olmalı")
    if video["width"] > 1920 or video["width"] * 16 != video["height"] * 9:
        problems.append("boyut 9:16 olmalı (1080x1920)")
    up, down = map(int, video["r_frame_rate"].split("/"))
    if not 23 <= up / down <= 60:
        problems.append("kare hızı 23 ile 60 arasında olmalı")
    if audio and (audio["codec_name"] != "aac" or int(audio["sample_rate"]) > 48000):
        problems.append("ses AAC ve en fazla 48 kHz olmalı")
    if not moov_first(head):
        problems.append("moov başta olmalı (ffmpeg -c copy -movflags +faststart)")
    return problems


def moov_first(head: bytes) -> bool:
    at = 0
    while at + 8 <= len(head):
        size, kind = int.from_bytes(head[at:at + 4], "big"), head[at + 4:at + 8]
        if kind in (b"moov", b"mdat"):
            return kind == b"moov"
        if size < 8:
            return False
        at += size
    return False


def check_video(path: Path) -> None:
    probe = json.loads(subprocess.run(
        ["ffprobe", "-v", "error", "-show_streams", "-show_format", "-of", "json", str(path)],
        check=True, capture_output=True).stdout)
    kind = {s["codec_type"]: s for s in reversed(probe["streams"])}
    if "video" not in kind:
        sys.exit("Dosyada görüntü yok")
    with path.open("rb") as f:
        head = f.read(65536)
    problems = video_problems(kind["video"], kind.get("audio"),
                              float(probe["format"]["duration"]), head, path.stat().st_size)
    if problems:
        sys.exit("Instagram bu videoyu kabul etmez: " + "; ".join(problems))


def add(args: argparse.Namespace) -> None:
    at = moment(args.at)
    if datetime.fromisoformat(at) < datetime.now(TURKEY):
        sys.exit("Zaman geçmişte")
    caption = args.caption_file.read_text(encoding="utf-8").strip()
    check_video(args.video)
    overview = call("overview")
    if args.account.lstrip("@") not in [a["username"] for a in overview["accounts"]]:
        sys.exit(f"Bağlı hesap yok: {args.account}")
    cover = None
    if args.cover:
        with tempfile.TemporaryDirectory() as folder:
            jpg = Path(folder) / "cover.jpg"
            subprocess.run(["ffmpeg", "-v", "error", "-i", str(args.cover), "-frames:v", "1",
                            "-pix_fmt", "yuvj420p", "-q:v", "2", str(jpg)], check=True)
            cover = call("files", file=(jpg, "image/jpeg"))["id"]
    video = call("files", file=(args.video, "video/mp4"))["id"]
    post = call("posts", {"account": args.account, "video": video, "cover": cover,
                          "caption": caption, "at": at, "ai": args.ai})
    print(f"Planlandı: {post['id']}  {args.account}  {args.at}")


def show() -> None:
    data = call("overview")
    for a in data["accounts"]:
        print(f"@{a['username']}  {a['error'] or 'bağlı'}")
    if not data["accounts"]:
        print("Bağlı hesap yok")
    for p in data["posts"]:
        at = datetime.fromisoformat(p["publish_at"]).astimezone(TURKEY)
        first = p["caption"].split("\n")[0][:50]
        print(f"{p['id']}  {at:%Y-%m-%d %H:%M}  {p['account'] or '-'}  {STATUS[p['status']]}"
              f"  {p['error'] or p['permalink'] or ''}  {first}")


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = parser.add_subparsers(dest="command", required=True)
    sub.add_parser("list")
    p = sub.add_parser("add")
    p.add_argument("account")
    p.add_argument("video", type=Path)
    p.add_argument("at")
    p.add_argument("--caption-file", type=Path, required=True)
    p.add_argument("--cover", type=Path)
    p.add_argument("--ai", action=argparse.BooleanOptionalAction, required=True)
    p = sub.add_parser("edit")
    p.add_argument("post")
    p.add_argument("--at")
    p.add_argument("--caption-file", type=Path)
    p = sub.add_parser("cancel")
    p.add_argument("post")
    args = parser.parse_args()

    if args.command == "list":
        show()
    elif args.command == "add":
        add(args)
    elif args.command == "edit":
        body = {}
        if args.at:
            body["at"] = moment(args.at)
        if args.caption_file:
            body["caption"] = args.caption_file.read_text(encoding="utf-8").strip()
        if not body:
            sys.exit("--at ya da --caption-file gerekli")
        call(f"post/{args.post}/edit", body)
        print("Değiştirildi")
    else:
        call(f"post/{args.post}/cancel", {})
        print("İptal edildi")


if __name__ == "__main__":
    main()
