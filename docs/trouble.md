# When it misbehaves

Prebuilt never has to be mended before you can go on. Switch it off, build, and look at it later.

## Switch it off

For one command:

```sh
PREBUILT=off cargo build
```

For a project: put a `#` before the `rustc-wrapper` line in the `.cargo/config.toml` that names it. Cargo builds on in the same `target` folder, and nothing there has to be deleted.

A compile that runs while you switch it off ends as it began. `PREBUILT=off` still starts the compiler through `PREBUILT_VIA`, so a project's queue goes on working.

## What went wrong?

| What you see | What to do |
|---|---|
| A build fails, and you doubt that it should | `PREBUILT=off cargo build`. If it fails there too, the mistake is in the crate. Prebuilt compiles a second time without itself whenever a failure could be its own doing |
| A program does something that its source doesn't say | `PREBUILT=prove cargo build` in an empty `target` folder, then `prebuilt`. "Not the same" is a wrong result: `prebuilt why CRATE` names the crate. Switch Prebuilt off and report it |
| Everything is compiled again and again | `prebuilt why` in that folder. It says for each crate what was different, or why its result wasn't kept |
| "its checkout's path, which it has baked in" | The crate uses `env!("CARGO_MANIFEST_DIR")` or has its folder in it some other way. It is another crate in each checkout, and so is all that stands on it |
| "what it is started through changed what was asked" | The program in `PREBUILT_VIA` adds arguments or variables. Start it before Prebuilt |
| "this system lets nobody watch or mount" | Prebuilt needs user namespaces and `ptrace`. Ubuntu has to [allow it](#allow-it-on-ubuntu). Most containers forbid both. Without them the compiler runs as if Prebuilt weren't there |
| "PREBUILT has a word that means nothing here" | It is misspelled. The README lists the words |
| A build stands still | Another checkout may be compiling the same crate, and this one waits for the result: `ps -ef \| grep :watch` shows what is compiled now. When that one ends, or is killed, the wait is over |
| The disk is full | `PREBUILT_GB=5 prebuilt tidy` makes the store fit in 5 GB now. `prebuilt clean` empties it |

## Allow it on Ubuntu

Since 23.10, Ubuntu lets a program make a user namespace only when an AppArmor profile says so. Put this in `/etc/apparmor.d/prebuilt`:

```
abi <abi/4.0>,
include <tunables/global>

profile prebuilt @{HOME}/.local/bin/prebuilt flags=(unconfined) {
  userns,
}
```

Then load it:

```sh
sudo apparmor_parser -r /etc/apparmor.d/prebuilt
```

It holds after a restart too, and for Prebuilt alone. If the program is somewhere else, write that path in the profile, and the real one if it is a link. To take the permission back, run `sudo apparmor_parser -R /etc/apparmor.d/prebuilt` and delete the file.

## How it repairs itself

- **Its work runs in a process of its own.** When that breaks or is killed, cargo's call starts the compiler as if Prebuilt weren't there.
- **A file is in the store only whole.** It is written beside its place and renamed, so a compile that is killed halfway leaves nothing that anybody takes. What it left behind goes within a day.
- **A damaged file is found when it is wanted.** Each file's name is the hash of what is in it. One that somebody has touched is read again, thrown out when it isn't what its name says, and compiled anew.
- **A lock goes with the process that holds it.** Nobody waits for one that has died.
- **The store keeps to its size.** It tidies while it is used, and makes do with half while less than a twentieth of the disk is free.

`prebuilt check` reads the whole store and throws out what isn't as it was kept. The store holds nothing that can't be compiled again, so `prebuilt clean` is always safe, also while builds run.

## Where things are

| Place | What it is |
|---|---|
| `~/.cache/prebuilt/log`, `log.1` | One line for each call, the last ten thousand or so |
| `~/.cache/prebuilt/` | The notes, and the store of the disk they are on |
| `.prebuilt/` in the highest folder you may write in | The store of any other disk with a `target` folder on it. `prebuilt` lists them all |

`PREBUILT_HOME` moves the notes.

A line of the log has eight parts with tabs between them: when (seconds since 1970), how it went, the milliseconds cargo waited, the milliseconds of the compile, the crate, the folder, why nothing was kept, and what was new.

| How it went | What it means |
|---|---|
| `hit`, `wait` | Taken from the store, the second after waiting for whoever compiled it |
| `made`, `lent` | Compiled, the second from another checkout's incremental state |
| `failed` | It didn't compile, or it was compiled again without Prebuilt. The seventh part says which |
| `plain` | Prebuilt stood aside. The seventh part says why |
| `alone` | Compiled with `PREBUILT=alone` |
| `proved`, `alike`, `wrong` | Compiled again with `PREBUILT=prove`: the same, the same code with other notes, or not the same |

## What a stuck or broken version leaves

Prebuilt is one file. To go back to an older one, put that in its place under the same name, by a rename or by a link that is swapped: a compile that is running starts its own file again. Versions share a store. One that can't read a result compiles the crate.
