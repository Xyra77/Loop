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

Loop is a programming language with Indonesian keywords. Its compiler, `loopc`, is written in Loop itself and turns `.lp` files directly into native Linux programs for x86-64 and ARM64. It is built for system automation, command line tools, networking and cryptography, backend services, and machine learning, and it is designed to grow into the quantum computing era.

---

# Why Loop Was Made

Loop is built for a future where quantum computers are part of everyday computing. When that day comes, much of today's cryptography breaks, and software has to work across ordinary processors and quantum hardware at the same time. Loop is the in-house language of [Xyra Company](https://github.com/Xyra-Company), made by its Core & Logic Team so that every division has one powerful language it owns completely, from the compiler down to the machine code, and can grow into that future instead of being replaced by it. It is written with Indonesian keywords so the team can read and write it in its own language.

| Stage | Goal |
|---|---|
| Today | The foundation: a self-hosted compiler with its own assembler, native speed, memory safety, a kernel enforced sandbox, verified TLS 1.3, and ML-KEM-768 post-quantum key exchange (FIPS 203) with SHA-3 in the `sandi` module |
| Next | Post-quantum TLS: hybrid X25519 + ML-KEM-768 key exchange in the TLS stack and ML-DSA signatures (FIPS 204) in `sandi`, replacing the elliptic curves that quantum computers will be able to break. The groundwork is already running in [Xueue](https://github.com/Xyra77/Xueue), Xyra's experimental post-quantum cryptography with hybrid X25519 + ML-KEM-768 and hash-based signatures |
| Next | Large scale machine learning, training and running big models natively in Loop |
| Later | Quantum circuit simulation in the standard library, for writing and testing quantum algorithms on ordinary machines |
| Future | Compiling Loop programs for quantum hardware alongside x86-64 and ARM64, so classical and quantum code live in one language |

What already exists serves each division of Xyra Company:

| Team | What Loop gives it |
|---|---|
| Core & Logic Team (R&D, compiler) | A self-hosted compiler and its own assembler, so the whole toolchain is owned and understood in house |
| Blue Team (infrastructure hardening) | Small static monitoring and response tools with no runtime to install, verified TLS, and a kernel enforced sandbox for running untrusted programs |
| Red Team (offensive operations) | Low level access through `mentah`, `asm`, system calls, and C libraries, plus TCP, TLS, and HTTP for building realistic attack simulations |
| Counter-Measure Team (active defense) | Fast native programs, parallel tasks without data races, and a built in HTTP and HTTPS server for defensive services |
| Synthetix Intel Team (AI and OSINT) | HTTP, JSON, CSV, and a database for collecting data, deep learning with tensors and autograd heading toward large models, and computer vision for images, video, and faces |

---

# Why Loop

| Strength | What it means |
|---|---|
| Tiny native executables | One static file that carries only the code it uses: about 500 bytes for a hello world, usually 15 to 130 KB for a real program. No runtime, no libc, no virtual machine. |
| Self-hosted, no toolchain | `loopc` is written in Loop, has its own assembler that covers SSE through AVX2 and the privileged instructions a kernel needs, and writes the executable itself. A small program compiles and starts in about 5 ms, with no C compiler involved. |
| Rust-class speed on numeric code | Functions that only compute are compiled twice, and the fast version keeps numbers in registers. On the project's benchmarks Loop and Rust (`opt-level=3`) come out about even, with executables around seven times smaller. |
| Mistakes found before running | Every function has a contract: what must hold when it is called and what it promises to return. Out of range indexes and broken conditions are rejected at compile time instead of when someone uses the program. |
| ARM64 from the same compiler | `loopc --arm64` writes executables for Raspberry Pi, ARM servers, and Android through Termux, from any machine and without a cross toolchain. `loopc` itself runs there too. ARM64 is new: every test passes in an emulator, but it has not been tried on real hardware yet. |
| Instant feedback | `loopc` keeps checking while you edit. After changing one line, the report arrives in a median of 2 to 3 ms on the compiler's own 23,000 lines, and under 2 ms on a generated 3.6 million line project. |
| Concurrency without data races | `tugas` runs functions in parallel and channels carry messages between them. Tasks share no variables, and the compiler rejects a task that writes a global. |
| Memory safe by default | Bounds checked arrays, typed values, and readable errors instead of crashes. Raw memory, system calls, assembly, and C libraries are available only inside explicit `mentah` and `tak_aman` blocks. |
| Packages with permissions | `loopc paket` installs libraries from GitHub, Codeberg, or Gitea, pinned by SHA-256. A package cannot run commands, touch files, use the network, or read the environment until you allow it, and the compiler traces every call down to the system calls to enforce this. |
| Sandbox built in | `loopc --kotak` runs a program under a kernel enforced seccomp filter, so it cannot start other programs, open connections, or write files. |
| Secure networking out of the box | TLS 1.3 with mandatory certificate verification and revocation checks, AES-GCM on hardware AES, and constant time ECDSA and P-256. |
| Post-quantum ready | ML-KEM-768, the NIST standard for key exchange that stays secure against quantum computers, is built into the `sandi` module. It matches Go's standard library byte for byte and avoids the division timing leak (KyberSlash) that hit many Kyber implementations. |
| Deep learning in the language | The `tensor` module has automatic differentiation, convolution, pooling, layer normalization, embeddings, causal softmax for attention, and the Adam and SGD optimizers, all checked against numerical gradients and numpy. `ml` builds trainable MLP and CNN models from a list of layers and saves them to a file. The work is heading toward training and running large models natively. |
| Computer vision built in | Webcam capture straight from V4L2 (YUYV or MJPEG, chosen automatically to fit the hardware), its own baseline JPEG decoder, image processing, video files, motion detection, Viola-Jones face and object detection that reads OpenCV's cascade files, LBPH face recognition, and sliding window detection with your own CNN. Results match OpenCV to within one pixel. |
| Complete standard library | JSON, CSV, HTTP client and server, database, templates, archives, CLI, terminal UI, statistics, deep learning, computer vision, and testing all ship with the language. |
| Indonesian syntax | `jika`, `selama`, `fungsi`, `kembali`: code reads naturally for Indonesian speakers while staying close to familiar languages. |

---

# Getting Started

The same steps work on x86-64 and ARM64 Linux, and in Termux on Android, and need nothing but `make`: no assembler, linker, or C compiler. `loopc` is written in Loop, so the repository carries it prebuilt for both machines, and `make check` rebuilds both from source and compares them byte for byte. Only programs that call C libraries need `ld` (binutils).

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
| `loopc --arm64 program.lp -o program` | write an ARM64 executable, from any machine |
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
| `matematika`, `acak` | statistics, matrices, repeatable randomness |
| `tensor`, `ml` | tensors with autograd, deep learning layers and optimizers, trainable MLP and CNN models, regression, k-means |
| `gambar`, `kamera`, `visi` | image and video processing, webcam capture, face and object detection, face recognition |
| `http`, `server`, `net` | HTTP and HTTPS client and server, TCP over IPv4 and IPv6, TLS 1.3 |
| `sandi`, `crypto` | SHA-2, SHA-3, HMAC, password hashing, secure random, ML-KEM-768 post-quantum key exchange, authenticated AES |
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
