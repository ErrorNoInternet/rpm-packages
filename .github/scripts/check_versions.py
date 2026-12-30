import re
import subprocess
import sys

global_pattern = re.compile(r"^%global\s+(\S+)\s+(.*)$", re.MULTILINE)
macro_pattern = re.compile(r"%\{([A-Za-z0-9_]+)\}")
shell_hash_pattern = re.compile(r"%\(c=([0-9a-fA-F]+);\s*echo \$\{c:0:7\}\)")


def rpmvercmp(a, b):
    if a == b:
        return 0
    i = j = 0
    while i < len(a) or j < len(b):
        while i < len(a) and not (a[i].isalnum() or a[i] in "~^"):
            i += 1
        while j < len(b) and not (b[j].isalnum() or b[j] in "~^"):
            j += 1
        if (i < len(a) and a[i] == "~") or (j < len(b) and b[j] == "~"):
            if not (i < len(a) and a[i] == "~"):
                return 1
            if not (j < len(b) and b[j] == "~"):
                return -1
            i += 1
            j += 1
            continue
        if (i < len(a) and a[i] == "^") or (j < len(b) and b[j] == "^"):
            if i >= len(a):
                return -1
            if j >= len(b):
                return 1
            if a[i] != "^":
                return 1
            if b[j] != "^":
                return -1
            i += 1
            j += 1
            continue
        if i >= len(a) or j >= len(b):
            break
        if a[i].isdigit():
            start_a = i
            while i < len(a) and a[i].isdigit():
                i += 1
            start_b = j
            while j < len(b) and b[j].isdigit():
                j += 1
            if j == start_b:
                return 1
            num_a = a[start_a:i].lstrip("0")
            num_b = b[start_b:j].lstrip("0")
            if len(num_a) != len(num_b):
                return 1 if len(num_a) > len(num_b) else -1
            if num_a != num_b:
                return 1 if num_a > num_b else -1
        else:
            start_a = i
            while i < len(a) and a[i].isalpha():
                i += 1
            start_b = j
            while j < len(b) and b[j].isalpha():
                j += 1
            if j == start_b:
                return -1
            word_a = a[start_a:i]
            word_b = b[start_b:j]
            if word_a != word_b:
                return 1 if word_a > word_b else -1
    if i >= len(a) and j >= len(b):
        return 0
    return -1 if i >= len(a) else 1


def expand(value, macros):
    for _ in range(20):
        expanded = macro_pattern.sub(lambda match: macros.get(match.group(1), match.group(0)), value)
        if expanded == value:
            break
        value = expanded
    value = shell_hash_pattern.sub(lambda match: match.group(1)[:7], value)
    if "%" in value:
        raise ValueError(f"unexpanded macro in {value}")
    return value


def spec_version(rev, path):
    text = subprocess.check_output(["git", "show", f"{rev}:{path}"], text=True)
    macros = {match.group(1): match.group(2).strip() for match in global_pattern.finditer(text)}
    match = re.search(r"^Version:\s*(\S.*?)\s*$", text, re.MULTILINE)
    if not match:
        raise ValueError(f"no Version in {path}")
    return expand(match.group(1), macros)


def exists(rev, path):
    return subprocess.run(
        ["git", "cat-file", "-e", f"{rev}:{path}"],
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
    ).returncode == 0


def main():
    base, head = sys.argv[1:3]
    changed = subprocess.check_output(
        ["git", "diff", "--name-only", base, head], text=True
    ).splitlines()
    failed = False
    for path in changed:
        if not path.endswith(".spec") or not exists(base, path) or not exists(head, path):
            continue
        old = spec_version(base, path)
        new = spec_version(head, path)
        if rpmvercmp(new, old) < 0:
            print(f"{path}: version decreased: {old} -> {new}")
            failed = True
    if failed:
        sys.exit(1)


if __name__ == "__main__":
    main()
