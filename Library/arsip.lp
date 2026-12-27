// Library/arsip.lp: membuka arsip .tar.gz, .tar, dan .gz. Pakai dengan: pakai arsip
//
//   tarGzBuka("rilis.tar.gz", "folder")    keluarkan isinya, hasilnya daftar path yang ditulis
//   gzipBuka("data.gz", "data")            buka satu berkas gzip
//   tarBuka("arsip.tar", "folder")
//
// Isi arsip tidak pernah ditulis di luar folder tujuan: path mutlak, "..", dan tautan simbolik dilewati.
// Tautan simbolik yang sudah ada di folder tujuan juga tidak diikuti.
// Satu berkas gzip paling besar 4 GB setelah dibuka; arsipBatas(n) menurunkannya, misalnya untuk
// arsip dari internet, supaya berkas kecil yang mengaku besar tidak menghabiskan memori.

angka _ARSIP_BATAS = 4294967295

fungsi arsipBatas(n) {
    // ukuran terbesar (byte) isi gzip setelah dibuka
    jika tipe(n) != "angka" atau n < 1 atau n > 4294967295 maka lempar("arsipBatas(): 1 sampai 4294967295 byte") akhir
    _ARSIP_BATAS = lantai(n)
    kembali _ARSIP_BATAS
}

fungsi _arsipBaca(path) {
    // [alamat, panjang] isi berkas di memori; bebaskan dengan _arsipBebas
    mentah {
        angka64 fd = syscall(2, path, 0, 0)
        jika fd < 0 maka lempar("arsip: tidak bisa membuka '" + path + "'") akhir
        penunjuk<angka64> st = alokasi(144)
        syscall(5, fd, st)
        angka64 n = st[6]
        bebas(st)
        penunjuk<angka8> p = alokasi(n + 16)
        angka64 i = 0
        selama i < n {
            angka64 r = syscall(0, fd, p + i, n - i)
            jika r <= 0 dan r != 0 - 4 maka
                syscall(3, fd)
                bebas(p)
                lempar("arsip: gagal membaca '" + path + "'")
            akhir
            jika r > 0 maka i += r akhir
        }
        syscall(3, fd)
        angka a = alamat(p)
        angka hn = n
        kembali [a, hn]
    }
}

fungsi _arsipBebas(b) {
    mentah {
        angka64 a = b[0]
        penunjuk<angka8> p = a
        bebas(p)
    }
}

fungsi _arsipTulis(path, alamat_, n, mode) {
    // tulis n byte dari alamat_ ke berkas baru
    mentah {
        angka64 m = mode
        angka64 fd = syscall(2, path, 577 + 524288 + 131072, m)
        jika fd < 0 maka lempar("arsip: tidak bisa menulis '" + path + "'") akhir
        angka64 a = alamat_
        angka64 sisa = n
        selama sisa > 0 {
            angka64 r = syscall(1, fd, a, sisa)
            jika r <= 0 dan r != 0 - 4 maka
                syscall(3, fd)
                lempar("arsip: gagal menulis '" + path + "' (disk penuh?)")
            akhir
            jika r > 0 maka
                a += r
                sisa -= r
            akhir
        }
        syscall(3, fd)
    }
}

// DEFLATE (RFC 1951). Keadaan: [masuk, panjang masuk, posisi, bit, banyak bit, keluar, kapasitas, terisi, galat]

tak_aman fungsi _ifBit(penunjuk<angka64> st, angka64 n) -> angka64 {
    angka64 buf = st[3]
    angka64 cnt = st[4]
    selama cnt < n {
        angka64 pos = st[2]
        jika pos >= st[1] maka
            st[8] = 1
            kembali 0
        akhir
        penunjuk<angka8> src = st[0]
        angka64 b = src[pos]
        st[2] = pos + 1
        buf = bitOR(buf, bitKiri(b, cnt))
        cnt += 8
    }
    st[3] = bitKanan(buf, n)
    st[4] = cnt - n
    kembali bitAND(buf, bitKiri(1, n) - 1)
}

tak_aman fungsi _ifBuat(penunjuk<angka16> h, penunjuk<angka16> pj, angka64 n) {
    // tabel Huffman: 16 hitungan per panjang kode, lalu simbol urut kodenya
    angka64 i = 0
    selama i < 16 {
        h[i] = 0
        i += 1
    }
    i = 0
    selama i < n {
        angka64 l = pj[i]
        h[l] = h[l] + 1
        i += 1
    }
    penunjuk<angka16> offs = alokasi(40)
    offs[1] = 0
    i = 1
    selama i < 15 {
        offs[i + 1] = offs[i] + h[i]
        i += 1
    }
    i = 0
    selama i < n {
        angka64 l2 = pj[i]
        jika l2 != 0 maka
            h[16 + offs[l2]] = i
            offs[l2] = offs[l2] + 1
        akhir
        i += 1
    }
    bebas(offs)
}

tak_aman fungsi _ifDekode(penunjuk<angka64> st, penunjuk<angka16> h) -> angka64 {
    angka64 kode = 0
    angka64 pertama = 0
    angka64 indeks = 0
    angka64 len = 1
    selama len <= 15 {
        kode = bitOR(kode, _ifBit(st, 1))
        angka64 hitung = h[len]
        jika kode - hitung < pertama maka kembali h[16 + indeks + kode - pertama] akhir
        indeks += hitung
        pertama = bitKiri(pertama + hitung, 1)
        kode = bitKiri(kode, 1)
        len += 1
    }
    st[8] = 1
    kembali 0 - 1
}

tak_aman fungsi _ifKode(penunjuk<angka64> st, penunjuk<angka16> hp, penunjuk<angka16> hj, penunjuk<angka16> t) {
    // t: dasar panjang (29), tambahan panjang (29), dasar jarak (30), tambahan jarak (30)
    penunjuk<angka8> out = st[5]
    selama st[8] == 0 {
        angka64 sym = _ifDekode(st, hp)
        jika st[8] != 0 maka kembali 0 akhir
        angka64 pos = st[7]
        jika sym < 256 maka
            jika pos >= st[6] maka
                st[8] = 2
                kembali 0
            akhir
            out[pos] = sym
            st[7] = pos + 1
        selain
            jika sym == 256 maka kembali 0 akhir
            sym -= 257
            jika sym >= 29 maka
                st[8] = 3
                kembali 0
            akhir
            angka64 len = t[sym] + _ifBit(st, t[29 + sym])
            angka64 ds = _ifDekode(st, hj)
            jika ds < 0 atau ds >= 30 maka
                st[8] = 3
                kembali 0
            akhir
            angka64 jarak = t[58 + ds] + _ifBit(st, t[88 + ds])
            jika jarak > pos atau pos + len > st[6] maka
                st[8] = 4
                kembali 0
            akhir
            angka64 i = 0
            selama i < len {
                out[pos + i] = out[pos + i - jarak]
                i += 1
            }
            st[7] = pos + len
        akhir
    }
}

tak_aman fungsi _inflateDengan(penunjuk<angka64> st, penunjuk<angka16> t, penunjuk<angka16> urutan) -> angka64 {
    // 0 bila berhasil, selain itu kode galat. urutan: urutan panjang kode untuk blok dinamis
    penunjuk<angka16> hp = alokasi(640)
    penunjuk<angka16> hj = alokasi(640)
    penunjuk<angka16> pj = alokasi(700)
    angka64 terakhir = 0
    selama terakhir == 0 dan st[8] == 0 {
        terakhir = _ifBit(st, 1)
        angka64 jenis = _ifBit(st, 2)
        angka64 i = 0
        jika jenis == 0 maka
            // tersimpan apa adanya: mulai di batas byte
            st[3] = 0
            st[4] = 0
            angka64 pos = st[2]
            jika pos + 4 > st[1] maka
                st[8] = 1
            selain
                penunjuk<angka8> src = st[0]
                angka64 n = src[pos] + src[pos + 1] * 256
                angka64 nn = src[pos + 2] + src[pos + 3] * 256
                jika n + nn != 65535 atau pos + 4 + n > st[1] atau st[7] + n > st[6] maka
                    st[8] = 5
                selain
                    penunjuk<angka8> out = st[5]
                    selama i < n {
                        out[st[7] + i] = src[pos + 4 + i]
                        i += 1
                    }
                    st[7] = st[7] + n
                    st[2] = pos + 4 + n
                akhir
            akhir
        akhir
        jika jenis == 1 maka
            selama i < 288 {
                pj[i] = 8
                jika i >= 144 dan i < 256 maka pj[i] = 9 akhir
                jika i >= 256 dan i < 280 maka pj[i] = 7 akhir
                i += 1
            }
            _ifBuat(hp, pj, 288)
            i = 0
            selama i < 30 {
                pj[i] = 5
                i += 1
            }
            _ifBuat(hj, pj, 30)
            _ifKode(st, hp, hj, t)
        akhir
        jika jenis == 2 maka
            angka64 nlit = _ifBit(st, 5) + 257
            angka64 ndist = _ifBit(st, 5) + 1
            angka64 ncode = _ifBit(st, 4) + 4
            jika nlit > 286 atau ndist > 30 maka st[8] = 6 akhir
            angka64 k = 0
            selama k < 19 {
                pj[k] = 0
                k += 1
            }
            k = 0
            selama k < ncode {
                pj[urutan[k]] = _ifBit(st, 3)
                k += 1
            }
            _ifBuat(hj, pj, 19)
            i = 0
            selama i < nlit + ndist dan st[8] == 0 {
                angka64 sym = _ifDekode(st, hj)
                jika sym < 16 maka
                    pj[i] = sym
                    i += 1
                selain
                    angka64 ulangi = 0
                    angka64 isi_ = 0
                    jika sym == 16 maka
                        jika i == 0 maka st[8] = 6 akhir
                        isi_ = pj[i - 1]
                        ulangi = 3 + _ifBit(st, 2)
                    akhir
                    jika sym == 17 maka ulangi = 3 + _ifBit(st, 3) akhir
                    jika sym == 18 maka ulangi = 11 + _ifBit(st, 7) akhir
                    jika sym > 18 atau i + ulangi > nlit + ndist maka st[8] = 6 akhir
                    selama ulangi > 0 dan st[8] == 0 {
                        pj[i] = isi_
                        i += 1
                        ulangi -= 1
                    }
                akhir
            }
            jika st[8] == 0 maka
                _ifBuat(hp, pj, nlit)
                _ifBuat(hj, pj + nlit, ndist)
                _ifKode(st, hp, hj, t)
            akhir
        akhir
        jika jenis == 3 maka st[8] = 7 akhir
    }
    bebas(hp)
    bebas(hj)
    bebas(pj)
    kembali st[8]
}

tak_aman fungsi _crc32(angka64 a, angka64 n) -> angka64 {
    penunjuk<angka32> t = alokasi(1024)
    angka64 i = 0
    angka32 c = 0
    selama i < 256 {
        c = i
        angka64 k = 0
        selama k < 8 {
            jika bitAND(c, 1) == 1 maka c = bitXOR(bitKanan(c, 1), 0xedb88320) selain c = bitKanan(c, 1) akhir
            k += 1
        }
        t[i] = c
        i += 1
    }
    penunjuk<angka8> p = a
    c = 0xffffffff
    i = 0
    selama i < n {
        c = bitXOR(t[bitAND(bitXOR(c, p[i]), 255)], bitKanan(c, 8))
        i += 1
    }
    bebas(t)
    kembali bitXOR(c, 0xffffffff)
}

fungsi _gunzipMemori(b) {
    // isi gzip di memori -> [alamat, panjang] hasilnya
    angka n = b[1]
    jika n < 18 maka lempar("arsip: bukan berkas gzip") akhir
    larik t_isi = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258,
        0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0,
        1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577,
        0, 0, 0, 0, 1, 1, 2, 2, 3, 3, 4, 4, 5, 5, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 12, 12, 13, 13]
    larik urutan = [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15]
    angka bts = _ARSIP_BATAS
    mentah {
        angka64 a = b[0]
        angka64 nb = n
        penunjuk<angka8> p = a
        jika p[0] != 31 atau p[1] != 139 atau p[2] != 8 maka lempar("arsip: bukan berkas gzip") akhir
        angka64 flg = p[3]
        angka64 pos = 10
        jika bitAND(flg, 4) != 0 maka pos = pos + 2 + p[pos] + p[pos + 1] * 256 akhir
        jika bitAND(flg, 8) != 0 maka
            selama pos < nb dan p[pos] != 0 { pos += 1 }
            pos += 1
        akhir
        jika bitAND(flg, 16) != 0 maka
            selama pos < nb dan p[pos] != 0 { pos += 1 }
            pos += 1
        akhir
        jika bitAND(flg, 2) != 0 maka pos += 2 akhir
        jika pos + 8 > nb maka lempar("arsip: berkas gzip terpotong") akhir
        angka64 ukuran = p[nb - 4] + p[nb - 3] * 256 + p[nb - 2] * 65536 + p[nb - 1] * 16777216
        angka64 crc = p[nb - 8] + p[nb - 7] * 256 + p[nb - 6] * 65536 + p[nb - 5] * 16777216
        angka64 batas_ = bts
        jika ukuran > batas_ maka lempar("arsip: isi gzip lebih besar dari batas " + bts + " byte") akhir
        penunjuk<angka16> t = alokasi(260)
        angka64 i = 0
        untuk v dalam t_isi {
            t[i] = v
            i += 1
        }
        penunjuk<angka64> st = alokasi(80)
        penunjuk<angka8> keluar_ = alokasi(ukuran + 16)
        st[0] = a + pos
        st[1] = nb - 8 - pos
        st[5] = alamat(keluar_)
        st[6] = ukuran
        penunjuk<angka16> u = alokasi(40)
        i = 0
        untuk v2 dalam urutan {
            u[i] = v2
            i += 1
        }
        angka64 galat = _inflateDengan(st, t, u)
        angka64 terisi = st[7]
        bebas(st)
        bebas(t)
        bebas(u)
        jika galat != 0 atau terisi != ukuran maka
            bebas(keluar_)
            angka hg = galat
            lempar("arsip: isi gzip rusak (kode " + hg + ")")
        akhir
        jika _crc32(alamat(keluar_), ukuran) != crc maka
            bebas(keluar_)
            lempar("arsip: isi gzip rusak (CRC tidak cocok)")
        akhir
        angka ha = alamat(keluar_)
        angka hn = ukuran
        kembali [ha, hn]
    }
}

fungsi gzipBuka(path, tujuan) {
    // buka berkas gzip ke berkas tujuan -> jumlah byte hasilnya
    larik b = _arsipBaca(path)
    milik h = kosong
    coba {
        h = _gunzipMemori(b)
    } tangkap {
        _arsipBebas(b)
        lempar(e)
    }
    _arsipBebas(b)
    _arsipTulis(tujuan, h[0], h[1], 420)
    _arsipBebas(h)
    kembali h[1]
}

fungsi _tarOktal(a, n) {
    // bilangan oktal di header tar
    mentah {
        angka64 x = a
        angka64 m = n
        penunjuk<angka8> p = x
        angka64 v = 0
        angka64 i = 0
        selama i < m dan (p[i] == 32 atau p[i] == 0) { i += 1 }
        selama i < m dan p[i] >= 48 dan p[i] <= 55 {
            v = v * 8 + p[i] - 48
            i += 1
        }
        angka hv = v
        kembali hv
    }
}

fungsi _tarTeks(a, n) {
    mentah {
        angka64 x = a
        angka64 m = n
        penunjuk<angka8> p = x
        teks h = bungkusTeks(p, m)
        kembali h
    }
}

fungsi _tarAman(nama) {
    // path relatif tanpa ".." dan tanpa bagian kosong
    jika nama == "" atau mulaiDengan(nama, "/") maka kembali salah akhir
    untuk b dalam pisah(nama, "/") {
        jika b == ".." maka kembali salah akhir
    }
    kembali benar
}

fungsi _folderBuatSemua(path) {
    teks jalan = ""
    untuk b dalam pisah(path, "/") {
        jika b != "" maka
            jalan = jalan + b + "/"
            _syscall(83, jalan, 493)
        akhir
    }
}

fungsi _tarMemori(b, folder) {
    // keluarkan tar dari memori ke folder -> path yang ditulis
    jika folder == "" maka folder = "." akhir
    jika tidak akhiriDengan(folder, "/") maka folder = folder + "/" akhir
    _folderBuatSemua(folder)
    larik hasil = []
    angka pos = 0
    teks nama_pax = ""
    selama pos + 512 <= b[1] {
        angka h = b[0] + pos
        teks nama = _tarTeks(h, 100)
        jika nama == "" maka hentikan akhir
        angka ukuran = _tarOktal(h + 124, 12)
        teks jenis = _tarTeks(h + 156, 1)
        teks awalan = ""
        jika _tarTeks(h + 257, 5) == "ustar" maka awalan = _tarTeks(h + 345, 155) akhir
        jika awalan != "" maka nama = awalan + "/" + nama akhir
        angka mode = bitAND(_tarOktal(h + 100, 8), 493)
        jika mode == 0 maka mode = 420 akhir
        angka isi_ = pos + 512
        jika isi_ + ukuran > b[1] maka lempar("arsip: berkas tar terpotong") akhir
        jika jenis == "L" maka
            // GNU: nama panjang untuk berkas berikutnya
            nama_pax = _tarTeks(b[0] + isi_, ukuran)
        akhir
        jika jenis == "x" maka
            // header pax: path panjang untuk berkas berikutnya
            untuk baris dalam pisah(_tarTeks(b[0] + isi_, ukuran), "\n") {
                angka sp = cariTeks(baris, " path=")
                jika sp >= 0 maka nama_pax = potong(baris, sp + 6, panjang(baris)) akhir
            }
        akhir
        jika jenis != "x" dan jenis != "L" dan jenis != "K" dan jenis != "g" maka
            jika nama_pax != "" maka nama = nama_pax akhir
            nama_pax = ""
            jika (jenis == "0" atau jenis == "" atau jenis == "7") dan _tarAman(nama) maka
                angka garis = -1
                angka i = 0
                selama i < panjang(nama) {
                    jika karakter(nama, i) == "/" maka garis = i akhir
                    i += 1
                }
                jika garis > 0 maka _folderBuatSemua(folder + potong(nama, 0, garis)) akhir
                _arsipTulis(folder + nama, b[0] + isi_, ukuran, mode)
                hasil = tambah(hasil, nama)
            akhir
            jika jenis == "5" dan _tarAman(nama) maka _folderBuatSemua(folder + nama) akhir
        akhir
        pos = isi_ + lantai((ukuran + 511) / 512) * 512
    }
    kembali hasil
}

fungsi tarBuka(path, folder) {
    larik b = _arsipBaca(path)
    milik h = kosong
    milik galat = kosong
    coba { h = _tarMemori(b, folder) } tangkap { galat = e }
    _arsipBebas(b)
    jika galat != kosong maka lempar(galat) akhir
    kembali h
}

fungsi tarGzBuka(path, folder) {
    larik b = _arsipBaca(path)
    milik t = kosong
    coba {
        t = _gunzipMemori(b)
    } tangkap {
        _arsipBebas(b)
        lempar(e)
    }
    _arsipBebas(b)
    milik h = kosong
    milik galat = kosong
    coba { h = _tarMemori(t, folder) } tangkap { galat = e }
    _arsipBebas(t)
    jika galat != kosong maka lempar(galat) akhir
    kembali h
}
