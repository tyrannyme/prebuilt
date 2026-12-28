# Prebuilt

<p>
  <picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/written_in-Blood-b3122a.svg?variant=outline&amp;size=sm&amp;font=geist&amp;mode=dark"><img alt="Written in Blood" src="https://shieldcn.dev/badge/written_in-Blood-b3122a.svg?variant=outline&amp;size=sm&amp;font=geist&amp;mode=light"></picture>
  <picture><source media="(prefers-color-scheme: dark)" srcset="https://shieldcn.dev/badge/runs_on-Linux_x86--64-555.svg?variant=outline&amp;size=sm&amp;font=geist&amp;mode=dark"><img alt="Runs on Linux x86-64" src="https://shieldcn.dev/badge/runs_on-Linux_x86--64-555.svg?variant=outline&amp;size=sm&amp;font=geist&amp;mode=light"></picture>
</p>

Prebuilt compiles a Rust crate once and gives the result to every other checkout on the computer.

Put this in `~/.cargo/config.toml`, or in a project's `.cargo/config.toml`:

```toml
[build]
rustc-wrapper = "/path/to/prebuilt"
```

Empty the `target` folders you already have, once: a crate that was compiled without Prebuilt has its checkout's path in it, and so everything on top of it would be of use to that checkout alone.

Then build as always. The next worktree, on any branch and in any folder, takes what is already compiled.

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

`PREBUILT=prove` puts that to the test on your own project: it compiles what the store has, too, and compares the two. A crate can differ without being wrong, because rustc writes slightly other metadata when it starts from incremental state.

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
| `PREBUILT=give` | Compiles all that Cargo asks for, takes neither results nor compiler state, and keeps what it made for all. For the check of a project, which has to prove what it builds. When something goes wrong, or less than a twentieth of the disk is free, it compiles as if Prebuilt weren't there. Build with `CARGO_INCREMENTAL=1`, or Cargo gives the crates other names than everybody's |
| `PREBUILT=prove` | Compiles what the store has, too, and compares the two. `prebuilt` says how many were the same |
| `PREBUILT_GB=30` | How much the store may hold on each disk |
| `PREBUILT_HOME` | Where the notes are, `~/.cache/prebuilt` unless you say otherwise |
| `PREBUILT_VIA` | A program to start each compile through, such as a queue. A result from the store doesn't go through it. One that changes the arguments or the variables of a compile makes its result nobody's: put such a program before Prebuilt, as Cargo's wrapper that starts `prebuilt` |

`PREBUILT` with any other word compiles as `off` does, and says so in the log.

## When something is wrong

`PREBUILT=off cargo build` builds without it. [When it misbehaves](docs/trouble.md) says how to switch it off for good, what each message means, how the store repairs itself and where the log is.

## Build it

You need [Blood](https://github.com/anomalyco/blood) 0.0.25.

```sh
blood build prebuilt.main --release -o out/prebuilt
blood test
```

The tests run the real cargo on small workspaces and try to make the store give a wrong result: files that macros read silently, edits in the middle of a compile, compilers that are killed, a damaged store, and long random walks of edits over three checkouts.
