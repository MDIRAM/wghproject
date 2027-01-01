import re
from pathlib import Path

_WORDS = Path(__file__).with_name("blocked_words.txt").read_text("utf-8").splitlines()
_VARIANTS = {"a": "[a4@]", "i": "[i1!]", "e": "[e3]", "o": "[o0]", "s": "[s5$]", "u": "[u*]"}


def _pattern(word: str) -> str:
    letters = [_VARIANTS.get(char, re.escape(char)) for char in word]
    return r"[._\-\u200b]?".join(letters)


_terms = sorted((word.strip() for word in _WORDS if word.strip()), key=len, reverse=True)
_blocked = re.compile(
    r"(?<![^\W_])(?:" + "|".join(map(_pattern, _terms)) + r")(?![^\W_])",
    re.IGNORECASE,
)


def censor(text: str) -> str:
    return _blocked.sub("****", text)
