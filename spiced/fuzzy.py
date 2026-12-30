"""Reproduce the fuzzy token expressions in queries.sql outside the timed path."""
from pathlib import Path


def edits(word):
    for i in range(len(word) + 1):
        yield word[:i] + "." + word[i:]
        if i < len(word):
            yield word[:i] + word[i+1:]
            yield word[:i] + "." + word[i+1:]
        if i + 1 < len(word):
            yield word[:i] + word[i+1] + word[i] + word[i+2:]


def compact(words):
    """Factor common prefixes and suffixes, making an empty alternative optional."""
    if len(words) == 1:
        return next(iter(words))
    if all(words):
        if len({w[0] for w in words}) == 1:
            return next(iter(words))[0] + compact({w[1:] for w in words})
        if len({w[-1] for w in words}) == 1:
            return compact({w[:-1] for w in words}) + next(iter(words))[-1]
    groups = {}
    for word in sorted(words - {""}):
        groups.setdefault(word[0], set()).add(word[1:])
    body = "|".join(c + compact(v) for c, v in groups.items())
    return "(" + body + ")" + ("?" if "" in words else "")


if __name__ == "__main__":
    sql = [line for line in Path(__file__).with_name("queries.sql").read_text().splitlines()
           if line and not line.startswith("--")]
    terms = {"connection"}
    for ids in ((22, 48, 59), (23, 24, 49)):
        terms |= {variant for word in terms for variant in edits(word)}
        expression = r"'\b" + compact(terms).replace(".", "[a-z0-9]") + r"\b'"
        for i in ids:
            if sql[i-1].count(expression) != (2 if i in (48, 49) else 1):
                raise SystemExit(f"Q{i} should use {expression}")
        print(f"Q{ids} match the generated token expression")
