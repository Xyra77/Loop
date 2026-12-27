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

Loop is a programming language with Indonesian keywords. Its compiler, `loopc`, is written in Loop itself and turns `.lp` files directly into native x86-64 Linux programs. The result is a single static executable that carries only the code it uses, about 500 bytes for a hello world and usually 15 to 130 KB for a real program. It needs no runtime, no libc, and no C compiler. `loopc` contains its own assembler and writes the executable itself, so a small program compiles and starts in about 5 ms.

It is meant for system automation, command line tools, networking and cryptography, backend services, and small machine learning experiments.

---

# Example Program

```loop
pakai json
pakai struktur

fungsi sapa(nama) {
    kembali "Halo, #{nama}!"
}

angka umur = 17
jika umur >= 17 maka
    cetak sapa("Budi")
selain
    cetak "Belum cukup umur"
akhir

// count words with a hash map
milik hitung = petaBaru()
untuk kata dalam pisah("satu dua satu tiga satu", " ") {
    petaTambahAngka(hitung, kata, 1)
}
cetak jsonTeks(hitung)          // {"satu":3,"dua":1,"tiga":1}

coba {
    jsonUrai("{\"rusak\": }")
} tangkap {
    cetak e                      // JSON baris 1 kolom 11: nilai tidak dikenal
}

cetak [3, 1, 2] |> urut() |> gabung("-")     // 1-2-3
```

---

# Larger Examples

Three complete programs live in `contoh/`. Run them from `seed/` after building.

| Command | What it does |
|---|---|
| `./loopc ../contoh/llm.lp` | Chat offline with an open model such as Qwen3 0.6B or DeepSeek R1 Distill 1.5B. The whole inference engine is written in Loop; the weights are downloaded once from Hugging Face |
| `./loopc ../contoh/ai.lp` | A 14,912 parameter GPT that trains in about 3 seconds and then invents Indonesian place names |
| `./loopc ../contoh/pohon.lp` | A rotating 3D Christmas tree in the terminal |

The LLM engine needs a CPU with AVX2 and matches llama.cpp in accuracy on the models it was tested with, at a bit more than half its speed. The three models it offers for download have not been tried with their real weights yet. See [docs/contoh.md](docs/contoh.md), in Indonesian.

---

# Getting Started

You need `nasm` and `ld` (binutils) on x86-64 Linux to build `loopc` once from `compiler.nasm`. After that they are only used for programs that call C libraries, or for `asm { }` blocks with instructions the built-in assembler does not know.

```bash
git clone https://github.com/Xyra77/Loop
cd Loop/seed
make                 # builds ./loopc from compiler.nasm
make test
sudo make install    # optional: /usr/local/bin/loopc
```

| Command | Result |
|---|---|
| `loopc program.lp` | compile and run; if there is a mistake, wait for you to fix it, then run |
| `loopc program.lp -o program` | write an executable |
| `loopc program.lp -o program.nasm` | write the assembly only |
| `loopc --cek program.lp` | check for mistakes without building anything |
| `loopc --awasi program.lp` | check on every save without ever running the program, for editors |
| `loopc --kontrak program.lp` | show the conditions and promises of every function |
| `loopc --kotak program.lp` | run without starting other programs, using the network, or writing files, enforced by the kernel |
| `loopc --izin=jaringan,berkas,perintah program.lp` | the same sandbox with those permissions opened |

The older interpreter with a REPL is still available through `make loop`, which needs GCC and `libssl-dev`. The standard library modules added since (json, struktur, matematika, and the rest of the second table below) target `loopc` only.

---

# Contracts

Every function has a contract: conditions that must hold when it is called, and promises about what it returns. `loopc` checks them at compile time, so mistakes like an index past the end of a list show up before the program is ever run, not later when someone uses it.

```loop
fungsi ambil(data, nomor) {
    syarat nomor >= 0 dan nomor < panjang(data)
    janji hasil == data[nomor]
    kembali data[nomor]
}
larik nilai = [80, 90, 70]
cetak ambil(nilai, 3)      // ditolak saat kompilasi: data cuma berisi 3
```

A function reading `data[nomor]` has that condition even without a written `syarat`, so out-of-range access is caught either way. The checker only rejects a line that would fail on every run; anything it cannot prove is still checked at run time as before, so no correct program is newly rejected. Run `loopc --kontrak program.lp` to see every function's conditions and promises, and `LOOP_KONTRAK=mati` to switch the check off. Details are in [docs/kontrak.md](docs/kontrak.md), in Indonesian.

## Checking while you type

No option is needed for this. When `loopc program.lp` finds a mistake in a terminal, it shows the mistake and waits. Fix the file and save, and the program is checked again and runs as soon as it is correct. Ctrl+C stops waiting. With `-o`, in a pipe, or in a script it stops with exit code 1 as before, and `LOOP_TUNGGU=mati` turns the waiting off. The old interpreter waits the same way after a syntax error.

While waiting, `loopc` remembers the result for every function and which other functions it depends on. After a save it reads only the definitions you edited again, and rechecks only those plus whatever depends on them, in your program and in every module of yours that it imports. It reports syntax errors, broken contracts, calls with the wrong number of arguments, and names that do not exist.

| Program | First check | After changing one line | Memory |
|---|---|---|---|
| 23,000 lines (`loopc` itself) | 0.3 s | median 2 to 3 ms, 90% under 10 ms, worst 64 ms | 80 MB |
| 3.6 million lines in 1,001 files | about 50 s | median 1.8 ms, 90% under 3.3 ms, worst 0.4 s | 950 MB |

The last column of times runs from saving the file to seeing the report, measured on two cores of a 2.3 GHz Xeon. The large program is generated by `make test-skala`, so real projects of that size may behave differently. The slow cases are edits that many definitions depend on, such as a global constant. Building an executable is a separate step and grows with the size of the program: 180,000 lines take about 7 seconds. How it works is described in [docs/kecepatan.md](docs/kecepatan.md), in Indonesian.

---

# Concurrency

`tugas f(x)` runs a function at the same time as the rest of the program, and `tunggu` collects its result. Tasks share no variables: arguments, results, and messages are copied, so two tasks can never race on the same data. Channels carry messages between tasks, and `pilih saluran` waits on several of them at once.

```loop
milik antre = saluran(10)

fungsi pekerja(antre) {
    angka n = 0
    untuk kerja dalam antre { n += kerja }
    kembali n
}

milik a = tugas pekerja(antre)
milik b = tugas pekerja(antre)
ulang 100 { kirimKe(antre, 1) }
tutupSaluran(antre)
cetak tunggu(a) + tunggu(b)      // 100

pilih saluran {
    kasus pesan dari antre -> cetak pesan
    kasus setelah 1000 -> cetak "nothing for a second"
}
```

The compiler rejects a task that writes a global variable, directly or through a function it calls, and names the variable. Each task is a child process, so a task costs about 0.1 to 1 ms to start. Details are in [docs/konkurensi.md](docs/konkurensi.md), in Indonesian.

---

# Packages

`loopc paket tambah github.com/orang/loop-warna` installs a library from GitHub, Codeberg, or another Gitea server into `paket/`, records it in `paket.lp`, and writes the exact version and the SHA-256 of its contents to `kunci.lp`. `loopc paket pasang` installs exactly what `kunci.lp` says and refuses a release whose contents have changed since. Package code never runs during installation. A package cannot run commands, touch files, open network connections, or read environment variables until `paket.lp` grants it `perintah`, `berkas`, `jaringan`, or `lingkungan`: the compiler follows every function the package can reach, through the standard library down to the system calls, and rejects the build with the path it found. A package that uses `mentah`, `asm`, `eksternal`, or raw memory functions only compiles after you list it in `izinkan_rendah`, which grants everything. The commands are tested against a local server that imitates GitHub; downloads from the real GitHub have not been tried yet. Details are in [docs/paket.md](docs/paket.md), in Indonesian.

---

# Memory Safety

Ordinary Loop code cannot touch memory it does not own. Array access is bounds checked, every value carries its type, memory is freed by a garbage collector, and calling something that is not a function, endless recursion, or running out of memory end in a readable error instead of a crash. Raw memory, system calls, and C functions are only reachable inside `mentah { }`, `asm { }`, and `tak_aman` functions, where nothing is checked for you.

These guards are tested with random programs that feed nonsense values to every operator and library function. They are not formally proven and have not been audited. Library internals, the functions and variables whose names start with `_`, can only be named inside `mentah`, and library objects such as channels hold no raw addresses, so changing or forging their fields cannot reach memory either. The guarantees are weaker than Rust's, because much of the checking happens at run time. The full list, including what is not covered, is in [docs/keamanan-memori.md](docs/keamanan-memori.md), in Indonesian.

---

# Low Level Code

When you need raw memory, exact integer sizes, system calls, assembly, or a C library, you ask for it with a `mentah { }` block or a `tak_aman` function, and the compiler keeps pointers from leaking out of it.

```loop
eksternal fungsi cos(x: mengambang64) -> mengambang64 dari "m"

mentah {
    penunjuk<angka32> p = alokasi(16)
    p[0] = 40
    p[1] = p[0] + 2
    cetak bungkusLarik(p, 2)     // [40, 42]
    bebas(p)
    cetak cos(0.0)               // 1
}
```

The full guide, in Indonesian, is [docs/level-rendah.md](docs/level-rendah.md).

---

# Performance

Functions that only compute (loops, numbers, arrays of numbers, text building, integer maps) are compiled twice. The fast version keeps plain numbers in registers. If anything unexpected happens, such as an index out of range or a number beyond 62 bits, the call is redone by the general version, so results and error messages never change.

Measured with `make bench` on one core of a 2.3 GHz Xeon, best of fifteen runs, against Rust with `opt-level=3`.

| Benchmark | Loop | Rust |
|---|---|---|
| Edit distance, 5,000 x 5,000 | 59 ms | 109 ms |
| 5 million map updates | 63 ms | 104 ms |
| Sorting 2 million integers | 54 ms | 65 ms |
| Building and scanning text of 2 million numbers | 40 ms | 43 ms |
| Recursive fib(38) | 85 ms | 95 ms |
| Matrix product, 400 x 400 | 42 ms | 46 ms |
| Sieve up to 10 million | 137 ms | 135 ms |
| GCD of 2,500 x 2,500 pairs | 168 ms | 160 ms |
| 11 queens | 10 ms | 9 ms |
| Planet simulation, 2 million steps | 84 ms | 71 ms |
| Mandelbrot, 800 x 800 | 42 ms | 35 ms |
| Collatz up to 600,000 | 101 ms | 84 ms |
| Knapsack, 3,000 items | 24 ms | 19 ms |
| Executable size | 51 KB | 367 KB |

Averaged over these programs the two are about even, and differences under 15% are within the noise of this shared machine. This is not a claim that Loop matches Rust in general: the sorting and map results come partly from simpler algorithms in Loop's runtime, and programs built around text, dictionaries, or function values cannot use the fast version and stay slower. Details are in [docs/kecepatan.md](docs/kecepatan.md), in Indonesian.

Memory is managed by a mark and sweep garbage collector. Small arrays that never leave their function live on the stack and never reach it.

---

# Standard Library

Import a module with `pakai nama`, or with `pakai nama sebagai n` to call its functions as `n.fungsi()`. Modules are looked up in `Library/` first, then next to your program, so your own `.lp` files can be imported the same way. Only the functions you use end up in the executable.

Strings, arrays, dictionaries, files, time, environment, and bitwise functions such as `potong`, `pisah`, `urut`, `peta`, `saring`, `kamusSet`, and `bacaFileTeks` are built in and need no import.

| Module | Purpose | Main functions |
|---|---|---|
| `io` | console input, tables, logging | `bacaDenganPrompt`, `cetakTabel`, `logInfo` |
| `bridge` | processes, environment, system information | `sistem`, `ambilEnv`, `namaOS` |
| `dasar` | common helpers under short names | `kamusBaru`, `median`, `unik` |
| `net` | TCP over IPv4 and IPv6, HTTP, TLS 1.3 | `httpGet`, `bukaKoneksiAman`, `tlsPercaya` |
| `crypto` | AES with password stretching and tamper detection | `enkripsiAES`, `dekripsiAES` |

| Module | Purpose | Main functions |
|---|---|---|
| `json` | read and write JSON, with line and column in errors | `jsonUrai`, `jsonTeks`, `jsonRapi`, `jsonBaca` |
| `csv` | RFC 4180 tables | `csvBaca`, `csvTeks`, `csvKolom`, `csvKamus` |
| `struktur` | hash map, set, stack, queue, priority queue, custom sorting | `petaBaru`, `himpunanBaru`, `prioritasBaru`, `urutPakai`, `urutTeks` |
| `matematika` | number formatting, statistics, vectors, matrices | `formatAngka`, `korelasi`, `matriksKali`, `matriksInvers` |
| `ml` | linear regression, nearest neighbours, k-means, small neural networks | `mlRegresi`, `mlTetangga`, `mlKelompok`, `mlJaringan` |
| `acak` | repeatable random numbers for simulations | `acakBenih`, `acakBulat`, `acakNormal`, `acakKocok` |
| `waktu` | dates, time zones, durations | `waktuFormat`, `waktuDariISO`, `waktuTambahBulan`, `durasiTeks` |
| `berkas` | files, folders, and paths | `folderIsi`, `folderTelusur`, `berkasSalin`, `pathGabung` |
| `http` | HTTP and HTTPS client: JSON, forms, headers, redirects, downloads | `httpAmbil`, `httpKirimJson`, `httpUnduh`, `httpMinta` |
| `peladen` | HTTP and HTTPS server with routes, forms, JSON, cookies, static files; many clients at once | `peladenRute`, `peladenFolder`, `peladenJalan`, `balasJson` |
| `arsip` | open .tar.gz, .tar, and .gz files safely | `tarGzBuka`, `tarBuka`, `gzipBuka` |
| `templat` | HTML and text templates with automatic escaping | `templatIsi`, `templatBerkas`, `htmlAman` |
| `basisdata` | single file database with indexes and transactions | `bdBuka`, `bdSimpan`, `bdCari`, `bdTransaksi` |
| `sandi` | SHA-2, HMAC, base64, password hashing, secure random | `sandiHashKata`, `sandiToken`, `sandiSha256`, `sandiBase64` |
| `cli` | options, arguments, subcommands, generated help | `cliBaru`, `cliOpsi`, `cliPerintah`, `cliJalankan` |
| `terminal` | colors, progress bars, menus, hidden input | `terminalWarna`, `terminalPilih`, `progresBaru` |
| `uji` | tests for your own programs | `ujiSama`, `ujiGalat`, `ujiSelesai` |

Each module file starts with a short description, and `tes/pustaka/` holds a runnable example for most modules in the second table. Guides with complete programs, including a small web application, are in [docs/pustaka.md](docs/pustaka.md), in Indonesian.

---

# Security Notes

Every TLS connection verifies the server certificate: the chain must lead to a CA trusted by the system, the name must match the host you asked for, and the server must prove it holds the private key. A connection that fails any of these stops with an error you can catch, and there is no option to turn the check off. The list of trusted CAs comes from the system `ca-certificates` package, or from the file named in `SSL_CERT_FILE`. To reach a local server or a company network with its own CA, add that certificate from your program:

```loop
pakai net

tlsPercaya("ca-lokal.pem")
cetak httpGet("https://localhost:8443/")
```

Revoked certificates are rejected: the client fetches the certificate revocation list (CRL) named in the server certificate, checks its signature, and caches it in `~/.cache/loop/crl` until the CA's next update. By default a list that cannot be fetched does not block the connection; `tlsCabut("wajib")` makes that an error too, and `tlsCabut("mati")` switches the check off. OCSP and revoked intermediate CAs are not checked.

AES-GCM uses the CPU's AES-NI and carry-less multiply instructions when available, so its timing does not depend on the key or the data; older CPUs fall back to lookup tables that can leak through timing. ECDSA signing and P-256 key exchange on the server side run in constant time. The TLS code is written in Loop and tested against OpenSSL and a set of deliberately dishonest servers, but it has not had an independent security audit, so prefer an audited library where a mistake would be costly.

To run a program you do not trust, use `loopc --kotak program.lp`. Before the first line runs, the program installs a seccomp filter that the kernel enforces, so it cannot start other programs, open network connections, or write, delete, or rename files, not even from `mentah` or `asm`. Reading files is still allowed. Open up only what it needs with `--izin=berkas,jaringan,perintah`.

A full review of the repository for security holes, what was found, how each was fixed, and what is still open is in [docs/keamanan.md](docs/keamanan.md), in Indonesian.

The `acak` module is predictable by design and must not be used for keys or passwords; use `sandiToken` or `sandiAcakByte` from `sandi`. Store passwords with `sandiHashKata`, never as a plain hash. The `peladen` server can speak HTTPS itself with an ECDSA P-256 certificate (RSA keys are not supported yet), and reads and answers each connection in its own process so slow clients cannot block others. Its TLS code has not been audited either, so a reverse proxy such as nginx or Caddy is still the safer choice on the open internet.

---

# Project Structure

```
Loop/
├── Library/              # Standard library, written in Loop
│   ├── _bawaan.lp        # Built-in functions, always available
│   ├── _net.lp  _tls.lp  _x509.lp  _http.lp  # Internals of net, http, peladen
│   ├── io.lp  bridge.lp  dasar.lp  net.lp  crypto.lp
│   ├── json.lp  csv.lp  struktur.lp  matematika.lp  ml.lp  acak.lp  waktu.lp  berkas.lp
│   ├── http.lp  peladen.lp  templat.lp  basisdata.lp  sandi.lp  cli.lp  terminal.lp  uji.lp  arsip.lp
│   └── _paket.lp         # The package manager behind `loopc paket`
├── seed/
│   ├── compiler.lp       # The compiler, written in Loop
│   ├── compiler.nasm     # The same compiler as assembly, used to build loopc
│   ├── loop.c            # Interpreter and REPL
│   └── Makefile
├── tes/
│   ├── *.lp              # Built-in functions by category
│   ├── native/           # Language and compiler tests
│   ├── pustaka/          # Standard library tests
│   ├── koneksi/          # Network tests against local servers
│   ├── c/                # Programs that call C functions
│   ├── bench/            # Benchmarks in Loop and Rust
│   └── alat/             # Test scripts
├── contoh/               # Example programs: a small GPT, an LLM engine, a 3D tree
├── docs/                 # Guides: libraries, examples, concurrency, packages, contracts, memory safety, speed, low level code, tests
├── spesifikasi/          # Designs for features that do not exist yet
├── src/Loop.png
├── README.md
└── LICENSE
```

Every file has a one line description in [docs/berkas.md](docs/berkas.md), in Indonesian.

---

# Testing

Run these from `seed/`.

| Command | What it checks |
|---|---|
| `make check` | `loopc` compiles its own source to exactly the same assembly |
| `make test` | language, compiler, standard library, contract checks, package permissions, and the `--kotak` sandbox |
| `make test-gc` | the same tests with the garbage collector running constantly |
| `make test-c` | calling C, and random low level programs compared with the same program in C (needs GCC and Python 3) |
| `make test-py` | the database against a Python model, terminal features in a real pty, and archives against Python's gzip and tar (needs Python 3) |
| `make test-net` | the HTTP client and server with many clients at once, HTTPS in the server, DNS, TLS, certificate checks and revocation lists, and `loopc paket`, all against local servers (needs Python 3 and OpenSSL; the certificate tests also need `pip install cryptography`) |
| `make test-perakit` | the built-in assembler against `nasm`, byte for byte (needs Python 3) |
| `make test-jalur` | random numeric programs, with and without the fast version (needs Python 3) |
| `make test-cek` | random edit sequences: `--awasi` must report exactly what a full check reports (needs Python 3) |
| `make test-memori` | nonsense values passed to every operator and library function, none may crash (needs Python 3) |
| `make test-contoh` | the programs in `contoh/`, and the LLM engine against a transformer written separately in Python (needs Python 3) |
| `make test-skala` | a generated program of 3.6 million lines: time from saving one changed line to the report (needs Python 3 and 1 GB of memory) |
| `make bench` | the benchmarks above (needs `rustc` and Python 3) |
| `make test-setara` | native output against the interpreter |

After changing `compiler.lp` or `_bawaan.lp`, run `make seed` to regenerate `compiler.nasm`.

---

# VS Code Extension

The extension adds syntax highlighting, snippets, auto indent, bracket pairing, syntax validation, and running files from the editor.

To install it from the Marketplace, open VS Code, press Ctrl+Shift+X, search for "Loop Language", and click Install. To install it manually:

```bash
code --install-extension loop-lang-1_4_0.vsix
```

---

# Roadmap

Memory without a garbage collector, through ownership rules, is drafted in [spesifikasi/kepemilikan.lp](spesifikasi/kepemilikan.lp). Other targets are RSA keys for the HTTPS server and builds for other platforms; today `loopc` only produces x86-64 Linux programs. Known limits are listed in [docs/status.md](docs/status.md).

---

# License

Apache License 2.0. Copyright 2026 Xyra77. See [LICENSE](LICENSE).

---

# Support

Issues and contributions: https://github.com/Xyra77/Loop
