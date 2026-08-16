# fixexec - fix JVM "Failed to mark memory page as executable" on Android/proot

An LD_PRELOAD shim that lets the JVM (java / javac / gradle / kotlin / ...) run
on Android chroot/proot environments (e.g. **Acode**, Termux-proot distros)
where `mprotect(PROT_EXEC)` is denied by the kernel / seccomp / SELinux policy.

## The problem

On Android (aarch64) the policy denies the `RW -> RWX` `mprotect()` transition
with `EACCES`/`EPERM`. Every JVM needs to mark anonymous memory executable to set
up its JIT code cache, so it dies immediately on startup:

```
$ java -version
Error occurred during initialization of VM
Failed to mark memory page as executable - check if grsecurity/PaX is enabled
```

Diagnosed symptoms in this environment:

- `mmap(..., PROT_READ|PROT_WRITE|PROT_EXEC, MAP_PRIVATE|MAP_ANONYMOUS)` works fine
- `mprotect(addr, len, PROT_READ|PROT_WRITE|PROT_EXEC)` fails with `EACCES`
- Processes report `Seccomp: 2` (2 filters), `NoNewPrivs: 1`, and a proot
  ptracer (`libproot-xed.so`), all in the `untrusted_app_27` SELinux domain

## The fix

`fixexec.so` intercepts `mprotect()`. When a call that would **add `PROT_EXEC`**
is denied, it performs a data-preserving in-place remap at the same address:

1. `mprotect(addr, len, PROT_READ|PROT_WRITE)` – make it readable
2. copy contents to a scratch buffer
3. `munmap(addr, len)`
4. `mmap(addr, len, PROT_READ|PROT_WRITE|PROT_EXEC, MAP_PRIVATE|MAP_ANONYMOUS|MAP_FIXED)`
5. copy contents back

The remap keeps the same virtual address (required, because JIT code holds
pc-relative references) and preserves data. For every other program and every
successful `mprotect` call the shim is a plain zero-overhead passthrough.

## Build

```
make
```

Produces `fixexec.so`.

## Install (auto-load for all shells)

```
sudo sh install.sh
```

This builds `fixexec.so`, installs it to `/usr/local/lib/fixexec.so`, and adds
an `LD_PRELOAD` export to `/etc/profile.d/fixexec.sh` so every new shell (and
every `java`/`gradle` it runs) is automatically fixed.

## Manual use

```
LD_PRELOAD=/usr/local/lib/fixexec.so java -version
LD_PRELOAD=/usr/local/lib/fixexec.so ./gradlew build
```

## Verify

```
$ java -version
openjdk version "21.0.10" 2026-01-20
OpenJDK Runtime Environment (build 21.0.10+7-alpine-r0)
OpenJDK 64-Bit Server VM (build 21.0.10+7-alpine-r0, mixed mode, sharing)
```

## How the problem was found

`strace -f java -version` showed the exact failing syscall on the VM thread:

```
mmap(NULL, 4096, PROT_READ|PROT_WRITE, MAP_PRIVATE|MAP_ANONYMOUS, -1, 0) = 0x75f1bf4000
mprotect(0x75f1bf4000, 4096, PROT_READ|PROT_WRITE|PROT_EXEC) = -1 EACCES (Permission denied)
```

A plain `C`/`python3` process running in the *same* shell, same SELinux domain,
succeeds at the identical call — the denial is specific to the JVM's own setup
of executable anonymous memory, which this shim routes around.

## License

GPLv3 (see LICENSE).