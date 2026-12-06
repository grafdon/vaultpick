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

## Versions and releases

vaultpick follows [Semantic Versioning](https://semver.org/). The next version
comes from the commit messages since the last tag:

| Commits since the last release              | 1.0.0 and later | before 1.0.0 |
| ------------------------------------------- | --------------- | ------------ |
| a breaking change (`!` or `BREAKING CHANGE:`) | major           | minor        |
| `feat`                                      | minor           | minor        |
| `fix`, `perf`                               | patch           | patch        |
| only `docs`, `test`, `ci`, `refactor`, `build`, `chore` | no release |  no release |

The commits workflow checks every commit on `main` and in pull requests with
`tools/check-commits`; run it yourself with
`tools/check-commits origin/main..HEAD`.

To make a release:

1. `make release` shows the next version and the release notes.
2. `tools/release --apply` runs `make check`, sets `version=` in `vaultpick`,
   commits `chore(release): X.Y.Z` and makes the signed tag `vX.Y.Z`. Nothing
   is pushed yet.
3. Push both: `git push origin main vX.Y.Z`.
4. The release workflow publishes `vaultpick`, `SHA256SUMS` and the
   attestation. The notes are made from the commits since the previous tag:
   breaking changes under "Changed" (with the text of their footer), `feat`
   under "New", `fix` and `perf` under "Fixed". Other types are left out, so
   write the summaries of `feat` and `fix` commits for people who use
   vaultpick.
