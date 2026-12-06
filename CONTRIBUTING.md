# Contributing

Ideas, bug reports and pull requests are welcome. For anything that could
expose a secret, see [SECURITY.md](SECURITY.md) instead.

## Before you send a change

```sh
make lint     # shellcheck
make test     # unit tests in every POSIX shell found, then the fzf UI in a pty
```

The tests use stand-ins for rbw and the clipboard, so they are safe on a
machine with a real vault. vaultpick stays one POSIX shell script; see the
scope in the [README](README.md#scope).

## Commit messages

Commits follow [Conventional Commits](https://www.conventionalcommits.org/en/v1.0.0/):

```text
<type>(<scope>): <summary>

<body: what changed and why, wrapped at 72 columns>

<footer, e.g. BREAKING CHANGE: ...>
```

- **summary**: imperative, lower case, no full stop, at most 72 characters
  including the type, e.g. `feat(list): mark notes and cards in a type column`.
- **scope** is optional. Use one of these, or leave it out:
  `list`, `clipboard`, `totp`, `fields`, `check`, `themes`, `completions`,
  `release`.
- **body**: what the change does for someone using vaultpick, and why. Not
  needed for small changes.

| Type       | For                                                       |
| ---------- | --------------------------------------------------------- |
| `feat`     | a new feature, key, option or setting                     |
| `fix`      | a bug fix                                                 |
| `docs`     | README, SECURITY, this file, screenshots                  |
| `test`     | tests and their stand-ins                                 |
| `ci`       | GitHub workflows                                          |
| `refactor` | a change to the code that changes no behaviour            |
| `perf`     | faster, without a change in behaviour                     |
| `build`    | Makefile, tools (such as `tools/screenshots`)             |
| `chore`    | anything else, such as releases                           |

A change that breaks how vaultpick was used so far (an option, a key or a
setting that now behaves differently or is gone) gets a `!` after the type
and a `BREAKING CHANGE:` footer that says what to do instead:

```text
feat(list)!: show the whole entry in the details pane

BREAKING CHANGE: -s no longer prints the entry; use rbw get --full.
```

Pull requests are squash-merged, so the title of a pull request follows the
same rules.

## Releases

1. Set `version=` in `vaultpick` and commit it as `chore(release): X.Y.Z`.
2. Wait for CI, then push a signed tag: `git tag -s -m "vaultpick X.Y.Z" vX.Y.Z`.
3. The release workflow attaches `vaultpick`, `SHA256SUMS` and the
   attestation. The release notes are written by hand, sorted by the commit
   types since the last release: `feat` under "New", `fix` under "Fixed",
   breaking changes under "Changed".
