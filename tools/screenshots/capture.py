#!/usr/bin/env python3
"""Drive vaultpick with the demo vault (stub rbw, nothing real is touched) in
a pseudo-terminal, follow what fzf draws with a small terminal emulator and
write the screen as JSON cells for render.swift. Called by tools/screenshots/make.

usage: capture.py OUT.json SCENARIO     (prints the screen as text, too)
"""
import fcntl, json, os, pty, re, select, struct, sys, tempfile, termios, time

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
COLS, ROWS = 112, 41


class Screen:
    def __init__(self, cols, rows):
        self.cols, self.rows = cols, rows
        self.grid = [[self.blank() for _ in range(cols)] for _ in range(rows)]
        self.x = self.y = 0
        self.attr = self.default_attr()
        self.buf = ""
        self.saved = (0, 0)
        self.autowrap = True
        self.pending = False

    @staticmethod
    def default_attr():
        return {"fg": None, "bg": None, "bold": False, "dim": False, "rev": False}

    def blank(self):
        return {"ch": " ", "fg": None, "bg": None, "bold": False, "dim": False, "rev": False}

    def scroll(self):
        self.grid.pop(0)
        self.grid.append([self.blank() for _ in range(self.cols)])

    def newline(self):
        if self.y == self.rows - 1:
            self.scroll()
        else:
            self.y += 1

    def put(self, ch):
        if self.pending and self.autowrap:
            self.x = 0
            self.newline()
        self.pending = False
        cell = dict(self.attr)
        cell["ch"] = ch
        self.grid[self.y][self.x] = cell
        if self.x == self.cols - 1:
            self.pending = True
        else:
            self.x += 1

    def sgr(self, params):
        ps = [int(p) if p else 0 for p in params.split(";")] if params else [0]
        i = 0
        while i < len(ps):
            p = ps[i]
            if p == 0:
                self.attr = self.default_attr()
            elif p == 1:
                self.attr["bold"] = True
            elif p == 2:
                self.attr["dim"] = True
            elif p == 22:
                self.attr["bold"] = self.attr["dim"] = False
            elif p == 7:
                self.attr["rev"] = True
            elif p == 27:
                self.attr["rev"] = False
            elif 30 <= p <= 37:
                self.attr["fg"] = p - 30
            elif 90 <= p <= 97:
                self.attr["fg"] = p - 90 + 8
            elif 40 <= p <= 47:
                self.attr["bg"] = p - 40
            elif 100 <= p <= 107:
                self.attr["bg"] = p - 100 + 8
            elif p == 39:
                self.attr["fg"] = None
            elif p == 49:
                self.attr["bg"] = None
            elif p in (38, 48):
                key = "fg" if p == 38 else "bg"
                if ps[i + 1] == 2:
                    self.attr[key] = "#%02x%02x%02x" % tuple(ps[i + 2:i + 5])
                    i += 4
                elif ps[i + 1] == 5:
                    self.attr[key] = ps[i + 2]
                    i += 2
            i += 1

    def feed(self, data, reply):
        self.buf += data
        out = ""
        i = 0
        s = self.buf
        n = len(s)
        while i < n:
            c = s[i]
            if c == "\x1b":
                if i + 1 >= n:
                    break
                if s[i + 1] == "[":
                    m = re.match(r"\x1b\[([?>=]?)([0-9;]*)([ -/]*)([@-~])", s[i:])
                    if not m:
                        if len(s) - i < 32:
                            break
                        i += 2
                        continue
                    priv, params, _, final = m.groups()
                    self.csi(priv, params, final, reply)
                    i += m.end()
                    continue
                if s[i + 1] == "]":
                    end = s.find("\x07", i)
                    end2 = s.find("\x1b\\", i)
                    ends = [e for e in (end, end2) if e >= 0]
                    if not ends:
                        break
                    e = min(ends)
                    i = e + (1 if e == end else 2)
                    continue
                if s[i + 1] == "7":
                    self.saved = (self.x, self.y)
                elif s[i + 1] == "8":
                    self.x, self.y = self.saved
                i += 2
                continue
            if c in "\r\n\b":
                self.pending = False
            if c == "\r":
                self.x = 0
            elif c == "\n":
                self.newline()
            elif c == "\b":
                self.x = max(0, self.x - 1)
            elif c == "\t":
                self.x = min(self.cols - 1, (self.x // 8 + 1) * 8)
            elif c >= " ":
                self.put(c)
            i += 1
        self.buf = s[i:]

    def csi(self, priv, params, final, reply):
        if final != "m":
            self.pending = False
        if priv:
            if priv == "?" and "7" in params.split(";") and final in "hl":
                self.autowrap = final == "h"
            return
        ps = [int(p) if p else 0 for p in params.split(";")] if params else []
        a = ps[0] if ps else 0
        n = a or 1
        if final == "m":
            self.sgr(params)
        elif final == "A":
            self.y = max(0, self.y - n)
        elif final == "B":
            self.y = min(self.rows - 1, self.y + n)
        elif final == "C":
            self.x = min(self.cols - 1, self.x + n)
        elif final == "D":
            self.x = max(0, self.x - n)
        elif final == "G":
            self.x = min(self.cols - 1, n - 1)
        elif final == "H" or final == "f":
            self.y = min(self.rows - 1, (ps[0] if ps else 1) - 1)
            self.x = min(self.cols - 1, (ps[1] if len(ps) > 1 else 1) - 1)
        elif final == "K":
            rng = {0: range(self.x, self.cols), 1: range(0, self.x + 1), 2: range(self.cols)}[a]
            for x in rng:
                self.grid[self.y][x] = self.blank()
        elif final == "J":
            if a == 0:
                for x in range(self.x, self.cols):
                    self.grid[self.y][x] = self.blank()
                for y in range(self.y + 1, self.rows):
                    self.grid[y] = [self.blank() for _ in range(self.cols)]
            elif a in (2, 3):
                self.grid = [[self.blank() for _ in range(self.cols)] for _ in range(self.rows)]
        elif final == "n" and a == 6:
            reply("\x1b[%d;%dR" % (self.y + 1, self.x + 1))


def run(scenario):
    global COLS, ROWS
    COLS, ROWS = scenario.get("size", (124, 41))
    tmp = tempfile.mkdtemp()
    state = os.path.join(tmp, "state", "vaultpick")
    os.makedirs(state)
    ident = "00000000-0000-4000-8000-%012d"
    with open(os.path.join(state, "history"), "w") as f:
        f.write("\n".join(ident % n for n in scenario["history"]) + "\n")
    script = f"""
root={ROOT}; tmp={tmp}
. "$root/tests/env.sh"
export XDG_STATE_HOME="$tmp/state" WAYLAND_DISPLAY=demo VAULTPICK_CLIPBOARD=wayland
{scenario.get('env', '')}
exec "$root/vaultpick" "$@"
"""
    env = {"PATH": os.environ["PATH"], "TERM": "xterm-256color", "LANG": "en_US.UTF-8",
           "HOME": tmp, "COLUMNS": str(COLS)}
    pid, fd = pty.fork()
    if pid == 0:
        os.chdir(tmp)
        os.execve("/bin/sh", ["sh", "-c", script, "vaultpick", *scenario["args"]], env)
    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack("HHHH", ROWS, COLS, 0, 0))
    scr = Screen(COLS, ROWS)
    # start at the bottom like a used terminal: fzf makes room above
    scr.y = ROWS - 1
    text = ""

    def reply(s):
        os.write(fd, s.encode())

    def pump(seconds):
        nonlocal text
        end = time.time() + seconds
        while time.time() < end:
            r, _, _ = select.select([fd], [], [], 0.05)
            if r:
                try:
                    data = os.read(fd, 65536).decode("utf-8", "replace")
                except OSError:
                    return
                text += data
                scr.feed(data, reply)

    pump(2.5)
    for keys, wait in scenario["keys"]:
        os.write(fd, keys.encode())
        pump(wait)
    rows = ["".join(c["ch"] for c in row) for row in scr.grid]
    os.kill(pid, 9)
    return scr, rows


# history: entries listed as recently used; keys: (keys, seconds to wait after)
SCENARIOS = {
    "copy": {"history": [5, 3, 8], "args": [], "keys": [("\r", 2.5)]},
    "mocha": {"history": [5, 3, 8], "args": ["totp"], "env": "export VAULTPICK_THEME=mocha",
              "keys": [("\x0e", 1.0), ("\x0f", 2.5)], "size": (124, 32)},
    "show": {"history": [5, 3, 8], "args": ["github"], "env": "export VAULTPICK_THEME=mocha",
             "keys": [("\x13", 2.5)], "size": (124, 36)},
}

if __name__ == "__main__":
    out, name = sys.argv[1], sys.argv[2]
    scr, rows = run(SCENARIOS[name])
    used = [i for i, r in enumerate(rows) if r.strip()]
    top, bottom = used[0], used[-1]
    grid = scr.grid[top:bottom + 1]
    json.dump({"cols": len(grid[0]), "rows": len(grid), "cells": grid}, open(out, "w"))
    print("\n".join(rows[top:bottom + 1]))
