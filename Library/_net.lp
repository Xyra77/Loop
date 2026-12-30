// Library/_net.lp: isi modul net: TCP, DNS, HTTP, TLS 1.3 di atas syscall.
// Dimuat otomatis menggantikan net.lp; interpreter tidak memakainya.

pakai _tls

fungsi ambil(arr, indeks) {
    jika indeks == kosong maka
        kembali _httpAmbil(arr)
    akhir
    angka n = panjang(arr)
    jika indeks < 0 maka
        indeks = n + indeks
    akhir
    jika indeks < 0 atau indeks >= n maka
        kembali 0
    akhir
    kembali arr[indeks]
}

fungsi _ipv4Literal(host) {
    larik bagian = pisah(host, ".")
    jika panjang(bagian) != 4 maka
        kembali 0 - 1
    akhir
    angka nilai = 0
    angka i = 0
    selama i < 4 {
        teks b = bagian[i]
        jika panjang(b) < 1 atau panjang(b) > 3 maka
            kembali 0 - 1
        akhir
        angka j = 0
        selama j < panjang(b) {
            angka k = kodeKarakter(karakter(b, j))
            jika k < 48 atau k > 57 maka
                kembali 0 - 1
            akhir
            j += 1
        }
        angka oktet = keAngka(b)
        jika oktet > 255 maka
            kembali 0 - 1
        akhir
        nilai = nilai + bitKiri(oktet, i * 8)
        i += 1
    }
    kembali nilai
}

fungsi _ipv6Bagian(s) {
    // kelompok 16 bit dari "a:b:c" (boleh diakhiri IPv4), atau kosong bila tidak sah
    larik h = []
    jika s == "" maka kembali h akhir
    larik bag = pisah(s, ":")
    angka i = 0
    selama i < panjang(bag) {
        teks b = bag[i]
        jika i == panjang(bag) - 1 dan cariTeks(b, ".") >= 0 maka
            angka v4 = _ipv4Literal(b)
            jika v4 < 0 maka kembali kosong akhir
            h = tambah(h, bitAND(v4, 255) * 256 + bitAND(bitKanan(v4, 8), 255))
            h = tambah(h, bitAND(bitKanan(v4, 16), 255) * 256 + bitAND(bitKanan(v4, 24), 255))
        selain
            jika panjang(b) < 1 atau panjang(b) > 4 maka kembali kosong akhir
            angka v = 0
            angka j = 0
            selama j < panjang(b) {
                angka d = cariTeks("0123456789abcdef", _ubahHuruf(karakter(b, j), 65, 90, 32))
                jika d < 0 maka kembali kosong akhir
                v = v * 16 + d
                j += 1
            }
            h = tambah(h, v)
        akhir
        i += 1
    }
    kembali h
}

fungsi _ipv6Literal(host) {
    // "2001:db8::1" atau "[2001:db8::1]" -> 16 byte; [] bila bukan alamat IPv6
    jika mulaiDengan(host, "[") dan akhiriDengan(host, "]") maka host = potong(host, 1, panjang(host) - 2) akhir
    jika cariTeks(host, ":") < 0 maka kembali [] akhir
    angka dua = cariTeks(host, "::")
    milik kiri = kosong
    milik kanan = []
    jika dua >= 0 maka
        teks sisa = potong(host, dua + 2, panjang(host))
        jika cariTeks(sisa, "::") >= 0 maka kembali [] akhir
        kiri = _ipv6Bagian(potong(host, 0, dua))
        kanan = _ipv6Bagian(sisa)
    selain
        kiri = _ipv6Bagian(host)
    akhir
    jika kiri == kosong atau kanan == kosong maka kembali [] akhir
    angka n = panjang(kiri) + panjang(kanan)
    jika (dua >= 0 dan n > 7) atau (dua < 0 dan n != 8) maka kembali [] akhir
    larik grup16 = kiri
    ulang 8 - n { grup16 = tambah(grup16, 0) }
    untuk k dalam kanan { grup16 = tambah(grup16, k) }
    larik h = []
    untuk k2 dalam grup16 { h = tambah(tambah(h, bitKanan(k2, 8)), bitAND(k2, 255)) }
    kembali h
}

fungsi _ipv6Teks(b) {
    // 16 byte -> bentuk pendek, mis. "2001:db8::1". Alamat IPv4 yang dipetakan ditulis sebagai IPv4
    angka nol10 = 1
    angka i = 0
    selama i < 10 {
        jika b[i] != 0 maka nol10 = 0 akhir
        i += 1
    }
    jika nol10 == 1 dan b[10] == 255 dan b[11] == 255 maka kembali "" + b[12] + "." + b[13] + "." + b[14] + "." + b[15] akhir
    larik k = []
    i = 0
    selama i < 16 {
        k = tambah(k, b[i] * 256 + b[i + 1])
        i += 2
    }
    // deret nol terpanjang (paling sedikit dua) diganti ::
    angka awal = -1
    angka lebar = 0
    i = 0
    selama i < 8 {
        angka j = i
        selama j < 8 dan k[j] == 0 { j += 1 }
        jika j - i > lebar dan j - i >= 2 maka
            awal = i
            lebar = j - i
        akhir
        jika j == i maka i += 1 selain i = j akhir
    }
    teks h = ""
    i = 0
    selama i < 8 {
        jika i == awal maka
            h = h + "::"
            i += lebar
        selain
            jika h != "" dan tidak akhiriDengan(h, ":") maka h = h + ":" akhir
            teks x = ""
            angka v = k[i]
            jika v == 0 maka x = "0" akhir
            selama v > 0 {
                x = karakter("0123456789abcdef", v % 16) + x
                v = lantai(v / 16)
            }
            h = h + x
            i += 1
        akhir
    }
    kembali h
}

fungsi _sockaddr(alamat, port) {
    // alamat = [2, ip IPv4] atau [10, 16 byte] -> [struktur sockaddr, panjangnya]
    jika alamat[0] == 2 maka
        teks a = _alokasi(16)
        angka port_be = bitKiri(bitAND(port, 255), 8) + bitKanan(port, 8)
        _tulis64(a, 0, 2 + bitKiri(port_be, 16))
        _tulis64(a, 4, alamat[1])
        _tulis64(a, 8, 0)
        kembali [a, 16]
    akhir
    teks s = _alokasi(28)
    angka i = 0
    selama i < 28 {
        _tulis8(s, i, 0)
        i += 1
    }
    _tulis8(s, 0, 10)
    _tulis8(s, 2, bitKanan(port, 8))
    _tulis8(s, 3, bitAND(port, 255))
    i = 0
    selama i < 16 {
        _tulis8(s, 8 + i, alamat[1][i])
        i += 1
    }
    kembali [s, 28]
}

fungsi _resolusi(host) {
    // semua alamat untuk host: [[2, ip IPv4] atau [10, 16 byte IPv6], ...], IPv4 lebih dulu
    jika mulaiDengan(host, "[") dan akhiriDengan(host, "]") maka host = potong(host, 1, panjang(host) - 2) akhir
    angka ip = _ipv4Literal(host)
    jika ip >= 0 maka kembali [[2, ip]] akhir
    larik v6 = _ipv6Literal(host)
    jika panjang(v6) == 16 maka kembali [[10, v6]] akhir
    jika host == "localhost" maka kembali [[2, _ipv4Literal("127.0.0.1")], [10, _ipv6Literal("::1")]] akhir
    larik dari_hosts = []
    larik dari_hosts6 = []
    teks isi = bacaFileTeks("/etc/hosts")
    untuk baris dalam pisah(gantiSemua(isi, "\t", " "), "\n") {
        teks b = baris
        angka pagar = cariTeks(b, "#")
        jika pagar >= 0 maka b = potong(b, 0, pagar) akhir
        larik token = pisah(trim(b), " ")
        jika panjang(token) >= 2 dan cari(token, host) >= 1 maka
            angka a4 = _ipv4Literal(token[0])
            larik a6 = _ipv6Literal(token[0])
            jika a4 >= 0 maka dari_hosts = tambah(dari_hosts, [2, a4]) akhir
            jika panjang(a6) == 16 maka dari_hosts6 = tambah(dari_hosts6, [10, a6]) akhir
        akhir
    }
    untuk x dalam dari_hosts6 { dari_hosts = tambah(dari_hosts, x) }
    jika panjang(dari_hosts) > 0 maka kembali dari_hosts akhir
    angka a = _dnsResolve(host)
    jika a >= 0 maka kembali [[2, a]] akhir
    // tanpa alamat IPv4: coba IPv6
    milik aaaa = _dnsResolveJenis(host, 28)
    jika tipe(aaaa) == "larik" maka kembali [[10, aaaa]] akhir
    kembali []
}

fungsi _resolusiIPv4(host) {
    angka ip = _ipv4Literal(host)
    jika ip >= 0 maka
        kembali ip
    akhir
    jika host == "localhost" maka
        kembali _ipv4Literal("127.0.0.1")
    akhir
    teks isi = bacaFileTeks("/etc/hosts")
    larik baris = pisah(gantiSemua(isi, "\t", " "), "\n")
    angka i = 0
    selama i < panjang(baris) {
        teks b = baris[i]
        angka pagar = cariTeks(b, "#")
        jika pagar >= 0 maka
            b = potong(b, 0, pagar)
        akhir
        larik token = pisah(trim(b), " ")
        jika panjang(token) >= 2 maka
            angka alamat = _ipv4Literal(token[0])
            jika alamat >= 0 maka
                angka t = 1
                selama t < panjang(token) {
                    jika token[t] == host maka
                        kembali alamat
                    akhir
                    t += 1
                }
            akhir
        akhir
        i += 1
    }
    kembali _dnsResolve(host)
}

// batas (detik) boleh dikosongkan; berlaku untuk menyambung, mengirim, dan menerima
fungsi _soketBatas(fd, batas) {
    // paling sedikit 1 ms, karena 0 berarti tanpa batas bagi kernel
    angka milis = maks([lantai(batas * 1000), 1])
    mentah {
        angka64 ms = milis
        penunjuk<angka64> tv = alokasi(16)
        tv[0] = ms / 1000
        tv[1] = ms % 1000 * 1000
        syscall(54, fd, 1, 20, tv, 16)
        syscall(54, fd, 1, 21, tv, 16)
        bebas(tv)
    }
}

fungsi sambung(host, port, batas) {
    // host boleh nama, IPv4, atau IPv6 (dengan atau tanpa kurung siku). Semua alamatnya dicoba bergantian
    larik daftar = _resolusi(host)
    angka i = 0
    selama i < panjang(daftar) {
        larik alamat = daftar[i]
        angka fd = _syscall(41, alamat[0], 1, 0)
        jika fd >= 0 maka
            jika batas != kosong maka _soketBatas(fd, batas) akhir
            larik sa = _sockaddr(alamat, port)
            jika _syscall(42, fd, sa[0], sa[1]) >= 0 maka
                kembali [_tandaObjek(), "koneksi", _koneksiTampil(host, port, 0, 1), fd, host, port, 0]
            akhir
            _syscall(3, fd)
        akhir
        i += 1
    }
    lempar("sambung() gagal konek ke " + host + ":" + port)
    kembali 0
}

fungsi _koneksiTampil(host, port, tls, buka) {
    teks a = "tcp"
    jika tls == 1 maka
        a = "tls"
    akhir
    teks s = "terbuka"
    jika buka == 0 maka
        s = "tertutup"
    akhir
    kembali "[Koneksi | " + host + ":" + port + " | " + a + " | " + s + "]"
}

fungsi _fdKoneksi(koneksi, pemanggil) {
    jika tipe(koneksi) != "koneksi" maka
        lempar(pemanggil + "() butuh koneksi")
        kembali 0 - 1
    akhir
    jika koneksi[3] < 0 maka
        lempar(pemanggil + "() koneksi sudah tertutup")
    akhir
    kembali koneksi[3]
}


// DNS lewat UDP
fungsi _dnsServers() {
    larik hasil = []
    teks ov = _sistemEnvGet("LOOP_DNS")
    jika panjang(ov) > 0 maka
        hasil = _dorong(hasil, ov)
        kembali hasil
    akhir
    teks isi = bacaFileTeks("/etc/resolv.conf")
    // Android tidak punya berkas itu; Termux menaruhnya di foldernya sendiri
    jika isi == "" maka isi = bacaFileTeks("/data/data/com.termux/files/usr/etc/resolv.conf") akhir
    larik baris = pisah(isi, "\n")
    angka i = 0
    selama i < panjang(baris) {
        larik tok = pisah(trim(gantiSemua(baris[i], "\t", " ")), " ")
        jika panjang(tok) >= 2 dan tok[0] == "nameserver" maka
            jika _ipv4Literal(tok[1]) >= 0 atau panjang(_ipv6Literal(tok[1])) == 16 maka
                hasil = _dorong(hasil, tok[1])
            akhir
        akhir
        i += 1
    }
    kembali hasil
}

fungsi _dnsLewatiNama(r, p, n) {
    selama p < n {
        angka l = _baca8(r, p)
        jika l == 0 maka
            kembali p + 1
        akhir
        jika bitAND(l, 192) == 192 maka
            kembali p + 2
        akhir
        p += l + 1
    }
    kembali p
}

fungsi _dnsTanya(host, server, portServer, jenis) {
    // server = [keluarga, alamat]. jenis 1: hasilnya IPv4 sebagai angka; jenis 28: IPv6 sebagai 16 byte.
    // Gagal: -1, nama tidak ada: -2
    // nama DNS paling panjang 253 huruf, tiap bagian 1 sampai 63. Yang lebih panjang tidak muat di
    // penyangga pertanyaan 512 byte, jadi ditolak di sini
    jika akhiriDengan(host, ".") maka host = potong(host, 0, panjang(host) - 1) akhir
    jika panjang(host) > 253 maka kembali 0 - 2 akhir
    untuk bagian_ dalam pisah(host, ".") {
        jika panjang(bagian_) < 1 atau panjang(bagian_) > 63 maka kembali 0 - 2 akhir
    }
    angka fd = _syscall(41, server[0], 2, 0)
    jika fd < 0 maka
        kembali 0 - 1
    akhir
    larik sa = _sockaddr(server, portServer)
    jika _syscall(42, fd, sa[0], sa[1]) < 0 maka
        _syscall(3, fd)
        kembali 0 - 1
    akhir
    teks q = _alokasi(512)
    angka id1 = acakAngka(0, 256)
    angka id2 = acakAngka(0, 256)
    _tulis8(q, 0, id1)
    _tulis8(q, 1, id2)
    _tulis8(q, 2, 1)
    _tulis8(q, 5, 1)
    angka pos = 12
    larik label = pisah(host, ".")
    angka li = 0
    selama li < panjang(label) {
        teks lb = label[li]
        _tulis8(q, pos, panjang(lb))
        pos += 1
        angka ci = 0
        selama ci < panjang(lb) {
            _tulis8(q, pos, kodeKarakter(karakter(lb, ci)))
            pos += 1
            ci += 1
        }
        li += 1
    }
    _tulis8(q, pos, 0)
    pos += 1
    _tulis8(q, pos, 0)
    _tulis8(q, pos + 1, jenis)
    _tulis8(q, pos + 2, 0)
    _tulis8(q, pos + 3, 1)
    pos += 4
    jika _syscall(1, fd, q, pos) != pos maka
        _syscall(3, fd)
        kembali 0 - 1
    akhir
    teks pfd = _alokasi(8)
    _tulis64(pfd, 0, fd + bitKiri(1, 32))
    angka siap = _syscall(7, pfd, 1, 3000)
    jika siap <= 0 maka
        _syscall(3, fd)
        kembali 0 - 1
    akhir
    teks r = _alokasi(1024)
    angka n = _syscall(0, fd, r, 1024)
    _syscall(3, fd)
    jika n < 12 maka
        kembali 0 - 1
    akhir
    jika _baca8(r, 0) != id1 atau _baca8(r, 1) != id2 maka
        kembali 0 - 1
    akhir
    angka rcode = bitAND(_baca8(r, 3), 15)
    jika rcode != 0 maka
        kembali 0 - 2
    akhir
    angka qd = _baca8(r, 5) + _baca8(r, 4) * 256
    angka an = _baca8(r, 7) + _baca8(r, 6) * 256
    angka p = 12
    angka k = 0
    selama k < qd {
        p = _dnsLewatiNama(r, p, n)
        p += 4
        k += 1
    }
    k = 0
    selama k < an dan p < n {
        p = _dnsLewatiNama(r, p, n)
        jika p + 10 > n maka
            kembali 0 - 1
        akhir
        angka tp = _baca8(r, p) * 256 + _baca8(r, p + 1)
        angka rl = _baca8(r, p + 8) * 256 + _baca8(r, p + 9)
        p += 10
        jika tp == 1 dan rl == 4 dan jenis == 1 dan p + 4 <= n maka
            kembali _baca8(r, p) + bitKiri(_baca8(r, p + 1), 8) + bitKiri(_baca8(r, p + 2), 16) + bitKiri(_baca8(r, p + 3), 24)
        akhir
        jika tp == 28 dan rl == 16 dan jenis == 28 dan p + 16 <= n maka
            larik h6 = []
            angka j = 0
            selama j < 16 {
                h6 = tambah(h6, _baca8(r, p + j))
                j += 1
            }
            kembali h6
        akhir
        p += rl
        k += 1
    }
    kembali 0 - 1
}

fungsi _dnsResolve(host) {
    // alamat IPv4 sebagai angka, atau -1
    milik h = _dnsResolveJenis(host, 1)
    jika tipe(h) == "angka" maka kembali h akhir
    kembali 0 - 1
}

fungsi _dnsResolveJenis(host, jenis) {
    // jenis 1 (A) atau 28 (AAAA); -1 bila tidak ketemu
    larik servers = _dnsServers()
    angka si = 0
    selama si < panjang(servers) {
        teks s = servers[si]
        teks hostS = s
        angka port = 53
        // "1.2.3.4:53", "[::1]:53", atau alamat saja
        jika mulaiDengan(s, "[") maka
            angka tutup = cariTeks(s, "]")
            jika tutup > 0 maka
                hostS = potong(s, 1, tutup - 1)
                jika potong(s, tutup + 1, 1) == ":" maka port = keAngka(potong(s, tutup + 2, panjang(s))) akhir
            akhir
        selain
            angka titik = cariTeks(s, ":")
            jika titik >= 0 dan _ipv4Literal(potong(s, 0, titik)) >= 0 maka
                hostS = potong(s, 0, titik)
                port = keAngka(potong(s, titik + 1, panjang(s)))
            akhir
        akhir
        larik server = []
        angka ip = _ipv4Literal(hostS)
        jika ip >= 0 maka server = [2, ip] akhir
        jika panjang(_ipv6Literal(hostS)) == 16 maka server = [10, _ipv6Literal(hostS)] akhir
        jika panjang(server) > 0 maka
            angka t = 0
            selama t < 2 {
                milik h = _dnsTanya(host, server, port, jenis)
                jika tipe(h) == "larik" maka kembali h akhir
                jika h >= 0 maka kembali h akhir
                jika h == 0 - 2 maka kembali 0 - 1 akhir
                t += 1
            }
        akhir
        si += 1
    }
    kembali 0 - 1
}

fungsi tlsCabut(cara) {
    // pemeriksaan pencabutan sertifikat: "lunak" (bawaan), "wajib", atau "mati". Lihat Library/_x509.lp
    jika cara != "lunak" dan cara != "wajib" dan cara != "mati" maka lempar("tlsCabut(): pilih \"lunak\", \"wajib\", atau \"mati\"") akhir
    _CABUT = cara
    kembali cara
}

fungsi _ambilByte(url, batas_byte, detik) {
    // isi http:// apa adanya sebagai larik byte (boleh biner). Hanya http, karena dipakai saat memeriksa
    // sertifikat; pengalihan diikuti sampai 3 kali, status selain 200 jadi galat
    teks u = url
    ulang 4 {
        jika tidak mulaiDengan(u, "http://") maka lempar("hanya http:// yang didukung ('" + u + "')") akhir
        teks sisa = potong(u, 7, panjang(u) - 7)
        angka ui = 0
        selama ui < panjang(sisa) {
            jika _baca8(sisa, ui) <= 32 atau _baca8(sisa, ui) == 127 maka lempar("url berisi spasi atau karakter kendali") akhir
            ui += 1
        }
        angka g = cariTeks(sisa, "/")
        teks hp = sisa
        teks jalan = "/"
        jika g >= 0 maka
            hp = potong(sisa, 0, g)
            jalan = potong(sisa, g, panjang(sisa) - g)
        akhir
        teks host = hp
        angka port = 80
        angka ti = cariTeks(hp, ":")
        jika ti >= 0 dan tidak mulaiDengan(hp, "[") maka
            host = potong(hp, 0, ti)
            port = keAngka(potong(hp, ti + 1, panjang(hp) - ti - 1))
        akhir
        jika host == "" atau port < 1 atau port > 65535 maka lempar("host atau port tidak sah") akhir
        milik k = sambung(host, port, detik)
        kirim(k, "GET " + jalan + " HTTP/1.1\r\nHost: " + hp + "\r\nUser-Agent: Loop/0.7\r\nConnection: close\r\n\r\n")
        larik isi_ = _bacaSampaiTutup(k[3], batas_byte)
        tutupKoneksi(k)
        // kepala dan isi
        angka n = panjang(isi_)
        angka p = 0
        selama p + 3 < n dan tidak (isi_[p] == 13 dan isi_[p + 1] == 10 dan isi_[p + 2] == 13 dan isi_[p + 3] == 10) { p += 1 }
        jika p + 3 >= n maka lempar("jawaban http tidak lengkap") akhir
        teks kepala = _ubahHuruf(bytesKeTeks(potongArray(isi_, 0, p)), 65, 90, 32)
        larik badan = potongArray(isi_, p + 4, n - p - 4)
        jika panjang(kepala) < 12 maka lempar("jawaban http tidak sah") akhir
        teks status = potong(kepala, 9, 3)
        jika status == "301" atau status == "302" atau status == "303" atau status == "307" atau status == "308" maka
            angka li = cariTeks(kepala, "\r\nlocation:")
            jika li < 0 maka lempar("pengalihan tanpa location") akhir
            teks asli = bytesKeTeks(potongArray(isi_, 0, p))
            teks lok = potong(asli, li + 11, panjang(asli) - li - 11)
            angka ujung = cariTeks(lok, "\r\n")
            jika ujung >= 0 maka lok = potong(lok, 0, ujung) akhir
            u = trim(lok)
            jika mulaiDengan(u, "/") maka u = "http://" + hp + u akhir
        selain
            jika status != "200" maka lempar("status " + status + " dari " + u) akhir
            jika cariTeks(kepala, "transfer-encoding: chunked") >= 0 maka kembali _lepasChunkByte(badan) akhir
            kembali badan
        akhir
    }
    lempar("terlalu banyak pengalihan")
}

fungsi _bacaSampaiTutup(fd, batas_byte) {
    // semua byte dari soket sampai ditutup lawan, paling banyak batas_byte
    mentah {
        angka64 f = fd
        angka64 bts = batas_byte
        angka64 kap = 65536
        penunjuk<angka8> p = alokasi(kap)
        angka64 n = 0
        angka64 r = 1
        selama r > 0 {
            jika n + 65536 > kap maka
                angka64 kap2 = kap * 2
                penunjuk<angka8> q = alokasi(kap2)
                angka64 i = 0
                selama i < n {
                    q[i] = p[i]
                    i += 1
                }
                bebas(p)
                p = q
                kap = kap2
            akhir
            r = syscall(0, f, p + n, 65536)
            jika r == 0 - 4 maka r = 1 akhir
            jika r > 0 maka n += r akhir
            jika n > bts maka
                bebas(p)
                lempar("jawaban lebih dari " + batas_byte + " byte")
            akhir
        }
        jika r < 0 maka
            bebas(p)
            lempar("koneksi terputus atau waktu habis")
        akhir
        larik h = bungkusLarik(p, n)
        bebas(p)
        kembali h
    }
}

fungsi _lepasChunkByte(b) {
    // Transfer-Encoding: chunked pada larik byte
    larik h = []
    angka n = panjang(b)
    angka p = 0
    selama p < n {
        angka ukuran = 0
        angka digit = 0
        selama p < n {
            angka c = b[p]
            angka v = 0 - 1
            jika c >= 48 dan c <= 57 maka v = c - 48 akhir
            jika c >= 97 dan c <= 102 maka v = c - 87 akhir
            jika c >= 65 dan c <= 70 maka v = c - 55 akhir
            jika v < 0 maka hentikan akhir
            ukuran = ukuran * 16 + v
            digit += 1
            p += 1
        }
        jika digit == 0 atau digit > 12 maka lempar("chunk tidak sah") akhir
        jika ukuran == 0 maka kembali h akhir
        selama p < n dan b[p] != 10 { p += 1 }
        p += 1
        jika p + ukuran > n maka lempar("chunk terpotong") akhir
        untuk x dalam potongArray(b, p, ukuran) { h = _dorong(h, x) }
        p = p + ukuran + 2
    }
    lempar("chunk penutup tidak ada")
}

fungsi tlsPercaya(path) {
    // Percayai juga sertifikat di file PEM ini, mis. CA kantor atau server lokal bertanda tangan sendiri.
    // Mengembalikan jumlah sertifikat yang dimuat.
    _x509MuatToko()
    angka n = _x509Tambah(path)
    jika n == 0 maka lempar("tlsPercaya(): tidak ada sertifikat di '" + path + "'") akhir
    kembali n
}

fungsi tlsSambung(host, port, batas) {
    milik kon = sambung(host, port, batas)
    angka fd = kon[3]
    larik k = []
    coba {
        k = _tlsJabat(fd, host)
    } tangkap {
        _syscall(3, fd)
        lempar("tlsSambung() ke " + host + ":" + port + " gagal: " + e)
    }
    _tlsTabel = _dorong(_tlsTabel, k)
    kon[6] = 1
    kon[2] = _koneksiTampil(host, port, 1, 1)
    kembali kon
}

fungsi kirim(koneksi, data) {
    angka fd = _fdKoneksi(koneksi, "kirim")
    jika _tlsAda(fd) maka
        kembali _tlsKirimData(_tlsCari(fd), data)
    akhir
    teks s = "" + data
    angka galat = 0
    mentah { galat = _soketTulis(fd, alamat(s), panjang(s)) }
    jika galat != 0 maka lempar("kirim() gagal mengirim data") akhir
    kembali panjang(s)
}

// jumlah byte dari terima() terakhir; panjang(teks) berhenti di byte nol, jadi tidak bisa dipakai menghitung
angka _terimaByte = 0

fungsi terima(koneksi, maks) {
    angka batas = 4096
    jika maks != kosong dan maks > 0 maka
        batas = maks
    akhir
    jika batas > 65536 maka
        batas = 65536
    akhir
    angka fd = _fdKoneksi(koneksi, "terima")
    jika _tlsAda(fd) maka
        teks aman = _tlsTerimaData(_tlsCari(fd), batas)
        _terimaByte = _tlsByte
        kembali aman
    akhir
    teks buf = _alokasi(batas + 1)
    angka n = _syscall(0, fd, buf, batas)
    _terimaByte = n
    jika n < 0 maka
        kembali ""
    akhir
    kembali buf
}

fungsi tutupKoneksi(koneksi) {
    jika tipe(koneksi) != "koneksi" maka
        lempar("tutupKoneksi() butuh koneksi")
        kembali kosong
    akhir
    angka fd = koneksi[3]
    jika fd < 0 maka
        kembali kosong
    akhir
    jika _tlsAda(fd) maka
        _tlsTutup(_tlsCari(fd))
        _tlsLepas(fd)
    akhir
    _syscall(3, fd)
    koneksi[3] = 0 - 1
    koneksi[2] = _koneksiTampil(koneksi[4], koneksi[5], koneksi[6], 0)
    kembali kosong
}

fungsi _httpAmbil(url) {
    teks skema = "http"
    teks sisa = url
    angka p = cariTeks(url, "://")
    jika p >= 0 maka
        skema = _ubahHuruf(potong(url, 0, p), 65, 90, 32)
        sisa = potong(url, p + 3, panjang(url))
    akhir
    // skema lain dulu diam-diam dibuka sebagai http biasa, termasuk "HTTPS://"
    jika skema != "http" dan skema != "https" maka lempar("ambil(): url harus diawali http:// atau https://") akhir
    // spasi dan karakter kendali (CR, LF) bisa menyelipkan kepala atau permintaan tambahan
    angka ui = 0
    selama ui < panjang(sisa) {
        angka uk = _baca8(sisa, ui)
        jika uk <= 32 atau uk == 127 maka lempar("ambil(): url berisi spasi atau karakter kendali") akhir
        ui += 1
    }
    angka pagar_ = cariTeks(sisa, "#")
    jika pagar_ >= 0 maka sisa = potong(sisa, 0, pagar_) akhir
    angka garis = cariTeks(sisa, "/")
    teks hostport = sisa
    teks path = "/"
    jika garis >= 0 maka
        hostport = potong(sisa, 0, garis)
        path = potong(sisa, garis, panjang(sisa))
    akhir
    teks host = hostport
    angka port = 80
    jika skema == "https" maka
        port = 443
    akhir
    angka titik = cariTeks(hostport, ":")
    // IPv6 dalam kurung siku: [::1]:8080
    jika mulaiDengan(hostport, "[") maka
        angka tutup = cariTeks(hostport, "]")
        titik = -1
        jika tutup > 0 dan potong(hostport, tutup + 1, 1) == ":" maka titik = tutup + 1 akhir
    akhir
    jika titik >= 0 maka
        host = potong(hostport, 0, titik)
        port = keAngka(potong(hostport, titik + 1, panjang(hostport)))
    akhir
    jika host == "" atau cariTeks(host, "@") >= 0 maka lempar("ambil(): nama host tidak sah") akhir
    jika port < 1 atau port > 65535 atau port != lantai(port) maka lempar("ambil(): port tidak sah") akhir
    milik fd = 0
    jika skema == "https" maka
        fd = tlsSambung(host, port)
    selain
        fd = sambung(host, port)
    akhir
    teks req = "GET " + path + " HTTP/1.1\r\nHost: " + host + "\r\nUser-Agent: Loop/0.6\r\nConnection: close\r\n\r\n"
    kirim(fd, req)
    teks hasil = ""
    angka lagi = 1
    angka byte_ = 0
    selama lagi == 1 {
        teks potongan = terima(fd, 4096)
        byte_ += _terimaByte
        jika _terimaByte <= 0 maka
            lagi = 0
        selain
            hasil = hasil + potongan
        akhir
        // server jahat bisa mengirim tanpa henti; batasnya sama dengan httpMinta()
        jika byte_ > 104857600 maka
            tutupKoneksi(fd)
            lempar("ambil(): jawaban dari " + host + " lebih dari 100 MB")
        akhir
    }
    angka terpotong = 0
    jika skema == "https" maka terpotong = _tlsCari(fd[3])[9] akhir
    tutupKoneksi(fd)
    angka badan = cariTeks(hasil, "\r\n\r\n")
    jika badan >= 0 maka
        teks kepala = _ubahHuruf(potong(hasil, 0, badan), 65, 90, 32)
        teks isi = potong(hasil, badan + 4, panjang(hasil))
        jika cariTeks(kepala, "transfer-encoding: chunked") >= 0 atau cariTeks(kepala, "transfer-encoding:chunked") >= 0 maka
            kembali _lepasChunk(isi)
        akhir
        // panjang isi harus sesuai janji server; kalau kurang, koneksinya putus di tengah
        angka janji = cariTeks(kepala, "\ncontent-length:")
        jika janji >= 0 maka
            janji += 16
            angka harap = 0
            selama janji < panjang(kepala) dan _baca8(kepala, janji) == 32 { janji += 1 }
            selama janji < panjang(kepala) dan _baca8(kepala, janji) >= 48 dan _baca8(kepala, janji) <= 57 {
                harap = harap * 10 + _baca8(kepala, janji) - 48
                janji += 1
            }
            jika byte_ - badan - 4 < harap maka lempar("ambil(): jawaban dari " + host + " terpotong") akhir
        selain
            jika terpotong == 1 maka lempar("ambil(): jawaban dari " + host + " terpotong") akhir
        akhir
        kembali isi
    akhir
    jika terpotong == 1 maka lempar("ambil(): jawaban dari " + host + " terpotong") akhir
    kembali hasil
}

// Transfer-Encoding: chunked -> sambung isi potongan
fungsi _lepasChunk(s) {
    angka n = panjang(s)
    angka p = 0
    teks hasil = ""
    selama p < n {
        angka ukuran = 0
        angka digit = 0
        selama p < n {
            angka k = _baca8(s, p)
            angka v = 0 - 1
            jika k >= 48 dan k <= 57 maka v = k - 48 akhir
            jika k >= 97 dan k <= 102 maka v = k - 87 akhir
            jika k >= 65 dan k <= 70 maka v = k - 55 akhir
            jika v < 0 maka hentikan akhir
            ukuran = ukuran * 16 + v
            digit += 1
            p += 1
        }
        jika digit > 0 dan ukuran == 0 maka kembali hasil akhir
        jika digit == 0 atau digit > 12 maka hentikan akhir
        selama p < n dan _baca8(s, p) != 10 {
            p += 1
        }
        p += 1
        angka sampai = p + ukuran
        jika sampai > n maka hentikan akhir
        hasil = hasil + _irisTeks(s, p, sampai)
        p = sampai + 2
    }
    // potongan penutup berukuran 0 tidak pernah datang
    lempar("ambil(): jawaban terpotong atau berisi data biner")
}

fungsi telusuri(url, kedalaman) {
    jika tipe(url) != "teks" maka
        lempar("telusuri(): argumen pertama harus teks (url)")
        kembali []
    akhir
    jika kedalaman != kosong dan tipe(kedalaman) != "angka" maka
        lempar("telusuri(): kedalaman harus angka")
        kembali []
    akhir
    teks sisa = _httpAmbil(url)
    larik hasil = []
    selama benar {
        angka idx = cariTeks(sisa, "href=")
        jika idx < 0 maka
            hentikan
        akhir
        sisa = potong(sisa, idx + 5, panjang(sisa))
        jika panjang(sisa) == 0 maka
            hentikan
        akhir
        teks kutip = karakter(sisa, 0)
        jika kutip != "\"" dan kutip != "'" maka
            lewati
        akhir
        sisa = potong(sisa, 1, panjang(sisa))
        angka akhirK = cariTeks(sisa, kutip)
        jika akhirK < 0 maka
            hentikan
        akhir
        jika akhirK > 0 maka
            hasil = _dorong(hasil, potong(sisa, 0, akhirK))
        akhir
        sisa = potong(sisa, akhirK + 1, panjang(sisa))
    }
    kembali hasil
}
