# FARClip Actions

FARClip monitors the system clipboard. When new content appears, it evaluates user-defined **Actions** before saving to history. If an action matches, the clipboard content is transformed silently — the original never enters history.

Actions live in **Settings > Actions** and run in definition order. First match wins.

---

## Regex Engine

FARClip uses Apple's `NSRegularExpression`, which supports **ICU-style regular expressions** (essentially PCRE). Supported syntax:

| Feature | Example |
|---------|---------|
| Character classes | `[a-z]`, `[^0-9]`, `\d`, `\w`, `\s` |
| Quantifiers | `*`, `+`, `?`, `{n,m}` (all greedy; append `?` for lazy) |
| Anchors | `^`, `$`, `\b`, `\B` |
| Groups | `(...)` capturing, `(?:...)` non-capturing |
| Alternation | `a\|b` |
| Backreferences | `\1`, `\2`, ... |
| Lookahead/lookbehind | `(?=...)`, `(?!...)`, `(?<=...)`, `(?<!...)` |
| Unicode properties | `\p{L}`, `\p{N}`, `\P{Z}` |
| Named captures | `(?<name>...)` |
| Case flags | `(?i)...`, `(?-i)...` |

**What gets matched** depends on the "Match rich text" toggle:

| Toggle off (default) | Toggle on |
|----------------------|-----------|
| Plain-text clipboard string | Plain text + newline + rich-text plain-string |

When "Match rich text" is on, FARClip extracts the plain-string representation from HTML or RTF clipboard data, appends it after the plain text (separated by `\n`), and matches against the combined string. This lets you write patterns that match formatted content.

---

## Replacement Actions

For **Replacement** type, the pattern is applied as a search-and-replace. The replacement template supports:

| Syntax | Meaning |
|--------|---------|
| `$1`, `$2`, ... | Nth capture group |
| `$`{name} | Named capture group |
| `$&` | Entire match |
| `` $` `` | Text before match |
| `$'` | Text after match |

**The entire matched text is replaced.** If the pattern matches, the full match text (plain or plain+rich) is replaced with the template result, and that result becomes the new clipboard content.

### Examples

| Pattern | Replacement | Input | Output |
|---------|-------------|-------|--------|
| `^hello$` | `world` | `hello` | `world` |
| `(\d{3})-(\d{4})` | `$1.$2` | `Call 555-1234` | `Call 555.1234` |
| `^(https?://[^?]+)\?.+$` | `$1` | `https://x.com/p?t=1` | `https://x.com/p` |
| `\b(\w)(\w+)` | `$1\u$2` | `hello world` | `h\uello w\uorld` |

> **Note:** FARClip uses ICU syntax, not Perl. Use `$1` for backreferences (not `\1` in the replacement). Case transforms like `\U` are **not** supported — use a script action instead.

---

## Script Actions

For **Script** type, the clipboard text is piped to an external process via **stdin**. If the script exits with code 0, its **stdout** becomes the new clipboard content. If it exits non-zero or times out (5 second limit), the action is skipped and the next action is tried.

### How it works

```
┌─────────────┐     stdin      ┌──────────────┐    stdout     ┌──────────────┐
│  Clipboard   │──────────────>│  Your Script  │─────────────>│  Clipboard   │
│  (plain text)│               │  (5s timeout) │              │  (replaced)  │
└─────────────┘               └──────────────┘              └──────────────┘
```

1. FARClip writes the matched text (UTF-8) to the process's stdin, then closes the write end
2. The script reads from stdin, does its work, writes to stdout
3. FARClip reads stdout (UTF-8) as the replacement text
4. If exit code != 0 or process exceeds 5 seconds, the action fails silently (logged to Console)

### Interpreter field

| Value | Behavior |
|-------|----------|
| Empty / blank | Script is executed directly (must have a valid shebang `#!` line and be `chmod +x`) |
| `/bin/bash` | Runs: `/binbash /path/to/script` |
| `/usr/bin/python3` | Runs: `/usr/bin/python3 /path/to/script` |
| `/usr/bin/env -S uv run --python ~/Scripts/.venv/bin/python` | Splits on spaces, runs: `/usr/bin/env -S uv run --python ~/Scripts/.venv/bin/python /path/to/script` |

The interpreter string is split on spaces. The first element becomes the executable; remaining elements become arguments prepended to the script path.

### Input

The script receives **the same text that was matched against** (plain text, or plain+rich if "Match rich text" is on) on stdin, encoded as UTF-8.

### Output

Whatever the script writes to **stdout** (UTF-8) becomes the new clipboard content. Trailing newlines are **not** stripped — your script should trim if needed.

**Stderr** is captured for error logging. If the process exits non-zero, stderr content is logged to Console.app under the `FARClip` subsystem.

### Timeout

Scripts have a hard **5-second timeout**. If the process hasn't exited within 5 seconds, it's terminated via `SIGTERM` and the action is treated as a failure.

### Script examples

**Strip tracking parameters from URLs (bash):**
```bash
#!/bin/bash
sed 's/[?&]utm_[a-z]*=[^&]*//g; s/[?&]fbclid=[^&]*//g; s/[?&]mc_cid=[^&]*//g'
```

**Format phone numbers (Python):**
```python
#!/usr/bin/env -S uv run --python ~/Scripts/.venv/bin/python
import sys, re
text = sys.stdin.read()
def fmt(m):
    return f"({m.group(1)}) {m.group(2)}-{m.group(3)}"
print(re.sub(r'1?(\d{3})(\d{3})(\d{4})', fmt, text), end='')
```

**Uppercase a matched region (any executable):**
```bash
#!/bin/bash
tr '[:lower:]' '[:upper:]'
```

---

## Pipeline Behavior

```
Clipboard changes
       │
       ▼
  Ignore filters pass?
       │ yes
       ▼
  Actions engine evaluates
       │
       ├── No action matched → save to history
       │
       └── Action matched
               │
               ├── Replace clipboard with result
               ├── Tag with .fromFARClip
               └── Return (skip history)
```

Key points:

- Actions run **before** history storage
- A matched action **replaces** the clipboard content silently — the original never appears in history
- The `.fromFARClip` tag prevents the transformed content from being re-processed
- Actions are evaluated in list order; first match wins
- Disabled actions are skipped
- Invalid regex patterns are logged to Console and skipped
- If "Notify when applied" is on, a system notification is shown with the action name

---

## Storage

Actions are persisted in UserDefaults via the Defaults framework under the key `clipboardActions`. The data is a JSON-encoded array of `ClipboardAction` objects.
