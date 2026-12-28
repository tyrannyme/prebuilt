# Contributing to Prebuilt

Prebuilt does one thing: it gives a crate that was compiled in one checkout to the others on the same computer. A wrong result costs more than all it saves, so when the two pull against each other, being right wins.

## What fits

- Fixes, above all for a result that was given and shouldn't have been. Such a case is worth a test even without a fix.
- Crates that are compiled again although nothing about them changed. `prebuilt why` says what Prebuilt thinks was different.
- Reports of how it runs on file systems other than btrfs and ext4, and with other linkers and toolchains.

Sharing results between computers, using the network, and running a service in the background are out of scope. So are Macs and Windows, for the watcher is built on Linux's own calls. For anything large, open an issue first.

## Setup

You need Linux on x86-64, Clang 16 or newer, Rust with clippy, and Blood 0.0.25. `.github/install-blood.sh` installs that version of Blood with its own installer. `blood guide` explains the language.

- `src/main.blood`: decides whether Cargo or a person is calling.
- `src/wrap.blood`: one call by Cargo, from looking for a result to keeping one.
- `src/call.blood`: what Cargo asked for, and where its folders are.
- `src/watch.blood`: runs the compiler and writes down every file it touches.
- `src/ear.blood`: hears which variables it asks for.
- `src/key.blood`: the questions a result depends on, and their answers.
- `src/store.blood`, `src/tidy.blood`: the files that are kept, and what goes when the store is full.
- `src/desk.blood`, `src/log.blood`: the commands, and the log they read.
- `src/os.blood`: calls into Linux.
- `src/traps_tests.blood`: attempts to make the store give a wrong result. `src/store_tests.blood`: the store by itself.

## The checks

CI runs these:

```sh
blood check
blood lint
blood build prebuilt.main --release -o out/prebuilt
.github/smoke-test.sh out/prebuilt
blood test --timeout=400
```

The tests start `out/prebuilt`, so build it first. They run the real Cargo on small workspaces they make themselves, and take a minute or several, depending on the computer. `blood test -k WORD` runs those with that word in the name. On Ubuntu your system has to [allow it](docs/trouble.md#allow-it-on-ubuntu), with the path of `out/prebuilt` in the profile.

## Pull requests

Say what changed and why. When behaviour changes, add a test. For anything that decides whether a result fits, that is a test in `src/traps_tests.blood` where the wrong result would be seen.

Look through what `prebuilt why` and the log print before you post it: they name your folders and crates.

## Releases

Set the version in `package.blood`, commit, and push a matching tag such as `v0.2.0`. GitHub Actions builds and tests the program, then publishes it. If a check fails, nothing is published.

## Security

Do not open a public issue for a vulnerability. See [SECURITY.md](SECURITY.md).

## Licence

By contributing, you agree that your contributions are licensed under the [MIT licence](LICENSE).
