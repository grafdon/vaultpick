# vaultpick

Pick an entry from your [Bitwarden](https://bitwarden.com) or
[Vaultwarden](https://github.com/dani-garcia/vaultwarden) vault in the
terminal and copy what you need: password, username, TOTP code or a custom
field.

![vaultpick after copying a password: the list stays open and the status line says what was copied](docs/demo.png)

vaultpick is a single POSIX shell script on top of
[rbw](https://github.com/doy/rbw), [fzf](https://github.com/junegunn/fzf) and
[jq](https://jqlang.org).

- **The list stays open after copying.** Username, password and TOTP code go
  one after another, without searching again.
- **Recently used entries come first.** Type a query and the whole vault is
  searched.
- **Nothing secret on screen unless you ask.** The status line says what was
  copied from which entry, never the value. The preview shows names and URLs
  only. `ctrl-s` shows the whole entry in the details pane, and it is gone
  again as soon as you move on: nothing is left in the terminal's scrollback.
- **The clipboard is cleared** after 45 seconds, if it still holds the value.
  Under Wayland and on macOS the value is also kept out of the clipboard
  history.
- **TOTP codes that are about to expire are skipped:** with five seconds or
  less left, vaultpick waits for the next code.
- **Everything from one list:** custom fields (`ctrl-f`), the login page in
  the browser (`ctrl-l`), a sync with the server (`ctrl-r`). Notes, cards,
  identities and SSH keys are listed too.
- **Search by anything you see:** name, username, URL, folder, `totp` for
  every entry with a second factor, or `note` and `card`.

## Requirements

- [rbw](https://github.com/doy/rbw) 1.14 or newer (1.15 for the URL column),
  set up and logged in (`rbw login`)
- [fzf](https://github.com/junegunn/fzf) 0.63 or newer
- [jq](https://jqlang.org)

## Install

Four steps, a few minutes.

### 1. Get vaultpick

vaultpick is one file. Download it to a directory on your `PATH` and make it
executable:

```sh
mkdir -p ~/.local/bin
curl -fsSL https://github.com/grafdon/vaultpick/releases/latest/download/vaultpick -o ~/.local/bin/vaultpick
chmod +x ~/.local/bin/vaultpick
```

Updating is the same three lines. To remove vaultpick, delete the file.

<details>
<summary>Check the download</summary>

Every release carries a `SHA256SUMS` file and a signed attestation that the
file was built by this repository's release workflow from the tagged commit.

```sh
cd ~/.local/bin
curl -fsSLO https://github.com/grafdon/vaultpick/releases/latest/download/SHA256SUMS
sha256sum -c SHA256SUMS        # macOS: shasum -a 256 -c SHA256SUMS
rm SHA256SUMS
gh attestation verify vaultpick --repo grafdon/vaultpick   # needs the GitHub CLI
```

The checksum catches a broken download; the attestation also proves where
the file comes from.

</details>

### 2. Install the tools it builds on

| System | Command |
| ------ | ------- |
| Arch, CachyOS, Manjaro | `sudo pacman -S rbw fzf jq wl-clipboard` |
| macOS | `brew install rbw fzf jq pinentry-mac` |
| Fedora | `sudo dnf install fzf jq wl-clipboard`, plus rbw as described below |
| Debian, Ubuntu | `sudo apt install jq wl-clipboard`, plus rbw and fzf as described below |

On X11 install `xclip` instead of `wl-clipboard`. On macOS also run
`rbw config set pinentry pinentry-mac`.

Some distributions package versions that are too old, or none at all. At the
time of writing that is rbw on Fedora, Debian stable and Ubuntu up to 26.04,
and fzf on Debian stable and Ubuntu before 26.04. There, install rbw with `cargo install --locked rbw` (see
[its README](https://github.com/doy/rbw#installation)) and take fzf from its
[releases](https://github.com/junegunn/fzf/releases). Step 4 tells you whether
your versions are new enough.

### 3. Connect rbw to your vault

rbw is the client that talks to Bitwarden or Vaultwarden. It needs to know
your account once:

```sh
rbw config set email you@example.com
rbw config set base_url https://vault.example.com   # only for Vaultwarden or self-hosted Bitwarden
rbw login
```

`rbw login` asks for your master password. After that rbw keeps the vault
unlocked for a while and asks again when needed.

### 4. Check the setup

```sh
vaultpick --check
```

This names anything that is missing and the command that fixes it. When it
says "Everything needed is in place", run `vaultpick`.

If you would rather type less: `alias pw=vaultpick`.

<details>
<summary>From a clone</summary>

```sh
git clone https://github.com/grafdon/vaultpick
cd vaultpick
make install            # copies vaultpick to ~/.local/bin; set PREFIX to change that
```

</details>

## Usage

```sh
vaultpick [query]                  # copy the password
vaultpick -o, --totp [query]       # copy the TOTP code
vaultpick -u, --username [query]   # copy the username
vaultpick -e, --edit [query]       # edit the entry
vaultpick -s, --show [query]       # show the whole entry, including the password
vaultpick -c, --check              # check the setup
vaultpick --completions SHELL      # shell completions for bash, zsh or fish
```

The option only decides what Enter does. Every action is also on a key:

| Key      | Action                              |
| -------- | ----------------------------------- |
| `enter`  | the chosen action (default: copy the password) |
| `ctrl-o` | copy the TOTP code                  |
| `ctrl-u` | copy the username                   |
| `ctrl-f` | copy a custom field; with several, pick one from a second list |
| `ctrl-s` | show the whole entry in the details pane, until you move on |
| `ctrl-l` | open the entry's web address in the browser |
| `ctrl-e` | edit the entry (`rbw edit`)         |
| `ctrl-r` | sync with the server and reload the list |
| `ctrl-t` | switch to the next theme            |
| `esc`    | close                               |

Entries you used recently are listed first and marked with `↺`. The columns
are name, username, type, URL (the host of the first URL; `+2` means two more)
and folder. The type column shows `● totp` for logins with a TOTP code, and
`note`, `card`, `ident` or `ssh` for the other kinds of entries. For those,
enter copies the main value: the note, the card number, the name or the
public key. The columns follow the width of the terminal; what does not fit
is cut off on screen but can still be searched.

`ctrl-s` shows the whole entry in the details pane, custom fields and notes
included; moving on hides it again:

![vaultpick with ctrl-s: the whole GitHub entry in the details pane](docs/demo-show.png)

`ctrl-l` opens the first `http` or `https` address of the entry; an address
without a scheme, such as `example.com/login`, is opened with `https`.

### Shell completions

```sh
vaultpick --completions fish > ~/.config/fish/completions/vaultpick.fish   # fish
echo 'eval "$(vaultpick --completions bash)"' >> ~/.bashrc                  # bash
vaultpick --completions zsh > "${fpath[1]}/_vaultpick"                      # zsh
```

## Configuration

Everything is set through environment variables.

| Variable                | Default | Meaning |
| ----------------------- | ------- | ------- |
| `VAULTPICK_THEME`       | `ansi`  | The theme to start with, one of the names below. A theme picked with `ctrl-t` wins over this. |
| `VAULTPICK_RECENT`      | `10`    | How many recently used entries are listed first. `0` turns the history off. |
| `VAULTPICK_CLEAR`       | `45`    | Seconds until the clipboard is cleared. `0` never clears. |
| `VAULTPICK_CLIPBOARD`   | `auto`  | Force a clipboard tool: `wayland`, `xclip`, `xsel`, `macos`, `termux`, `wsl` or `rbw`. |
| `VAULTPICK_ASCII`       | from the locale | `1` uses ASCII only, for terminals or fonts without Unicode. |
| `VAULTPICK_PASS_LAYOUT` | `0`     | `1` is for vaults imported from `pass` or `gopass`, where the folder is the site and the entry is the username (`logins/example.com/jane`): the folder is then shown as the name. |

### Themes

`ctrl-t` in the list switches to the next theme and remembers it in
`~/.config/vaultpick/theme`; delete that file to go back to `VAULTPICK_THEME`.

- `ansi` uses your terminal's 16 colours and works everywhere, light or dark.
- The others need a terminal with 24-bit colour: `amber`, `mocha` and `latte`
  (Catppuccin Mocha and Latte), `dracula`, `gruvbox`, `nord`, `onedark`,
  `rosepine`, `solarized` and `tokyonight`. `latte` is for light terminals,
  the rest for dark ones.
- [`NO_COLOR`](https://no-color.org) turns colour off, whatever the theme.

The `mocha` theme, searching for every entry with a TOTP code; the status
line says how long the copied code is valid:

![vaultpick with the mocha theme, the query "totp" and a copied TOTP code](docs/demo-mocha.png)

## Platforms

vaultpick runs wherever rbw runs. The clipboard is the part that differs:

| System | Clipboard tool | Clears after timeout | Status |
| ------ | -------------- | -------------------- | ------ |
| Linux, Wayland | `wl-copy` (wl-clipboard) | yes, and hidden from the clipboard history | used daily |
| macOS | `pbcopy`, through `osascript` | yes, and hidden from the clipboard history | automated tests |
| Linux and BSD, X11 | `xclip` or `xsel` | yes | automated tests with a stand-in, reports welcome |
| Android, Termux | `termux-clipboard-set` | yes | automated tests with a stand-in, reports welcome |
| Windows, WSL | `wl-copy` under WSLg, otherwise `clip.exe` | only with `wl-copy` | `clip.exe` path untested, reports welcome |
| anything else | rbw's own clipboard support | no | fallback |

Native Windows is not supported, because rbw does not run there.

## Security notes

- vaultpick never stores or prints a secret. It asks rbw for the value at the
  moment you copy it and hands it to the clipboard tool through a pipe, not as
  a command-line argument.
- `ctrl-s` shows the whole entry inside fzf's details pane, not in the
  terminal, and switches back to the preview without secrets as soon as you
  move on or copy something. The TOTP secret itself is never shown.
- "Kept out of the clipboard history" means: under Wayland the value is
  marked with wl-copy's `--sensitive`; on macOS it carries the
  [nspasteboard.org](http://nspasteboard.org) markers, which clipboard
  managers such as Maccy, Raycast, Alfred and Paste honour.
- `ctrl-l` opens only `http` and `https` addresses. An entry from a shared
  vault cannot start other programs through `file:` or custom URL schemes.
- The history of recently used entries holds entry IDs only, no names, in
  `~/.local/state/vaultpick/history` (mode 600).
- To mark entries that have a TOTP secret, vaultpick reads the entry IDs from
  rbw's local cache file. That file format is internal to rbw; if it changes,
  the marker disappears and everything else keeps working.
- Names, usernames, folders and URLs come from the vault, which may be shared
  with others. Control characters in them are replaced before anything is
  shown, so an entry cannot send escape sequences to your terminal.
- A clipboard is shared with every program in your session. Clearing it after
  45 seconds limits the exposure; it does not remove it.

Found a problem? See [SECURITY.md](SECURITY.md).

## Scope

vaultpick is a picker for rbw and intends to stay one file. Other backends,
such as the official `bw` command-line client, are out of scope.

Known limits:

- Columns are aligned by character count, so wide characters (CJK, emoji) in
  names shift the columns of that line.
- New TOTP secrets have to be added in the web vault or an app; `rbw edit`
  changes passwords and notes only.

## Roadmap

- Packages, so that installing and updating is one command: AUR first, then
  a Homebrew tap, later Debian/Ubuntu.

Ideas and pull requests are welcome; see [CONTRIBUTING.md](CONTRIBUTING.md).

## Development

```sh
make test     # unit tests in every POSIX shell found, then the fzf UI in a pty
make lint     # shellcheck
tests/demo    # run vaultpick against a demo vault; nothing real is touched
make screenshots   # the images in docs/, from the demo vault (macOS only)
```

The tests replace rbw, the clipboard tools and the programs that open web
addresses with stand-ins in `tests/stubs`,
so they are safe to run on a machine with a real vault.

## License

[MIT](LICENSE)
