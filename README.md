<p align="center"><img alt="Prebuilt on a plastic frame of crates, with two already snapped out." src=".github/banner.png" width="1280"></p>

# Prebuilt

Prebuilt compiles a Rust crate once and gives the result to every other checkout on the computer.

<p align="center">
  <a href="https://github.com/tyrannyme/prebuilt/actions/workflows/ci.yml"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/github/tyrannyme/prebuilt/ci.svg?variant=outline&amp;size=sm&amp;font=geist&amp;mode=dark"><img alt="CI status" src="https://shieldcn.dev/github/tyrannyme/prebuilt/ci.svg?variant=outline&amp;size=sm&amp;font=geist&amp;mode=light"></picture></a>
  <a href="https://github.com/anomalyco/blood"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/written%20in-Blood-F81D3B.svg?variant=secondary&amp;size=sm&amp;font=geist&amp;mode=dark"><img alt="Written in Blood" src="https://shieldcn.dev/badge/written%20in-Blood-F81D3B.svg?variant=secondary&amp;size=sm&amp;font=geist&amp;mode=light"></picture></a>
  <a href="LICENSE"><picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/license-MIT-71717A.svg?variant=secondary&amp;size=sm&amp;font=geist&amp;mode=dark"><img alt="MIT license" src="https://shieldcn.dev/badge/license-MIT-71717A.svg?variant=secondary&amp;size=sm&amp;font=geist&amp;mode=light"></picture></a>
</p>

It is for whoever has the same project in several folders: a git worktree for each branch, or one for each coding agent. Plain Cargo compiles everything again in each of them. With Prebuilt, the second folder takes what the first one compiled, and compiles only what is different. If you have one checkout of each project, you gain little.

It is free, it runs on your computer, and it never uses the network.

## What it needs

- **Linux 5.3 or newer on x86-64, with glibc 2.34 or newer.** Ubuntu 22.04, Debian 12 and Fedora 35 have that. There is no version for Macs or Windows.
- **Permission to watch the compiler.** Prebuilt uses `ptrace` and unprivileged user namespaces. Most systems allow both. Ubuntu 23.10 and later don't at first: [one small file](docs/trouble.md#allow-it-on-ubuntu) changes that for Prebuilt alone. Most containers don't either.
- **Room on the disk.** It keeps up to 30 GB of results on each disk you build on, or as much as you say. On btrfs a result shares its blocks with your `target` folder and takes next to no room there. On ext4 and most others it is a real copy.
- **A recent Rust.** Its tests pass with Rust 1.100. Older ones probably work, too.

Where something is missing, your builds go on as if Prebuilt weren't there, and `prebuilt` says so.

**It is young.** It was written in December 2026, and one computer has used it for real work so far. A store that gives a wrong result is worse than none, so [try it on your own project](#how-it-knows-that-a-result-fits) with `PREBUILT=prove` before you rely on it, and don't build your releases with it yet.

## Install

```sh
curl -fsSLO https://github.com/tyrannyme/prebuilt/releases/latest/download/prebuilt-linux-x86_64.tar.gz
tar -xzf prebuilt-linux-x86_64.tar.gz
install -Dm755 prebuilt-linux-x86_64/prebuilt ~/.local/bin/prebuilt
```

Each [release](https://github.com/tyrannyme/prebuilt/releases) has a `checksums.txt` to check your download against.

Then put this in `~/.cargo/config.toml`, or in the `.cargo/config.toml` of one project, with the whole path of your own home folder:

```toml
[build]
rustc-wrapper = "/home/you/.local/bin/prebuilt"
```

Cargo takes one wrapper, so Prebuilt stands in the place of another one, such as sccache.

Empty the `target` folders you already have, once: a crate that was compiled without Prebuilt has its checkout's path in it, and so everything on top of it would be of use to that checkout alone.

Then build as always. The next worktree, on any branch and in any folder, takes what is already compiled.

To see it work, build a project in two folders:

```sh
git clone https://github.com/BurntSushi/ripgrep.git one
git clone one two
(cd one && cargo build)
(cd two && cargo build)
prebuilt
```

The last command says how much was taken instead of compiled.

## What it saves

A large Rust program that stands on hundreds of outside crates, on a machine with 4 threads and nothing else to do. "First" is a checkout that finds nothing in the store, and "next" is the one after it:

| | First | Next |
|---|---|---|
| Everything with all its tests | 9 min 40 s | 17 s |
| The program, optimized | 5 min 30 s | 10 s |
| The same after merging newer work | 2 min 52 s | 3 s |

The first checkout pays for it: about a fifth more processor time than plain Cargo in the last row. All the tests together took about 15 GB in the store. On btrfs the next checkout's build folder of 1.9 GB took 41 MB of the disk.

Where many worktrees of it are edited all day, a third of the compiles come from the store. Most of the rest is code that nobody had compiled before.

A checkout still compiles what it changes, and the crates that stand on that.

## What it does

- **It gives finished results away.** Libraries, procedural macros, linked programs, tests and clippy's findings. On btrfs a copy shares its blocks with the store, so it takes next to no disk.
- **It lends rustc's incremental state.** When a checkout edits a big crate it never compiled itself, rustc starts from the state of the checkout that is most alike, and compiles the difference.
- **It compiles a thing once at a time.** When two checkouts want the same crate, one compiles it and the other waits for the result.
- **It looks after itself.** The store stays under 30 GB on each disk, or under half of that while less than a twentieth of the disk is free, and what saves the least compiling for the room it takes goes first. Libraries stay longest, for other crates stand on them. A file that was damaged is found when it is wanted, and made anew.

## How it knows that a result fits

Cargo knows which sources a crate has. It doesn't know what a procedural macro read, which linker ran, or that a file was looked for and wasn't there. So Prebuilt watches the compiler: a seccomp filter stops it, and everything it starts, whenever it opens, looks for, lists, starts or writes a file.

What it saw becomes a list of questions: what is in this file, what does this folder list, is this place still empty, what does this variable say. Another checkout gets the result only when it gives the same answer to every one of them. When something can't be asked again, such as what a macro heard over the network, the result isn't kept.

Two checkouts would still differ by their paths. So the compiler runs in a mount namespace of its own, where every checkout and every build folder is at the same place. That needs no root and no nightly compiler.

A crate that bakes its folder in with `env!("CARGO_MANIFEST_DIR")` really is different in each checkout, and so is every crate that uses it. `prebuilt why` names such crates.

`PREBUILT=prove cargo build` puts all of this to the test on your own project: it compiles what the store has, too, and compares the two. Afterwards `prebuilt` says how many were the same. A crate can differ without being wrong, because rustc writes slightly other metadata when it starts from incremental state.

## When it isn't sure

It compiles. A result is taken only when every question has the same answer as before.

- **What it can't ask again, it doesn't keep.** That is what a macro heard over the network, a file that changed while it was read, or a text that may be a secret from your environment.
- **When Prebuilt itself breaks or is killed,** Cargo's call starts the compiler as if Prebuilt weren't there.
- **When a compile fails and the fault could be Prebuilt's,** it compiles again without itself, and Cargo hears that answer.
- **When a file in the store is damaged,** its hash no longer fits. It is thrown out and compiled anew.

What it can't do is look outside the compiler. A build script runs without it, so Cargo alone decides when to run that again, as always.

One thing looks different: the paths in debug information are relative to the checkout. Start your debugger in the checkout's folder, and it finds the sources.

## Commands

```
prebuilt         what was taken from the store, and what the store holds
prebuilt why     what was compiled in this folder lately, and what was different
prebuilt why X   the same for the crate X, wherever it was compiled
prebuilt check   reads the whole store, and throws out what isn't as it was kept
prebuilt tidy    makes the store fit its size now; it does so by itself, too
prebuilt clean   empties the store
```

| Variable | What it does |
|---|---|
| `PREBUILT=off` | Compiles as if Prebuilt weren't there |
| `PREBUILT=alone` | Compiles in Prebuilt's own way, but takes nothing from the store and keeps nothing in it. For a tool that needs what the compiler leaves behind. `CODE_SWAP=1` says the same |
| `PREBUILT=make` | Compiles the project's own crates here, whatever the store has, and keeps them for all. For the one folder that others start from |
| `PREBUILT=prove` | Compiles what the store has, too, and compares the two. `prebuilt` says how many were the same |
| `PREBUILT_GB=30` | How much the store may hold on each disk |
| `PREBUILT_HOME` | Where the notes are, `~/.cache/prebuilt` unless you say otherwise |
| `PREBUILT_VIA` | A program to start each compile through, such as a queue. A result from the store doesn't go through it. One that changes the arguments or the variables of a compile makes its result nobody's: put such a program before Prebuilt, as Cargo's wrapper that starts `prebuilt` |

`PREBUILT` with any other word compiles as `off` does, and says so in the log.

## When something is wrong

`PREBUILT=off cargo build` builds without it. [When it misbehaves](docs/trouble.md) says what each message means, how the store repairs itself and where the log is.

## Turn it off, or remove it

To turn it off, delete the `rustc-wrapper` line, or put a `#` before it. Cargo goes on in the same `target` folders, and nothing in them has to go.

To remove it, do that first, for Cargo stops when it can't find the wrapper it is told to use. Then:

```sh
prebuilt    # lists its stores
prebuilt clean
rm -rf ~/.cache/prebuilt ~/.local/bin/prebuilt
```

If you built on more than one disk, each other disk has a folder called `.prebuilt`, which the first command names. Delete that too.

## Build it yourself

It is written in [Blood](https://github.com/anomalyco/blood), a language in early pre-alpha. You need Blood 0.0.25, Clang 16 or newer, and Rust with clippy for the tests.

```sh
git clone https://github.com/tyrannyme/prebuilt.git
cd prebuilt
blood build prebuilt.main --release -o out/prebuilt
blood test --timeout=400
```

The tests run the real cargo on small workspaces and try to make the store give a wrong result: files that macros read silently, edits in the middle of a compile, compilers that are killed, a damaged store, and long random walks of edits over three checkouts.

## Contributing and security

See [CONTRIBUTING.md](CONTRIBUTING.md) for what fits and the checks to run. Report suspected vulnerabilities as [SECURITY.md](SECURITY.md) describes, not in a public issue.

## Licence

[MIT](LICENSE).
