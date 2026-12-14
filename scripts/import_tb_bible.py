#!/usr/bin/env python3
"""Import the complete Indonesian TB Bible from SonnyLab into WorshipDesk."""

from __future__ import annotations

import argparse
import json
import os
import sqlite3
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path


API_URL = "https://bible.sonnylab.com/"
BIBLE_ID = "sonnylab-tb"

# Canonical Protestant order and chapter counts.
BOOKS = [
    ("GEN", "Kejadian", 50), ("EXO", "Keluaran", 40),
    ("LEV", "Imamat", 27), ("NUM", "Bilangan", 36),
    ("DEU", "Ulangan", 34), ("JOS", "Yosua", 24),
    ("JDG", "Hakim-hakim", 21), ("RUT", "Rut", 4),
    ("1SA", "1 Samuel", 31), ("2SA", "2 Samuel", 24),
    ("1KI", "1 Raja-raja", 22), ("2KI", "2 Raja-raja", 25),
    ("1CH", "1 Tawarikh", 29), ("2CH", "2 Tawarikh", 36),
    ("EZR", "Ezra", 10), ("NEH", "Nehemia", 13),
    ("EST", "Ester", 10), ("JOB", "Ayub", 42),
    ("PSA", "Mazmur", 150), ("PRO", "Amsal", 31),
    ("ECC", "Pengkhotbah", 12), ("SNG", "Kidung Agung", 8),
    ("ISA", "Yesaya", 66), ("JER", "Yeremia", 52),
    ("LAM", "Ratapan", 5), ("EZK", "Yehezkiel", 48),
    ("DAN", "Daniel", 12), ("HOS", "Hosea", 14),
    ("JOL", "Yoel", 3), ("AMO", "Amos", 9),
    ("OBA", "Obaja", 1), ("JON", "Yunus", 4),
    ("MIC", "Mikha", 7), ("NAM", "Nahum", 3),
    ("HAB", "Habakuk", 3), ("ZEP", "Zefanya", 3),
    ("HAG", "Hagai", 2), ("ZEC", "Zakharia", 14),
    ("MAL", "Maleakhi", 4), ("MAT", "Matius", 28),
    ("MRK", "Markus", 16), ("LUK", "Lukas", 24),
    ("JHN", "Yohanes", 21), ("ACT", "Kisah Para Rasul", 28),
    ("ROM", "Roma", 16), ("1CO", "1 Korintus", 16),
    ("2CO", "2 Korintus", 13), ("GAL", "Galatia", 6),
    ("EPH", "Efesus", 6), ("PHP", "Filipi", 4),
    ("COL", "Kolose", 4), ("1TH", "1 Tesalonika", 5),
    ("2TH", "2 Tesalonika", 3), ("1TI", "1 Timotius", 6),
    ("2TI", "2 Timotius", 4), ("TIT", "Titus", 3),
    ("PHM", "Filemon", 1), ("HEB", "Ibrani", 13),
    ("JAS", "Yakobus", 5), ("1PE", "1 Petrus", 5),
    ("2PE", "2 Petrus", 3), ("1JN", "1 Yohanes", 5),
    ("2JN", "2 Yohanes", 1), ("3JN", "3 Yohanes", 1),
    ("JUD", "Yudas", 1), ("REV", "Wahyu", 22),
]


def find_database() -> Path:
    appdata = Path(os.environ.get("APPDATA", Path.home() / "AppData" / "Roaming"))
    candidates = [
        appdata / "com.example" / "worshipdesk" / "worshipdesk.db",
        appdata / "WorshipDesk" / "worshipdesk.db",
    ]
    for candidate in candidates:
        if candidate.is_file():
            return candidate
    matches = list(appdata.glob("**/worshipdesk.db"))
    if len(matches) == 1:
        return matches[0]
    if len(matches) > 1:
        raise RuntimeError(
            "Ditemukan lebih dari satu worshipdesk.db. Tentukan yang benar dengan --database.\n"
            + "\n".join(str(path) for path in matches)
        )
    raise FileNotFoundError(
        "Database WorshipDesk tidak ditemukan. Jalankan aplikasi sekali, atau berikan "
        "lokasi dengan --database PATH."
    )


def open_database(path: Path) -> sqlite3.Connection:
    if not path.exists():
        raise FileNotFoundError(f"Database tidak ditemukan: {path}")
    db = sqlite3.connect(path, timeout=30)
    db.execute("PRAGMA foreign_keys = ON")
    db.executescript(
        """
        CREATE TABLE IF NOT EXISTS scripture_cache (
          cache_key TEXT NOT NULL PRIMARY KEY,
          bible_id TEXT NOT NULL,
          passage_id TEXT NOT NULL,
          response_json TEXT NOT NULL,
          cached_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS scripture_entries (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          book_code TEXT NOT NULL,
          book_name TEXT NOT NULL,
          chapter INTEGER NOT NULL,
          title TEXT NOT NULL DEFAULT '',
          reference TEXT NOT NULL,
          content TEXT NOT NULL,
          created_at TEXT NOT NULL
        );
        CREATE TABLE IF NOT EXISTS scripture_verses (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          scripture_entry_id INTEGER NOT NULL
            REFERENCES scripture_entries(id) ON DELETE CASCADE,
          chapter INTEGER NOT NULL,
          verse INTEGER NOT NULL,
          text TEXT NOT NULL
        );
        """
    )
    db.commit()
    return db


def fetch_chapter(book: str, chapter: int) -> list[dict]:
    # SonnyLab/alkitab.mobi uses names such as "1Samuel" as API book slugs.
    api_book = {
        "Kisah Para Rasul": "Kisah",
        "Kidung Agung": "KidungAgung",
    }.get(book, book)
    if api_book[:1].isdigit():
        api_book = api_book.replace(" ", "")
    query = (
        'query { passages(version: tb, book: "'
        + api_book.replace("\\", "\\\\").replace('"', '\\"')
        + f'", chapter: {chapter}) {{ verses {{ verse type content }} }} }}'
    )
    request = urllib.request.Request(
        API_URL,
        data=json.dumps({"query": query}).encode("utf-8"),
        headers={"Content-Type": "application/json", "Accept": "application/json"},
        method="POST",
    )
    last_error: Exception | None = None
    for attempt in range(5):
        try:
            with urllib.request.urlopen(request, timeout=45) as response:
                result = json.loads(response.read().decode("utf-8"))
            if result.get("errors"):
                raise RuntimeError(str(result["errors"]))
            rows = result.get("data", {}).get("passages", {}).get("verses")
            if not rows:
                raise RuntimeError(f"API tidak mengembalikan ayat {book} {chapter}.")
            return rows
        except (urllib.error.URLError, TimeoutError, RuntimeError, json.JSONDecodeError) as error:
            last_error = error
            if attempt < 4:
                time.sleep(min(2 ** (attempt + 1), 30))
    raise RuntimeError(f"Gagal mengambil {book} {chapter}: {last_error}")


def split_pericopes(rows: list[dict]) -> list[dict]:
    result: list[dict] = []
    title = ""
    verses: list[dict] = []

    def finish() -> None:
        if verses:
            first, last = verses[0]["verse"], verses[-1]["verse"]
            result.append({"title": title, "verses": verses.copy(), "first": first, "last": last})
            verses.clear()

    for row in rows:
        content = (row.get("content") or "").strip()
        if not content:
            continue
        if row.get("type") == "title":
            finish()
            title = content
        elif int(row.get("verse") or 0) > 0:
            verses.append({"verse": int(row["verse"]), "text": content})
    finish()
    return result


def import_chapter(db: sqlite3.Connection, code: str, book: str, chapter: int) -> bool:
    passage_id = f"{code}.{chapter}"
    cache_key = f"{BIBLE_ID}:{passage_id}"
    cached = db.execute(
        "SELECT response_json FROM scripture_cache WHERE cache_key = ?", (cache_key,)
    ).fetchone()
    already_imported = db.execute(
        "SELECT 1 FROM scripture_entries WHERE book_code = ? AND chapter = ? LIMIT 1",
        (code, chapter),
    ).fetchone()
    if cached and already_imported:
        return False
    rows = json.loads(cached[0]) if cached else fetch_chapter(book, chapter)
    pericopes = split_pericopes(rows)
    if not pericopes:
        raise RuntimeError(f"Tidak ada teks ayat untuk {book} {chapter}.")

    now = time.strftime("%Y-%m-%dT%H:%M:%SZ", time.gmtime())
    with db:
        db.execute(
            "DELETE FROM scripture_entries WHERE book_code = ? AND chapter = ?",
            (code, chapter),
        )
        if not cached:
            db.execute(
                "INSERT INTO scripture_cache "
                "(cache_key, bible_id, passage_id, response_json, cached_at) "
                "VALUES (?, ?, ?, ?, ?)",
                (cache_key, BIBLE_ID, passage_id, json.dumps(rows, ensure_ascii=False), now),
            )
        for pericope in pericopes:
            reference = f"{chapter}:{pericope['first']}-{pericope['last']}"
            cursor = db.execute(
                "INSERT INTO scripture_entries "
                "(book_code, book_name, chapter, title, reference, content, created_at) "
                "VALUES (?, ?, ?, ?, ?, ?, ?)",
                (
                    code,
                    book,
                    chapter,
                    pericope["title"],
                    reference,
                    " ".join(verse["text"] for verse in pericope["verses"]),
                    now,
                ),
            )
            db.executemany(
                "INSERT INTO scripture_verses (scripture_entry_id, chapter, verse, text) "
                "VALUES (?, ?, ?, ?)",
                [
                    (cursor.lastrowid, chapter, verse["verse"], verse["text"])
                    for verse in pericope["verses"]
                ],
            )
    return not cached


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument(
        "--database",
        type=Path,
        help="Path to worshipdesk.db (default: detect under %%APPDATA%%)",
    )
    parser.add_argument("--only-book", help="Import only one book code, e.g. GEN")
    parser.add_argument("--limit-chapters", type=int, help="Limit chapters for a quick trial")
    args = parser.parse_args()

    selected_books = [book for book in BOOKS if not args.only_book or book[0] == args.only_book.upper()]
    if not selected_books:
        parser.error(f"Kode kitab tidak dikenal: {args.only_book}")
    db_path = args.database or find_database()
    print(f"Database: {db_path}")
    print("Tutup WorshipDesk sebelum impor agar database tidak sedang dipakai.")
    db = open_database(db_path)
    imported = cached = failed = 0
    processed = 0
    total = sum(chapters for _, _, chapters in selected_books)
    try:
        for code, book, chapters in selected_books:
            for chapter in range(1, chapters + 1):
                if args.limit_chapters is not None and processed >= args.limit_chapters:
                    break
                try:
                    was_fetched = import_chapter(db, code, book, chapter)
                    imported += 1
                    cached += int(not was_fetched)
                except Exception as error:  # continue, then report all failures
                    failed += 1
                    print(f"GAGAL {book} {chapter}: {error}", file=sys.stderr)
                processed += 1
                if processed % 25 == 0 or processed == total:
                    print(f"Progres: {processed}/{min(total, args.limit_chapters or total)} pasal")
            if args.limit_chapters is not None and processed >= args.limit_chapters:
                break
    finally:
        db.close()
    print(f"Selesai. Pasal tersimpan: {imported}; dari cache lokal: {cached}; gagal: {failed}.")
    return 1 if failed else 0


if __name__ == "__main__":
    raise SystemExit(main())
