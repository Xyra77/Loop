// Library/gambar.lp: gambar dan video: JPEG/PPM/PGM/BMP, Y4M, filter, tepi, blob, deteksi gerak. Pakai dengan: pakai gambar
//
// Gambar adalah tensor angka8 berbentuk [tinggi, lebar, kanal] (kanal 1 abu-abu atau 3 RGB), jadi bisa langsung
// diolah fungsi tensor dan diubah menjadi masukan model dengan gambarKeTensor().
//   milik g = gambarBaca("foto.ppm")
//   milik abu = gambarAbu(g)
//   milik tepi = gambarSobel(gambarBlur(abu, 1.4))
//   gambarSimpan(gambarAmbang(tepi, gambarOtsu(tepi)), "tepi.pgm")
//   untuk b dalam gambarBlob(biner, 50) { gambarKotak(g, b, [255, 0, 0]) }
// Gambar dibebaskan dengan tensorBebas(), seperti tensor lain.
pakai tensor
pakai matematika
pakai struktur

fungsi _gbInfo(g, nama) {
    // [alamat, tinggi, lebar, kanal]
    larik i = _tsInfo(g, nama)
    jika i[2] != 1 atau i[3] != 3 maka lempar(nama + ": butuh gambar (tensor angka8 [tinggi, lebar, kanal])") akhir
    jika i[4][2] != 1 dan i[4][2] != 3 maka lempar(nama + ": kanal gambar harus 1 atau 3") akhir
    kembali [i[0], i[4][0], i[4][1], i[4][2]]
}

fungsi gambarBuat(lebar, tinggi, kanal) {
    // gambar hitam; kanal 1 (abu-abu) atau 3 (RGB)
    jika kanal == kosong maka kanal = 3 akhir
    jika kanal != 1 dan kanal != 3 maka lempar("gambarBuat(): kanal harus 1 atau 3") akhir
    kembali tensorBuat8([tinggi, lebar, kanal])
}

fungsi gambarLebar(g) { kembali _gbInfo(g, "gambarLebar()")[2] }
fungsi gambarTinggi(g) { kembali _gbInfo(g, "gambarTinggi()")[1] }
fungsi gambarKanal(g) { kembali _gbInfo(g, "gambarKanal()")[3] }

fungsi gambarPiksel(g, x, y) {
    // nilai piksel: angka untuk abu-abu, [r, g, b] untuk RGB
    larik i = _gbInfo(g, "gambarPiksel()")
    jika x != lantai(x) atau y != lantai(y) atau x < 0 atau y < 0 atau x >= i[2] atau y >= i[1] maka lempar("gambarPiksel(): (" + x + ", " + y + ") di luar gambar " + i[2] + "x" + i[1]) akhir
    angka awal = (y * i[2] + x) * i[3]
    jika i[3] == 1 maka kembali tensorAmbil(g, awal) akhir
    kembali [tensorAmbil(g, awal), tensorAmbil(g, awal + 1), tensorAmbil(g, awal + 2)]
}

fungsi gambarTulisPiksel(g, x, y, warna) {
    larik i = _gbInfo(g, "gambarTulisPiksel()")
    jika x != lantai(x) atau y != lantai(y) atau x < 0 atau y < 0 atau x >= i[2] atau y >= i[1] maka lempar("gambarTulisPiksel(): (" + x + ", " + y + ") di luar gambar") akhir
    angka awal = (y * i[2] + x) * i[3]
    larik w = _gbWarna(warna, i[3], "gambarTulisPiksel()")
    angka c = 0
    selama c < i[3] {
        tensorTulis(g, awal + c, w[c])
        c += 1
    }
}

fungsi _gbWarna(warna, kanal, nama) {
    larik w = []
    jika tipe(warna) == "angka" maka
        ulang kanal { w = _dorong(w, warna) }
    selain
        jika tipe(warna) != "larik" maka lempar(nama + ": warna harus angka atau [r, g, b]") akhir
        jika kanal == 1 dan panjang(warna) == 3 maka
            w = [lantai((warna[0] * 77 + warna[1] * 150 + warna[2] * 29) / 256)]
        selain
            w = warna
        akhir
    akhir
    jika panjang(w) != kanal maka lempar(nama + ": warna harus berisi " + kanal + " angka") akhir
    untuk v dalam w {
        jika tipe(v) != "angka" atau v != lantai(v) atau v < 0 atau v > 255 maka lempar(nama + ": nilai warna harus 0 sampai 255") akhir
    }
    kembali w
}

// berkas

fungsi _gbBacaSemua(jalur, nama) {
    // isi berkas di memori: [alamat, ukuran]; bebaskan dengan _tsBebasAlamat
    angka a = 0
    angka n = 0
    mentah {
        angka64 fd = syscall(2, jalur, 0, 0)
        jika fd < 0 maka lempar(nama + ": tidak bisa membuka " + jalur) akhir
        angka64 uk = syscall(8, fd, 0, 2)
        syscall(8, fd, 0, 0)
        jika uk < 1 atau uk > 4294967296 maka
            syscall(3, fd)
            lempar(nama + ": " + jalur + " kosong atau terlalu besar")
        akhir
        penunjuk<angka8> buf = alokasi(uk + 16)
        angka64 dapat = 0
        selama dapat < uk {
            angka64 r = syscall(0, fd, alamat(buf) + dapat, uk - dapat)
            jika r <= 0 maka
                syscall(3, fd)
                bebas(buf)
                lempar(nama + ": gagal membaca " + jalur)
            akhir
            dapat = dapat + r
        }
        syscall(3, fd)
        angka64 ab = alamat(buf)
        a = ab
        n = uk
    }
    kembali [a, n]
}

fungsi _gbByte(a, i) {
    mentah {
        angka64 aa = a
        angka64 ii = i
        penunjuk<angka8> p = aa
        angka64 v = p[ii]
        angka h = v
        kembali h
    }
}

// baca bilangan teks kepala PPM/PGM/Y4M, melewati spasi dan komentar #: [nilai, posisi sesudahnya]
fungsi _gbAngkaKepala(a, n, pos, nama) {
    selama pos < n {
        angka c = _gbByte(a, pos)
        jika c == 35 maka
            selama pos < n dan _gbByte(a, pos) != 10 { pos += 1 }
        selain jika c == 32 atau c == 9 atau c == 10 atau c == 13 maka
            pos += 1
        selain
            hentikan
        akhir akhir
    }
    angka v = 0
    angka digit = 0
    selama pos < n {
        angka c2 = _gbByte(a, pos)
        jika c2 < 48 atau c2 > 57 maka hentikan akhir
        v = v * 10 + c2 - 48
        digit += 1
        jika v > 100000000 maka lempar(nama + ": kepala gambar rusak") akhir
        pos += 1
    }
    jika digit == 0 maka lempar(nama + ": kepala gambar rusak") akhir
    kembali [v, pos]
}

fungsi gambarBaca(jalur) {
    // baca PPM (P6), PGM (P5), BMP 24/32 bit, atau JPEG baseline (.jpg); ffmpeg, GIMP, dan OpenCV bisa membuatnya
    larik f = _gbBacaSemua(jalur, "gambarBaca()")
    angka a = f[0]
    angka n = f[1]
    milik g = kosong
    jika n > 3 dan _gbByte(a, 0) == 255 dan _gbByte(a, 1) == 216 dan _gbByte(a, 2) == 255 maka
        coba { g = _gbDekodeJpeg(a, n, jalur, 0) } tangkap {
            _tsBebasAlamat(a)
            lempar(e)
        }
        _tsBebasAlamat(a)
        kembali g
    akhir
    jika n > 54 dan _gbByte(a, 0) == 66 dan _gbByte(a, 1) == 77 maka
        coba { g = _gbBacaBmp(a, n, jalur) } tangkap {
            _tsBebasAlamat(a)
            lempar(e)
        }
        _tsBebasAlamat(a)
        kembali g
    akhir
    coba {
        jika n < 3 atau _gbByte(a, 0) != 80 atau (_gbByte(a, 1) != 54 dan _gbByte(a, 1) != 53) maka lempar("gambarBaca(): " + jalur + " bukan PPM (P6) atau PGM (P5)") akhir
        angka kanal = 3
        jika _gbByte(a, 1) == 53 maka kanal = 1 akhir
        larik v1 = _gbAngkaKepala(a, n, 2, "gambarBaca()")
        larik v2 = _gbAngkaKepala(a, n, v1[1], "gambarBaca()")
        larik v3 = _gbAngkaKepala(a, n, v2[1], "gambarBaca()")
        angka lebar = v1[0]
        angka tinggi = v2[0]
        jika v3[0] != 255 maka lempar("gambarBaca(): hanya gambar 8 bit (nilai maksimum 255)") akhir
        jika lebar < 1 atau tinggi < 1 maka lempar("gambarBaca(): ukuran gambar rusak") akhir
        angka mulai = v3[1] + 1
        angka perlu = lebar * tinggi * kanal
        jika mulai + perlu > n maka lempar("gambarBaca(): " + jalur + " terpotong") akhir
        g = gambarBuat(lebar, tinggi, kanal)
        _tsSalinIsi([a + mulai, perlu, 1], _tsInfo(g, "gambarBaca()"))
    } tangkap {
        _tsBebasAlamat(a)
        lempar(e)
    }
    _tsBebasAlamat(a)
    kembali g
}

fungsi _gbTulisBerkas(jalur, kepala, a, n, nama) {
    mentah {
        angka64 fd = syscall(2, jalur, 577, 420)
        jika fd < 0 maka lempar(nama + ": tidak bisa menulis " + jalur) akhir
        angka64 nk = panjang(kepala)
        angka64 r1 = syscall(1, fd, kepala, nk)
        angka64 aa = a
        angka64 nn = n
        angka64 tulis = 0
        selama tulis < nn {
            angka64 r = syscall(1, fd, aa + tulis, nn - tulis)
            jika r <= 0 maka
                syscall(3, fd)
                lempar(nama + ": gagal menulis " + jalur)
            akhir
            tulis = tulis + r
        }
        syscall(3, fd)
        jika r1 != nk maka lempar(nama + ": gagal menulis " + jalur) akhir
    }
}

tak_aman fungsi _pngCrc(angka64 addr, angka64 n) -> angka64 {
    penunjuk<angka8> p = addr
    angka64 crc = 4294967295
    angka64 i = 0
    selama i < n {
        crc = bitXOR(crc, p[i])
        angka64 k = 0
        selama k < 8 {
            angka64 bit = bitAND(crc, 1)
            crc = bitKanan(crc, 1)
            jika bit == 1 maka crc = bitXOR(crc, 3988292384) akhir
            k += 1
        }
        i += 1
    }
    kembali bitXOR(crc, 4294967295)
}

tak_aman fungsi _pngAdler(angka64 addr, angka64 n) -> angka64 {
    penunjuk<angka8> p = addr
    angka64 a = 1
    angka64 b = 0
    angka64 i = 0
    selama i < n {
        a = a + p[i]
        jika a >= 65521 maka a = a - 65521 akhir
        b = b + a
        jika b >= 65521 maka b = b - 65521 akhir
        i += 1
    }
    kembali bitOR(bitKiri(b, 16), a)
}

// simpan PNG (bit depth 8, abu-abu atau RGB). DEFLATE blok tersimpan (belum terkompres)
fungsi _gbSimpanPng(g, jalur) {
    larik info = _gbInfo(g, "gambarSimpan()")
    angka src = info[0]
    angka t = info[1]
    angka l = info[2]
    angka ch = info[3]
    angka ct = 2
    jika ch == 1 maka ct = 0 akhir
    jika ch == 4 maka ct = 6 akhir
    angka stride = l * ch
    angka rawn = t * (1 + stride)
    milik rawbuf = tensorBuat8([rawn])
    angka rawa = _tsInfo(rawbuf, "gambarSimpan()")[0]
    mentah {
        angka64 sa = src
        angka64 ra = rawa
        angka64 st = stride
        angka64 tt = t
        penunjuk<angka8> sp = sa
        penunjuk<angka8> rp = ra
        angka64 y = 0
        selama y < tt {
            angka64 ro = y * (1 + st)
            rp[ro] = 0
            angka64 x = 0
            selama x < st {
                rp[ro + 1 + x] = sp[y * st + x]
                x += 1
            }
            y += 1
        }
    }
    angka nblk = lantai((rawn + 65534) / 65535)
    jika nblk == 0 maka nblk = 1 akhir
    angka zlibn = 2 + 5 * nblk + rawn + 4
    angka total = 8 + 25 + 12 + zlibn + 12
    milik buf = tensorBuat8([total])
    angka ba = _tsInfo(buf, "gambarSimpan()")[0]
    mentah {
        angka64 baa = ba
        angka64 raa = rawa
        angka64 rn = rawn
        angka64 zl = zlibn
        angka64 ww = l
        angka64 hh = t
        angka64 cty = ct
        penunjuk<angka8> q = baa
        q[0] = 137 q[1] = 80 q[2] = 78 q[3] = 71 q[4] = 13 q[5] = 10 q[6] = 26 q[7] = 10
        angka64 pos = 8
        q[pos] = 0 q[pos + 1] = 0 q[pos + 2] = 0 q[pos + 3] = 13
        pos = pos + 4
        angka64 ih = pos
        q[pos] = 73 q[pos + 1] = 72 q[pos + 2] = 68 q[pos + 3] = 82
        pos = pos + 4
        q[pos] = bitAND(bitKanan(ww, 24), 255) q[pos + 1] = bitAND(bitKanan(ww, 16), 255) q[pos + 2] = bitAND(bitKanan(ww, 8), 255) q[pos + 3] = bitAND(ww, 255)
        pos = pos + 4
        q[pos] = bitAND(bitKanan(hh, 24), 255) q[pos + 1] = bitAND(bitKanan(hh, 16), 255) q[pos + 2] = bitAND(bitKanan(hh, 8), 255) q[pos + 3] = bitAND(hh, 255)
        pos = pos + 4
        q[pos] = 8 q[pos + 1] = cty q[pos + 2] = 0 q[pos + 3] = 0 q[pos + 4] = 0
        pos = pos + 5
        angka64 c1 = _pngCrc(baa + ih, pos - ih)
        q[pos] = bitAND(bitKanan(c1, 24), 255) q[pos + 1] = bitAND(bitKanan(c1, 16), 255) q[pos + 2] = bitAND(bitKanan(c1, 8), 255) q[pos + 3] = bitAND(c1, 255)
        pos = pos + 4
        q[pos] = bitAND(bitKanan(zl, 24), 255) q[pos + 1] = bitAND(bitKanan(zl, 16), 255) q[pos + 2] = bitAND(bitKanan(zl, 8), 255) q[pos + 3] = bitAND(zl, 255)
        pos = pos + 4
        angka64 id = pos
        q[pos] = 73 q[pos + 1] = 68 q[pos + 2] = 65 q[pos + 3] = 84
        pos = pos + 4
        q[pos] = 120 q[pos + 1] = 1
        pos = pos + 2
        penunjuk<angka8> rp2 = raa
        angka64 off = 0
        selama off < rn {
            angka64 len = rn - off
            jika len > 65535 maka len = 65535 akhir
            angka64 last = 0
            jika off + len >= rn maka last = 1 akhir
            q[pos] = last
            pos = pos + 1
            q[pos] = bitAND(len, 255) q[pos + 1] = bitAND(bitKanan(len, 8), 255)
            pos = pos + 2
            angka64 nlen = bitXOR(len, 65535)
            q[pos] = bitAND(nlen, 255) q[pos + 1] = bitAND(bitKanan(nlen, 8), 255)
            pos = pos + 2
            angka64 j = 0
            selama j < len {
                q[pos + j] = rp2[off + j]
                j += 1
            }
            pos = pos + len
            off = off + len
        }
        angka64 ad = _pngAdler(raa, rn)
        q[pos] = bitAND(bitKanan(ad, 24), 255) q[pos + 1] = bitAND(bitKanan(ad, 16), 255) q[pos + 2] = bitAND(bitKanan(ad, 8), 255) q[pos + 3] = bitAND(ad, 255)
        pos = pos + 4
        angka64 c2 = _pngCrc(baa + id, pos - id)
        q[pos] = bitAND(bitKanan(c2, 24), 255) q[pos + 1] = bitAND(bitKanan(c2, 16), 255) q[pos + 2] = bitAND(bitKanan(c2, 8), 255) q[pos + 3] = bitAND(c2, 255)
        pos = pos + 4
        q[pos] = 0 q[pos + 1] = 0 q[pos + 2] = 0 q[pos + 3] = 0
        pos = pos + 4
        angka64 ie = pos
        q[pos] = 73 q[pos + 1] = 69 q[pos + 2] = 78 q[pos + 3] = 68
        pos = pos + 4
        angka64 c3 = _pngCrc(baa + ie, 4)
        q[pos] = bitAND(bitKanan(c3, 24), 255) q[pos + 1] = bitAND(bitKanan(c3, 16), 255) q[pos + 2] = bitAND(bitKanan(c3, 8), 255) q[pos + 3] = bitAND(c3, 255)
        pos = pos + 4
    }
    _gbTulisBerkas(jalur, "", ba, total, "gambarSimpan()")
    tensorBebas(buf)
    tensorBebas(rawbuf)
}

// Encoder JPEG baseline
fungsi _jeTabel() {
    kembali [[0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5, 12, 19, 26, 33, 40, 48, 41, 34, 27, 20, 13, 6, 7, 14, 21, 28, 35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23, 30, 37, 44, 51, 58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63], [16, 11, 10, 16, 24, 40, 51, 61, 12, 12, 14, 19, 26, 58, 60, 55, 14, 13, 16, 24, 40, 57, 69, 56, 14, 17, 22, 29, 51, 87, 80, 62, 18, 22, 37, 56, 68, 109, 103, 77, 24, 35, 55, 64, 81, 104, 113, 92, 49, 64, 78, 87, 103, 121, 120, 101, 72, 92, 95, 98, 112, 100, 103, 99], [17, 18, 24, 47, 99, 99, 99, 99, 18, 21, 26, 66, 99, 99, 99, 99, 24, 26, 56, 99, 99, 99, 99, 99, 47, 66, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99, 99], [0, 1, 5, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0, 0, 0], [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11], [0, 3, 1, 1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0, 0], [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11], [0, 2, 1, 3, 3, 2, 4, 3, 5, 5, 4, 4, 0, 0, 1, 125], [1, 2, 3, 0, 4, 17, 5, 18, 33, 49, 65, 6, 19, 81, 97, 7, 34, 113, 20, 50, 129, 145, 161, 8, 35, 66, 177, 193, 21, 82, 209, 240, 36, 51, 98, 114, 130, 9, 10, 22, 23, 24, 25, 26, 37, 38, 39, 40, 41, 42, 52, 53, 54, 55, 56, 57, 58, 67, 68, 69, 70, 71, 72, 73, 74, 83, 84, 85, 86, 87, 88, 89, 90, 99, 100, 101, 102, 103, 104, 105, 106, 115, 116, 117, 118, 119, 120, 121, 122, 131, 132, 133, 134, 135, 136, 137, 138, 146, 147, 148, 149, 150, 151, 152, 153, 154, 162, 163, 164, 165, 166, 167, 168, 169, 170, 178, 179, 180, 181, 182, 183, 184, 185, 186, 194, 195, 196, 197, 198, 199, 200, 201, 202, 210, 211, 212, 213, 214, 215, 216, 217, 218, 225, 226, 227, 228, 229, 230, 231, 232, 233, 234, 241, 242, 243, 244, 245, 246, 247, 248, 249, 250], [0, 2, 1, 2, 4, 4, 3, 4, 7, 5, 4, 4, 0, 1, 2, 119], [0, 1, 2, 3, 17, 4, 5, 33, 49, 6, 18, 65, 81, 7, 97, 113, 19, 34, 50, 129, 8, 20, 66, 145, 161, 177, 193, 9, 35, 51, 82, 240, 21, 98, 114, 209, 10, 22, 36, 52, 225, 37, 241, 23, 24, 25, 26, 38, 39, 40, 41, 42, 53, 54, 55, 56, 57, 58, 67, 68, 69, 70, 71, 72, 73, 74, 83, 84, 85, 86, 87, 88, 89, 90, 99, 100, 101, 102, 103, 104, 105, 106, 115, 116, 117, 118, 119, 120, 121, 122, 130, 131, 132, 133, 134, 135, 136, 137, 138, 146, 147, 148, 149, 150, 151, 152, 153, 154, 162, 163, 164, 165, 166, 167, 168, 169, 170, 178, 179, 180, 181, 182, 183, 184, 185, 186, 194, 195, 196, 197, 198, 199, 200, 201, 202, 210, 211, 212, 213, 214, 215, 216, 217, 218, 226, 227, 228, 229, 230, 231, 232, 233, 234, 242, 243, 244, 245, 246, 247, 248, 249, 250]]
}

// isi buffer angka64 dari larik
fungsi _jeIsiBuf(buf, data) {
    angka adr = _tsInfo(buf, "gambarSimpanJpeg()")[0]
    angka i = 0
    selama i < panjang(data) {
        angka v = data[i]
        mentah {
            angka64 aa = adr
            angka64 ii = i
            angka64 vv = v
            penunjuk<angka64> p = aa
            p[ii] = vv
        }
        i += 1
    }
    kembali adr
}

// bangun kode Huffman kanonik ke bufKode/bufUkuran (angka64[256]) dari BITS(16)+VALUES
fungsi _jeHuff(bufKode, bufUkuran, bits, vals) {
    angka kodeAdr = _tsInfo(bufKode, "jpg")[0]
    angka ukrAdr = _tsInfo(bufUkuran, "jpg")[0]
    angka kode = 0
    angka k = 0
    angka l = 1
    selama l <= 16 {
        angka c = 0
        selama c < bits[l - 1] {
            angka sym = vals[k]
            mentah {
                angka64 ka = kodeAdr
                angka64 ua = ukrAdr
                angka64 sy = sym
                angka64 kd = kode
                angka64 uk = l
                penunjuk<angka64> pk = ka
                penunjuk<angka64> pu = ua
                pk[sy] = kd
                pu[sy] = uk
            }
            kode += 1
            k += 1
            c += 1
        }
        kode = kode * 2
        l += 1
    }
    kembali 0
}

tak_aman fungsi _jeKat(angka64 v) -> angka64 {
    jika v < 0 maka v = 0 - v akhir
    angka64 c = 0
    selama v > 0 {
        v = bitKanan(v, 1)
        c += 1
    }
    kembali c
}

tak_aman fungsi _jeEmit(angka64 ctx, angka64 code, angka64 size) {
    penunjuk<angka64> C = ctx
    penunjuk<angka8> out = C[0]
    angka64 pos = C[1]
    angka64 acc = C[2]
    angka64 nb = C[3]
    acc = bitOR(bitKiri(acc, size), bitAND(code, bitKiri(1, size) - 1))
    nb = nb + size
    selama nb >= 8 {
        angka64 b = bitAND(bitKanan(acc, nb - 8), 255)
        out[pos] = b
        pos = pos + 1
        jika b == 255 maka
            out[pos] = 0
            pos = pos + 1
        akhir
        nb = nb - 8
    }
    acc = bitAND(acc, bitKiri(1, nb) - 1)
    C[1] = pos
    C[2] = acc
    C[3] = nb
    kembali 0
}

tak_aman fungsi _jePutB(angka64 ctx, angka64 b) {
    penunjuk<angka64> C = ctx
    penunjuk<angka8> out = C[0]
    angka64 pos = C[1]
    out[pos] = b
    C[1] = pos + 1
    kembali 0
}

fungsi _jePut(ctx, b) {
    mentah {
        angka64 cc = ctx
        angka64 bb = b
        _jePutB(cc, bb)
    }
    kembali 0
}

fungsi _jeBlokN(ctx, comp, bx, by) {
    mentah {
        angka64 c1 = ctx
        angka64 c2 = comp
        angka64 b1 = bx
        angka64 b2 = by
        _jeBlok(c1, c2, b1, b2)
    }
    kembali 0
}

fungsi _jeFlushN(ctx) {
    mentah {
        angka64 cc = ctx
        _jeFlush(cc)
    }
    kembali 0
}

// satu blok 8x8: ekstrak, FDCT, kuantisasi zigzag, entropy. ctx[6]=blk,[7]=tmp(float),[8]=qco(int)
tak_aman fungsi _jeBlok(angka64 ctx, angka64 comp, angka64 bx, angka64 by) {
    penunjuk<angka64> C = ctx
    penunjuk<angka64> M = comp
    penunjuk<mengambang64> cs = C[5]
    penunjuk<mengambang64> blk = C[6]
    penunjuk<mengambang64> tmp = C[7]
    penunjuk<angka64> qco = C[8]
    penunjuk<angka8> plane = M[0]
    angka64 pw = M[1]
    angka64 ph = M[2]
    penunjuk<angka64> qt = M[3]
    penunjuk<angka64> zig = C[4]
    // ekstrak + level shift
    angka64 yy = 0
    selama yy < 8 {
        angka64 sy = by * 8 + yy
        jika sy >= ph maka sy = ph - 1 akhir
        angka64 xx = 0
        selama xx < 8 {
            angka64 sx = bx * 8 + xx
            jika sx >= pw maka sx = pw - 1 akhir
            blk[yy * 8 + xx] = mengambang64(plane[sy * pw + sx]) - 128.0
            xx += 1
        }
        yy += 1
    }
    // FDCT: tmp[y*8+u] = sum_x blk[y*8+x]*cs[u*8+x]
    angka64 y2 = 0
    selama y2 < 8 {
        angka64 u2 = 0
        selama u2 < 8 {
            mengambang64 s = 0.0
            angka64 x2 = 0
            selama x2 < 8 {
                s = s + blk[y2 * 8 + x2] * cs[u2 * 8 + x2]
                x2 += 1
            }
            tmp[y2 * 8 + u2] = s
            u2 += 1
        }
        y2 += 1
    }
    // blk[v*8+u] = sum_y tmp[y*8+u]*cs[v*8+y]
    angka64 v3 = 0
    selama v3 < 8 {
        angka64 u3 = 0
        selama u3 < 8 {
            mengambang64 s2 = 0.0
            angka64 y3 = 0
            selama y3 < 8 {
                s2 = s2 + tmp[y3 * 8 + u3] * cs[v3 * 8 + y3]
                y3 += 1
            }
            blk[v3 * 8 + u3] = s2
            u3 += 1
        }
        v3 += 1
    }
    // kuantisasi (urutan zigzag -> qco[0..63])
    angka64 k = 0
    selama k < 64 {
        angka64 nat = zig[k]
        mengambang64 f = blk[nat] / mengambang64(qt[nat])
        angka64 iv = 0
        jika f >= 0.0 maka iv = angka64(f + 0.5) selain iv = 0 - angka64(0.0 - f + 0.5) akhir
        qco[k] = iv
        k += 1
    }
    // DC
    penunjuk<angka64> dcC = M[4]
    penunjuk<angka64> dcS = M[5]
    penunjuk<angka64> acC = M[6]
    penunjuk<angka64> acS = M[7]
    angka64 diff = qco[0] - M[8]
    M[8] = qco[0]
    angka64 kd = _jeKat(diff)
    _jeEmit(ctx, dcC[kd], dcS[kd])
    jika kd > 0 maka
        angka64 md = diff
        jika diff < 0 maka md = diff + bitKiri(1, kd) - 1 akhir
        _jeEmit(ctx, bitAND(md, bitKiri(1, kd) - 1), kd)
    akhir
    // AC
    angka64 run = 0
    angka64 kk = 1
    selama kk < 64 {
        jika qco[kk] == 0 maka
            run = run + 1
        selain
            selama run > 15 {
                _jeEmit(ctx, acC[240], acS[240])
                run = run - 16
            }
            angka64 ka = _jeKat(qco[kk])
            angka64 rs = run * 16 + ka
            _jeEmit(ctx, acC[rs], acS[rs])
            angka64 ma = qco[kk]
            jika ma < 0 maka ma = qco[kk] + bitKiri(1, ka) - 1 akhir
            _jeEmit(ctx, bitAND(ma, bitKiri(1, ka) - 1), ka)
            run = 0
        akhir
        kk += 1
    }
    jika run > 0 maka _jeEmit(ctx, acC[0], acS[0]) akhir
    kembali 0
}


fungsi gambarSimpanJpeg(g, jalur, kualitas) {
    // simpan JPEG baseline; kualitas 1 sampai 100 (bawaan 90)
    jika kualitas == kosong maka kualitas = 90 akhir
    jika tipe(kualitas) != "angka" atau kualitas != lantai(kualitas) atau kualitas < 1 atau kualitas > 100 maka lempar("gambarSimpanJpeg(): kualitas harus bilangan bulat 1 sampai 100") akhir
    angka skala = 200 - kualitas * 2
    jika kualitas < 50 maka skala = lantai(5000 / kualitas) akhir
    larik tb = _jeTabel()
    larik zigL = tb[0]
    // kuantisasi natural (skala kualitas), simpan natural dan zigzag
    milik qlBuf = tensorBuat8([64 * 8])
    milik qcBuf = tensorBuat8([64 * 8])
    larik qlNat = []
    larik qcNat = []
    angka i = 0
    selama i < 64 {
        angka vl = lantai((tb[1][i] * skala + 50) / 100)
        jika vl < 1 maka vl = 1 akhir
        jika vl > 255 maka vl = 255 akhir
        angka vc = lantai((tb[2][i] * skala + 50) / 100)
        jika vc < 1 maka vc = 1 akhir
        jika vc > 255 maka vc = 255 akhir
        qlNat = tambah(qlNat, vl)
        qcNat = tambah(qcNat, vc)
        i += 1
    }
    angka qlAdr = _jeIsiBuf(qlBuf, qlNat)
    angka qcAdr = _jeIsiBuf(qcBuf, qcNat)
    // tabel kosinus maju 0.5*cu*cos
    milik cosB = tensorBuat([64])
    angka u = 0
    selama u < 8 {
        angka cu = 1.0
        jika u == 0 maka cu = 0.7071067811865476 akhir
        angka x = 0
        selama x < 8 {
            tensorTulis(cosB, u * 8 + x, 0.5 * cu * kosinus((2 * x + 1) * u * PI() / 16))
            x += 1
        }
        u += 1
    }
    angka cosAdr = _tsInfo(cosB, "jpg")[0]
    // zigzag buffer
    milik zigBuf = tensorBuat8([64 * 8])
    angka zigAdr = _jeIsiBuf(zigBuf, zigL)
    // huffman: DC luma, AC luma, DC chroma, AC chroma
    milik dclC = tensorBuat8([256 * 8])
    milik dclS = tensorBuat8([256 * 8])
    milik aclC = tensorBuat8([256 * 8])
    milik aclS = tensorBuat8([256 * 8])
    milik dccC = tensorBuat8([256 * 8])
    milik dccS = tensorBuat8([256 * 8])
    milik accC = tensorBuat8([256 * 8])
    milik accS = tensorBuat8([256 * 8])
    _jeHuff(dclC, dclS, tb[3], tb[4])
    _jeHuff(aclC, aclS, tb[7], tb[8])
    _jeHuff(dccC, dccS, tb[5], tb[6])
    _jeHuff(accC, accS, tb[9], tb[10])
    // bidang warna
    larik gi = _gbInfo(g, "gambarSimpanJpeg()")
    angka l = gi[2]
    angka t = gi[1]
    angka ch = gi[3]
    jika l > 65535 atau t > 65535 maka lempar("gambarSimpanJpeg(): JPEG paling besar 65535x65535") akhir
    angka ncomp = 3
    jika ch == 1 maka ncomp = 1 akhir
    milik yBuf = tensorBuat8([l * t])
    angka yAdr = _tsInfo(yBuf, "jpg")[0]
    milik cbBuf = tensorBuat8([l * t])
    milik crBuf = tensorBuat8([l * t])
    angka cbAdr = _tsInfo(cbBuf, "jpg")[0]
    angka crAdr = _tsInfo(crBuf, "jpg")[0]
    jika ncomp == 1 maka
        milik abu = gambarAbu(g)
        angka sa = _gbInfo(abu, "jpg")[0]
        mentah {
            angka64 ss = sa
            angka64 ya = yAdr
            angka64 nn = l * t
            penunjuk<angka8> sp = ss
            penunjuk<angka8> yp = ya
            angka64 j = 0
            selama j < nn { yp[j] = sp[j] j += 1 }
        }
        tensorBebas(abu)
    selain
        milik rgb = gambarRGB(g)
        angka ra = _gbInfo(rgb, "jpg")[0]
        mentah {
            angka64 rr = ra
            angka64 ya = yAdr
            angka64 ba = cbAdr
            angka64 ca = crAdr
            angka64 nn = l * t
            penunjuk<angka8> rp = rr
            penunjuk<angka8> yp = ya
            penunjuk<angka8> bp = ba
            penunjuk<angka8> cp2 = ca
            angka64 j = 0
            selama j < nn {
                mengambang64 R = mengambang64(rp[j * 3])
                mengambang64 G = mengambang64(rp[j * 3 + 1])
                mengambang64 B = mengambang64(rp[j * 3 + 2])
                mengambang64 Y = 0.299 * R + 0.587 * G + 0.114 * B
                mengambang64 Cb = 0.0 - 0.168736 * R - 0.331264 * G + 0.5 * B + 128.0
                mengambang64 Cr = 0.5 * R - 0.418688 * G - 0.081312 * B + 128.0
                angka64 iy = angka64(Y + 0.5)
                jika iy > 255 maka iy = 255 akhir
                angka64 ib = angka64(Cb + 0.5)
                jika ib > 255 maka ib = 255 akhir
                jika ib < 0 maka ib = 0 akhir
                angka64 ic = angka64(Cr + 0.5)
                jika ic > 255 maka ic = 255 akhir
                jika ic < 0 maka ic = 0 akhir
                yp[j] = iy
                bp[j] = ib
                cp2[j] = ic
                j += 1
            }
        }
        tensorBebas(rgb)
    akhir
    // buffer keluaran + konteks
    // satu blok paling banyak 22 + 63 * 26 bit, dua kali lipat bila semua byte-nya FF: tidak pernah lebih dari 416 byte
    angka mcx = lantai((l + 7) / 8)
    angka mcy = lantai((t + 7) / 8)
    angka sebaris = mcx * ncomp * 416 + 1024
    angka kapas = sebaris + lantai(l * t / 2)
    milik outBuf = tensorBuat8([kapas])
    angka outAdr = _tsInfo(outBuf, "jpg")[0]
    milik blkBuf = tensorBuat([64])
    milik tmpBuf = tensorBuat([64])
    milik qcoBuf = tensorBuat8([64 * 8])
    milik ctxBuf = tensorBuat8([9 * 8])
    angka ctxAdr = _jeIsiBuf(ctxBuf, [outAdr, 0, 0, 0, zigAdr, cosAdr, _tsInfo(blkBuf, "jpg")[0], _tsInfo(tmpBuf, "jpg")[0], _tsInfo(qcoBuf, "jpg")[0]])
    // comp buffers
    milik cY = tensorBuat8([9 * 8])
    angka cYAdr = _jeIsiBuf(cY, [yAdr, l, t, qlAdr, _tsInfo(dclC, "jpg")[0], _tsInfo(dclS, "jpg")[0], _tsInfo(aclC, "jpg")[0], _tsInfo(aclS, "jpg")[0], 0])
    milik cB = tensorBuat8([9 * 8])
    angka cBAdr = _jeIsiBuf(cB, [cbAdr, l, t, qcAdr, _tsInfo(dccC, "jpg")[0], _tsInfo(dccS, "jpg")[0], _tsInfo(accC, "jpg")[0], _tsInfo(accS, "jpg")[0], 0])
    milik cR = tensorBuat8([9 * 8])
    angka cRAdr = _jeIsiBuf(cR, [crAdr, l, t, qcAdr, _tsInfo(dccC, "jpg")[0], _tsInfo(dccS, "jpg")[0], _tsInfo(accC, "jpg")[0], _tsInfo(accS, "jpg")[0], 0])
    // tulis header
    _jeHeader(ctxAdr, [l, t, ncomp], [qlNat, qcNat, zigL, tb])
    // loop MCU
    angka by = 0
    selama by < mcy {
        angka terpakai = _jePos(ctxAdr)
        jika terpakai + sebaris > kapas maka
            kapas = kapas * 2 + sebaris
            milik baru = tensorBuat8([kapas])
            angka baruAdr = _tsInfo(baru, "jpg")[0]
            _jePindah(ctxAdr, baruAdr, terpakai)
            tensorBebas(outBuf)
            outBuf = baru
            outAdr = baruAdr
        akhir
        angka bx = 0
        selama bx < mcx {
            _jeBlokN(ctxAdr, cYAdr, bx, by)
            jika ncomp == 3 maka
                _jeBlokN(ctxAdr, cBAdr, bx, by)
                _jeBlokN(ctxAdr, cRAdr, bx, by)
            akhir
            bx += 1
        }
        by += 1
    }
    // flush bit sisa (pad 1) lalu EOI
    _jeFlushN(ctxAdr)
    _jePut(ctxAdr, 255)
    _jePut(ctxAdr, 217)
    angka total = _jePos(ctxAdr)
    _gbTulisBerkas(jalur, "", outAdr, total, "gambarSimpanJpeg()")
}

tak_aman fungsi _jeFlush(angka64 ctx) {
    penunjuk<angka64> C = ctx
    angka64 nb = C[3]
    jika nb > 0 maka
        angka64 sisa = 8 - nb
        _jeEmit(ctx, bitKiri(1, sisa) - 1, sisa)
    akhir
    kembali 0
}

// byte yang sudah ditulis
fungsi _jePos(ctx) {
    angka h = 0
    mentah {
        angka64 cc = ctx
        penunjuk<angka64> C = cc
        h = C[1]
    }
    kembali h
}

// salin n byte keluaran ke bufer baru lalu pakai bufer itu
fungsi _jePindah(ctx, baru, n) {
    mentah {
        angka64 cc = ctx
        angka64 bb = baru
        angka64 nn = n
        penunjuk<angka64> C = cc
        penunjuk<angka8> dari_ = C[0]
        penunjuk<angka8> ke = bb
        angka64 i = 0
        selama i < nn {
            ke[i] = dari_[i]
            i += 1
        }
        C[0] = bb
    }
}

fungsi _jeMark(ctx, hi, lo) {
    _jePut(ctx, hi)
    _jePut(ctx, lo)
    kembali 0
}

fungsi _jeTulisDht(ctx, kelasId, bits, vals) {
    angka n = panjang(vals)
    _jeMark(ctx, 255, 196)
    _jePut(ctx, bitAND(bitKanan(19 + n, 8), 255))
    _jePut(ctx, bitAND(19 + n, 255))
    _jePut(ctx, kelasId)
    angka i = 0
    selama i < 16 { _jePut(ctx, bits[i]) i += 1 }
    i = 0
    selama i < n { _jePut(ctx, vals[i]) i += 1 }
    kembali 0
}

fungsi _jeHeader(ctx, dim, qz) {
    angka l = dim[0]
    angka t = dim[1]
    angka ncomp = dim[2]
    larik qlNat = qz[0]
    larik qcNat = qz[1]
    larik zigL = qz[2]
    larik tb = qz[3]
    // SOI
    _jeMark(ctx, 255, 216)
    // APP0 JFIF
    _jeMark(ctx, 255, 224)
    _jePut(ctx, 0) _jePut(ctx, 16)
    _jePut(ctx, 74) _jePut(ctx, 70) _jePut(ctx, 73) _jePut(ctx, 70) _jePut(ctx, 0)
    _jePut(ctx, 1) _jePut(ctx, 1) _jePut(ctx, 0)
    _jePut(ctx, 0) _jePut(ctx, 1) _jePut(ctx, 0) _jePut(ctx, 1)
    _jePut(ctx, 0) _jePut(ctx, 0)
    // DQT luma (zigzag)
    _jeMark(ctx, 255, 219)
    _jePut(ctx, 0) _jePut(ctx, 67) _jePut(ctx, 0)
    angka k = 0
    selama k < 64 { _jePut(ctx, qlNat[zigL[k]]) k += 1 }
    jika ncomp == 3 maka
        _jeMark(ctx, 255, 219)
        _jePut(ctx, 0) _jePut(ctx, 67) _jePut(ctx, 1)
        k = 0
        selama k < 64 { _jePut(ctx, qcNat[zigL[k]]) k += 1 }
    akhir
    // SOF0
    _jeMark(ctx, 255, 192)
    angka slen = 8 + 3 * ncomp
    _jePut(ctx, bitAND(bitKanan(slen, 8), 255)) _jePut(ctx, bitAND(slen, 255))
    _jePut(ctx, 8)
    _jePut(ctx, bitAND(bitKanan(t, 8), 255)) _jePut(ctx, bitAND(t, 255))
    _jePut(ctx, bitAND(bitKanan(l, 8), 255)) _jePut(ctx, bitAND(l, 255))
    _jePut(ctx, ncomp)
    _jePut(ctx, 1) _jePut(ctx, 17) _jePut(ctx, 0)
    jika ncomp == 3 maka
        _jePut(ctx, 2) _jePut(ctx, 17) _jePut(ctx, 1)
        _jePut(ctx, 3) _jePut(ctx, 17) _jePut(ctx, 1)
    akhir
    // DHT
    _jeTulisDht(ctx, 0, tb[3], tb[4])
    _jeTulisDht(ctx, 16, tb[7], tb[8])
    jika ncomp == 3 maka
        _jeTulisDht(ctx, 1, tb[5], tb[6])
        _jeTulisDht(ctx, 17, tb[9], tb[10])
    akhir
    // SOS
    _jeMark(ctx, 255, 218)
    angka soslen = 6 + 2 * ncomp
    _jePut(ctx, bitAND(bitKanan(soslen, 8), 255)) _jePut(ctx, bitAND(soslen, 255))
    _jePut(ctx, ncomp)
    _jePut(ctx, 1) _jePut(ctx, 0)
    jika ncomp == 3 maka
        _jePut(ctx, 2) _jePut(ctx, 17)
        _jePut(ctx, 3) _jePut(ctx, 17)
    akhir
    _jePut(ctx, 0) _jePut(ctx, 63) _jePut(ctx, 0)
    kembali 0
}

fungsi gambarSimpan(g, jalur) {
    // simpan sebagai PPM (RGB) atau PGM (abu-abu); berakhiran .bmp disimpan sebagai BMP yang bisa dibuka peramban
    jika akhiriDengan(hurufKecil(jalur), ".bmp") maka kembali _gbSimpanBmp(g, jalur) akhir
    jika akhiriDengan(hurufKecil(jalur), ".png") maka kembali _gbSimpanPng(g, jalur) akhir
    jika akhiriDengan(hurufKecil(jalur), ".jpg") atau akhiriDengan(hurufKecil(jalur), ".jpeg") maka kembali gambarSimpanJpeg(g, jalur, 90) akhir
    larik i = _gbInfo(g, "gambarSimpan()")
    teks jenis = "P6"
    jika i[3] == 1 maka jenis = "P5" akhir
    _gbTulisBerkas(jalur, jenis + "\n" + i[2] + " " + i[1] + "\n255\n", i[0], i[1] * i[2] * i[3], "gambarSimpan()")
}

// warna dan ukuran

fungsi gambarAbu(g) {
    // RGB ke abu-abu (bobot BT.601: 0.299, 0.587, 0.114); gambar abu-abu disalin apa adanya
    larik i = _gbInfo(g, "gambarAbu()")
    jika i[3] == 1 maka kembali tensorSalin(g) akhir
    milik h = gambarBuat(i[2], i[1], 1)
    angka a = i[0]
    angka b = _gbInfo(h, "gambarAbu()")[0]
    angka n = i[1] * i[2]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 nn = n
        penunjuk<angka8> p = aa
        penunjuk<angka8> q = bb
        angka64 k = 0
        selama k < nn {
            q[k] = bitKanan(p[k * 3] * 19595 + p[k * 3 + 1] * 38470 + p[k * 3 + 2] * 7471 + 32768, 16)
            k += 1
        }
    }
    kembali h
}

fungsi gambarRGB(g) {
    // abu-abu ke RGB (tiga kanal sama), untuk menggambar kotak berwarna
    larik i = _gbInfo(g, "gambarRGB()")
    jika i[3] == 3 maka kembali tensorSalin(g) akhir
    milik h = gambarBuat(i[2], i[1], 3)
    angka a = i[0]
    angka b = _gbInfo(h, "gambarRGB()")[0]
    angka n = i[1] * i[2]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 nn = n
        penunjuk<angka8> p = aa
        penunjuk<angka8> q = bb
        angka64 k = 0
        selama k < nn {
            q[k * 3] = p[k]
            q[k * 3 + 1] = p[k]
            q[k * 3 + 2] = p[k]
            k += 1
        }
    }
    kembali h
}

fungsi gambarUbahUkuran(g, lebar, tinggi) {
    // ubah ukuran dengan interpolasi bilinear (sama dengan INTER_LINEAR milik OpenCV)
    larik i = _gbInfo(g, "gambarUbahUkuran()")
    jika lebar != lantai(lebar) atau tinggi != lantai(tinggi) atau lebar < 1 atau tinggi < 1 atau lebar > 65536 atau tinggi > 65536 maka lempar("gambarUbahUkuran(): ukuran baru harus 1 sampai 65536") akhir
    milik h = gambarBuat(lebar, tinggi, i[3])
    angka a = i[0]
    angka b = _gbInfo(h, "gambarUbahUkuran()")[0]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 st = i[1]
        angka64 sl = i[2]
        angka64 k = i[3]
        angka64 dt = tinggi
        angka64 dl = lebar
        penunjuk<angka8> p = aa
        penunjuk<angka8> q = bb
        mengambang64 sy = mengambang64(st) / mengambang64(dt)
        mengambang64 sx = mengambang64(sl) / mengambang64(dl)
        angka64 y = 0
        selama y < dt {
            mengambang64 fy = (mengambang64(y) + 0.5) * sy - 0.5
            jika fy < 0.0 maka fy = 0.0 akhir
            angka64 y0 = angka64(fy)
            angka64 y1 = y0 + 1
            jika y1 >= st maka y1 = st - 1 akhir
            mengambang64 wy = fy - mengambang64(y0)
            angka64 x = 0
            selama x < dl {
                mengambang64 fx = (mengambang64(x) + 0.5) * sx - 0.5
                jika fx < 0.0 maka fx = 0.0 akhir
                angka64 x0 = angka64(fx)
                angka64 x1 = x0 + 1
                jika x1 >= sl maka x1 = sl - 1 akhir
                mengambang64 wx = fx - mengambang64(x0)
                angka64 c = 0
                selama c < k {
                    mengambang64 v00 = mengambang64(p[(y0 * sl + x0) * k + c])
                    mengambang64 v01 = mengambang64(p[(y0 * sl + x1) * k + c])
                    mengambang64 v10 = mengambang64(p[(y1 * sl + x0) * k + c])
                    mengambang64 v11 = mengambang64(p[(y1 * sl + x1) * k + c])
                    mengambang64 v = (v00 * (1.0 - wx) + v01 * wx) * (1.0 - wy) + (v10 * (1.0 - wx) + v11 * wx) * wy
                    q[(y * dl + x) * k + c] = angka64(v + 0.5)
                    c += 1
                }
                x += 1
            }
            y += 1
        }
    }
    kembali h
}

fungsi gambarKecilkan(g, lebar, tinggi) {
    // perkecil dengan merata-ratakan kotak piksel (lebih halus dari bilinear untuk pengecilan besar)
    larik i = _gbInfo(g, "gambarKecilkan()")
    jika lebar != lantai(lebar) atau tinggi != lantai(tinggi) atau lebar < 1 atau tinggi < 1 atau lebar > i[2] atau tinggi > i[1] maka lempar("gambarKecilkan(): ukuran baru harus 1 sampai ukuran asal") akhir
    milik h = gambarBuat(lebar, tinggi, i[3])
    angka a = i[0]
    angka b = _gbInfo(h, "gambarKecilkan()")[0]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 st = i[1]
        angka64 sl = i[2]
        angka64 k = i[3]
        angka64 dt = tinggi
        angka64 dl = lebar
        penunjuk<angka8> p = aa
        penunjuk<angka8> q = bb
        angka64 o = 0
        angka64 y = 0
        selama y < dt {
            angka64 ya = y * st / dt
            angka64 yb = (y + 1) * st / dt
            angka64 x = 0
            selama x < dl {
                angka64 xa = x * sl / dl
                angka64 xb = (x + 1) * sl / dl
                angka64 c = 0
                selama c < k {
                    angka64 jml = 0
                    angka64 yy = ya
                    selama yy < yb {
                        angka64 xx = xa
                        selama xx < xb {
                            jml = jml + p[(yy * sl + xx) * k + c]
                            xx += 1
                        }
                        yy += 1
                    }
                    angka64 luas = (yb - ya) * (xb - xa)
                    q[o] = (jml + luas / 2) / luas
                    o += 1
                    c += 1
                }
                x += 1
            }
            y += 1
        }
    }
    kembali h
}

fungsi gambarPotong(g, x0, y0, lebar, tinggi) {
    // bagian persegi panjang gambar
    larik i = _gbInfo(g, "gambarPotong()")
    jika x0 != lantai(x0) atau y0 != lantai(y0) atau lebar != lantai(lebar) atau tinggi != lantai(tinggi) maka lempar("gambarPotong(): koordinat harus bilangan bulat") akhir
    jika x0 < 0 atau y0 < 0 atau lebar < 1 atau tinggi < 1 atau x0 + lebar > i[2] atau y0 + tinggi > i[1] maka lempar("gambarPotong(): potongan di luar gambar " + i[2] + "x" + i[1]) akhir
    milik h = gambarBuat(lebar, tinggi, i[3])
    angka a = i[0]
    angka b = _gbInfo(h, "gambarPotong()")[0]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 sl = i[2]
        angka64 k = i[3]
        angka64 xx = x0
        angka64 yy = y0
        angka64 dl = lebar
        angka64 dt = tinggi
        penunjuk<angka8> p = aa
        penunjuk<angka8> q = bb
        angka64 y = 0
        selama y < dt {
            angka64 j = 0
            selama j < dl * k {
                q[y * dl * k + j] = p[((yy + y) * sl + xx) * k + j]
                j += 1
            }
            y += 1
        }
    }
    kembali h
}

fungsi gambarCermin(g) {
    // balik kiri-kanan (seperti kamera depan)
    larik i = _gbInfo(g, "gambarCermin()")
    milik h = gambarBuat(i[2], i[1], i[3])
    angka a = i[0]
    angka b = _gbInfo(h, "gambarCermin()")[0]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 t = i[1]
        angka64 l = i[2]
        angka64 k = i[3]
        penunjuk<angka8> p = aa
        penunjuk<angka8> q = bb
        angka64 y = 0
        selama y < t {
            angka64 x = 0
            selama x < l {
                angka64 c = 0
                selama c < k {
                    q[(y * l + x) * k + c] = p[(y * l + l - 1 - x) * k + c]
                    c += 1
                }
                x += 1
            }
            y += 1
        }
    }
    kembali h
}

// filter

fungsi gambarBlur(g, sigma) {
    // blur Gauss dengan simpangan sigma piksel (dua lintasan terpisah, tepi dipantulkan seperti OpenCV)
    larik i = _gbInfo(g, "gambarBlur()")
    jika tipe(sigma) != "angka" atau sigma <= 0 atau sigma > 100 maka lempar("gambarBlur(): sigma harus di atas 0 sampai 100") akhir
    angka r = lantai(sigma * 3 + 0.5)
    jika r < 1 maka r = 1 akhir
    larik bobot = []
    angka jml = 0
    angka k = 0 - r
    selama k <= r {
        angka w = eksponen(0 - k * k / (2 * sigma * sigma))
        bobot = _dorong(bobot, w)
        jml += w
        k += 1
    }
    milik kern = tensorBuat([2 * r + 1])
    larik norm = []
    untuk w2 dalam bobot { norm = _dorong(norm, w2 / jml) }
    tensorIsi(kern, norm)
    milik h = _gbKonvolusiPisah(g, kern, r)
    tensorBebas(kern)
    kembali h
}

fungsi _gbKonvolusiPisah(g, kern, r) {
    larik i = _gbInfo(g, "gambarBlur()")
    milik h = gambarBuat(i[2], i[1], i[3])
    milik antara = tensorBuat([i[1] * i[2] * i[3]])
    angka a = i[0]
    angka b = _gbInfo(h, "gambarBlur()")[0]
    angka m = _tsInfo(antara, "gambarBlur()")[0]
    angka w = _tsInfo(kern, "gambarBlur()")[0]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 mm = m
        angka64 ww = w
        angka64 t = i[1]
        angka64 l = i[2]
        angka64 k = i[3]
        angka64 rr = r
        penunjuk<angka8> p = aa
        penunjuk<angka8> q = bb
        penunjuk<mengambang64> s = mm
        penunjuk<mengambang64> kw = ww
        // mendatar
        angka64 y = 0
        selama y < t {
            angka64 x = 0
            selama x < l {
                angka64 c = 0
                selama c < k {
                    mengambang64 jml = 0.0
                    angka64 d = 0 - rr
                    selama d <= rr {
                        angka64 xx = x + d
                        // pantulan BORDER_REFLECT_101
                        jika xx < 0 maka xx = 0 - xx akhir
                        jika xx >= l maka xx = 2 * l - 2 - xx akhir
                        jika xx < 0 maka xx = 0 akhir
                        jml = jml + kw[d + rr] * mengambang64(p[(y * l + xx) * k + c])
                        d += 1
                    }
                    s[(y * l + x) * k + c] = jml
                    c += 1
                }
                x += 1
            }
            y += 1
        }
        // menegak
        y = 0
        selama y < t {
            angka64 x2 = 0
            selama x2 < l {
                angka64 c2 = 0
                selama c2 < k {
                    mengambang64 jml2 = 0.0
                    angka64 d2 = 0 - rr
                    selama d2 <= rr {
                        angka64 yy = y + d2
                        jika yy < 0 maka yy = 0 - yy akhir
                        jika yy >= t maka yy = 2 * t - 2 - yy akhir
                        jika yy < 0 maka yy = 0 akhir
                        jml2 = jml2 + kw[d2 + rr] * s[(yy * l + x2) * k + c2]
                        d2 += 1
                    }
                    angka64 v = angka64(jml2 + 0.5)
                    jika v > 255 maka v = 255 akhir
                    q[(y * l + x2) * k + c2] = v
                    c2 += 1
                }
                x2 += 1
            }
            y += 1
        }
    }
    tensorBebas(antara)
    kembali h
}

fungsi gambarSobel(g) {
    // kekuatan tepi |gx| + |gy| dengan kernel Sobel 3x3, hasil abu-abu dijepit 0..255
    milik abu = gambarAbu(g)
    larik i = _gbInfo(abu, "gambarSobel()")
    milik h = gambarBuat(i[2], i[1], 1)
    angka a = i[0]
    angka b = _gbInfo(h, "gambarSobel()")[0]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 t = i[1]
        angka64 l = i[2]
        penunjuk<angka8> p = aa
        penunjuk<angka8> q = bb
        angka64 y = 0
        selama y < t {
            angka64 ya = y - 1
            angka64 yb = y + 1
            jika ya < 0 maka ya = 1 akhir
            jika yb >= t maka yb = t - 2 akhir
            jika ya < 0 maka ya = 0 akhir
            jika yb < 0 maka yb = 0 akhir
            angka64 x = 0
            selama x < l {
                angka64 xa = x - 1
                angka64 xb = x + 1
                jika xa < 0 maka xa = 1 akhir
                jika xb >= l maka xb = l - 2 akhir
                jika xa < 0 maka xa = 0 akhir
                jika xb < 0 maka xb = 0 akhir
                angka64 gx = p[ya * l + xb] + 2 * p[y * l + xb] + p[yb * l + xb] - p[ya * l + xa] - 2 * p[y * l + xa] - p[yb * l + xa]
                angka64 gy = p[yb * l + xa] + 2 * p[yb * l + x] + p[yb * l + xb] - p[ya * l + xa] - 2 * p[ya * l + x] - p[ya * l + xb]
                jika gx < 0 maka gx = 0 - gx akhir
                jika gy < 0 maka gy = 0 - gy akhir
                angka64 v = gx + gy
                jika v > 255 maka v = 255 akhir
                q[y * l + x] = v
                x += 1
            }
            y += 1
        }
    }
    tensorBebas(abu)
    kembali h
}

fungsi gambarHistogram(g) {
    // banyak piksel tiap nilai 0..255 (semua kanal digabung)
    larik i = _gbInfo(g, "gambarHistogram()")
    milik hist = tensorBuat([256])
    angka a = i[0]
    angka b = _tsInfo(hist, "gambarHistogram()")[0]
    angka n = i[1] * i[2] * i[3]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 nn = n
        penunjuk<angka8> p = aa
        penunjuk<mengambang64> q = bb
        angka64 k = 0
        selama k < nn {
            q[p[k]] = q[p[k]] + 1.0
            k += 1
        }
    }
    larik h = tensorDatar(hist)
    tensorBebas(hist)
    kembali h
}

fungsi gambarOtsu(g) {
    // nilai ambang terbaik menurut metode Otsu, untuk gambarAmbang()
    larik h = gambarHistogram(g)
    angka total = 0
    angka jml = 0
    angka i = 0
    selama i < 256 {
        total += h[i]
        jml += i * h[i]
        i += 1
    }
    angka bawah = 0
    angka jmlBawah = 0
    angka terbaik = 0
    angka nilaiTerbaik = -1
    i = 0
    selama i < 256 {
        bawah += h[i]
        jika bawah > 0 maka
            angka atas = total - bawah
            jika atas == 0 maka hentikan akhir
            jmlBawah += i * h[i]
            angka m0 = jmlBawah / bawah
            angka m1 = (jml - jmlBawah) / atas
            angka v = bawah * atas * (m0 - m1) * (m0 - m1)
            jika v > nilaiTerbaik maka
                nilaiTerbaik = v
                terbaik = i
            akhir
        akhir
        i += 1
    }
    kembali terbaik
}

fungsi gambarAmbang(g, ambang) {
    // piksel abu-abu di atas ambang menjadi 255, sisanya 0
    milik abu = gambarAbu(g)
    larik i = _gbInfo(abu, "gambarAmbang()")
    angka a = i[0]
    angka n = i[1] * i[2]
    mentah {
        angka64 aa = a
        angka64 nn = n
        angka64 am = ambang
        penunjuk<angka8> p = aa
        angka64 k = 0
        selama k < nn {
            jika p[k] > am maka p[k] = 255 selain p[k] = 0 akhir
            k += 1
        }
    }
    kembali abu
}

fungsi gambarEkualisasi(g) {
    // ratakan histogram supaya kontras gambar abu-abu naik (sama dengan equalizeHist milik OpenCV)
    milik abu = gambarAbu(g)
    larik h = gambarHistogram(abu)
    larik i = _gbInfo(abu, "gambarEkualisasi()")
    angka total = i[1] * i[2]
    angka kum = 0
    angka minimum = -1
    larik peta = []
    angka v = 0
    selama v < 256 {
        kum += h[v]
        jika minimum < 0 dan h[v] > 0 maka minimum = kum akhir
        peta = _dorong(peta, kum)
        v += 1
    }
    larik lut = []
    untuk c dalam peta {
        jika total == minimum maka lut = _dorong(lut, 0)
        selain lut = _dorong(lut, jepitBulat((c - minimum) * 255 / (total - minimum)))
        akhir
    }
    _gbTerapkanLut(abu, lut)
    kembali abu
}

fungsi jepitBulat(x) {
    angka v = lantai(x + 0.5)
    jika v < 0 maka kembali 0 akhir
    jika v > 255 maka kembali 255 akhir
    kembali v
}

fungsi _gbTerapkanLut(g, lut) {
    larik i = _gbInfo(g, "gambar")
    milik t = tensorBuat8([256])
    tensorIsi(t, lut)
    angka a = i[0]
    angka b = _tsInfo(t, "gambar")[0]
    angka n = i[1] * i[2] * i[3]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 nn = n
        penunjuk<angka8> p = aa
        penunjuk<angka8> q = bb
        angka64 k = 0
        selama k < nn {
            p[k] = q[p[k]]
            k += 1
        }
    }
    tensorBebas(t)
}

fungsi _gbMorfologi(g, r, dilasi, nama) {
    milik abu = gambarAbu(g)
    larik i = _gbInfo(abu, nama)
    jika r != lantai(r) atau r < 1 atau r > 50 maka lempar(nama + ": jari-jari harus 1 sampai 50") akhir
    milik h = gambarBuat(i[2], i[1], 1)
    angka a = i[0]
    angka b = _gbInfo(h, nama)[0]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 t = i[1]
        angka64 l = i[2]
        angka64 rr = r
        angka64 di = dilasi
        penunjuk<angka8> p = aa
        penunjuk<angka8> q = bb
        angka64 y = 0
        selama y < t {
            angka64 x = 0
            selama x < l {
                angka64 v = 255
                jika di == 1 maka v = 0 akhir
                angka64 dy = 0 - rr
                selama dy <= rr {
                    angka64 yy = y + dy
                    jika yy >= 0 dan yy < t maka
                        angka64 dx = 0 - rr
                        selama dx <= rr {
                            angka64 xx = x + dx
                            jika xx >= 0 dan xx < l maka
                                angka64 s = p[yy * l + xx]
                                jika di == 1 maka
                                    jika s > v maka v = s akhir
                                selain
                                    jika s < v maka v = s akhir
                                akhir
                            akhir
                            dx += 1
                        }
                    akhir
                    dy += 1
                }
                q[y * l + x] = v
                x += 1
            }
            y += 1
        }
    }
    tensorBebas(abu)
    kembali h
}

fungsi gambarErosi(g, r) {
    // kikis daerah terang: minimum di kotak (2r+1) x (2r+1)
    kembali _gbMorfologi(g, r, 0, "gambarErosi()")
}

fungsi gambarDilasi(g, r) {
    // tebalkan daerah terang: maksimum di kotak (2r+1) x (2r+1)
    kembali _gbMorfologi(g, r, 1, "gambarDilasi()")
}

fungsi gambarBeda(a, b) {
    // selisih mutlak dua gambar berukuran sama, untuk deteksi gerak
    larik ia = _gbInfo(a, "gambarBeda()")
    larik ib = _gbInfo(b, "gambarBeda()")
    jika ia[1] != ib[1] atau ia[2] != ib[2] atau ia[3] != ib[3] maka lempar("gambarBeda(): ukuran gambar tidak sama") akhir
    milik h = gambarBuat(ia[2], ia[1], ia[3])
    angka pa = ia[0]
    angka pb = ib[0]
    angka pc = _gbInfo(h, "gambarBeda()")[0]
    angka n = ia[1] * ia[2] * ia[3]
    mentah {
        angka64 x = pa
        angka64 y = pb
        angka64 z = pc
        angka64 nn = n
        penunjuk<angka8> p = x
        penunjuk<angka8> q = y
        penunjuk<angka8> r = z
        angka64 k = 0
        selama k < nn {
            angka64 s = p[k] - q[k]
            jika s < 0 maka s = 0 - s akhir
            r[k] = s
            k += 1
        }
    }
    kembali h
}

// blob dan gambar

fungsi gambarBlob(g, luasMinimum) {
    // daerah terang yang tersambung (8 arah) pada gambar biner: larik [x, y, lebar, tinggi, luas], terbesar dulu
    jika luasMinimum == kosong maka luasMinimum = 1 akhir
    milik abu = gambarAbu(g)
    larik i = _gbInfo(abu, "gambarBlob()")
    milik label = tensorBuat([i[1] * i[2]])
    milik tumpuk = tensorBuat([i[1] * i[2] * 2 + 2])
    milik kotak = tensorBuat([20000 * 5])
    angka a = i[0]
    angka pl = _tsInfo(label, "gambarBlob()")[0]
    angka ps = _tsInfo(tumpuk, "gambarBlob()")[0]
    angka pk = _tsInfo(kotak, "gambarBlob()")[0]
    angka banyak = 0
    mentah {
        angka64 aa = a
        angka64 al = pl
        angka64 as_ = ps
        angka64 ak = pk
        angka64 t = i[1]
        angka64 l = i[2]
        angka64 lmin = luasMinimum
        penunjuk<angka8> p = aa
        penunjuk<mengambang64> lb = al
        penunjuk<angka64> st = as_
        penunjuk<angka64> kt = ak
        angka64 nb = 0
        angka64 mulai = 0
        selama mulai < t * l {
            jika p[mulai] > 127 dan lb[mulai] == 0.0 maka
                angka64 x0 = l
                angka64 y0 = t
                angka64 x1 = 0
                angka64 y1 = 0
                angka64 luas = 0
                angka64 sp = 0
                st[0] = mulai
                sp = 1
                lb[mulai] = 1.0
                selama sp > 0 {
                    sp -= 1
                    angka64 q = st[sp]
                    angka64 qy = q / l
                    angka64 qx = q - qy * l
                    luas += 1
                    jika qx < x0 maka x0 = qx akhir
                    jika qx > x1 maka x1 = qx akhir
                    jika qy < y0 maka y0 = qy akhir
                    jika qy > y1 maka y1 = qy akhir
                    angka64 dy = 0 - 1
                    selama dy <= 1 {
                        angka64 ny = qy + dy
                        jika ny >= 0 dan ny < t maka
                            angka64 dx = 0 - 1
                            selama dx <= 1 {
                                angka64 nx = qx + dx
                                jika nx >= 0 dan nx < l maka
                                    angka64 nq = ny * l + nx
                                    jika p[nq] > 127 dan lb[nq] == 0.0 maka
                                        lb[nq] = 1.0
                                        st[sp] = nq
                                        sp += 1
                                    akhir
                                akhir
                                dx += 1
                            }
                        akhir
                        dy += 1
                    }
                }
                jika luas >= lmin dan nb < 20000 maka
                    kt[nb * 5] = x0
                    kt[nb * 5 + 1] = y0
                    kt[nb * 5 + 2] = x1 - x0 + 1
                    kt[nb * 5 + 3] = y1 - y0 + 1
                    kt[nb * 5 + 4] = luas
                    nb += 1
                akhir
            akhir
            mulai += 1
        }
        banyak = nb
    }
    larik h = []
    angka k = 0
    selama k < banyak {
        larik b = []
        angka j = 0
        selama j < 5 {
            b = _dorong(b, _tsBaca64(pk + (k * 5 + j) * 8))
            j += 1
        }
        h = _dorong(h, b)
        k += 1
    }
    tensorBebas(abu)
    tensorBebas(label)
    tensorBebas(tumpuk)
    tensorBebas(kotak)
    kembali urutPakai(h, _gbLuasLebihBesar)
}

fungsi _gbLuasLebihBesar(a, b) {
    kembali b[4] - a[4]
}

fungsi gambarKotak(g, kotak, warna, tebal) {
    // gambar bingkai kotak [x, y, lebar, tinggi] langsung di g (hasil gambarBlob() bisa dipakai apa adanya);
    // bagian di luar gambar dipotong. tebal bawaan 2 piksel
    larik i = _gbInfo(g, "gambarKotak()")
    jika tipe(kotak) != "larik" atau panjang(kotak) < 4 maka lempar("gambarKotak(): kotak harus [x, y, lebar, tinggi]") akhir
    angka x = kotak[0]
    angka y = kotak[1]
    angka lebar = kotak[2]
    angka tinggi = kotak[3]
    jika tebal == kosong maka tebal = 2 akhir
    untuk v dalam [x, y, lebar, tinggi] {
        jika tipe(v) != "angka" atau v != lantai(v) atau v < -1073741824 atau v > 1073741824 maka lempar("gambarKotak(): koordinat kotak harus bilangan bulat") akhir
    }
    jika tebal != lantai(tebal) atau tebal < 1 atau tebal > 1000 maka lempar("gambarKotak(): tebal harus 1 sampai 1000") akhir
    larik w = _gbWarna(warna, i[3], "gambarKotak()")
    milik tw = tensorBuat8([3])
    tensorIsi(tw, [w[0], w[panjang(w) - 1], w[panjang(w) - 1]])
    jika i[3] == 3 maka tensorIsi(tw, w) akhir
    angka a = i[0]
    angka pw = _tsInfo(tw, "gambarKotak()")[0]
    mentah {
        angka64 aa = a
        angka64 ww = pw
        angka64 t = i[1]
        angka64 l = i[2]
        angka64 k = i[3]
        angka64 x0 = lantai(x)
        angka64 y0 = lantai(y)
        angka64 lb = lantai(lebar)
        angka64 tg = lantai(tinggi)
        angka64 x1 = x0 + lb - 1
        angka64 y1 = y0 + tg - 1
        angka64 tb = tebal
        penunjuk<angka8> p = aa
        penunjuk<angka8> wr = ww
        // jepit rentang ke gambar supaya kotak raksasa tidak membuat putaran panjang
        angka64 ya = y0
        angka64 yb = y1
        angka64 xa = x0
        angka64 xb = x1
        jika ya < 0 maka ya = 0 akhir
        jika xa < 0 maka xa = 0 akhir
        jika yb >= t maka yb = t - 1 akhir
        jika xb >= l maka xb = l - 1 akhir
        angka64 yy = ya
        selama yy <= yb {
            angka64 xx = xa
            selama xx <= xb {
                jika yy >= 0 dan yy < t dan xx >= 0 dan xx < l maka
                    jika yy < y0 + tb atau yy > y1 - tb atau xx < x0 + tb atau xx > x1 - tb maka
                        angka64 c = 0
                        selama c < k {
                            p[(yy * l + xx) * k + c] = wr[c]
                            c += 1
                        }
                    akhir
                akhir
                xx += 1
            }
            yy += 1
        }
    }
    tensorBebas(tw)
    kembali g
}

fungsi gambarKeTensor(g) {
    // gambar menjadi tensor mengambang64 [1, kanal, tinggi, lebar] bernilai 0..1, siap untuk model CNN
    larik i = _gbInfo(g, "gambarKeTensor()")
    milik h = tensorBuat([1, i[3], i[1], i[2]])
    angka a = i[0]
    angka b = _tsInfo(h, "gambarKeTensor()")[0]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 t = i[1]
        angka64 l = i[2]
        angka64 k = i[3]
        penunjuk<angka8> p = aa
        penunjuk<mengambang64> q = bb
        angka64 c = 0
        selama c < k {
            angka64 y = 0
            selama y < t * l {
                q[c * t * l + y] = mengambang64(p[y * k + c]) / 255.0
                y += 1
            }
            c += 1
        }
    }
    kembali h
}

fungsi gambarLarik(g) {
    // semua piksel sebagai larik datar bernilai 0..1, untuk mlJaringan atau mlModel
    larik h = []
    untuk v dalam tensorDatar(g) { h = _dorong(h, v / 255) }
    kembali h
}

// deteksi gerak

fungsi gerakBaru(laju) {
    // model latar untuk deteksi gerak; laju 0.02 sampai 0.1 (makin besar makin cepat menyesuaikan)
    jika laju == kosong maka laju = 0.05 akhir
    jika laju <= 0 atau laju > 1 maka lempar("gerakBaru(): laju harus di atas 0 sampai 1") akhir
    kembali ["gerak", laju, kosong]
}

fungsi gerakDeteksi(model, frame, ambang, luasMinimum) {
    // bandingkan frame dengan latar: larik kotak [x, y, lebar, tinggi, luas] daerah yang bergerak.
    // Latar ikut diperbarui. ambang 25 dan luasMinimum 100 titik awal yang lazim.
    jika tipe(model) != "larik" atau model[0] != "gerak" maka lempar("gerakDeteksi(): butuh hasil gerakBaru()") akhir
    jika ambang == kosong maka ambang = 25 akhir
    jika luasMinimum == kosong maka luasMinimum = 100 akhir
    milik abu = gambarAbu(frame)
    milik kecil = gambarBlur(abu, 1)
    tensorBebas(abu)
    larik i = _gbInfo(kecil, "gerakDeteksi()")
    jika model[2] == kosong maka
        model[2] = tensorKeMengambang(kecil, 1)
        tensorBebas(kecil)
        kembali []
    akhir
    jika tensorBentuk(model[2]) != [i[1], i[2], 1] maka lempar("gerakDeteksi(): ukuran frame berubah") akhir
    milik topeng = gambarBuat(i[2], i[1], 1)
    angka a = i[0]
    angka b = _tsInfo(model[2], "gerakDeteksi()")[0]
    angka m = _gbInfo(topeng, "gerakDeteksi()")[0]
    angka n = i[1] * i[2]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 mm = m
        angka64 nn = n
        mengambang64 lj = model[1]
        mengambang64 am = ambang
        penunjuk<angka8> p = aa
        penunjuk<mengambang64> latar = bb
        penunjuk<angka8> q = mm
        angka64 k = 0
        selama k < nn {
            mengambang64 v = mengambang64(p[k])
            mengambang64 d = v - latar[k]
            jika d < 0.0 maka d = 0.0 - d akhir
            jika d > am maka q[k] = 255 selain q[k] = 0 akhir
            latar[k] = latar[k] + lj * (v - latar[k])
            k += 1
        }
    }
    tensorBebas(kecil)
    milik rapat = gambarDilasi(topeng, 2)
    tensorBebas(topeng)
    larik h = gambarBlob(rapat, luasMinimum)
    tensorBebas(rapat)
    kembali h
}

// video Y4M
//
// YUV4MPEG2 adalah video mentah yang dibaca dan ditulis ffmpeg, mpv, dan VLC:
//   ffmpeg -i rekaman.mp4 -pix_fmt yuv420p rekaman.y4m
//   ffmpeg -i hasil.y4m hasil.mp4

fungsi videoBuka(jalur) {
    // buka video .y4m (4:2:0, 4:4:4, atau mono) untuk dibaca frame demi frame
    angka fd = 0
    mentah {
        angka64 f = syscall(2, jalur, 0, 0)
        jika f < 0 maka lempar("videoBuka(): tidak bisa membuka " + jalur) akhir
        fd = f
    }
    teks kepala = _gbBacaBaris(fd, "videoBuka()")
    jika tidak mulaiDengan(kepala, "YUV4MPEG2 ") maka
        _gbTutupFd(fd)
        lempar("videoBuka(): " + jalur + " bukan berkas Y4M")
    akhir
    angka lebar = 0
    angka tinggi = 0
    teks warna = "420jpeg"
    angka fps = 25
    untuk bagian dalam pisah(kepala, " ") {
        jika mulaiDengan(bagian, "W") maka lebar = keAngka(potong(bagian, 1, panjang(bagian) - 1)) akhir
        jika mulaiDengan(bagian, "H") maka tinggi = keAngka(potong(bagian, 1, panjang(bagian) - 1)) akhir
        jika mulaiDengan(bagian, "C") maka warna = potong(bagian, 1, panjang(bagian) - 1) akhir
        jika mulaiDengan(bagian, "F") maka
            larik r = pisah(potong(bagian, 1, panjang(bagian) - 1), ":")
            jika panjang(r) == 2 dan keAngka(r[1]) > 0 maka fps = keAngka(r[0]) / keAngka(r[1]) akhir
        akhir
    }
    jika lebar < 2 atau tinggi < 2 atau lebar > 16384 atau tinggi > 16384 maka
        _gbTutupFd(fd)
        lempar("videoBuka(): ukuran video tidak sah")
    akhir
    angka jenis = 0
    jika mulaiDengan(warna, "420") maka jenis = 420 akhir
    jika mulaiDengan(warna, "444") dan tidak mulaiDengan(warna, "444alpha") maka jenis = 444 akhir
    jika warna == "mono" maka jenis = 1 akhir
    jika jenis == 0 maka
        _gbTutupFd(fd)
        lempar("videoBuka(): format warna C" + warna + " belum didukung (pakai -pix_fmt yuv420p)")
    akhir
    kembali [_tandaObjek(), "video", "[Video " + lebar + "x" + tinggi + "]", fd, lebar, tinggi, jenis, fps, 0]
}

fungsi videoInfo(v) {
    // [lebar, tinggi, fps]
    jika tipe(v) != "video" maka lempar("videoInfo(): butuh hasil videoBuka()") akhir
    kembali [v[4], v[5], v[7]]
}

fungsi _gbTutupFd(fd) {
    mentah {
        angka64 f = fd
        syscall(3, f)
    }
}

fungsi _gbBacaBaris(fd, nama) {
    teks s = ""
    mentah {
        angka64 f = fd
        penunjuk<angka8> b = alokasi(1024)
        angka64 n = 0
        selama n < 1000 {
            angka64 r = syscall(0, f, alamat(b) + n, 1)
            jika r <= 0 maka hentikan akhir
            jika b[n] == 10 maka hentikan akhir
            n += 1
        }
        s = bungkusTeks(b, n)
        bebas(b)
    }
    kembali s
}

fungsi videoFrame(v) {
    // frame berikutnya sebagai gambar RGB (atau abu-abu untuk video mono); kosong bila video habis
    jika tipe(v) != "video" maka lempar("videoFrame(): butuh hasil videoBuka()") akhir
    angka fd = v[3]
    jika fd < 0 maka lempar("videoFrame(): video sudah ditutup") akhir
    teks kepala = _gbBacaBaris(fd, "videoFrame()")
    jika kepala == "" maka kembali kosong akhir
    jika tidak mulaiDengan(kepala, "FRAME") maka lempar("videoFrame(): berkas video rusak") akhir
    angka l = v[4]
    angka t = v[5]
    angka jenis = v[6]
    angka cl = l
    angka ct = t
    jika jenis == 420 maka
        cl = lantai((l + 1) / 2)
        ct = lantai((t + 1) / 2)
    akhir
    angka ukuran = l * t
    jika jenis != 1 maka ukuran = l * t + 2 * cl * ct akhir
    milik mentahFrame = tensorBuat8([ukuran])
    angka a = _tsInfo(mentahFrame, "videoFrame()")[0]
    angka dapat = 0
    mentah {
        angka64 f = fd
        angka64 aa = a
        angka64 uk = ukuran
        angka64 d = 0
        selama d < uk {
            angka64 r = syscall(0, f, aa + d, uk - d)
            jika r <= 0 maka hentikan akhir
            d = d + r
        }
        dapat = d
    }
    jika dapat < ukuran maka
        tensorBebas(mentahFrame)
        kembali kosong
    akhir
    v[8] = v[8] + 1
    jika jenis == 1 maka
        milik g1 = gambarBuat(l, t, 1)
        _tsSalinIsi([a, ukuran, 1], _tsInfo(g1, "videoFrame()"))
        tensorBebas(mentahFrame)
        kembali g1
    akhir
    milik g = gambarBuat(l, t, 3)
    angka b = _gbInfo(g, "videoFrame()")[0]
    mentah {
        angka64 aa2 = a
        angka64 bb = b
        angka64 ll = l
        angka64 tt = t
        angka64 cll = cl
        angka64 ctt = ct
        angka64 sub = 1
        jika jenis == 420 maka sub = 2 akhir
        penunjuk<angka8> py = aa2
        penunjuk<angka8> pu = aa2 + ll * tt
        penunjuk<angka8> pv = aa2 + ll * tt + cll * ctt
        penunjuk<angka8> q = bb
        angka64 y = 0
        selama y < tt {
            angka64 x = 0
            selama x < ll {
                // BT.601 rentang terbatas, seperti keluaran ffmpeg -pix_fmt yuv420p
                angka64 yy = py[y * ll + x] - 16
                angka64 ci = (y / sub) * cll + x / sub
                angka64 u = pu[ci] - 128
                angka64 vv = pv[ci] - 128
                angka64 r = bitKanan(298 * yy + 409 * vv + 128, 8)
                angka64 g2 = bitKanan(298 * yy - 100 * u - 208 * vv + 128, 8)
                angka64 b2 = bitKanan(298 * yy + 516 * u + 128, 8)
                jika r < 0 maka r = 0 akhir
                jika r > 255 maka r = 255 akhir
                jika g2 < 0 maka g2 = 0 akhir
                jika g2 > 255 maka g2 = 255 akhir
                jika b2 < 0 maka b2 = 0 akhir
                jika b2 > 255 maka b2 = 255 akhir
                q[(y * ll + x) * 3] = r
                q[(y * ll + x) * 3 + 1] = g2
                q[(y * ll + x) * 3 + 2] = b2
                x += 1
            }
            y += 1
        }
    }
    tensorBebas(mentahFrame)
    kembali g
}

fungsi videoTutup(v) {
    jika tipe(v) != "video" atau v[3] < 0 maka kembali kosong akhir
    _gbTutupFd(v[3])
    v[3] = -1
}

fungsi videoTulisBuka(jalur, lebar, tinggi, fps) {
    // video .y4m baru (4:2:0) untuk ditulis dengan videoTulisFrame(); ubah ke mp4 dengan ffmpeg
    jika fps == kosong maka fps = 25 akhir
    jika lebar != lantai(lebar) atau tinggi != lantai(tinggi) atau lebar < 2 atau tinggi < 2 maka lempar("videoTulisBuka(): ukuran tidak sah") akhir
    angka fd = 0
    teks kepala = "YUV4MPEG2 W" + lebar + " H" + tinggi + " F" + lantai(fps) + ":1 Ip A1:1 C420jpeg\n"
    mentah {
        angka64 f = syscall(2, jalur, 577, 420)
        jika f < 0 maka lempar("videoTulisBuka(): tidak bisa menulis " + jalur) akhir
        angka64 nk = panjang(kepala)
        syscall(1, f, kepala, nk)
        fd = f
    }
    kembali [_tandaObjek(), "videotulis", "[VideoTulis " + lebar + "x" + tinggi + "]", fd, lebar, tinggi]
}

fungsi videoTulisFrame(w, g) {
    // tambah satu frame; gambar harus seukuran video
    jika tipe(w) != "videotulis" maka lempar("videoTulisFrame(): butuh hasil videoTulisBuka()") akhir
    jika w[3] < 0 maka lempar("videoTulisFrame(): video sudah ditutup") akhir
    milik rgb = gambarRGB(g)
    larik i = _gbInfo(rgb, "videoTulisFrame()")
    jika i[2] != w[4] atau i[1] != w[5] maka
        tensorBebas(rgb)
        lempar("videoTulisFrame(): gambar " + i[2] + "x" + i[1] + " tidak seukuran video " + w[4] + "x" + w[5])
    akhir
    angka l = i[2]
    angka t = i[1]
    angka cl = lantai((l + 1) / 2)
    angka ct = lantai((t + 1) / 2)
    milik buf = tensorBuat8([l * t + 2 * cl * ct])
    angka a = i[0]
    angka b = _tsInfo(buf, "videoTulisFrame()")[0]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 ll = l
        angka64 tt = t
        angka64 cll = cl
        angka64 ctt = ct
        penunjuk<angka8> p = aa
        penunjuk<angka8> py = bb
        penunjuk<angka8> pu = bb + ll * tt
        penunjuk<angka8> pv = bb + ll * tt + cll * ctt
        angka64 y = 0
        selama y < tt {
            angka64 x = 0
            selama x < ll {
                angka64 r = p[(y * ll + x) * 3]
                angka64 g2 = p[(y * ll + x) * 3 + 1]
                angka64 b2 = p[(y * ll + x) * 3 + 2]
                py[y * ll + x] = bitKanan(66 * r + 129 * g2 + 25 * b2 + 128, 8) + 16
                x += 1
            }
            y += 1
        }
        // kroma: rata-rata kotak 2x2
        angka64 cy = 0
        selama cy < ctt {
            angka64 cx = 0
            selama cx < cll {
                angka64 jr = 0
                angka64 jg = 0
                angka64 jb = 0
                angka64 nk = 0
                angka64 dy = 0
                selama dy < 2 {
                    angka64 dx = 0
                    selama dx < 2 {
                        angka64 sy = cy * 2 + dy
                        angka64 sx = cx * 2 + dx
                        jika sy < tt dan sx < ll maka
                            jr = jr + p[(sy * ll + sx) * 3]
                            jg = jg + p[(sy * ll + sx) * 3 + 1]
                            jb = jb + p[(sy * ll + sx) * 3 + 2]
                            nk += 1
                        akhir
                        dx += 1
                    }
                    dy += 1
                }
                jr = jr / nk
                jg = jg / nk
                jb = jb / nk
                pu[cy * cll + cx] = bitKanan(0 - 38 * jr - 74 * jg + 112 * jb + 128, 8) + 128
                pv[cy * cll + cx] = bitKanan(112 * jr - 94 * jg - 18 * jb + 128, 8) + 128
                cx += 1
            }
            cy += 1
        }
        angka64 f = w[3]
        syscall(1, f, "FRAME\n", 6)
        angka64 n = ll * tt + 2 * cll * ctt
        angka64 tulis = 0
        selama tulis < n {
            angka64 rr = syscall(1, f, bb + tulis, n - tulis)
            jika rr <= 0 maka hentikan akhir
            tulis = tulis + rr
        }
    }
    tensorBebas(buf)
    tensorBebas(rgb)
}

fungsi videoTulisTutup(w) {
    jika tipe(w) != "videotulis" atau w[3] < 0 maka kembali kosong akhir
    _gbTutupFd(w[3])
    w[3] = -1
}

// BMP

fungsi _gbBaca32(a, o) {
    kembali _gbByte(a, o) + _gbByte(a, o + 1) * 256 + _gbByte(a, o + 2) * 65536 + _gbByte(a, o + 3) * 16777216
}

fungsi _gbBacaBmp(a, n, jalur) {
    angka data = _gbBaca32(a, 10)
    angka lebar = _gbBaca32(a, 18)
    angka tinggiMentah = _gbBaca32(a, 22)
    angka bit_ = _gbByte(a, 28) + _gbByte(a, 29) * 256
    angka kompresi = _gbBaca32(a, 30)
    angka atasDulu = 0
    angka tinggi = tinggiMentah
    jika tinggiMentah >= 2147483648 maka
        tinggi = 4294967296 - tinggiMentah
        atasDulu = 1
    akhir
    jika (bit_ != 24 dan bit_ != 32) atau (kompresi != 0 dan kompresi != 3) maka lempar("gambarBaca(): hanya BMP 24 atau 32 bit tanpa kompresi") akhir
    jika lebar < 1 atau tinggi < 1 atau lebar > 65536 atau tinggi > 65536 maka lempar("gambarBaca(): ukuran BMP rusak") akhir
    angka bpp = bit_ / 8
    angka baris = lantai((lebar * bpp + 3) / 4) * 4
    jika data + baris * tinggi > n maka lempar("gambarBaca(): " + jalur + " terpotong") akhir
    milik g = gambarBuat(lebar, tinggi, 3)
    angka b = _gbInfo(g, "gambarBaca()")[0]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 dd = data
        angka64 l = lebar
        angka64 t = tinggi
        angka64 bp = bpp
        angka64 br = baris
        angka64 ad = atasDulu
        penunjuk<angka8> p = aa
        penunjuk<angka8> q = bb
        angka64 y = 0
        selama y < t {
            angka64 sy = t - 1 - y
            jika ad == 1 maka sy = y akhir
            angka64 x = 0
            selama x < l {
                angka64 o = dd + sy * br + x * bp
                q[(y * l + x) * 3] = p[o + 2]
                q[(y * l + x) * 3 + 1] = p[o + 1]
                q[(y * l + x) * 3 + 2] = p[o]
                x += 1
            }
            y += 1
        }
    }
    kembali g
}

fungsi _gbSimpanBmp(g, jalur) {
    milik rgb = gambarRGB(g)
    larik i = _gbInfo(rgb, "gambarSimpan()")
    angka l = i[2]
    angka t = i[1]
    angka baris = lantai((l * 3 + 3) / 4) * 4
    angka total = 54 + baris * t
    milik buf = tensorBuat8([total])
    angka a = i[0]
    angka b = _tsInfo(buf, "gambarSimpan()")[0]
    mentah {
        angka64 aa = a
        angka64 bb = b
        angka64 ll = l
        angka64 tt = t
        angka64 br = baris
        angka64 tot = total
        penunjuk<angka8> p = aa
        penunjuk<angka8> q = bb
        penunjuk<angka32> h = bb + 2
        q[0] = 66
        q[1] = 77
        h[0] = tot
        h[2] = 54
        h[3] = 40
        h[4] = ll
        h[5] = tt
        penunjuk<angka16> h16 = bb + 26
        h16[0] = 1
        h16[1] = 24
        h[8] = br * tt
        h[9] = 2835
        h[10] = 2835
        angka64 y = 0
        selama y < tt {
            angka64 sy = tt - 1 - y
            angka64 x = 0
            selama x < ll {
                angka64 o = 54 + sy * br + x * 3
                q[o] = p[(y * ll + x) * 3 + 2]
                q[o + 1] = p[(y * ll + x) * 3 + 1]
                q[o + 2] = p[(y * ll + x) * 3]
                x += 1
            }
            y += 1
        }
    }
    _gbTulisBerkas(jalur, "", b, total, "gambarSimpan()")
    tensorBebas(buf)
    tensorBebas(rgb)
}

// JPEG baseline
//
// Decoder JPEG sekuensial (SOF0): Huffman, dequantisasi, IDCT, YCbCr ke RGB, upsample kroma.
// Dipakai gambarBaca() untuk berkas .jpg/.jpeg dan kamera.lp untuk frame MJPEG. JPEG progresif (SOF2) ditolak.

angka _jpgZig = 0

tak_aman fungsi _jpgSiapZig() {
    jika _jpgZig != 0 maka kembali 0 akhir
    penunjuk<angka64> z = alokasi(64 * 8)
    z[0]=0 z[1]=1 z[2]=8 z[3]=16 z[4]=9 z[5]=2 z[6]=3 z[7]=10
    z[8]=17 z[9]=24 z[10]=32 z[11]=25 z[12]=18 z[13]=11 z[14]=4 z[15]=5
    z[16]=12 z[17]=19 z[18]=26 z[19]=33 z[20]=40 z[21]=48 z[22]=41 z[23]=34
    z[24]=27 z[25]=20 z[26]=13 z[27]=6 z[28]=7 z[29]=14 z[30]=21 z[31]=28
    z[32]=35 z[33]=42 z[34]=49 z[35]=56 z[36]=57 z[37]=50 z[38]=43 z[39]=36
    z[40]=29 z[41]=22 z[42]=15 z[43]=23 z[44]=30 z[45]=37 z[46]=44 z[47]=51
    z[48]=58 z[49]=59 z[50]=52 z[51]=45 z[52]=38 z[53]=31 z[54]=39 z[55]=46
    z[56]=53 z[57]=60 z[58]=61 z[59]=54 z[60]=47 z[61]=55 z[62]=62 z[63]=63
    _jpgZig = alamat(z)
    kembali 0
}

// isi tabel Huffman dari badan segmen DHT p[seg..ujung). Hasil 0 ok, -1 rusak
tak_aman fungsi _jpgDht(angka64 a, angka64 seg, angka64 ujung, angka64 huff) -> angka64 {
    penunjuk<angka8> p = a
    angka64 p3 = seg
    selama p3 < ujung {
        angka64 tc = bitKanan(p[p3], 4)
        angka64 hid = bitAND(p[p3], 15)
        jika tc > 1 atau hid > 3 atau p3 + 17 > ujung maka kembali 0 - 1 akhir
        penunjuk<mengambang64> T = huff + (tc * 4 + hid) * 307 * 8
        angka64 total = 0
        angka64 l = 1
        selama l <= 16 {
            total = total + p[p3 + l]
            l += 1
        }
        jika total > 256 atau p3 + 17 + total > ujung maka kembali 0 - 1 akhir
        angka64 kode = 0
        angka64 kk = 0
        l = 1
        selama l <= 16 {
            angka64 cnt = p[p3 + l]
            // kode sepanjang l bit tidak boleh lebih dari 2^l
            jika kode + cnt > bitKiri(1, l) maka kembali 0 - 1 akhir
            T[34 + l] = mengambang64(kk)
            T[17 + l] = mengambang64(kode)
            jika cnt > 0 maka T[l] = mengambang64(kode + cnt - 1) selain T[l] = 0.0 - 1.0 akhir
            kode = bitKiri(kode + cnt, 1)
            angka64 j = 0
            selama j < cnt {
                T[51 + kk] = mengambang64(p[p3 + 17 + kk])
                kk += 1
                j += 1
            }
            l += 1
        }
        p3 += 17 + total
    }
    kembali 0
}

// parse penanda sampai SOS; isi info, quant, huff, comp. Hasil 0 ok, -1 rusak, -2 progresif, -3 jenis lain
tak_aman fungsi _jpgHeader(angka64 a, angka64 n, angka64 info) {
    _jpgSiapZig()
    penunjuk<angka8> p = a
    penunjuk<mengambang64> inf = info
    penunjuk<mengambang64> q = angka64(inf[6])
    angka64 huff = angka64(inf[7])
    penunjuk<mengambang64> cp = angka64(inf[8])
    angka64 zgAlamat = _jpgZig
    penunjuk<angka64> zig = zgAlamat
    // kosongkan maxcode semua tabel
    angka64 ti = 0
    selama ti < 8 {
        penunjuk<mengambang64> T = huff + ti * 307 * 8
        angka64 l0 = 1
        selama l0 <= 16 { T[l0] = 0.0 - 1.0 l0 += 1 }
        ti += 1
    }
    jika p[0] != 255 atau p[1] != 216 maka kembali 0 - 1 akhir
    angka64 pos = 2
    angka64 restart = 0
    angka64 adaDht = 0
    angka64 adaSof = 0
    selama pos + 4 <= n {
        jika p[pos] != 255 maka kembali 0 - 1 akhir
        // FF berulang sebelum penanda itu pengisi yang sah
        selama pos + 4 < n dan p[pos + 1] == 255 { pos += 1 }
        angka64 m = p[pos + 1]
        pos += 2
        jika m == 217 maka kembali 0 - 1 akhir
        angka64 len = p[pos] * 256 + p[pos + 1]
        angka64 seg = pos + 2
        angka64 ujung = pos + len
        jika ujung > n atau len < 2 maka kembali 0 - 1 akhir
        jika m == 192 atau m == 193 maka
            // panjang segmen harus memuat semua komponen; hanya 8 bit, abu-abu atau YCbCr
            jika adaSof == 1 atau len < 8 maka kembali 0 - 1 akhir
            jika len < 8 + 3 * p[seg + 5] maka kembali 0 - 1 akhir
            jika p[seg] != 8 maka kembali 0 - 3 akhir
            adaSof = 1
            angka64 tinggi = p[seg + 1] * 256 + p[seg + 2]
            angka64 lebar = p[seg + 3] * 256 + p[seg + 4]
            angka64 nc = p[seg + 5]
            jika lebar < 1 atau tinggi < 1 maka kembali 0 - 1 akhir
            jika nc != 1 dan nc != 3 maka kembali 0 - 3 akhir
            inf[0] = mengambang64(lebar)
            inf[1] = mengambang64(tinggi)
            inf[2] = mengambang64(nc)
            angka64 hmax = 1
            angka64 vmax = 1
            angka64 c = 0
            selama c < nc {
                angka64 base = seg + 6 + c * 3
                angka64 samp = p[base + 1]
                angka64 h = bitKanan(samp, 4)
                angka64 vv = bitAND(samp, 15)
                jika h < 1 atau h > 4 atau vv < 1 atau vv > 4 atau p[base + 2] > 3 maka kembali 0 - 1 akhir
                // satu komponen tidak pernah diselang-seling, jadi faktornya tidak berarti
                jika nc == 1 maka
                    h = 1
                    vv = 1
                akhir
                cp[c * 9] = mengambang64(p[base])
                cp[c * 9 + 1] = mengambang64(h)
                cp[c * 9 + 2] = mengambang64(vv)
                cp[c * 9 + 3] = mengambang64(p[base + 2])
                jika h > hmax maka hmax = h akhir
                jika vv > vmax maka vmax = vv akhir
                c += 1
            }
            inf[4] = mengambang64(hmax)
            inf[5] = mengambang64(vmax)
        akhir
        jika m == 194 maka kembali 0 - 2 akhir
        jika m == 219 maka
            angka64 p2 = seg
            selama p2 < ujung {
                angka64 pq = bitKanan(p[p2], 4)
                angka64 id = bitAND(p[p2], 15)
                jika id > 3 maka kembali 0 - 1 akhir
                p2 += 1
                jika pq > 1 atau p2 + 64 * (pq + 1) > ujung maka kembali 0 - 1 akhir
                angka64 k = 0
                selama k < 64 {
                    angka64 nilai = p[p2]
                    p2 += 1
                    jika pq == 1 maka
                        nilai = nilai * 256 + p[p2]
                        p2 += 1
                    akhir
                    q[id * 64 + zig[k]] = mengambang64(nilai)
                    k += 1
                }
            }
        akhir
        jika m == 196 maka
            jika _jpgDht(a, seg, ujung, huff) != 0 maka kembali 0 - 1 akhir
            adaDht = 1
        akhir
        jika m == 221 maka
            jika len < 4 maka kembali 0 - 1 akhir
            restart = p[seg] * 256 + p[seg + 1]
        akhir
        jika m == 218 maka
            // semua komponen harus ada di satu scan (scan terpisah belum didukung)
            jika adaSof == 0 atau len < 3 maka kembali 0 - 1 akhir
            angka64 ns = p[seg]
            jika ns != angka64(inf[2]) maka kembali 0 - 3 akhir
            jika len < 6 + 2 * ns maka kembali 0 - 1 akhir
            angka64 cocok = 0
            angka64 c2 = 0
            selama c2 < ns {
                angka64 cs = p[seg + 1 + c2 * 2]
                angka64 td = p[seg + 2 + c2 * 2]
                jika bitKanan(td, 4) > 3 atau bitAND(td, 15) > 3 maka kembali 0 - 1 akhir
                angka64 ci = 0
                selama ci < angka64(inf[2]) {
                    jika angka64(cp[ci * 9]) == cs maka
                        cocok += 1
                        cp[ci * 9 + 4] = mengambang64(bitKanan(td, 4))
                        cp[ci * 9 + 5] = mengambang64(bitAND(td, 15) + 4)
                    akhir
                    ci += 1
                }
                c2 += 1
            }
            jika cocok != ns maka kembali 0 - 1 akhir
            inf[14] = mengambang64(adaDht)
            inf[3] = mengambang64(restart)
            inf[13] = mengambang64(seg + 1 + ns * 2 + 3)
            kembali 0
        akhir
        pos = ujung
    }
    kembali 0 - 1
}

// aliran entropi. st = [posisi, bit yang sudah dibaca (rata kanan), banyaknya bit, penanda, panjang data,
// 1 bila data habis sebelum selesai, banyaknya bit nol tambahan sesudah data habis]

tak_aman fungsi _jpgIsi(penunjuk<angka64> s, penunjuk<angka8> p) {
    // tambah bit sampai paling sedikit 32, byte demi byte: FF00 menjadi FF, dan sesudah penanda diisi nol
    angka64 pos = s[0]
    angka64 buf = s[1]
    angka64 nb = s[2]
    angka64 akhir_ = s[4]
    selama nb < 32 {
        angka64 b = 0
        jika s[3] == 0 dan pos < akhir_ maka
            b = p[pos]
            pos += 1
            jika b == 255 maka
                angka64 di_ = pos
                selama di_ < akhir_ dan p[di_] == 255 { di_ += 1 }
                jika di_ < akhir_ dan p[di_] == 0 maka
                    pos = di_ + 1
                selain
                    // penanda, atau data habis: posisinya tetap di FF supaya bisa dicari lagi
                    pos = pos - 1
                    s[3] = 1
                    s[6] = s[6] + 8
                    b = 0
                akhir
            akhir
        selain
            s[3] = 1
            s[6] = s[6] + 8
        akhir
        buf = buf * 256 + b
        nb += 8
    }
    s[0] = pos
    s[1] = buf
    s[2] = nb
    kembali 0
}

tak_aman fungsi _jpgCepat(angka64 huff, angka64 tabel) {
    // tabel cepat dari hasil _jpgDht, 8 KB per tabel: 1024 isi untuk 10 bit berikutnya, lalu batas dan selisih
    // kode menurut panjangnya (512 dan 536 dalam satuan 8 byte), lalu simbolnya (byte ke-4608).
    // Isi: bit 0-5 bit yang dipakai, 8-11 lompatan, 12-15 ukuran, 16 nilainya sudah termasuk, 17-28 nilai + 1024
    angka64 ti = 0
    selama ti < 8 {
        penunjuk<mengambang64> T = huff + ti * 307 * 8
        angka64 dasar = tabel + ti * 8192
        penunjuk<angka32> F = dasar
        penunjuk<angka64> L = dasar
        penunjuk<angka8> V = dasar + 4608
        angka64 i = 0
        selama i < 512 {
            L[i] = 0
            i += 1
        }
        i = 0
        selama i < 256 {
            V[i] = angka64(T[51 + i])
            i += 1
        }
        angka64 batas = 0
        angka64 l = 1
        selama l <= 16 {
            angka64 maks = angka64(T[l])
            angka64 kode = angka64(T[17 + l])
            angka64 selisih = angka64(T[34 + l]) - kode
            L[536 + l] = selisih
            jika maks >= 0 maka
                batas = bitKiri(maks + 1, 16 - l)
                jika l <= 10 maka
                    selama kode <= maks {
                        angka64 rs = V[selisih + kode]
                        angka64 s = bitAND(rs, 15)
                        angka64 sisa = 10 - l
                        angka64 k = bitKiri(kode, sisa)
                        angka64 ujung = k + bitKiri(1, sisa)
                        angka64 polos = l + bitAND(rs, 240) * 16 + s * 4096
                        selama k < ujung {
                            angka64 e_ = polos
                            jika s > 0 dan s <= sisa maka
                                angka64 v = bitAND(bitKanan(k, sisa - s), bitKiri(1, s) - 1)
                                jika v < bitKiri(1, s - 1) maka v = v - bitKiri(1, s) + 1 akhir
                                e_ = polos + s + 65536 + (v + 1024) * 131072
                            akhir
                            F[k] = e_
                            k += 1
                        }
                        kode += 1
                    }
                akhir
            akhir
            L[512 + l] = batas
            l += 1
        }
        ti += 1
    }
    kembali 0
}

tak_aman fungsi _jpgBlok(penunjuk<angka64> s, angka64 a, penunjuk<angka64> t, penunjuk<angka64> pred, penunjuk<angka16> blok) -> angka64 {
    // satu blok 8x8: koefisien yang sudah didequantisasi ke blok (yang sudah nol). t = [tabel DC, tabel AC,
    // kuantisasi urutan zigzag, zigzag]. Hasil: nomor zigzag koefisien terakhir yang bukan nol
    angka64 pos = s[0]
    angka64 buf = s[1]
    angka64 nb = s[2]
    penunjuk<angka32> F = t[0]
    penunjuk<angka64> q = t[2]
    penunjuk<angka8> zig = t[3]
    angka64 k = 0
    angka64 terakhir = 0
    selama k < 64 {
        jika nb < 32 maka
            angka64 w = 255
            jika pos + 4 <= s[4] maka
                penunjuk<angka32> p4 = a + pos
                w = p4[0]
            akhir
            // ada byte FF di antara empat byte ini?
            jika bitAND(bitAND(0xFFFFFFFF - w - 0x01010101, w), 0x80808080) == 0 maka
                buf = buf * 4294967296 + bitAND(w, 255) * 16777216 + bitAND(w, 65280) * 256 + bitAND(bitKanan(w, 8), 65280) + bitKanan(w, 24)
                nb += 32
                pos += 4
            selain
                s[0] = pos
                s[1] = buf
                s[2] = nb
                _jpgIsi(alamat(s), a)
                pos = s[0]
                buf = s[1]
                nb = s[2]
            akhir
        akhir
        angka64 e_ = F[bitAND(bitKanan(buf, nb - 10), 1023)]
        jika bitAND(e_, 65536) != 0 maka
            nb = nb - bitAND(e_, 63)
            jika k == 0 maka
                angka64 dc = pred[0] + bitKanan(e_, 17) - 1024
                pred[0] = dc
                blok[0] = dc * q[0]
                F = t[1]
                k = 1
            selain
                k += bitAND(bitKanan(e_, 8), 15)
                jika k > 63 maka hentikan akhir
                blok[zig[k]] = (bitKanan(e_, 17) - 1024) * q[k]
                terakhir = k
                k += 1
            akhir
            lewati
        akhir
        angka64 r = bitAND(bitKanan(e_, 8), 15)
        angka64 u = bitAND(bitKanan(e_, 12), 15)
        jika e_ != 0 maka
            nb = nb - bitAND(e_, 63)
        selain
            // kode lebih panjang dari 10 bit
            penunjuk<angka64> L = alamat(F)
            angka64 p16 = bitAND(bitKanan(buf, nb - 16), 65535)
            angka64 l = 11
            selama l < 16 dan p16 >= L[512 + l] { l += 1 }
            angka64 rs = 0
            jika p16 < L[512 + l] maka
                penunjuk<angka8> V = alamat(F) + 4608
                rs = V[bitAND(bitKanan(p16, 16 - l) + L[536 + l], 255)]
            akhir
            r = bitKanan(rs, 4)
            u = bitAND(rs, 15)
            nb = nb - l
        akhir
        angka64 v = 0
        jika u > 0 maka
            nb = nb - u
            v = bitAND(bitKanan(buf, nb), bitKiri(1, u) - 1)
            jika v < bitKiri(1, u - 1) maka v = v - bitKiri(1, u) + 1 akhir
        akhir
        jika k == 0 maka
            angka64 dc = pred[0] + v
            pred[0] = dc
            blok[0] = dc * q[0]
            F = t[1]
            k = 1
            lewati
        akhir
        jika u == 0 maka
            jika r != 15 maka hentikan akhir
            k += 16
            lewati
        akhir
        k += r
        jika k > 63 maka hentikan akhir
        blok[zig[k]] = v * q[k]
        terakhir = k
        k += 1
    }
    s[0] = pos
    s[1] = buf
    s[2] = nb
    // bit nol tambahan sudah terpakai: datanya terpotong
    jika s[6] > nb maka s[5] = 1 akhir
    kembali terakhir
}

// tetapan SIMD: pasangan pengali IDCT (8), pembulatan (2), lalu untuk warna dan kroma. Selalu rata 16 byte
angka _jpgTetap = 0

tak_aman fungsi _jpgDua(penunjuk<angka64> t, angka64 v) {
    t[0] = v
    t[1] = v
    kembali 0
}

tak_aman fungsi _jpgSiapTetap() {
    jika _jpgTetap != 0 maka kembali 0 akhir
    penunjuk<angka8> asal = alokasi(24 * 16 + 16)
    penunjuk<angka64> t = bitAND(alamat(asal) + 15, 0 - 16)
    // IDCT
    _jpgDua(alamat(t) + 0, 0x25A1E6DC25A1E6DC)
    _jpgDua(alamat(t) + 16, 0x192525A1192525A1)
    _jpgDua(alamat(t) + 32, 0xE333ECC1E333ECC1)
    _jpgDua(alamat(t) + 48, 0x133EE333133EE333)
    _jpgDua(alamat(t) + 64, 0xADFDEFB0ADFDEFB0)
    _jpgDua(alamat(t) + 80, 0x1051ADFD1051ADFD)
    _jpgDua(alamat(t) + 96, 0x115129CF115129CF)
    _jpgDua(alamat(t) + 112, 0xD6301151D6301151)
    // pembulatan 11 dan 18 bit
    _jpgDua(alamat(t) + 128, 0x40000000400)
    _jpgDua(alamat(t) + 144, 0x2000000020000)
    // tengah
    _jpgDua(alamat(t) + 160, 0x8080808080808080)
    // warna: 128, 0.402, -0.228, (-0.34414, 0.28586), setengah, 1
    _jpgDua(alamat(t) + 176, 0x80008000800080)
    _jpgDua(alamat(t) + 192, 0x66E966E966E966E9)
    _jpgDua(alamat(t) + 208, 0xC5A2C5A2C5A2C5A2)
    _jpgDua(alamat(t) + 224, 0x492EA7E6492EA7E6)
    _jpgDua(alamat(t) + 240, 0x800000008000)
    _jpgDua(alamat(t) + 256, 0x1000100010001)
    // topeng RGB
    _jpgDua(alamat(t) + 272, 0xFFFFFF)
    _jpgDua(alamat(t) + 288, 0xFFFFFF000000)
    // kroma: 2, 8, 7
    _jpgDua(alamat(t) + 304, 0x2000200020002)
    _jpgDua(alamat(t) + 320, 0x8000800080008)
    _jpgDua(alamat(t) + 336, 0x7000700070007)
    angka64 al = alamat(t)
    _jpgTetap = al
    kembali 0
}

tak_aman fungsi _jpgIdct(penunjuk<angka16> b, angka64 t, angka64 o, angka64 lebar, angka64 terakhir) {
    // IDCT 8x8 dengan SSE2, langsung ke bidang o. Hitungannya sama dengan jidctint milik libjpeg.
    // t: 96 byte untuk menyimpan xmm8 sampai xmm13
    jika terakhir == 0 maka
        // hanya DC: satu warna rata
        angka64 v = b[0]
        jika v > 32767 maka v = v - 65536 akhir
        v = bitKanan(v * 4 + 16, 5) + 128
        jika v < 0 maka v = 0 akhir
        jika v > 255 maka v = 255 akhir
        v = v * 0x0101010101010101
        angka64 y = 0
        selama y < 8 {
            penunjuk<angka64> w = o
            w[0] = v
            o += lebar
            y += 1
        }
        kembali 0
    akhir
    angka64 tetap = _jpgTetap
    asm {
        "mov rsi, #{b}"
        "mov r8, #{t}"
        "mov rdi, #{o}"
        "mov rdx, #{lebar}"
        "mov rcx, #{tetap}"
        "movdqu [r8 + 0], xmm8"
        "movdqu [r8 + 16], xmm9"
        "movdqu [r8 + 32], xmm10"
        "movdqu [r8 + 48], xmm11"
        "movdqu [r8 + 64], xmm12"
        "movdqu [r8 + 80], xmm13"
        "movdqu xmm0, [rsi + 0]"
        "movdqu xmm1, [rsi + 16]"
        "movdqu xmm2, [rsi + 32]"
        "movdqu xmm3, [rsi + 48]"
        "movdqu xmm4, [rsi + 64]"
        "movdqu xmm5, [rsi + 80]"
        "movdqu xmm6, [rsi + 96]"
        "movdqu xmm7, [rsi + 112]"
        // kolom
        "movdqa xmm8, xmm3"
        "paddw xmm8, xmm7"
        "movdqa xmm9, xmm1"
        "paddw xmm9, xmm5"
        "movdqa xmm10, xmm8"
        "punpcklwd xmm10, xmm9"
        "punpckhwd xmm8, xmm9"
        "movdqa xmm9, xmm10"
        "movdqa xmm11, xmm8"
        "pmaddwd xmm10, [rcx]"
        "pmaddwd xmm8, [rcx]"
        "pmaddwd xmm9, [rcx + 16]"
        "pmaddwd xmm11, [rcx + 16]"
        "movdqa xmm12, xmm7"
        "punpcklwd xmm12, xmm1"
        "punpckhwd xmm7, xmm1"
        "movdqa xmm13, xmm12"
        "movdqa xmm1, xmm7"
        "pmaddwd xmm12, [rcx + 32]"
        "pmaddwd xmm7, [rcx + 32]"
        "pmaddwd xmm13, [rcx + 48]"
        "pmaddwd xmm1, [rcx + 48]"
        "paddd xmm12, xmm10"
        "paddd xmm7, xmm8"
        "paddd xmm13, xmm9"
        "paddd xmm1, xmm11"
        "movdqa xmm14, xmm5"
        "punpcklwd xmm14, xmm3"
        "punpckhwd xmm5, xmm3"
        "movdqa xmm15, xmm14"
        "movdqa xmm3, xmm5"
        "pmaddwd xmm14, [rcx + 64]"
        "pmaddwd xmm5, [rcx + 64]"
        "pmaddwd xmm15, [rcx + 80]"
        "pmaddwd xmm3, [rcx + 80]"
        "paddd xmm14, xmm9"
        "paddd xmm5, xmm11"
        "paddd xmm15, xmm10"
        "paddd xmm3, xmm8"
        "movdqa xmm8, xmm2"
        "punpcklwd xmm8, xmm6"
        "punpckhwd xmm2, xmm6"
        "movdqa xmm9, xmm8"
        "movdqa xmm6, xmm2"
        "pmaddwd xmm8, [rcx + 96]"
        "pmaddwd xmm2, [rcx + 96]"
        "pmaddwd xmm9, [rcx + 112]"
        "pmaddwd xmm6, [rcx + 112]"
        "movdqa xmm10, xmm0"
        "paddw xmm0, xmm4"
        "psubw xmm10, xmm4"
        "pxor xmm4, xmm4"
        "punpcklwd xmm4, xmm0"
        "psrad xmm4, 3"
        "pxor xmm11, xmm11"
        "punpckhwd xmm11, xmm0"
        "psrad xmm11, 3"
        "pxor xmm0, xmm0"
        "punpcklwd xmm0, xmm10"
        "psrad xmm0, 3"
        "punpckhwd xmm10, xmm10"
        "psrad xmm10, 16"
        "pslld xmm10, 13"
        "paddd xmm4, [rcx + 128]"
        "paddd xmm11, [rcx + 128]"
        "paddd xmm0, [rcx + 128]"
        "paddd xmm10, [rcx + 128]"
        "psubd xmm4, xmm8"
        "paddd xmm8, xmm8"
        "paddd xmm8, xmm4"
        "psubd xmm11, xmm2"
        "paddd xmm2, xmm2"
        "paddd xmm2, xmm11"
        "psubd xmm0, xmm9"
        "paddd xmm9, xmm9"
        "paddd xmm9, xmm0"
        "psubd xmm10, xmm6"
        "paddd xmm6, xmm6"
        "paddd xmm6, xmm10"
        "psubd xmm8, xmm13"
        "paddd xmm13, xmm13"
        "paddd xmm13, xmm8"
        "psubd xmm2, xmm1"
        "paddd xmm1, xmm1"
        "paddd xmm1, xmm2"
        "psrad xmm8, 11"
        "psrad xmm2, 11"
        "psrad xmm13, 11"
        "psrad xmm1, 11"
        "packssdw xmm13, xmm1"
        "packssdw xmm8, xmm2"
        "psubd xmm9, xmm15"
        "paddd xmm15, xmm15"
        "paddd xmm15, xmm9"
        "psubd xmm6, xmm3"
        "paddd xmm3, xmm3"
        "paddd xmm3, xmm6"
        "psrad xmm9, 11"
        "psrad xmm6, 11"
        "psrad xmm15, 11"
        "psrad xmm3, 11"
        "packssdw xmm15, xmm3"
        "packssdw xmm9, xmm6"
        "psubd xmm0, xmm14"
        "paddd xmm14, xmm14"
        "paddd xmm14, xmm0"
        "psubd xmm10, xmm5"
        "paddd xmm5, xmm5"
        "paddd xmm5, xmm10"
        "psrad xmm0, 11"
        "psrad xmm10, 11"
        "psrad xmm14, 11"
        "psrad xmm5, 11"
        "packssdw xmm14, xmm5"
        "packssdw xmm0, xmm10"
        "psubd xmm4, xmm12"
        "paddd xmm12, xmm12"
        "paddd xmm12, xmm4"
        "psubd xmm11, xmm7"
        "paddd xmm7, xmm7"
        "paddd xmm7, xmm11"
        "psrad xmm4, 11"
        "psrad xmm11, 11"
        "psrad xmm12, 11"
        "psrad xmm7, 11"
        "packssdw xmm12, xmm7"
        "packssdw xmm4, xmm11"
        // baris menjadi kolom
        "movdqa xmm1, xmm13"
        "punpcklwd xmm13, xmm15"
        "punpckhwd xmm1, xmm15"
        "movdqa xmm2, xmm14"
        "punpcklwd xmm14, xmm12"
        "punpckhwd xmm2, xmm12"
        "movdqa xmm3, xmm4"
        "punpcklwd xmm4, xmm0"
        "punpckhwd xmm3, xmm0"
        "movdqa xmm5, xmm9"
        "punpcklwd xmm9, xmm8"
        "punpckhwd xmm5, xmm8"
        "movdqa xmm6, xmm13"
        "punpckldq xmm13, xmm14"
        "punpckhdq xmm6, xmm14"
        "movdqa xmm7, xmm1"
        "punpckldq xmm1, xmm2"
        "punpckhdq xmm7, xmm2"
        "movdqa xmm10, xmm4"
        "punpckldq xmm4, xmm9"
        "punpckhdq xmm10, xmm9"
        "movdqa xmm11, xmm3"
        "punpckldq xmm3, xmm5"
        "punpckhdq xmm11, xmm5"
        "movdqa xmm0, xmm13"
        "punpcklqdq xmm0, xmm4"
        "punpckhqdq xmm13, xmm4"
        "movdqa xmm2, xmm6"
        "punpcklqdq xmm2, xmm10"
        "punpckhqdq xmm6, xmm10"
        "movdqa xmm4, xmm1"
        "punpcklqdq xmm4, xmm3"
        "punpckhqdq xmm1, xmm3"
        "movdqa xmm9, xmm7"
        "punpcklqdq xmm9, xmm11"
        "punpckhqdq xmm7, xmm11"
        "movdqa xmm3, xmm6"
        "movdqa xmm6, xmm9"
        "movdqa xmm5, xmm1"
        "movdqa xmm1, xmm13"
        // baris
        "movdqa xmm8, xmm3"
        "paddw xmm8, xmm7"
        "movdqa xmm9, xmm1"
        "paddw xmm9, xmm5"
        "movdqa xmm10, xmm8"
        "punpcklwd xmm10, xmm9"
        "punpckhwd xmm8, xmm9"
        "movdqa xmm9, xmm10"
        "movdqa xmm11, xmm8"
        "pmaddwd xmm10, [rcx]"
        "pmaddwd xmm8, [rcx]"
        "pmaddwd xmm9, [rcx + 16]"
        "pmaddwd xmm11, [rcx + 16]"
        "movdqa xmm12, xmm7"
        "punpcklwd xmm12, xmm1"
        "punpckhwd xmm7, xmm1"
        "movdqa xmm13, xmm12"
        "movdqa xmm1, xmm7"
        "pmaddwd xmm12, [rcx + 32]"
        "pmaddwd xmm7, [rcx + 32]"
        "pmaddwd xmm13, [rcx + 48]"
        "pmaddwd xmm1, [rcx + 48]"
        "paddd xmm12, xmm10"
        "paddd xmm7, xmm8"
        "paddd xmm13, xmm9"
        "paddd xmm1, xmm11"
        "movdqa xmm14, xmm5"
        "punpcklwd xmm14, xmm3"
        "punpckhwd xmm5, xmm3"
        "movdqa xmm15, xmm14"
        "movdqa xmm3, xmm5"
        "pmaddwd xmm14, [rcx + 64]"
        "pmaddwd xmm5, [rcx + 64]"
        "pmaddwd xmm15, [rcx + 80]"
        "pmaddwd xmm3, [rcx + 80]"
        "paddd xmm14, xmm9"
        "paddd xmm5, xmm11"
        "paddd xmm15, xmm10"
        "paddd xmm3, xmm8"
        "movdqa xmm8, xmm2"
        "punpcklwd xmm8, xmm6"
        "punpckhwd xmm2, xmm6"
        "movdqa xmm9, xmm8"
        "movdqa xmm6, xmm2"
        "pmaddwd xmm8, [rcx + 96]"
        "pmaddwd xmm2, [rcx + 96]"
        "pmaddwd xmm9, [rcx + 112]"
        "pmaddwd xmm6, [rcx + 112]"
        "movdqa xmm10, xmm0"
        "paddw xmm0, xmm4"
        "psubw xmm10, xmm4"
        "pxor xmm4, xmm4"
        "punpcklwd xmm4, xmm0"
        "psrad xmm4, 3"
        "pxor xmm11, xmm11"
        "punpckhwd xmm11, xmm0"
        "psrad xmm11, 3"
        "pxor xmm0, xmm0"
        "punpcklwd xmm0, xmm10"
        "psrad xmm0, 3"
        "punpckhwd xmm10, xmm10"
        "psrad xmm10, 16"
        "pslld xmm10, 13"
        "paddd xmm4, [rcx + 144]"
        "paddd xmm11, [rcx + 144]"
        "paddd xmm0, [rcx + 144]"
        "paddd xmm10, [rcx + 144]"
        "psubd xmm4, xmm8"
        "paddd xmm8, xmm8"
        "paddd xmm8, xmm4"
        "psubd xmm11, xmm2"
        "paddd xmm2, xmm2"
        "paddd xmm2, xmm11"
        "psubd xmm0, xmm9"
        "paddd xmm9, xmm9"
        "paddd xmm9, xmm0"
        "psubd xmm10, xmm6"
        "paddd xmm6, xmm6"
        "paddd xmm6, xmm10"
        "psubd xmm8, xmm13"
        "paddd xmm13, xmm13"
        "paddd xmm13, xmm8"
        "psubd xmm2, xmm1"
        "paddd xmm1, xmm1"
        "paddd xmm1, xmm2"
        "psrad xmm8, 18"
        "psrad xmm2, 18"
        "psrad xmm13, 18"
        "psrad xmm1, 18"
        "packssdw xmm13, xmm1"
        "packssdw xmm8, xmm2"
        "psubd xmm9, xmm15"
        "paddd xmm15, xmm15"
        "paddd xmm15, xmm9"
        "psubd xmm6, xmm3"
        "paddd xmm3, xmm3"
        "paddd xmm3, xmm6"
        "psrad xmm9, 18"
        "psrad xmm6, 18"
        "psrad xmm15, 18"
        "psrad xmm3, 18"
        "packssdw xmm15, xmm3"
        "packssdw xmm9, xmm6"
        "psubd xmm0, xmm14"
        "paddd xmm14, xmm14"
        "paddd xmm14, xmm0"
        "psubd xmm10, xmm5"
        "paddd xmm5, xmm5"
        "paddd xmm5, xmm10"
        "psrad xmm0, 18"
        "psrad xmm10, 18"
        "psrad xmm14, 18"
        "psrad xmm5, 18"
        "packssdw xmm14, xmm5"
        "packssdw xmm0, xmm10"
        "psubd xmm4, xmm12"
        "paddd xmm12, xmm12"
        "paddd xmm12, xmm4"
        "psubd xmm11, xmm7"
        "paddd xmm7, xmm7"
        "paddd xmm7, xmm11"
        "psrad xmm4, 18"
        "psrad xmm11, 18"
        "psrad xmm12, 18"
        "psrad xmm7, 18"
        "packssdw xmm12, xmm7"
        "packssdw xmm4, xmm11"
        "movdqa xmm1, xmm13"
        "punpcklwd xmm13, xmm15"
        "punpckhwd xmm1, xmm15"
        "movdqa xmm2, xmm14"
        "punpcklwd xmm14, xmm12"
        "punpckhwd xmm2, xmm12"
        "movdqa xmm3, xmm4"
        "punpcklwd xmm4, xmm0"
        "punpckhwd xmm3, xmm0"
        "movdqa xmm5, xmm9"
        "punpcklwd xmm9, xmm8"
        "punpckhwd xmm5, xmm8"
        "movdqa xmm6, xmm13"
        "punpckldq xmm13, xmm14"
        "punpckhdq xmm6, xmm14"
        "movdqa xmm7, xmm1"
        "punpckldq xmm1, xmm2"
        "punpckhdq xmm7, xmm2"
        "movdqa xmm10, xmm4"
        "punpckldq xmm4, xmm9"
        "punpckhdq xmm10, xmm9"
        "movdqa xmm11, xmm3"
        "punpckldq xmm3, xmm5"
        "punpckhdq xmm11, xmm5"
        "movdqa xmm0, xmm13"
        "punpcklqdq xmm0, xmm4"
        "punpckhqdq xmm13, xmm4"
        "movdqa xmm2, xmm6"
        "punpcklqdq xmm2, xmm10"
        "punpckhqdq xmm6, xmm10"
        "movdqa xmm4, xmm1"
        "punpcklqdq xmm4, xmm3"
        "punpckhqdq xmm1, xmm3"
        "movdqa xmm9, xmm7"
        "punpcklqdq xmm9, xmm11"
        "punpckhqdq xmm7, xmm11"
        "movdqa xmm3, xmm6"
        "movdqa xmm6, xmm9"
        "movdqa xmm5, xmm1"
        "movdqa xmm1, xmm13"
        // 16 bit ke 8 bit dengan jepitan, lalu geser tengahnya ke 128
        "packsswb xmm0, xmm1"
        "packsswb xmm2, xmm3"
        "packsswb xmm4, xmm5"
        "packsswb xmm6, xmm7"
        "movdqa xmm8, [rcx + 160]"
        "paddb xmm0, xmm8"
        "paddb xmm2, xmm8"
        "paddb xmm4, xmm8"
        "paddb xmm6, xmm8"
        "movq [rdi], xmm0"
        "add rdi, rdx"
        "psrldq xmm0, 8"
        "movq [rdi], xmm0"
        "add rdi, rdx"
        "movq [rdi], xmm2"
        "add rdi, rdx"
        "psrldq xmm2, 8"
        "movq [rdi], xmm2"
        "add rdi, rdx"
        "movq [rdi], xmm4"
        "add rdi, rdx"
        "psrldq xmm4, 8"
        "movq [rdi], xmm4"
        "add rdi, rdx"
        "movq [rdi], xmm6"
        "add rdi, rdx"
        "psrldq xmm6, 8"
        "movq [rdi], xmm6"
        "add rdi, rdx"
        "movdqu xmm8, [r8 + 0]"
        "movdqu xmm9, [r8 + 16]"
        "movdqu xmm10, [r8 + 32]"
        "movdqu xmm11, [r8 + 48]"
        "movdqu xmm12, [r8 + 64]"
        "movdqu xmm13, [r8 + 80]"
    }
    kembali 0
}

tak_aman fungsi _jpgJepit(angka64 v) -> angka64 {
    jika v < 0 maka kembali 0 akhir
    jika v > 255 maka kembali 255 akhir
    kembali v
}

tak_aman fungsi _jpgLebar2(penunjuk<angka8> i0, penunjuk<angka8> o, angka64 w) {
    // kroma satu baris menjadi dua kali lebar: 3/4 tetangga terdekat + 1/4 yang berikutnya, seperti libjpeg
    jika w <= 2 maka
        angka64 j = 0
        selama j < w {
            o[j * 2] = i0[j]
            o[j * 2 + 1] = i0[j]
            j += 1
        }
        kembali 0
    akhir
    // 8 sekaligus, sisanya satu-satu
    angka64 tetap = _jpgTetap
    angka64 x = 1
    asm {
        "mov rsi, #{i0}"
        "mov rdi, #{o}"
        "mov rdx, #{w}"
        "mov rcx, #{tetap}"
        "mov eax, 1"
        "pxor xmm7, xmm7"
        ".l2_ulang:"
        "lea r8, [rax + 9]"
        "cmp r8, rdx"
        "jg .l2_selesai"
        "movq xmm0, [rsi + rax]"
        "movq xmm1, [rsi + rax - 1]"
        "movq xmm2, [rsi + rax + 1]"
        "punpcklbw xmm0, xmm7"
        "punpcklbw xmm1, xmm7"
        "punpcklbw xmm2, xmm7"
        "movdqa xmm3, xmm0"
        "paddw xmm3, xmm3"
        "paddw xmm3, xmm0"
        "paddw xmm1, xmm3"
        "paddw xmm1, [rcx + 256]"
        "psrlw xmm1, 2"
        "paddw xmm2, xmm3"
        "paddw xmm2, [rcx + 304]"
        "psrlw xmm2, 2"
        "psllw xmm2, 8"
        "por xmm1, xmm2"
        "movdqu [rdi + rax*2], xmm1"
        "add rax, 8"
        "jmp .l2_ulang"
        ".l2_selesai:"
        "mov #{x}, rax"
    }
    selama x < w {
        angka64 kanan = i0[x]
        jika x + 1 < w maka kanan = i0[x + 1] akhir
        o[x * 2] = bitKanan(i0[x] * 3 + i0[x - 1] + 1, 2)
        o[x * 2 + 1] = bitKanan(i0[x] * 3 + kanan + 2, 2)
        x += 1
    }
    // ujungnya tetap
    o[0] = i0[0]
    o[1] = bitKanan(i0[0] * 3 + i0[1] + 2, 2)
    o[w * 2 - 1] = i0[w - 1]
    kembali 0
}

tak_aman fungsi _jpgLebar2Tinggi2(penunjuk<angka8> i0, penunjuk<angka8> i1, penunjuk<angka8> o, angka64 w) {
    // sama, ditambah 3/4 baris terdekat (i0) + 1/4 baris di sebelahnya (i1)
    jika w <= 2 maka
        angka64 j = 0
        selama j < w {
            o[j * 2] = i0[j]
            o[j * 2 + 1] = i0[j]
            j += 1
        }
        kembali 0
    akhir
    angka64 tetap = _jpgTetap
    angka64 x = 1
    asm {
        "mov rsi, #{i0}"
        "mov r9, #{i1}"
        "mov rdi, #{o}"
        "mov rdx, #{w}"
        "mov rcx, #{tetap}"
        "mov eax, 1"
        "pxor xmm7, xmm7"
        ".l4_ulang:"
        "lea r8, [rax + 9]"
        "cmp r8, rdx"
        "jg .l4_selesai"
        "movq xmm0, [rsi + rax]"
        "movq xmm5, [r9 + rax]"
        "punpcklbw xmm0, xmm7"
        "punpcklbw xmm5, xmm7"
        "paddw xmm5, xmm0"
        "paddw xmm0, xmm0"
        "paddw xmm0, xmm5"
        "movq xmm1, [rsi + rax - 1]"
        "movq xmm5, [r9 + rax - 1]"
        "punpcklbw xmm1, xmm7"
        "punpcklbw xmm5, xmm7"
        "paddw xmm5, xmm1"
        "paddw xmm1, xmm1"
        "paddw xmm1, xmm5"
        "movq xmm2, [rsi + rax + 1]"
        "movq xmm5, [r9 + rax + 1]"
        "punpcklbw xmm2, xmm7"
        "punpcklbw xmm5, xmm7"
        "paddw xmm5, xmm2"
        "paddw xmm2, xmm2"
        "paddw xmm2, xmm5"
        "movdqa xmm3, xmm0"
        "paddw xmm3, xmm3"
        "paddw xmm3, xmm0"
        "paddw xmm1, xmm3"
        "paddw xmm1, [rcx + 320]"
        "psrlw xmm1, 4"
        "paddw xmm2, xmm3"
        "paddw xmm2, [rcx + 336]"
        "psrlw xmm2, 4"
        "psllw xmm2, 8"
        "por xmm1, xmm2"
        "movdqu [rdi + rax*2], xmm1"
        "add rax, 8"
        "jmp .l4_ulang"
        ".l4_selesai:"
        "mov #{x}, rax"
    }
    angka64 kiri = i0[0] * 3 + i1[0]
    angka64 ini = i0[1] * 3 + i1[1]
    o[0] = bitKanan(kiri * 4 + 8, 4)
    o[1] = bitKanan(kiri * 3 + ini + 7, 4)
    kiri = i0[x - 1] * 3 + i1[x - 1]
    ini = i0[x] * 3 + i1[x]
    selama x < w {
        angka64 kanan = ini
        jika x + 1 < w maka kanan = i0[x + 1] * 3 + i1[x + 1] akhir
        angka64 tiga = ini * 3
        o[x * 2] = bitKanan(tiga + kiri + 8, 4)
        o[x * 2 + 1] = bitKanan(tiga + kanan + 7, 4)
        kiri = ini
        ini = kanan
        x += 1
    }
    kembali 0
}

tak_aman fungsi _jpgWarna(penunjuk<angka8> y, penunjuk<angka8> cb, penunjuk<angka8> cr, penunjuk<angka8> o, angka64 n) {
    // satu baris YCbCr ke RGB, hasilnya sama dengan libjpeg: 8 piksel sekaligus, sisanya satu-satu
    angka64 tetap = _jpgTetap
    angka64 x = 0
    asm {
        "mov rsi, #{y}"
        "mov r9, #{cb}"
        "mov r10, #{cr}"
        "mov rdi, #{o}"
        "mov rdx, #{n}"
        "mov rcx, #{tetap}"
        "xor eax, eax"
        "pxor xmm7, xmm7"
        ".w_ulang:"
        // tulisan terakhir melewati 24 byte, jadi selalu disisakan paling sedikit satu piksel
        "lea r8, [rax + 9]"
        "cmp r8, rdx"
        "jg .w_selesai"
        "movq xmm0, [rsi + rax]"
        "movq xmm1, [r9 + rax]"
        "movq xmm2, [r10 + rax]"
        "punpcklbw xmm0, xmm7"
        "punpcklbw xmm1, xmm7"
        "punpcklbw xmm2, xmm7"
        "psubw xmm1, [rcx + 176]"
        "psubw xmm2, [rcx + 176]"
        // R = Y + Cr + 0.402 Cr
        "movdqa xmm3, xmm2"
        "paddw xmm3, xmm3"
        "pmulhw xmm3, [rcx + 192]"
        "paddw xmm3, [rcx + 256]"
        "psraw xmm3, 1"
        "paddw xmm3, xmm2"
        "paddw xmm3, xmm0"
        // B = Y + 2 Cb - 0.228 Cb
        "movdqa xmm4, xmm1"
        "paddw xmm4, xmm4"
        "pmulhw xmm4, [rcx + 208]"
        "paddw xmm4, [rcx + 256]"
        "psraw xmm4, 1"
        "paddw xmm4, xmm1"
        "paddw xmm4, xmm1"
        "paddw xmm4, xmm0"
        // G = Y - 0.34414 Cb + 0.28586 Cr - Cr
        "movdqa xmm5, xmm1"
        "punpcklwd xmm5, xmm2"
        "punpckhwd xmm1, xmm2"
        "pmaddwd xmm5, [rcx + 224]"
        "pmaddwd xmm1, [rcx + 224]"
        "paddd xmm5, [rcx + 240]"
        "paddd xmm1, [rcx + 240]"
        "psrad xmm5, 16"
        "psrad xmm1, 16"
        "packssdw xmm5, xmm1"
        "psubw xmm5, xmm2"
        "paddw xmm5, xmm0"
        "packuswb xmm3, xmm3"
        "packuswb xmm5, xmm5"
        "packuswb xmm4, xmm4"
        // R G B 0 per piksel, lalu dirapatkan menjadi 6 byte per dua piksel
        "punpcklbw xmm3, xmm5"
        "punpcklbw xmm4, xmm7"
        "movdqa xmm5, xmm3"
        "punpcklwd xmm3, xmm4"
        "punpckhwd xmm5, xmm4"
        "movdqa xmm4, xmm3"
        "pand xmm4, [rcx + 272]"
        "psrlq xmm3, 8"
        "pand xmm3, [rcx + 288]"
        "por xmm3, xmm4"
        "movdqa xmm4, xmm5"
        "pand xmm4, [rcx + 272]"
        "psrlq xmm5, 8"
        "pand xmm5, [rcx + 288]"
        "por xmm5, xmm4"
        "movq [rdi], xmm3"
        "psrldq xmm3, 8"
        "movq [rdi + 6], xmm3"
        "movq [rdi + 12], xmm5"
        "psrldq xmm5, 8"
        "movq [rdi + 18], xmm5"
        "add rdi, 24"
        "add rax, 8"
        "jmp .w_ulang"
        ".w_selesai:"
        "mov #{x}, rax"
    }
    o = o + x * 3
    selama x < n {
        angka64 yy = y[x] * 65536 + 32768
        angka64 b = cb[x] - 128
        angka64 r = cr[x] - 128
        angka64 m = bitKanan(yy + r * 91881, 16)
        angka64 h = bitKanan(yy - b * 22554 - r * 46802, 16)
        angka64 u = bitKanan(yy + b * 116130, 16)
        jika bitAND(bitOR(bitOR(m, h), u), 0 - 256) != 0 maka
            m = _jpgJepit(m)
            h = _jpgJepit(h)
            u = _jpgJepit(u)
        akhir
        o[0] = m
        o[1] = h
        o[2] = u
        o = o + 3
        x += 1
    }
    kembali 0
}

tak_aman fungsi _jpgBarisKroma(penunjuk<mengambang64> cp, angka64 rh, angka64 rv, angka64 y, angka64 ukuran, angka64 sementara) -> angka64 {
    // baris ke-y sebuah komponen kroma dalam resolusi penuh: alamat bidangnya sendiri, atau sementara.
    // rh dan rv: 1 atau 2 kali lebih kecil dari gambar; ukuran: lebar * 65536 + tinggi komponennya yang sungguhan
    angka64 bidang = angka64(cp[6])
    angka64 lebar = angka64(cp[7])
    angka64 w = bitKanan(ukuran, 16)
    jika rh == 1 maka kembali bidang + y * lebar akhir
    jika rv == 1 maka
        _jpgLebar2(bidang + y * lebar, sementara, w)
        kembali sementara
    akhir
    angka64 y0 = y / 2
    angka64 y1 = y0 + 1
    jika bitAND(y, 1) == 0 maka y1 = y0 - 1 akhir
    jika y1 < 0 maka y1 = 0 akhir
    jika y1 >= bitAND(ukuran, 65535) maka y1 = y0 akhir
    _jpgLebar2Tinggi2(bidang + y0 * lebar, bidang + y1 * lebar, sementara, w)
    kembali sementara
}

// decode scan ke bidang komponen lalu susun ke out (alamat gambar). Hasil 0 ok, -1 datanya habis sebelum selesai
tak_aman fungsi _jpgDekode(angka64 info, angka64 out) -> angka64 {
    penunjuk<mengambang64> inf = info
    angka64 lebar = angka64(inf[0])
    angka64 tinggi = angka64(inf[1])
    angka64 nc = angka64(inf[2])
    angka64 restart = angka64(inf[3])
    angka64 hmax = angka64(inf[4])
    angka64 vmax = angka64(inf[5])
    penunjuk<mengambang64> qf = angka64(inf[6])
    penunjuk<mengambang64> cp = angka64(inf[8])
    // 1: hanya terangnya (Y) yang diminta, jadi kroma dibaca tanpa disusun
    angka64 abu = angka64(inf[15])
    angka64 a = angka64(inf[11])
    angka64 mcusX = (lebar + 8 * hmax - 1) / (8 * hmax)
    angka64 mcusY = (tinggi + 8 * vmax - 1) / (8 * vmax)
    angka64 c = 0
    selama c < nc {
        angka64 pw = mcusX * angka64(cp[c * 9 + 1]) * 8
        angka64 phh = mcusY * angka64(cp[c * 9 + 2]) * 8
        penunjuk<angka8> plane = alokasi(pw * phh + 8)
        cp[c * 9 + 6] = mengambang64(alamat(plane))
        cp[c * 9 + 7] = mengambang64(pw)
        cp[c * 9 + 8] = mengambang64(phh)
        c += 1
    }
    // ruang kerja: tabel cepat, kuantisasi dan zigzag dalam bilangan bulat, dan satu blok
    penunjuk<angka8> kerja = alokasi(8 * 8192 + 4 * 512 + 64)
    angka64 tabel = alamat(kerja)
    _jpgCepat(angka64(inf[7]), tabel)
    penunjuk<angka64> q = tabel + 65536
    penunjuk<angka8> zig = tabel + 65536 + 2048
    angka64 zgAlamat = _jpgZig
    penunjuk<angka64> zg = zgAlamat
    angka64 k = 0
    selama k < 64 {
        zig[k] = zg[k]
        c = 0
        selama c < 4 {
            q[c * 64 + k] = angka64(qf[c * 64 + zg[k]])
            c += 1
        }
        k += 1
    }
    penunjuk<angka64> st = alokasi(56)
    st[0] = angka64(inf[13])
    st[1] = 0
    st[2] = 0
    st[3] = 0
    st[4] = angka64(inf[12]) - a
    st[5] = 0
    st[6] = 0
    penunjuk<angka64> pred = alokasi(32)
    penunjuk<angka64> tb = alokasi(32)
    tb[3] = alamat(zig)
    pred[0] = 0
    pred[1] = 0
    pred[2] = 0
    penunjuk<angka16> blok = alokasi(64 * 2)
    penunjuk<angka64> blok8 = alamat(blok)
    penunjuk<angka8> tmp = alokasi(96)
    _jpgSiapTetap()
    k = 0
    selama k < 16 {
        blok8[k] = 0
        k += 1
    }
    angka64 sisaRst = restart
    angka64 my = 0
    selama my < mcusY dan st[5] == 0 {
        angka64 mx = 0
        selama mx < mcusX dan st[5] == 0 {
            jika restart > 0 dan sisaRst == 0 maka
                // cari FF Dn berikutnya
                penunjuk<angka8> pp = a
                angka64 rp = st[0]
                selama rp + 1 < st[4] dan (pp[rp] != 255 atau pp[rp + 1] == 0 atau pp[rp + 1] == 255) { rp += 1 }
                jika rp + 1 >= st[4] maka st[5] = 1 selain
                    jika pp[rp + 1] < 208 atau pp[rp + 1] > 215 maka st[5] = 1 akhir
                akhir
                st[0] = rp + 2
                st[1] = 0
                st[2] = 0
                st[3] = 0
                st[6] = 0
                pred[0] = 0
                pred[1] = 0
                pred[2] = 0
                sisaRst = restart
            akhir
            angka64 ci = 0
            selama ci < nc {
                penunjuk<mengambang64> ck = alamat(cp) + ci * 72
                angka64 ch = angka64(ck[1])
                angka64 cv = angka64(ck[2])
                tb[0] = tabel + angka64(ck[4]) * 8192
                tb[1] = tabel + angka64(ck[5]) * 8192
                tb[2] = alamat(q) + angka64(ck[3]) * 512
                angka64 pw = angka64(ck[7])
                angka64 ke = angka64(ck[6]) + my * cv * 8 * pw + mx * ch * 8
                angka64 bi = 0
                angka64 nb = ch * cv
                angka64 bx = 0
                selama bi < nb {
                    angka64 terakhir = _jpgBlok(st, a, tb, alamat(pred) + ci * 8, blok)
                    jika ci == 0 atau abu == 0 maka _jpgIdct(blok, alamat(tmp), ke + bx * 8, pw, terakhir) akhir
                    jika terakhir == 0 maka
                        blok8[0] = 0
                    selain
                        k = 0
                        selama k < 16 {
                            blok8[k] = 0
                            blok8[k + 1] = 0
                            blok8[k + 2] = 0
                            blok8[k + 3] = 0
                            k += 4
                        }
                    akhir
                    bx += 1
                    jika bx == ch maka
                        bx = 0
                        ke += pw * 8
                    akhir
                    bi += 1
                }
                ci += 1
            }
            sisaRst = sisaRst - 1
            mx += 1
        }
        my += 1
    }
    angka64 habis = st[5]
    jika habis == 0 maka _jpgSusun(info, out) akhir
    c = 0
    selama c < nc {
        penunjuk<angka8> pl = angka64(cp[c * 9 + 6])
        bebas(pl)
        c += 1
    }
    bebas(kerja)
    bebas(st)
    bebas(pred)
    bebas(tb)
    bebas(blok)
    bebas(tmp)
    kembali 0 - habis
}

tak_aman fungsi _jpgSusun(angka64 info, angka64 out) {
    // bidang komponen menjadi gambar. Tidak dipanggil bila datanya terpotong
    penunjuk<mengambang64> inf = info
    angka64 lebar = angka64(inf[0])
    angka64 tinggi = angka64(inf[1])
    angka64 hmax = angka64(inf[4])
    angka64 vmax = angka64(inf[5])
    penunjuk<mengambang64> cp = angka64(inf[8])
    angka64 yP = angka64(cp[6])
    angka64 yPw = angka64(cp[7])
    angka64 yh = angka64(cp[1])
    angka64 yv = angka64(cp[2])
    angka64 y = 0
    angka64 penuh = 0
    jika yh == hmax dan yv == vmax maka penuh = 1 akhir
    jika angka64(inf[2]) == 1 atau angka64(inf[15]) == 1 maka
        penunjuk<angka8> o = out
        selama y < tinggi {
            penunjuk<angka8> brs = yP + (y * yv / vmax) * yPw
            angka64 x = 0
            jika penuh == 1 maka
                selama x < lebar {
                    o[x] = brs[x]
                    x += 1
                }
            selain
                selama x < lebar {
                    o[x] = brs[x * yh / hmax]
                    x += 1
                }
            akhir
            o = o + lebar
            y += 1
        }
        kembali 0
    akhir
    angka64 ch = angka64(cp[10])
    angka64 cv = angka64(cp[11])
    angka64 rh = hmax / ch
    angka64 rv = vmax / cv
    // 4:4:4, 4:2:2, dan 4:2:0 lewat jalur bilangan bulat; susunan lain, yang hampir tidak pernah ada, lewat jalur umum
    jika penuh == 0 atau cp[19] != cp[10] atau cp[20] != cp[11] atau rh * ch != hmax atau rv * cv != vmax atau rh > 2 atau rv > rh maka
        kembali _jpgSusunUmum(info, out)
    akhir
    angka64 ukuran = ((lebar * ch + hmax - 1) / hmax) * 65536 + (tinggi * cv + vmax - 1) / vmax
    penunjuk<angka8> sem = alokasi(lebar * 2 + 64)
    angka64 s1 = alamat(sem)
    angka64 s2 = s1 + lebar + 32
    selama y < tinggi {
        angka64 cb = _jpgBarisKroma(alamat(cp) + 72, rh, rv, y, ukuran, s1)
        angka64 cr = _jpgBarisKroma(alamat(cp) + 144, rh, rv, y, ukuran, s2)
        _jpgWarna(yP + y * yPw, cb, cr, out + y * lebar * 3, lebar)
        y += 1
    }
    bebas(sem)
    kembali 0
}

tak_aman fungsi _jpgSusunUmum(angka64 info, angka64 out) {
    // susunan kroma yang tidak biasa: bilinear pecahan, lambat tapi menerima faktor apa pun
    penunjuk<mengambang64> inf = info
    angka64 lebar = angka64(inf[0])
    angka64 tinggi = angka64(inf[1])
    angka64 hmax = angka64(inf[4])
    angka64 vmax = angka64(inf[5])
    penunjuk<mengambang64> cp = angka64(inf[8])
    penunjuk<angka8> o = out
    // kroma bilinear dengan setup vertikal per baris. Y hampir selalu resolusi penuh; kalau berkasnya
    // memberi Y faktor lebih kecil dari kroma, Y diambil dari tetangga terdekat supaya tidak keluar bidang
    angka64 yh = angka64(cp[1])
    angka64 yv = angka64(cp[2])
    penunjuk<angka8> yP = angka64(cp[6])
    angka64 yPw = angka64(cp[7])
    penunjuk<angka8> bP = angka64(cp[9 + 6])
    angka64 bPw = angka64(cp[9 + 7])
    angka64 bPh = angka64(cp[9 + 8])
    penunjuk<angka8> rP = angka64(cp[18 + 6])
    angka64 rPw = angka64(cp[18 + 7])
    angka64 rPh = angka64(cp[18 + 8])
    mengambang64 bRh = cp[9 + 1] / mengambang64(hmax)
    mengambang64 bRv = cp[9 + 2] / mengambang64(vmax)
    mengambang64 rRh = cp[18 + 1] / mengambang64(hmax)
    mengambang64 rRv = cp[18 + 2] / mengambang64(vmax)
    angka64 y = 0
    selama y < tinggi {
        mengambang64 bsy = (mengambang64(y) + 0.5) * bRv - 0.5
        jika bsy < 0.0 maka bsy = 0.0 akhir
        angka64 by0 = angka64(bsy)
        angka64 by1 = by0 + 1
        jika by1 >= bPh maka by1 = bPh - 1 akhir
        jika by0 >= bPh maka by0 = bPh - 1 akhir
        mengambang64 bwy = bsy - mengambang64(by0)
        angka64 bRow0 = by0 * bPw
        angka64 bRow1 = by1 * bPw
        mengambang64 rsy = (mengambang64(y) + 0.5) * rRv - 0.5
        jika rsy < 0.0 maka rsy = 0.0 akhir
        angka64 ry0 = angka64(rsy)
        angka64 ry1 = ry0 + 1
        jika ry1 >= rPh maka ry1 = rPh - 1 akhir
        jika ry0 >= rPh maka ry0 = rPh - 1 akhir
        mengambang64 rwy = rsy - mengambang64(ry0)
        angka64 rRow0 = ry0 * rPw
        angka64 rRow1 = ry1 * rPw
        angka64 yRow = (y * yv / vmax) * yPw
        angka64 oRow = (y * lebar) * 3
        angka64 x = 0
        selama x < lebar {
            angka64 yx = x
            jika yh != hmax maka yx = x * yh / hmax akhir
            mengambang64 YY = mengambang64(yP[yRow + yx])
            mengambang64 bsx = (mengambang64(x) + 0.5) * bRh - 0.5
            jika bsx < 0.0 maka bsx = 0.0 akhir
            angka64 bx0 = angka64(bsx)
            angka64 bx1 = bx0 + 1
            jika bx1 >= bPw maka bx1 = bPw - 1 akhir
            jika bx0 >= bPw maka bx0 = bPw - 1 akhir
            mengambang64 bwx = bsx - mengambang64(bx0)
            mengambang64 cb = (mengambang64(bP[bRow0 + bx0]) * (1.0 - bwx) + mengambang64(bP[bRow0 + bx1]) * bwx) * (1.0 - bwy) + (mengambang64(bP[bRow1 + bx0]) * (1.0 - bwx) + mengambang64(bP[bRow1 + bx1]) * bwx) * bwy - 128.0
            mengambang64 rsx = (mengambang64(x) + 0.5) * rRh - 0.5
            jika rsx < 0.0 maka rsx = 0.0 akhir
            angka64 rx0 = angka64(rsx)
            angka64 rx1 = rx0 + 1
            jika rx1 >= rPw maka rx1 = rPw - 1 akhir
            jika rx0 >= rPw maka rx0 = rPw - 1 akhir
            mengambang64 rwx = rsx - mengambang64(rx0)
            mengambang64 cr = (mengambang64(rP[rRow0 + rx0]) * (1.0 - rwx) + mengambang64(rP[rRow0 + rx1]) * rwx) * (1.0 - rwy) + (mengambang64(rP[rRow1 + rx0]) * (1.0 - rwx) + mengambang64(rP[rRow1 + rx1]) * rwx) * rwy - 128.0
            mengambang64 rf = YY + 1.402 * cr
            mengambang64 gf = YY - 0.344136 * cb - 0.714136 * cr
            mengambang64 bf = YY + 1.772 * cb
            angka64 oi = oRow + x * 3
            jika rf >= 255.0 maka o[oi] = 255 selain jika rf <= 0.0 maka o[oi] = 0 selain o[oi] = angka64(rf + 0.5) akhir akhir
            jika gf >= 255.0 maka o[oi + 1] = 255 selain jika gf <= 0.0 maka o[oi + 1] = 0 selain o[oi + 1] = angka64(gf + 0.5) akhir akhir
            jika bf >= 255.0 maka o[oi + 2] = 255 selain jika bf <= 0.0 maka o[oi + 2] = 0 selain o[oi + 2] = angka64(bf + 0.5) akhir akhir
            x += 1
        }
        y += 1
    }
    kembali 0
}

fungsi _jpgDhtStandar(huffAdr) {
    larik tb = _jeTabel()
    larik isi = []
    untuk u dalam [[0, 3], [16, 7], [1, 5], [17, 9]] {
        isi = _dorong(isi, u[0])
        untuk v dalam tb[u[1]] { isi = _dorong(isi, v) }
        untuk v dalam tb[u[1] + 1] { isi = _dorong(isi, v) }
    }
    angka n = panjang(isi)
    milik seg = tensorBuat8([n])
    angka i = 0
    selama i < n {
        tensorTulis(seg, i, isi[i])
        i += 1
    }
    angka sa = _tsInfo(seg, "jpg")[0]
    mentah {
        angka64 s2 = sa
        angka64 n2 = n
        angka64 h2 = huffAdr
        _jpgDht(s2, 0, n2, h2)
    }
    tensorBebas(seg)
}

fungsi _gbDekodeJpeg(a, n, jalur, abu) {
    // abu = 1: hanya terangnya, jadi gambar satu kanal
    milik info = tensorBuat([32])
    milik quant = tensorBuat([256])
    milik huff = tensorBuat([8 * 307])
    milik comp = tensorBuat([36])
    tensorTulis(info, 6, _tsInfo(quant, "jpg")[0])
    tensorTulis(info, 7, _tsInfo(huff, "jpg")[0])
    tensorTulis(info, 8, _tsInfo(comp, "jpg")[0])
    tensorTulis(info, 11, a)
    tensorTulis(info, 12, a + n)
    angka ia = _tsInfo(info, "jpg")[0]
    angka status = 0
    mentah {
        angka64 aa = a
        angka64 nn = n
        angka64 iaa = ia
        angka64 r = _jpgHeader(aa, nn, iaa)
        status = r
    }
    jika status == 0 - 2 maka
        tensorBebas(info) tensorBebas(quant) tensorBebas(huff) tensorBebas(comp)
        lempar("gambarBaca(): " + jalur + " JPEG progresif belum didukung (simpan ulang sebagai baseline)")
    akhir
    jika status == 0 - 3 maka
        tensorBebas(info) tensorBebas(quant) tensorBebas(huff) tensorBebas(comp)
        lempar("gambarBaca(): " + jalur + " jenis JPEG ini belum didukung (hanya 8 bit, abu-abu atau YCbCr, satu scan)")
    akhir
    jika status != 0 maka
        tensorBebas(info) tensorBebas(quant) tensorBebas(huff) tensorBebas(comp)
        lempar("gambarBaca(): " + jalur + " bukan JPEG baseline yang sah")
    akhir
    angka lebar = tensorAmbil(info, 0)
    angka tinggi = tensorAmbil(info, 1)
    angka nc = tensorAmbil(info, 2)
    // frame MJPEG dari webcam biasanya tidak membawa DHT: pakai tabel standar
    jika tensorAmbil(info, 14) == 0 maka _jpgDhtStandar(_tsInfo(huff, "jpg")[0]) akhir
    jika abu == 1 maka
        nc = 1
        tensorTulis(info, 15, 1)
    akhir
    milik g = gambarBuat(lebar, tinggi, nc)
    angka og = _gbInfo(g, "jpg")[0]
    mentah {
        angka64 iaa = ia
        angka64 ogg = og
        angka64 r = _jpgDekode(iaa, ogg)
        status = r
    }
    tensorBebas(info) tensorBebas(quant) tensorBebas(huff) tensorBebas(comp)
    jika status != 0 maka
        tensorBebas(g)
        lempar("gambarBaca(): " + jalur + " terpotong atau datanya rusak")
    akhir
    kembali g
}
