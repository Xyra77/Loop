<div align="center">
  <img src="https://github.com/Xyra77/Loop/blob/main/src/Loop.png" alt="Loop Language" width="180"/>

# Loop Language
Modern programming language with Indonesian-based syntax.
Self-hosted compiler, native executables, no runtime.

[![Version](https://img.shields.io/badge/version-0.6-blueviolet)](#)
[![VS Code](https://img.shields.io/badge/VS%20Code-Extension-blue?logo=visualstudiocode)](#)
[![License](https://img.shields.io/badge/license-Apache%202.0-green)](LICENSE)

</div>

---

# About Loop

Loop is a programming language with Indonesian keywords. Its compiler, `loopc`, is written in Loop itself and turns `.lp` files directly into native x86-64 Linux programs. It is built for system automation, command line tools, networking and cryptography, backend services, and machine learning, with large models as the direction it is growing in.

---

# Why Loop

| Strength | What it means |
|---|---|
| Tiny native executables | One static file that carries only the code it uses: about 500 bytes for a hello world, usually 15 to 130 KB for a real program. No runtime, no libc, no virtual machine. |
| Self-hosted, no toolchain | `loopc` is written in Loop, has its own assembler, and writes the executable itself. A small program compiles and starts in about 5 ms, with no C compiler involved. |
| Rust-class speed on numeric code | Functions that only compute are compiled twice, and the fast version keeps numbers in registers. On the project's benchmarks Loop and Rust (`opt-level=3`) come out about even, with executables around seven times smaller. |
| Mistakes found before running | Every function has a contract: what must hold when it is called and what it promises to return. Out of range indexes and broken conditions are rejected at compile time instead of when someone uses the program. |
| Instant feedback | `loopc` keeps checking while you edit. After changing one line, the report arrives in a median of 2 to 3 ms on the compiler's own 23,000 lines, and under 2 ms on a generated 3.6 million line project. |
| Concurrency without data races | `tugas` runs functions in parallel and channels carry messages between them. Tasks share no variables, and the compiler rejects a task that writes a global. |
| Memory safe by default | Bounds checked arrays, typed values, and readable errors instead of crashes. Raw memory, system calls, assembly, and C libraries are available only inside explicit `mentah` and `tak_aman` blocks. |
| Packages with permissions | `loopc paket` installs libraries from GitHub, Codeberg, or Gitea, pinned by SHA-256. A package cannot run commands, touch files, use the network, or read the environment until you allow it, and the compiler traces every call down to the system calls to enforce this. |
| Sandbox built in | `loopc --kotak` runs a program under a kernel enforced seccomp filter, so it cannot start other programs, open connections, or write files. |
| Secure networking out of the box | TLS 1.3 with mandatory certificate verification and revocation checks, AES-GCM on AES-NI, and constant time ECDSA and P-256. |
| Machine learning in the language | Regression, nearest neighbours, k-means, and neural networks ship in the `ml` module, with vectors and matrices in `matematika`. Heavy math can drop to SIMD assembly inside `mentah`, and the work is heading toward training and running large models natively. |
| Batteries included | JSON, CSV, HTTP client and server, database, templates, archives, CLI, terminal UI, statistics, and testing all ship with the language. |
| Indonesian syntax | `jika`, `selama`, `fungsi`, `kembali`: code reads naturally for Indonesian speakers while staying close to familiar languages. |

---

# Getting Started

You need `nasm` and `ld` (binutils) on x86-64 Linux to build `loopc` once.

```bash
git clone https://github.com/Xyra77/Loop
cd Loop/seed
make                 # builds ./loopc
make check           # loopc rebuilds itself and must produce the same output
sudo make install    # optional: /usr/local/bin/loopc
```

| Command | Result |
|---|---|
| `loopc program.lp` | compile and run; on a mistake, wait for the fix and run again |
| `loopc program.lp -o program` | write an executable |
| `loopc --cek program.lp` | check without building |
| `loopc --kontrak program.lp` | show every function's contract |
| `loopc --kotak program.lp` | run inside the sandbox |
| `loopc paket tambah github.com/orang/loop-warna` | add a package |

---

# Standard Library

Import a module with `pakai nama`. Only the functions you use end up in the executable.

| Module | Purpose |
|---|---|
| built in | text, arrays, dictionaries, files, time, environment, bitwise operations |
| `json`, `csv` | data formats with precise error locations |
| `struktur` | hash map, set, stack, queue, priority queue, custom sorting |
| `matematika`, `ml`, `acak` | statistics, matrices, regression, k-means, neural networks, repeatable randomness |
| `http`, `peladen`, `net` | HTTP and HTTPS client and server, TCP over IPv4 and IPv6, TLS 1.3 |
| `sandi`, `crypto` | SHA-2, HMAC, password hashing, secure random, authenticated AES |
| `basisdata` | single file database with indexes and transactions |
| `templat`, `arsip`, `berkas` | HTML templates with escaping, safe .tar.gz handling, files and folders |
| `cli`, `terminal`, `io` | command line options, colors, menus, progress bars, tables |
| `waktu`, `bridge` | dates and time zones, processes and system information |
| `uji` | tests for your own programs |

---

# VS Code Extension

The extension brings the full cycle into the editor: completion, hover, and parameter hints for every library function; live error and contract checks from `loopc`; one click run, Run and Debug, and Test Explorer; a project explorer and new project templates; organize imports, rename, find references, quick fixes, and formatting.

```bash
code --install-extension loop-lang.vsix
```

---

# License

Apache License 2.0. Copyright 2026 Xyra77. See [LICENSE](LICENSE).

Issues and contributions: https://github.com/Xyra77/Loop
