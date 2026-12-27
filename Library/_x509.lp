// Library/_x509.lp: verifikasi sertifikat untuk TLS, ditulis dengan Loop murni.
//
// Isinya: SHA-384/512, bilangan besar (Montgomery), RSA PKCS#1 v1.5 dan PSS, ECDSA P-256/P-384,
// pembaca DER/X.509, dan pemeriksaan rantai sampai CA yang dipercaya sistem.
// Byte direpresentasikan sebagai larik angka 0..255. Apa pun yang tidak dikenali ditolak.

// SHA-384 dan SHA-512
// kata 64 bit disimpan sebagai pasangan [32 bit atas, 32 bit bawah] berurutan
larik _sha512K = [1116352408, 3609767458, 1899447441, 602891725, 3049323471, 3964484399, 3921009573, 2173295548, 961987163, 4081628472, 1508970993, 3053834265, 2453635748, 2937671579, 2870763221, 3664609560, 3624381080, 2734883394, 310598401, 1164996542, 607225278, 1323610764, 1426881987, 3590304994, 1925078388, 4068182383, 2162078206, 991336113, 2614888103, 633803317, 3248222580, 3479774868, 3835390401, 2666613458, 4022224774, 944711139, 264347078, 2341262773, 604807628, 2007800933, 770255983, 1495990901, 1249150122, 1856431235, 1555081692, 3175218132, 1996064986, 2198950837, 2554220882, 3999719339, 2821834349, 766784016, 2952996808, 2566594879, 3210313671, 3203337956, 3336571891, 1034457026, 3584528711, 2466948901, 113926993, 3758326383, 338241895, 168717936, 666307205, 1188179964, 773529912, 1546045734, 1294757372, 1522805485, 1396182291, 2643833823, 1695183700, 2343527390, 1986661051, 1014477480, 2177026350, 1206759142, 2456956037, 344077627, 2730485921, 1290863460, 2820302411, 3158454273, 3259730800, 3505952657, 3345764771, 106217008, 3516065817, 3606008344, 3600352804, 1432725776, 4094571909, 1467031594, 275423344, 851169720, 430227734, 3100823752, 506948616, 1363258195, 659060556, 3750685593, 883997877, 3785050280, 958139571, 3318307427, 1322822218, 3812723403, 1537002063, 2003034995, 1747873779, 3602036899, 1955562222, 1575990012, 2024104815, 1125592928, 2227730452, 2716904306, 2361852424, 442776044, 2428436474, 593698344, 2756734187, 3733110249, 3204031479, 2999351573, 3329325298, 3815920427, 3391569614, 3928383900, 3515267271, 566280711, 3940187606, 3454069534, 4118630271, 4000239992, 116418474, 1914138554, 174292421, 2731055270, 289380356, 3203993006, 460393269, 320620315, 685471733, 587496836, 852142971, 1086792851, 1017036298, 365543100, 1126000580, 2618297676, 1288033470, 3409855158, 1501505948, 4234509866, 1607167915, 987167468, 1816402316, 1246189591]

fungsi _sha512Umum(data, awal, panjangOut) {
    larik h = salin(awal)
    larik m = salin(data)
    angka n = panjang(data)
    m = _dorong(m, 128)
    selama panjang(m) % 128 != 112 { m = _dorong(m, 0) }
    ulang 8 { m = _dorong(m, 0) }
    angka sh = 56
    selama sh >= 0 {
        m = _dorong(m, bitAND(bitKanan(n * 8, sh), 255))
        sh -= 8
    }
    larik w = []
    ulang 160 { w = _dorong(w, 0) }
    larik v = salin(awal)
    angka blok = 0
    selama blok < panjang(m) {
        angka t = 0
        selama t < 32 {
            angka j = blok + t * 4
            w[t] = m[j] * 16777216 + m[j + 1] * 65536 + m[j + 2] * 256 + m[j + 3]
            t += 1
        }
        selama t < 160 {
            angka a1 = w[t - 30]
            angka b1 = w[t - 29]
            angka a2 = w[t - 4]
            angka b2 = w[t - 3]
            // s0 = rotr 1, rotr 8, shr 7; s1 = rotr 19, rotr 61, shr 6
            angka s0h = bitXOR(bitXOR(bitOR(bitKanan(a1, 1), bitAND(bitKiri(b1, 31), 4294967295)), bitOR(bitKanan(a1, 8), bitAND(bitKiri(b1, 24), 4294967295))), bitKanan(a1, 7))
            angka s0l = bitXOR(bitXOR(bitOR(bitKanan(b1, 1), bitAND(bitKiri(a1, 31), 4294967295)), bitOR(bitKanan(b1, 8), bitAND(bitKiri(a1, 24), 4294967295))), bitOR(bitKanan(b1, 7), bitAND(bitKiri(a1, 25), 4294967295)))
            angka s1h = bitXOR(bitXOR(bitOR(bitKanan(a2, 19), bitAND(bitKiri(b2, 13), 4294967295)), bitOR(bitKanan(b2, 29), bitAND(bitKiri(a2, 3), 4294967295))), bitKanan(a2, 6))
            angka s1l = bitXOR(bitXOR(bitOR(bitKanan(b2, 19), bitAND(bitKiri(a2, 13), 4294967295)), bitOR(bitKanan(a2, 29), bitAND(bitKiri(b2, 3), 4294967295))), bitOR(bitKanan(b2, 6), bitAND(bitKiri(a2, 26), 4294967295)))
            angka l = w[t - 31] + s0l + w[t - 13] + s1l
            w[t] = bitAND(w[t - 32] + s0h + w[t - 14] + s1h + bitKanan(l, 32), 4294967295)
            w[t + 1] = bitAND(l, 4294967295)
            t += 2
        }
        t = 0
        selama t < 16 {
            v[t] = h[t]
            t += 1
        }
        t = 0
        selama t < 160 {
            angka eh = v[8]
            angka el = v[9]
            angka ah = v[0]
            angka al = v[1]
            // S1 = rotr 14, 18, 41; S0 = rotr 28, 34, 39
            angka S1h = bitXOR(bitXOR(bitOR(bitKanan(eh, 14), bitAND(bitKiri(el, 18), 4294967295)), bitOR(bitKanan(eh, 18), bitAND(bitKiri(el, 14), 4294967295))), bitOR(bitKanan(el, 9), bitAND(bitKiri(eh, 23), 4294967295)))
            angka S1l = bitXOR(bitXOR(bitOR(bitKanan(el, 14), bitAND(bitKiri(eh, 18), 4294967295)), bitOR(bitKanan(el, 18), bitAND(bitKiri(eh, 14), 4294967295))), bitOR(bitKanan(eh, 9), bitAND(bitKiri(el, 23), 4294967295)))
            angka S0h = bitXOR(bitXOR(bitOR(bitKanan(ah, 28), bitAND(bitKiri(al, 4), 4294967295)), bitOR(bitKanan(al, 2), bitAND(bitKiri(ah, 30), 4294967295))), bitOR(bitKanan(al, 7), bitAND(bitKiri(ah, 25), 4294967295)))
            angka S0l = bitXOR(bitXOR(bitOR(bitKanan(al, 28), bitAND(bitKiri(ah, 4), 4294967295)), bitOR(bitKanan(ah, 2), bitAND(bitKiri(al, 30), 4294967295))), bitOR(bitKanan(ah, 7), bitAND(bitKiri(al, 25), 4294967295)))
            // ch = g ^ (e & (f ^ g)), maj = (a & b) | (c & (a | b))
            angka chh = bitXOR(v[12], bitAND(eh, bitXOR(v[10], v[12])))
            angka chl = bitXOR(v[13], bitAND(el, bitXOR(v[11], v[13])))
            angka t1l = v[15] + S1l + chl + _sha512K[t + 1] + w[t + 1]
            angka t1h = v[14] + S1h + chh + _sha512K[t] + w[t] + bitKanan(t1l, 32)
            t1l = bitAND(t1l, 4294967295)
            t1h = bitAND(t1h, 4294967295)
            angka t2l = S0l + bitOR(bitAND(al, v[3]), bitAND(v[5], bitOR(al, v[3])))
            angka t2h = S0h + bitOR(bitAND(ah, v[2]), bitAND(v[4], bitOR(ah, v[2]))) + bitKanan(t2l, 32)
            t2l = bitAND(t2l, 4294967295)
            angka dl = v[7] + t1l
            angka dh = v[6] + t1h + bitKanan(dl, 32)
            v[14] = v[12]
            v[15] = v[13]
            v[12] = v[10]
            v[13] = v[11]
            v[10] = eh
            v[11] = el
            v[8] = bitAND(dh, 4294967295)
            v[9] = bitAND(dl, 4294967295)
            v[6] = v[4]
            v[7] = v[5]
            v[4] = v[2]
            v[5] = v[3]
            v[2] = ah
            v[3] = al
            angka rl = t1l + t2l
            v[0] = bitAND(t1h + t2h + bitKanan(rl, 32), 4294967295)
            v[1] = bitAND(rl, 4294967295)
            t += 2
        }
        t = 0
        selama t < 16 {
            angka jl = h[t + 1] + v[t + 1]
            h[t] = bitAND(h[t] + v[t] + bitKanan(jl, 32), 4294967295)
            h[t + 1] = bitAND(jl, 4294967295)
            t += 2
        }
        blok += 128
    }
    larik hasil = []
    angka i = 0
    selama i < panjangOut {
        hasil = _dorong(hasil, bitAND(bitKanan(h[(i - i % 4) / 4], 24 - 8 * (i % 4)), 255))
        i += 1
    }
    kembali hasil
}

fungsi _sha512(data) {
    kembali _sha512Umum(data, [1779033703, 4089235720, 3144134277, 2227873595, 1013904242, 4271175723, 2773480762, 1595750129, 1359893119, 2917565137, 2600822924, 725511199, 528734635, 4215389547, 1541459225, 327033209], 64)
}

fungsi _sha384(data) {
    kembali _sha512Umum(data, [3418070365, 3238371032, 1654270250, 914150663, 2438529370, 812702999, 355462360, 4144912697, 1731405415, 4290775857, 2394180231, 1750603025, 3675008525, 1694076839, 1203062813, 3204075428], 48)
}

fungsi _shaPilih(bit_, data) {
    // versi sandi ditulis di mentah, jauh lebih cepat untuk data besar seperti daftar pencabutan
    jika bit_ == 256 maka kembali hexKeBytes(sandiSha256(data)) akhir
    jika bit_ == 384 maka kembali hexKeBytes(sandiSha384(data)) akhir
    jika bit_ == 512 maka kembali hexKeBytes(sandiSha512(data)) akhir
    lempar("_shaPilih(): ukuran tidak dikenal")
}

// bilangan besar
// larik digit basis 2^26, digit terkecil dulu. Hasil kali dua digit 2^52, jadi ratusan di antaranya
// bisa dijumlahkan sebelum menyentuh batas 62 bit bilangan bulat Loop.

fungsi _bnDariBytes(b, awal, ujung) {
    larik h = []
    angka kumpul = 0
    angka bit_ = 0
    angka i = ujung - 1
    selama i >= awal {
        kumpul += bitKiri(b[i], bit_)
        bit_ += 8
        jika bit_ >= 26 maka
            h = _dorong(h, bitAND(kumpul, 67108863))
            kumpul = bitKanan(kumpul, 26)
            bit_ -= 26
        akhir
        i -= 1
    }
    kembali _dorong(h, kumpul)
}

fungsi _bnDariHex(s) {
    larik b = hexKeBytes(s)
    kembali _bnDariBytes(b, 0, panjang(b))
}

fungsi _bnPas(a, n) {
    // samakan jumlah digit jadi n; digit yang dibuang harus nol
    larik h = []
    angka i = 0
    selama i < n {
        jika i < panjang(a) maka h = _dorong(h, a[i]) selain h = _dorong(h, 0) akhir
        i += 1
    }
    selama i < panjang(a) {
        jika a[i] != 0 maka lempar("bilangan terlalu besar") akhir
        i += 1
    }
    kembali h
}

fungsi _bnKeBytes(a, n) {
    // n byte, terbesar dulu
    larik h = []
    ulang n { h = _dorong(h, 0) }
    angka kumpul = 0
    angka bit_ = 0
    angka i = 0
    angka p = n - 1
    selama p >= 0 {
        jika bit_ < 8 dan i < panjang(a) maka
            kumpul += bitKiri(a[i], bit_)
            bit_ += 26
            i += 1
        akhir
        h[p] = bitAND(kumpul, 255)
        kumpul = bitKanan(kumpul, 8)
        bit_ -= 8
        p -= 1
    }
    kembali h
}

fungsi _bnBanding(a, b) {
    // -1, 0, 1; jumlah digit harus sama
    angka i = panjang(a) - 1
    selama i >= 0 {
        jika a[i] < b[i] maka kembali 0 - 1 akhir
        jika a[i] > b[i] maka kembali 1 akhir
        i -= 1
    }
    kembali 0
}

fungsi _bnNol(a) {
    untuk x dalam a { jika x != 0 maka kembali salah akhir }
    kembali benar
}

fungsi _bnKurang(a, b) {
    // a - b, dengan a >= b
    larik h = []
    angka pinjam = 0
    angka i = 0
    angka n = panjang(a)
    selama i < n {
        angka x = a[i] - b[i] - pinjam
        pinjam = 0
        jika x < 0 maka
            x += 67108864
            pinjam = 1
        akhir
        h = _dorong(h, x)
        i += 1
    }
    kembali h
}

fungsi _bnJumlahBit(a) {
    angka i = panjang(a) - 1
    selama i > 0 dan a[i] == 0 { i -= 1 }
    angka n = i * 26
    angka x = a[i]
    selama x > 0 {
        n += 1
        x = bitKanan(x, 1)
    }
    kembali n
}

fungsi _bnBit(a, i) {
    angka d = (i - i % 26) / 26
    jika d >= panjang(a) maka kembali 0 akhir
    kembali bitAND(bitKanan(a[d], i % 26), 1)
}

// konteks modulus ganjil: [n, -1/n mod 2^26, R^2 mod n, R mod n], R = 2^(26 * digit)
fungsi _mgBaru(n) {
    angka inv = 1
    ulang 5 { inv = inv * (2 - n[0] * inv % 67108864) % 67108864 }
    inv = (67108864 - inv) % 67108864
    jika inv < 0 maka inv += 67108864 akhir
    angka k = panjang(n)
    larik x = _bnPas([1], k)
    larik r1 = []
    angka i = 0
    selama i < 52 * k {
        jika i == 26 * k maka r1 = x akhir
        x = _mgTambah(n, x, x)
        i += 1
    }
    kembali [n, inv, x, r1]
}

fungsi _mgTambah(n, a, b) {
    // (a + b) mod n
    larik h = []
    angka bawa = 0
    angka i = 0
    angka k = panjang(n)
    selama i < k {
        angka x = a[i] + b[i] + bawa
        bawa = bitKanan(x, 26)
        h = _dorong(h, bitAND(x, 67108863))
        i += 1
    }
    jika bawa == 0 maka
        jika _bnBanding(h, n) < 0 maka kembali h akhir
    akhir
    // pinjaman terakhir meniadakan bawaan
    kembali _bnKurang(h, n)
}

fungsi _mgKurang(n, a, b) {
    // (a - b) mod n
    jika _bnBanding(a, b) >= 0 maka kembali _bnKurang(a, b) akhir
    kembali _bnKurang(n, _bnKurang(b, a))
}

fungsi _mgKali(m, a, b) {
    // a * b / R mod n
    larik n = m[0]
    angka inv = m[1]
    angka k = panjang(n)
    larik t = []
    ulang 2 * k + 1 { t = _dorong(t, 0) }
    angka i = 0
    selama i < k {
        angka x = a[i]
        angka j = 0
        angka p = i
        selama j < k {
            t[p] = t[p] + x * b[j]
            j += 1
            p += 1
        }
        angka q = bitAND(bitAND(t[i], 67108863) * inv, 67108863)
        j = 0
        p = i
        selama j < k {
            t[p] = t[p] + q * n[j]
            j += 1
            p += 1
        }
        t[i + 1] = t[i + 1] + bitKanan(t[i], 26)
        i += 1
    }
    larik h = []
    angka bawa = 0
    i = k
    selama i < 2 * k {
        angka y = t[i] + bawa
        bawa = bitKanan(y, 26)
        h = _dorong(h, bitAND(y, 67108863))
        i += 1
    }
    jika bawa + t[2 * k] == 0 maka
        jika _bnBanding(h, n) < 0 maka kembali h akhir
    akhir
    kembali _bnKurang(h, n)
}

fungsi _mgPangkat(m, a, e) {
    // a (bentuk Montgomery) pangkat e (bilangan besar biasa)
    larik h = m[3]
    angka i = _bnJumlahBit(e) - 1
    selama i >= 0 {
        h = _mgKali(m, h, h)
        jika _bnBit(e, i) == 1 maka h = _mgKali(m, h, a) akhir
        i -= 1
    }
    kembali h
}

fungsi _mgInvers(m, a) {
    // modulus prima: a^(n-2)
    kembali _mgPangkat(m, a, _bnKurang(m[0], _bnPas([2], panjang(m[0]))))
}

fungsi _mgMasuk(m, a) {
    kembali _mgKali(m, _bnPas(a, panjang(m[0])), m[2])
}

fungsi _mgKeluar(m, a) {
    kembali _mgKali(m, a, _bnPas([1], panjang(m[0])))
}

// RSA
fungsi _rsaBuka(kunci, sig) {
    // sig^e mod n sebagai byte, atau [] bila bentuknya salah. kunci = ["rsa", byte n, e]
    larik nb = kunci[1]
    jika panjang(sig) != panjang(nb) maka kembali [] akhir
    larik n = _bnDariBytes(nb, 0, panjang(nb))
    larik s = _bnDariBytes(sig, 0, panjang(sig))
    jika _bnBanding(s, n) >= 0 maka kembali [] akhir
    larik m = _mgBaru(n)
    kembali _bnKeBytes(_mgKeluar(m, _mgPangkat(m, _mgMasuk(m, s), kunci[2])), panjang(nb))
}

fungsi _rsaPkcs1(kunci, bit_, pesan, sig) {
    // bentuk yang diharapkan disusun utuh lalu dibandingkan, jadi tidak ada celah di pengisi
    larik em = _rsaBuka(kunci, sig)
    jika panjang(em) == 0 maka kembali salah akhir
    teks awalan = "3031300d060960864801650304020105000420"
    jika bit_ == 384 maka awalan = "3041300d060960864801650304020205000430" akhir
    jika bit_ == 512 maka awalan = "3051300d060960864801650304020305000440" akhir
    larik info = hexKeBytes(awalan)
    larik harap = [0, 1]
    angka isi_ = panjang(em) - 3 - panjang(info) - bit_ / 8
    jika isi_ < 8 maka kembali salah akhir
    ulang isi_ { harap = tambah(harap, 255) }
    harap = tambah(harap, 0)
    untuk x dalam info { harap = tambah(harap, x) }
    untuk y dalam _shaPilih(bit_, pesan) { harap = tambah(harap, y) }
    kembali em == harap
}

fungsi _rsaPss(kunci, bit_, pesan, sig) {
    // MGF1 dan hash memakai fungsi yang sama, garam sepanjang hash (aturan TLS 1.3)
    larik em = _rsaBuka(kunci, sig)
    jika panjang(em) == 0 maka kembali salah akhir
    larik nb = kunci[1]
    angka emBit = _bnJumlahBit(_bnDariBytes(nb, 0, panjang(nb))) - 1
    angka emLen = lantai((emBit + 7) / 8)
    angka hl = bit_ / 8
    jika emLen < panjang(em) maka
        jika em[0] != 0 maka kembali salah akhir
        em = potongArray(em, 1, emLen)
    akhir
    angka dbl = emLen - hl - 1
    jika dbl < hl + 1 atau em[emLen - 1] != 188 maka kembali salah akhir
    larik H = potongArray(em, dbl, hl)
    // bit di atas emBit harus nol
    angka lebih = 8 * emLen - emBit
    jika bitKanan(em[0], 8 - lebih) != 0 maka kembali salah akhir
    larik topeng = []
    angka hitung = 0
    selama panjang(topeng) < dbl {
        larik blok = salin(H)
        blok = tambah(blok, bitAND(bitKanan(hitung, 24), 255))
        blok = tambah(blok, bitAND(bitKanan(hitung, 16), 255))
        blok = tambah(blok, bitAND(bitKanan(hitung, 8), 255))
        blok = tambah(blok, bitAND(hitung, 255))
        untuk x dalam _shaPilih(bit_, blok) { topeng = tambah(topeng, x) }
        hitung += 1
    }
    larik db = []
    angka i = 0
    selama i < dbl {
        db = tambah(db, bitXOR(em[i], topeng[i]))
        i += 1
    }
    db[0] = bitAND(db[0], bitKanan(255, lebih))
    i = 0
    selama i < dbl - hl - 1 {
        jika db[i] != 0 maka kembali salah akhir
        i += 1
    }
    jika db[i] != 1 maka kembali salah akhir
    larik m2 = [0, 0, 0, 0, 0, 0, 0, 0]
    untuk y dalam _shaPilih(bit_, pesan) { m2 = tambah(m2, y) }
    i = dbl - hl
    selama i < dbl {
        m2 = tambah(m2, db[i])
        i += 1
    }
    kembali _shaPilih(bit_, m2) == H
}

// ECDSA
// kurva: [konteks p, konteks n, b, Gx, Gy, panjang byte]; b dan titik dalam bentuk Montgomery
larik _ecP256 = []
larik _ecP384 = []

fungsi _ecBaru(p, n, b, gx, gy, byte_) {
    larik mp = _mgBaru(_bnDariHex(p))
    larik mn = _mgBaru(_bnDariHex(n))
    kembali [mp, mn, _mgMasuk(mp, _bnDariHex(b)), _mgMasuk(mp, _bnDariHex(gx)), _mgMasuk(mp, _bnDariHex(gy)), byte_]
}

fungsi _ecKurva(nama) {
    jika nama == "p256" maka
        jika panjang(_ecP256) == 0 maka
            _ecP256 = _ecBaru("ffffffff00000001000000000000000000000000ffffffffffffffffffffffff", "ffffffff00000000ffffffffffffffffbce6faada7179e84f3b9cac2fc632551", "5ac635d8aa3a93e7b3ebbd55769886bc651d06b0cc53b0f63bce3c3e27d2604b", "6b17d1f2e12c4247f8bce6e563a440f277037d812deb33a0f4a13945d898c296", "4fe342e2fe1a7f9b8ee7eb4a7c0f9e162bce33576b315ececbb6406837bf51f5", 32)
        akhir
        kembali _ecP256
    akhir
    jika panjang(_ecP384) == 0 maka
        _ecP384 = _ecBaru("fffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffffeffffffff0000000000000000ffffffff", "ffffffffffffffffffffffffffffffffffffffffffffffffc7634d81f4372ddf581a0db248b0a77aecec196accc52973", "b3312fa7e23ee7e4988e056be3f82d19181d9c6efe8141120314088f5013875ac656398d8a2ed19d2a85c8edd3ec2aef", "aa87ca22be8b05378eb1c71ef320ad746e1d3b628ba79b9859f741e082542a385502f25dbf55296c3a545e3872760ab7", "3617de4a96262c6f5d9e98bf9292dc29f8f41dbd289a147ce9da3113b5f0b8c00a60b1ce1d7e819d7a431d7c90ea0e5f", 48)
    akhir
    kembali _ecP384
}

// titik Jacobian [X, Y, Z]; Z = 0 berarti titik di tak hingga
fungsi _ecGanda(mp, t) {
    larik n = mp[0]
    larik d = _mgKali(mp, t[2], t[2])
    larik g = _mgKali(mp, t[1], t[1])
    larik b = _mgKali(mp, t[0], g)
    larik a = _mgKali(mp, _mgKurang(n, t[0], d), _mgTambah(n, t[0], d))
    a = _mgTambah(n, _mgTambah(n, a, a), a)
    larik b4 = _mgTambah(n, b, b)
    b4 = _mgTambah(n, b4, b4)
    larik x = _mgKurang(n, _mgKali(mp, a, a), _mgTambah(n, b4, b4))
    larik yz = _mgTambah(n, t[1], t[2])
    larik z = _mgKurang(n, _mgKurang(n, _mgKali(mp, yz, yz), g), d)
    larik g8 = _mgKali(mp, g, g)
    ulang 3 { g8 = _mgTambah(n, g8, g8) }
    kembali [x, _mgKurang(n, _mgKali(mp, a, _mgKurang(n, b4, x)), g8), z]
}

fungsi _ecTambah(mp, t, qx, qy) {
    // t + (qx, qy) dengan titik kedua affine
    larik n = mp[0]
    jika _bnNol(t[2]) maka kembali [qx, qy, mp[3]] akhir
    larik zz = _mgKali(mp, t[2], t[2])
    larik h = _mgKurang(n, _mgKali(mp, qx, zz), t[0])
    larik r = _mgKurang(n, _mgKali(mp, _mgKali(mp, qy, zz), t[2]), t[1])
    jika _bnNol(h) maka
        jika _bnNol(r) maka kembali _ecGanda(mp, t) akhir
        kembali [mp[3], mp[3], _bnPas([0], panjang(n))]
    akhir
    larik hh = _mgKali(mp, h, h)
    larik hhh = _mgKali(mp, hh, h)
    larik v = _mgKali(mp, t[0], hh)
    larik x = _mgKurang(n, _mgKurang(n, _mgKali(mp, r, r), hhh), _mgTambah(n, v, v))
    kembali [x, _mgKurang(n, _mgKali(mp, r, _mgKurang(n, v, x)), _mgKali(mp, t[1], hhh)), _mgKali(mp, t[2], h)]
}

fungsi _ecdsaCek(kunci, bit_, pesan, sig) {
    // kunci = ["p256" atau "p384", byte x, byte y]; sig = DER SEQUENCE { r, s }
    larik kv = _ecKurva(kunci[0])
    larik mp = kv[0]
    larik mn = kv[1]
    larik p = mp[0]
    larik n = mn[0]
    angka k = panjang(p)
    larik luar = _derBaca(sig, 0, panjang(sig))
    jika luar[0] != 48 atau luar[2] != panjang(sig) maka kembali salah akhir
    larik rs = _derAnak(sig, luar)
    jika panjang(rs) != 2 maka kembali salah akhir
    larik angka_ = []
    untuk e dalam rs {
        jika e[0] != 2 atau e[1] == e[2] maka kembali salah akhir
        jika sig[e[1]] >= 128 atau e[2] - e[1] > kv[5] + 1 maka kembali salah akhir
        larik x = _bnPas(_bnDariBytes(sig, e[1], e[2]), k)
        jika _bnNol(x) atau _bnBanding(x, n) >= 0 maka kembali salah akhir
        angka_ = tambah(angka_, x)
    }
    larik r = angka_[0]

    // titik kunci harus benar-benar ada di kurva: y^2 = x^3 - 3x + b
    larik qx = _bnPas(_bnDariBytes(kunci[1], 0, panjang(kunci[1])), k)
    larik qy = _bnPas(_bnDariBytes(kunci[2], 0, panjang(kunci[2])), k)
    jika _bnBanding(qx, p) >= 0 atau _bnBanding(qy, p) >= 0 maka kembali salah akhir
    qx = _mgMasuk(mp, qx)
    qy = _mgMasuk(mp, qy)
    larik kanan = _mgKali(mp, _mgKali(mp, qx, qx), qx)
    ulang 3 { kanan = _mgKurang(p, kanan, qx) }
    jika _mgKali(mp, qy, qy) != _mgTambah(p, kanan, kv[2]) maka kembali salah akhir
    jika qx == kv[3] maka kembali salah akhir

    larik hash = _shaPilih(bit_, pesan)
    angka hb = panjang(hash)
    jika hb > kv[5] maka hb = kv[5] akhir
    larik z = _bnPas(_bnDariBytes(hash, 0, hb), k)
    jika _bnBanding(z, n) >= 0 maka z = _bnKurang(z, n) akhir

    larik w = _mgInvers(mn, _mgMasuk(mn, angka_[1]))
    larik u1 = _mgKali(mn, z, w)
    larik u2 = _mgKali(mn, r, w)

    // u1*G + u2*Q sekaligus; G + Q disiapkan dalam bentuk affine
    larik gq = _ecTambah(mp, [kv[3], kv[4], mp[3]], qx, qy)
    larik zi = _mgInvers(mp, gq[2])
    larik zi2 = _mgKali(mp, zi, zi)
    larik sx = _mgKali(mp, gq[0], zi2)
    larik sy = _mgKali(mp, gq[1], _mgKali(mp, zi2, zi))
    larik t = [mp[3], mp[3], _bnPas([0], k)]
    angka i = kv[5] * 8 - 1
    selama i >= 0 {
        t = _ecGanda(mp, t)
        angka a = _bnBit(u1, i)
        angka b = _bnBit(u2, i)
        jika a == 1 dan b == 1 maka t = _ecTambah(mp, t, sx, sy) akhir
        jika a == 1 dan b == 0 maka t = _ecTambah(mp, t, kv[3], kv[4]) akhir
        jika a == 0 dan b == 1 maka t = _ecTambah(mp, t, qx, qy) akhir
        i -= 1
    }
    jika _bnNol(t[2]) maka kembali salah akhir
    // x mod n == r, diperiksa tanpa membagi: X == r * Z^2, atau X == (r + n) * Z^2 bila r + n < p
    larik zz = _mgKali(mp, t[2], t[2])
    jika _mgKali(mp, _mgMasuk(mp, r), zz) == t[0] maka kembali benar akhir
    larik sela = _bnKurang(p, n)
    jika _bnBanding(n, p) < 0 dan _bnBanding(r, sela) < 0 maka
        kembali _mgKali(mp, _mgMasuk(mp, _bnKurang(p, _bnKurang(sela, r))), zz) == t[0]
    akhir
    kembali salah
}

// DER
fungsi _derRusak() {
    lempar("sertifikat rusak (DER tidak sah)")
}

fungsi _derBaca(b, p, batas) {
    // elemen di posisi p: [tag, awal isi, ujung isi]
    jika p + 2 > batas maka _derRusak() akhir
    angka tag = b[p]
    angka n = b[p + 1]
    p += 2
    jika bitAND(tag, 31) == 31 maka _derRusak() akhir
    jika n >= 128 maka
        angka k = n - 128
        jika k == 0 atau k > 3 atau p + k > batas maka _derRusak() akhir
        n = 0
        ulang k {
            n = n * 256 + b[p]
            p += 1
        }
        // DER mewajibkan bentuk terpendek
        jika n < 128 atau (k == 2 dan n < 256) atau (k == 3 dan n < 65536) maka _derRusak() akhir
    akhir
    jika p + n > batas maka _derRusak() akhir
    kembali [tag, p, p + n]
}

fungsi _derAnak(b, el) {
    // semua elemen langsung di dalam el
    larik h = []
    angka p = el[1]
    selama p < el[2] {
        larik e = _derBaca(b, p, el[2])
        h = tambah(h, e)
        p = e[2]
    }
    kembali h
}

fungsi _derTag(el, tag) {
    jika el[0] != tag maka _derRusak() akhir
    kembali el
}

fungsi _iris(b, awal, ujung) {
    kembali potongArray(b, awal, ujung - awal)
}

fungsi _irisHex(b, awal, ujung) {
    kembali bytesKeHex(_iris(b, awal, ujung))
}

fungsi _derWaktu(b, el) {
    // UTCTime YYMMDDHHMMSSZ atau GeneralizedTime YYYYMMDDHHMMSSZ -> detik Unix
    angka n = el[2] - el[1]
    larik d = []
    angka i = el[1]
    selama i < el[2] - 1 {
        jika b[i] < 48 atau b[i] > 57 maka _derRusak() akhir
        d = tambah(d, b[i] - 48)
        i += 1
    }
    jika n < 2 maka _derRusak() akhir
    jika b[el[2] - 1] != 90 maka _derRusak() akhir
    angka tahun = 0
    angka p = 0
    jika el[0] == 23 dan n == 13 maka
        tahun = d[0] * 10 + d[1]
        jika tahun >= 50 maka tahun += 1900 selain tahun += 2000 akhir
        p = 2
    selain
        jika el[0] != 24 atau n != 15 maka _derRusak() akhir
        tahun = d[0] * 1000 + d[1] * 100 + d[2] * 10 + d[3]
        p = 4
    akhir
    larik u = []
    ulang 5 {
        u = tambah(u, d[p] * 10 + d[p + 1])
        p += 2
    }
    jika u[0] < 1 atau u[0] > 12 atau u[1] < 1 atau u[1] > 31 atau u[2] > 23 atau u[3] > 59 atau u[4] > 59 maka _derRusak() akhir
    angka y = tahun
    jika u[0] <= 2 maka y -= 1 akhir
    angka era = lantai(y / 400)
    angka yoe = y - era * 400
    angka doy = lantai((153 * ((u[0] + 9) % 12) + 2) / 5) + u[1] - 1
    angka hari = era * 146097 + yoe * 365 + lantai(yoe / 4) - lantai(yoe / 100) + doy - 719468
    kembali hari * 86400 + u[2] * 3600 + u[3] * 60 + u[4]
}

// X.509
// Sertifikat terurai adalah larik; nomor kolomnya:
//   0 der          1 [awal, ujung] bagian yang ditandatangani   2 [awal, ujung] penerbit
//   3 [awal, ujung] subjek   4 berlaku dari   5 berlaku sampai   6 kunci   7 algoritma tanda tangan (hex)
//   8 tanda tangan   9 CA (1/0)   10 batas panjang rantai (-1 = tanpa batas, -2 = versi 1)   11 keyUsage (-1 = tidak ada)
//   12 extendedKeyUsage (larik hex, atau kosong)   13 nama alternatif [[jenis, byte], ...]
//   14 batasan nama [diizinkan, dilarang] atau kosong   15 ekstensi kritis yang tidak dikenal

fungsi _x509Kunci(b, el) {
    larik bag = _derAnak(b, _derTag(el, 48))
    jika panjang(bag) != 2 maka _derRusak() akhir
    larik algo = _derAnak(b, _derTag(bag[0], 48))
    _derTag(bag[1], 3)
    jika panjang(algo) == 0 atau bag[1][2] - bag[1][1] < 2 maka _derRusak() akhir
    jika b[bag[1][1]] != 0 maka _derRusak() akhir
    angka a = bag[1][1] + 1
    angka u = bag[1][2]
    teks oid = _irisHex(b, algo[0][1], algo[0][2])
    jika oid == "2a864886f70d010101" maka
        larik ne = _derAnak(b, _derTag(_derBaca(b, a, u), 48))
        jika panjang(ne) != 2 maka _derRusak() akhir
        angka na = _derTag(ne[0], 2)[1]
        angka nu = ne[0][2]
        jika na == nu maka _derRusak() akhir
        jika b[na] == 0 maka na += 1 akhir
        jika na >= nu maka _derRusak() akhir
        jika b[na] == 0 maka _derRusak() akhir
        angka bit_ = (nu - na) * 8
        // RSA di bawah 2048 bit sudah tidak layak dipercaya; di atas 8192 cuma membuang waktu
        jika bit_ < 2048 atau bit_ > 8192 atau b[nu - 1] % 2 == 0 maka kembali ["lain"] akhir
        larik e = _bnDariBytes(b, _derTag(ne[1], 2)[1], ne[1][2])
        jika _bnJumlahBit(e) > 33 atau _bnJumlahBit(e) < 2 atau _bnBit(e, 0) == 0 maka kembali ["lain"] akhir
        kembali ["rsa", _iris(b, na, nu), e]
    akhir
    jika oid == "2a8648ce3d0201" dan panjang(algo) == 2 maka
        teks kurva = _irisHex(b, algo[1][1], algo[1][2])
        angka n = 0
        teks nama = "p256"
        jika kurva == "2a8648ce3d030107" maka n = 32 akhir
        jika kurva == "2b81040022" maka
            n = 48
            nama = "p384"
        akhir
        jika n == 0 maka kembali ["lain"] akhir
        // hanya bentuk tidak terkompresi: 04 | x | y
        jika u - a != 2 * n + 1 maka kembali ["lain"] akhir
        jika b[a] != 4 maka kembali ["lain"] akhir
        kembali [nama, _iris(b, a + 1, a + 1 + n), _iris(b, a + 1 + n, u)]
    akhir
    kembali ["lain"]
}

fungsi _x509Batasan(b, el) {
    // NameConstraints -> [diizinkan, dilarang], isinya [jenis, byte]
    larik h = [[], []]
    untuk g dalam _derAnak(b, _derTag(_derBaca(b, el[1], el[2]), 48)) {
        angka ke = g[0] - 160
        jika ke != 0 dan ke != 1 maka _derRusak() akhir
        untuk s dalam _derAnak(b, g) {
            larik dasar = _derAnak(b, _derTag(s, 48))
            jika panjang(dasar) != 1 maka _derRusak() akhir
            h[ke] = tambah(h[ke], [bitAND(dasar[0][0], 31), _iris(b, dasar[0][1], dasar[0][2])])
        }
    }
    kembali h
}

fungsi _x509Ekstensi(b, el, c) {
    larik lihat = []
    untuk e dalam _derAnak(b, _derTag(_derBaca(b, el[1], el[2]), 48)) {
        larik f = _derAnak(b, _derTag(e, 48))
        angka nf = panjang(f)
        jika nf < 2 atau nf > 3 maka _derRusak() akhir
        teks oid = _irisHex(b, _derTag(f[0], 6)[1], f[0][2])
        jika ada(lihat, oid) maka _derRusak() akhir
        lihat = tambah(lihat, oid)
        angka kritis = 0
        jika nf == 3 maka
            _derTag(f[1], 1)
            jika f[1][2] - f[1][1] != 1 maka _derRusak() akhir
            jika b[f[1][1]] != 0 maka kritis = 1 akhir
        akhir
        larik v = _derTag(f[nf - 1], 4)
        angka kenal = 0
        jika oid == "551d13" maka
            kenal = 1
            larik bc = _derAnak(b, _derTag(_derBaca(b, v[1], v[2]), 48))
            angka i = 0
            jika panjang(bc) > 0 maka
                jika bc[0][0] == 1 maka
                    jika bc[0][2] - bc[0][1] != 1 maka _derRusak() akhir
                    jika b[bc[0][1]] != 0 maka c[9] = 1 akhir
                    i = 1
                akhir
            akhir
            jika i < panjang(bc) maka
                _derTag(bc[i], 2)
                jika bc[i][2] - bc[i][1] != 1 maka _derRusak() akhir
                c[10] = b[bc[i][1]]
                jika c[10] > 127 maka _derRusak() akhir
            akhir
        akhir
        jika oid == "551d0f" maka
            kenal = 1
            larik ku = _derTag(_derBaca(b, v[1], v[2]), 3)
            c[11] = 0
            jika ku[2] - ku[1] > 1 maka c[11] = b[ku[1] + 1] akhir
        akhir
        jika oid == "551d25" maka
            kenal = 1
            larik eku = []
            untuk o dalam _derAnak(b, _derTag(_derBaca(b, v[1], v[2]), 48)) {
                eku = tambah(eku, _irisHex(b, _derTag(o, 6)[1], o[2]))
            }
            c[12] = eku
        akhir
        jika oid == "551d11" maka
            kenal = 1
            larik san = []
            untuk o2 dalam _derAnak(b, _derTag(_derBaca(b, v[1], v[2]), 48)) {
                san = tambah(san, [bitAND(o2[0], 31), _iris(b, o2[1], o2[2])])
            }
            c[13] = san
        akhir
        jika oid == "551d1e" maka
            kenal = 1
            c[14] = _x509Batasan(b, v)
        akhir
        // kebijakan sertifikat tidak memengaruhi pemeriksaan nama host
        jika oid == "551d20" maka kenal = 1 akhir
        jika oid == "551d1f" maka
            // CRLDistributionPoints: ambil semua URI di fullName
            kenal = 1
            larik url_ = []
            untuk dp dalam _derAnak(b, _derTag(_derBaca(b, v[1], v[2]), 48)) {
                untuk dpn dalam _derAnak(b, _derTag(dp, 48)) {
                    jika dpn[0] == 160 maka
                        untuk fn dalam _derAnak(b, dpn) {
                            jika fn[0] == 160 maka
                                untuk gn dalam _derAnak(b, fn) {
                                    jika gn[0] == 134 maka url_ = tambah(url_, bytesKeTeks(_iris(b, gn[1], gn[2]))) akhir
                                }
                            akhir
                        }
                    akhir
                }
            }
            c[17] = url_
        akhir
        jika kritis == 1 dan kenal == 0 maka c[15] = oid akhir
    }
    kembali 0
}

fungsi _x509Urai(b) {
    larik luar = _derTag(_derBaca(b, 0, panjang(b)), 48)
    jika luar[2] != panjang(b) maka _derRusak() akhir
    larik bag = _derAnak(b, luar)
    jika panjang(bag) != 3 maka _derRusak() akhir
    larik tbs = _derTag(bag[0], 48)
    larik f = _derAnak(b, tbs)
    angka i = 0
    angka versi = 1
    jika panjang(f) < 6 maka _derRusak() akhir
    jika f[0][0] == 160 maka
        larik ve = _derTag(_derBaca(b, f[0][1], f[0][2]), 2)
        jika ve[2] - ve[1] != 1 maka _derRusak() akhir
        versi = b[ve[1]] + 1
        i = 1
    akhir
    jika panjang(f) < i + 6 maka _derRusak() akhir
    _derTag(f[i], 2)
    // algoritma di dalam dan di luar bagian yang ditandatangani harus sama persis
    _derTag(f[i + 1], 48)
    _derTag(bag[1], 48)
    jika _irisHex(b, f[i + 1][1], f[i + 1][2]) != _irisHex(b, bag[1][1], bag[1][2]) maka _derRusak() akhir
    larik algo = _derAnak(b, bag[1])
    jika panjang(algo) == 0 maka _derRusak() akhir
    larik masa = _derAnak(b, _derTag(f[i + 3], 48))
    jika panjang(masa) != 2 maka _derRusak() akhir
    larik tt = _derTag(bag[2], 3)
    jika tt[2] - tt[1] < 2 maka _derRusak() akhir
    jika b[tt[1]] != 0 maka _derRusak() akhir
    larik c = [b, [luar[1], tbs[2]], [_derTag(f[i + 2], 48)[1], f[i + 2][2]], [_derTag(f[i + 4], 48)[1], f[i + 4][2]]]
    c = tambah(c, _derWaktu(b, masa[0]))
    c = tambah(c, _derWaktu(b, masa[1]))
    c = tambah(c, _x509Kunci(b, f[i + 5]))
    c = tambah(c, _irisHex(b, _derTag(algo[0], 6)[1], algo[0][2]))
    c = tambah(c, _iris(b, tt[1] + 1, tt[2]))
    // nilai awal ekstensi
    c = tambah(c, 0)
    jika versi == 1 maka c = tambah(c, 0 - 2) selain c = tambah(c, 0 - 1) akhir
    c = tambah(c, 0 - 1)
    c = tambah(c, kosong)
    c = tambah(c, [])
    c = tambah(c, kosong)
    c = tambah(c, "")
    // 16 nomor seri, 17 alamat daftar pencabutan (CRL)
    c = tambah(c, _iris(b, _derTag(f[i], 2)[1], f[i][2]))
    c = tambah(c, [])
    i += 6
    selama i < panjang(f) {
        jika f[i][0] == 163 maka
            jika versi != 3 maka _derRusak() akhir
            _x509Ekstensi(b, f[i], c)
        selain
            // issuerUniqueID dan subjectUniqueID: boleh ada, tidak dipakai
            jika f[i][0] != 129 dan f[i][0] != 130 maka _derRusak() akhir
        akhir
        i += 1
    }
    kembali c
}

fungsi _x509Tanda(kunci, algo, pesan, sig) {
    // SHA-1 dan MD5 sengaja tidak ada
    jika kunci[0] == "rsa" maka
        jika algo == "2a864886f70d01010b" maka kembali _rsaPkcs1(kunci, 256, pesan, sig) akhir
        jika algo == "2a864886f70d01010c" maka kembali _rsaPkcs1(kunci, 384, pesan, sig) akhir
        jika algo == "2a864886f70d01010d" maka kembali _rsaPkcs1(kunci, 512, pesan, sig) akhir
        kembali salah
    akhir
    jika kunci[0] == "p256" atau kunci[0] == "p384" maka
        jika algo == "2a8648ce3d040302" maka kembali _ecdsaCek(kunci, 256, pesan, sig) akhir
        jika algo == "2a8648ce3d040303" maka kembali _ecdsaCek(kunci, 384, pesan, sig) akhir
        jika algo == "2a8648ce3d040304" maka kembali _ecdsaCek(kunci, 512, pesan, sig) akhir
    akhir
    kembali salah
}

// nama host
fungsi _hostIp(host) {
    // "1.2.3.4" -> [1, 2, 3, 4], alamat IPv6 -> 16 byte; selain itu []
    jika cariTeks(host, ":") >= 0 maka kembali _ipv6Literal(host) akhir
    larik h = []
    larik bag = pisah(host, ".")
    jika panjang(bag) != 4 maka kembali [] akhir
    untuk x dalam bag {
        jika tidak regexCocok(x, "^[0-9]+$") atau panjang(x) > 3 maka kembali [] akhir
        angka v = teksAngka(x)
        jika v > 255 maka kembali [] akhir
        h = tambah(h, v)
    }
    kembali h
}

fungsi _namaDns(byte_) {
    // huruf kecil, tanpa titik di ujung; "" bila ada karakter yang tidak wajar (termasuk NUL)
    teks h = ""
    untuk k dalam byte_ {
        jika k >= 65 dan k <= 90 maka k += 32 akhir
        angka sah = 0
        jika (k >= 97 dan k <= 122) atau (k >= 48 dan k <= 57) atau k == 45 atau k == 46 atau k == 95 atau k == 42 maka sah = 1 akhir
        jika sah == 0 maka kembali "" akhir
        h = h + dariKode(k)
    }
    jika akhiriDengan(h, ".") maka h = potong(h, 0, panjang(h) - 1) akhir
    kembali h
}

fungsi _cocokDns(pola, host) {
    // *.contoh.com cocok dengan a.contoh.com, tidak dengan contoh.com atau a.b.contoh.com
    jika pola == "" maka kembali salah akhir
    jika mulaiDengan(pola, "*.") maka
        teks ekor = potong(pola, 1, panjang(pola))
        jika cariTeks(ekor, "*") >= 0 atau cariTeks(potong(ekor, 1, panjang(ekor)), ".") < 0 maka kembali salah akhir
        angka t = cariTeks(host, ".")
        jika t <= 0 maka kembali salah akhir
        kembali potong(host, t, panjang(host)) == ekor
    akhir
    jika cariTeks(pola, "*") >= 0 maka kembali salah akhir
    kembali pola == host
}

fungsi _x509CocokHost(c, host) {
    // hanya subjectAltName; nama umum (CN) sudah lama tidak dianggap
    larik ip = _hostIp(host)
    jika panjang(ip) > 0 maka
        untuk s dalam c[13] { jika s[0] == 7 dan s[1] == ip maka kembali benar akhir }
        kembali salah
    akhir
    teks h = _namaDns(_bytesDariTeks(host))
    jika h == "" maka kembali salah akhir
    untuk s2 dalam c[13] {
        jika s2[0] == 2 maka
            jika _cocokDns(_namaDns(s2[1]), h) maka kembali benar akhir
        akhir
    }
    kembali salah
}

fungsi _dalamBatas(jenis, nilai, batas) {
    jika jenis == 7 maka
        // alamat diikuti mask
        angka n = panjang(nilai)
        jika panjang(batas) != 2 * n maka kembali salah akhir
        angka i = 0
        selama i < n {
            jika bitAND(nilai[i], batas[n + i]) != bitAND(batas[i], batas[n + i]) maka kembali salah akhir
            i += 1
        }
        kembali benar
    akhir
    jika panjang(batas) == 0 maka kembali benar akhir
    teks a = _namaDns(nilai)
    teks b = _namaDns(batas)
    jika a == "" atau b == "" maka kembali salah akhir
    jika mulaiDengan(b, ".") maka kembali akhiriDengan(a, b) akhir
    kembali a == b atau akhiriDengan(a, "." + b)
}

fungsi _x509NamaDiizinkan(daun, batasan) {
    // semua nama di sertifikat server harus lolos batasan CA; jenis batasan yang tidak dikenal = tolak
    untuk g dalam batasan {
        untuk e dalam g { jika e[0] != 2 dan e[0] != 7 dan e[0] != 1 dan e[0] != 6 maka kembali salah akhir }
    }
    untuk s dalam daun[13] {
        jika s[0] == 2 atau s[0] == 7 maka
            angka adaIzin = 0
            angka lolos = 0
            untuk e2 dalam batasan[0] {
                jika e2[0] == s[0] maka
                    adaIzin = 1
                    jika _dalamBatas(s[0], s[1], e2[1]) maka lolos = 1 akhir
                akhir
            }
            jika adaIzin == 1 dan lolos == 0 maka kembali salah akhir
            untuk e3 dalam batasan[1] {
                jika e3[0] == s[0] maka
                    jika _dalamBatas(s[0], s[1], e3[1]) maka kembali salah akhir
                    // nama tak wajar tidak bisa dipastikan bebas dari larangan
                    jika s[0] == 2 dan _namaDns(s[1]) == "" maka kembali salah akhir
                akhir
            }
        akhir
    }
    kembali benar
}

// CA yang dipercaya
// isi: byte DER; subjek dibandingkan dulu, sisanya baru diurai kalau cocok
larik _x509Toko = []
angka _x509Termuat = 0

fungsi _x509Pem(s) {
    // semua blok CERTIFICATE di teks PEM, sebagai larik byte DER
    larik tabel = []
    angka i = 0
    ulang 128 { tabel = _dorong(tabel, 0 - 1) }
    teks abjad = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    selama i < 64 {
        tabel[_baca8(abjad, i)] = i
        i += 1
    }
    larik hasil = []
    larik der = []
    angka dalam_ = 0
    angka kumpul = 0
    angka bit_ = 0
    angka n = panjang(s)
    i = 0
    selama i < n {
        angka c = _baca8(s, i)
        jika c == 45 maka
            jika dalam_ == 0 dan potong(s, i, 27) == "-----BEGIN CERTIFICATE-----" maka
                dalam_ = 1
                der = []
                kumpul = 0
                bit_ = 0
            selain
                jika dalam_ == 1 maka
                    jika potong(s, i, 25) == "-----END CERTIFICATE-----" maka hasil = tambah(hasil, der) akhir
                    dalam_ = 0
                akhir
            akhir
            // lewati baris penanda, tapi berhenti bila penanda berikutnya menempel di baris yang sama
            i += 5
            selama i < n dan _baca8(s, i) != 10 dan potong(s, i, 11) != "-----BEGIN " { i += 1 }
            jika _baca8(s, i) == 45 maka i -= 1 akhir
        selain
            jika dalam_ == 1 dan c < 128 maka
                angka v = tabel[c]
                jika v >= 0 maka
                    kumpul = bitAND(kumpul, 255) * 64 + v
                    bit_ += 6
                    jika bit_ >= 8 maka
                        bit_ -= 8
                        der = _dorong(der, bitAND(bitKanan(kumpul, bit_), 255))
                    akhir
                akhir
            akhir
        akhir
        i += 1
    }
    kembali hasil
}

fungsi _x509Subjek(b) {
    // [awal, ujung] isi subjek tanpa mengurai sisanya
    larik luar = _derBaca(b, 0, panjang(b))
    larik tbs = _derBaca(b, luar[1], luar[2])
    larik e = _derBaca(b, tbs[1], tbs[2])
    jika e[0] == 160 maka e = _derBaca(b, e[2], tbs[2]) akhir
    ulang 4 { e = _derBaca(b, e[2], tbs[2]) }
    kembali [e[1], e[2]]
}

fungsi _x509Tambah(path) {
    // jumlah sertifikat yang ditambahkan
    angka n = 0
    untuk der dalam _x509Pem(bacaFileTeks(path)) {
        coba {
            _x509Toko = tambah(_x509Toko, [der, _x509Subjek(der)])
            n += 1
        } tangkap {
            n += 0
        }
    }
    kembali n
}

fungsi _x509MuatToko() {
    jika _x509Termuat == 1 maka kembali 0 akhir
    _x509Termuat = 1
    larik calon = ["/etc/ssl/certs/ca-certificates.crt", "/etc/pki/ca-trust/extracted/pem/tls-ca-bundle.pem", "/etc/pki/tls/certs/ca-bundle.crt", "/etc/ssl/ca-bundle.pem", "/etc/ssl/cert.pem"]
    teks dari_env = _sistemEnvGet("SSL_CERT_FILE")
    jika dari_env != "" maka calon = [dari_env] akhir
    untuk p dalam calon { jika _x509Tambah(p) > 0 maka kembali 0 akhir }
    kembali 0
}

fungsi _samaIris(a, ra, b, rb) {
    angka n = ra[1] - ra[0]
    jika n != rb[1] - rb[0] maka kembali salah akhir
    // dari belakang: nama CA biasanya baru berbeda di ujung
    angka i = n - 1
    selama i >= 0 {
        jika a[ra[0] + i] != b[rb[0] + i] maka kembali salah akhir
        i -= 1
    }
    kembali benar
}

// rantai
fungsi _x509Berlaku(c, t) {
    kembali c[4] <= t dan t <= c[5]
}

fungsi _x509UntukServer(c) {
    // tanpa extendedKeyUsage = bebas; kalau ada harus memuat serverAuth atau any
    jika c[12] == kosong maka kembali benar akhir
    kembali ada(c[12], "2b06010505070301") atau ada(c[12], "551d2500")
}

fungsi _x509Penerbit(ca, anak, daun, dalam_, akar, t) {
    // "" bila ca sah menerbitkan anak; selain itu alasannya. dalam_ = jumlah CA perantara di bawah ca
    jika tidak _x509Berlaku(ca, t) maka kembali "sertifikat CA sudah tidak berlaku" akhir
    jika ca[15] != "" maka kembali "CA memakai ekstensi yang tidak dikenal" akhir
    jika ca[9] == 0 maka
        // akar tua versi 1 tidak bisa menyebut dirinya CA; diterima hanya karena ada di daftar tepercaya
        jika akar == 0 atau ca[10] != 0 - 2 maka kembali "penerbitnya bukan CA" akhir
    akhir
    jika ca[10] >= 0 dan dalam_ > ca[10] maka kembali "rantai lebih panjang dari yang diizinkan CA" akhir
    jika ca[11] >= 0 maka
        jika bitAND(ca[11], 4) == 0 maka kembali "CA tidak boleh menerbitkan sertifikat" akhir
    akhir
    jika tidak _x509UntukServer(ca) maka kembali "CA bukan untuk server web" akhir
    jika ca[14] != kosong maka
        jika tidak _x509NamaDiizinkan(daun, ca[14]) maka kembali "nama di luar wewenang CA" akhir
    akhir
    larik b = anak[0]
    jika tidak _x509Tanda(ca[6], anak[7], _iris(b, anak[1][0], anak[1][1]), anak[8]) maka
        kembali "tanda tangan sertifikat salah"
    akhir
    kembali ""
}

fungsi _x509Naik(c, daun, perantara, terpakai, dalam_, jatah) {
    // "" bila ada jalan dari c ke CA yang dipercaya. jatah = [sisa penerbit yang boleh dicoba, waktu]
    angka t = jatah[1]
    teks sebab = "penerbitnya tidak dipercaya"
    untuk a dalam _x509Toko {
        jika _samaIris(c[0], c[2], a[0], a[1]) maka
            jatah[0] = jatah[0] - 1
            jika jatah[0] < 0 maka kembali "rantai sertifikat terlalu rumit" akhir
            teks s = "sertifikat CA rusak"
            milik ca_ = kosong
            coba {
                ca_ = _x509Urai(a[0])
                s = _x509Penerbit(ca_, c, daun, dalam_, 1, t)
            } tangkap { s = e }
            jika s == "" maka
                jika dalam_ == 0 maka jatah[2] = ca_ akhir
                kembali ""
            akhir
            sebab = s
        akhir
    }
    jika dalam_ >= 8 maka kembali "rantai sertifikat terlalu panjang" akhir
    angka i = 0
    selama i < panjang(perantara) {
        larik p = perantara[i]
        jika terpakai[i] == 0 dan _samaIris(c[0], c[2], p[0], p[3]) maka
            jatah[0] = jatah[0] - 1
            jika jatah[0] < 0 maka kembali "rantai sertifikat terlalu rumit" akhir
            teks s2 = _x509Penerbit(p, c, daun, dalam_, 0, t)
            jika s2 == "" maka
                terpakai[i] = 1
                s2 = _x509Naik(p, daun, perantara, terpakai, dalam_ + 1, jatah)
                terpakai[i] = 0
            akhir
            jika s2 == "" maka
                jika dalam_ == 0 maka jatah[2] = p akhir
                kembali ""
            akhir
            sebab = s2
        akhir
        i += 1
    }
    kembali sebab
}

fungsi _x509Periksa(daftar, host, t) {
    // daftar = byte DER, sertifikat server paling depan. Hasil: sertifikat server terurai, atau galat
    jika panjang(daftar) == 0 maka lempar("server tidak mengirim sertifikat") akhir
    jika panjang(daftar) > 16 maka lempar("server mengirim terlalu banyak sertifikat") akhir
    larik daun = _x509Urai(daftar[0])
    jika tidak _x509CocokHost(daun, host) maka lempar("sertifikat bukan untuk '" + host + "'") akhir
    jika t < daun[4] maka lempar("sertifikat belum berlaku (periksa jam komputer)") akhir
    jika t > daun[5] maka lempar("sertifikat sudah kedaluwarsa") akhir
    jika daun[6][0] == "lain" maka lempar("kunci sertifikat terlalu lemah atau jenisnya tidak didukung") akhir
    jika daun[15] != "" maka lempar("sertifikat memakai ekstensi yang tidak dikenal") akhir
    jika tidak _x509UntukServer(daun) maka lempar("sertifikat bukan untuk server web") akhir
    jika daun[11] >= 0 maka
        jika bitAND(daun[11], 128) == 0 maka lempar("sertifikat tidak boleh dipakai untuk tanda tangan") akhir
    akhir
    _x509MuatToko()
    jika panjang(_x509Toko) == 0 maka
        lempar("daftar CA tidak ditemukan. Pasang paket ca-certificates atau isi SSL_CERT_FILE")
    akhir
    // sertifikat yang dipercaya langsung, mis. server lokal bertanda tangan sendiri
    untuk a dalam _x509Toko { jika a[0] == daftar[0] maka kembali daun akhir }
    larik perantara = []
    larik terpakai = []
    angka i = 1
    selama i < panjang(daftar) {
        // perantara yang rusak diabaikan; yang menentukan adalah ada tidaknya jalan yang sah
        coba {
            perantara = tambah(perantara, _x509Urai(daftar[i]))
            terpakai = tambah(terpakai, 0)
        } tangkap {
            i += 0
        }
        i += 1
    }
    larik jatah = [24, t, kosong]
    teks sebab = _x509Naik(daun, daun, perantara, terpakai, 0, jatah)
    jika sebab != "" maka lempar("sertifikat ditolak: " + sebab) akhir
    _crlPeriksa(daun, jatah[2], t)
    kembali daun
}

// ---------------------------------------------------------------- pencabutan (CRL)
// Sertifikat server dicocokkan dengan daftar pencabutan dari alamat di sertifikatnya sendiri. Daftar
// itu ditandatangani CA yang sama, jadi boleh diambil lewat http biasa, dan disimpan sampai jadwal
// terbitan berikutnya: di memori, dan di ~/.cache/loop/crl. OCSP tidak dipakai lagi oleh banyak CA
// (Let's Encrypt menghentikannya Agustus 2025), jadi tidak diperiksa.
//   lunak  bawaan: sertifikat yang tercantum ditolak; bila daftarnya tidak bisa diambil, tetap lanjut
//   wajib  daftar yang tidak bisa diambil juga ditolak, kecuali sertifikat berumur paling lama 10 hari
//   mati   tidak diperiksa

teks _CABUT = "lunak"
larik _crlIngat = []      // [url, isi daftar (larik byte), jadwal berikutnya]

fungsi _crlPeriksa(daun, ca, t) {
    jika _CABUT == "mati" maka kembali 0 akhir
    teks hasil = "tidak tahu"
    teks sebab = "sertifikat tidak menyebut daftar pencabutan"
    jika ca != kosong maka
        untuk url dalam daun[17] {
            jika hasil == "tidak tahu" dan mulaiDengan(url, "http://") maka
                coba {
                    hasil = _crlCocok(_crlAmbil(url, t), daun, ca, t)
                } tangkap {
                    sebab = e
                }
            akhir
        }
    selain
        sebab = "penerbitnya tidak diketahui"
    akhir
    jika hasil == "dicabut" maka lempar("sertifikat ditolak: sudah dicabut oleh penerbitnya") akhir
    jika hasil == "tidak tahu" dan _CABUT == "wajib" maka
        // sertifikat berumur pendek memang tidak wajib punya daftar pencabutan
        jika daun[5] - daun[4] > 864000 maka lempar("status pencabutan tidak bisa dipastikan (" + sebab + ")") akhir
    akhir
    kembali 0
}

fungsi _crlCocok(crl, daun, ca, t) {
    // "dicabut", "baik", atau galat bila daftarnya tidak sah
    jika panjang(crl) == 0 maka lempar("daftar pencabutan kosong") akhir
    larik luar = _derTag(_derBaca(crl, 0, panjang(crl)), 48)
    jika luar[2] != panjang(crl) maka _derRusak() akhir
    larik bag = _derAnak(crl, luar)
    jika panjang(bag) != 3 maka _derRusak() akhir
    larik tbs = _derTag(bag[0], 48)
    larik algo = _derAnak(crl, _derTag(bag[1], 48))
    larik tt = _derTag(bag[2], 3)
    jika panjang(algo) == 0 atau tt[2] - tt[1] < 2 atau crl[tt[1]] != 0 maka _derRusak() akhir
    jika tidak _x509Tanda(ca[6], _irisHex(crl, _derTag(algo[0], 6)[1], algo[0][2]), _iris(crl, luar[1], tbs[2]), _iris(crl, tt[1] + 1, tt[2])) maka
        lempar("tanda tangan daftar pencabutan salah")
    akhir
    larik f = _derAnak(crl, tbs)
    angka i = 0
    jika panjang(f) > 0 dan f[0][0] == 2 maka i = 1 akhir
    jika panjang(f) < i + 3 maka _derRusak() akhir
    // penerbit daftar harus penerbit sertifikat ini
    larik nama = _derTag(f[i + 1], 48)
    jika tidak _samaIris(crl, [nama[1], nama[2]], daun[0], daun[2]) maka lempar("daftar pencabutan dari penerbit lain") akhir
    jika _derWaktu(crl, f[i + 2]) > t maka lempar("daftar pencabutan belum berlaku") akhir
    angka j = i + 3
    jika j < panjang(f) dan (f[j][0] == 23 atau f[j][0] == 24) maka
        jika _derWaktu(crl, f[j]) < t maka lempar("daftar pencabutan sudah kedaluwarsa") akhir
        j += 1
    selain
        lempar("daftar pencabutan tanpa jadwal berikutnya")
    akhir
    milik daftar = kosong
    jika j < panjang(f) dan f[j][0] == 48 maka
        daftar = f[j]
        j += 1
    akhir
    jika j < panjang(f) maka
        // ekstensi: daftar tak langsung (milik penerbit lain) atau ekstensi kritis yang asing tidak dipercaya
        untuk e dalam _derAnak(crl, _derTag(_derBaca(crl, f[j][1], f[j][2]), 48)) {
            larik ef = _derAnak(crl, _derTag(e, 48))
            teks oid = _irisHex(crl, _derTag(ef[0], 6)[1], ef[0][2])
            angka kritis = 0
            jika panjang(ef) == 3 maka
                jika crl[ef[1][1]] != 0 maka kritis = 1 akhir
            akhir
            jika oid == "551d1c" maka
                larik idp = _derAnak(crl, _derTag(_derBaca(crl, ef[panjang(ef) - 1][1], ef[panjang(ef) - 1][2]), 48))
                untuk x dalam idp {
                    // [2] onlyContainsCACerts dan [4] indirectCRL: daftar ini bukan untuk sertifikat server
                    jika x[0] == 130 atau x[0] == 132 atau x[0] == 133 maka lempar("daftar pencabutan bukan untuk sertifikat ini") akhir
                }
            selain
                // delta hanya berisi perubahan sejak daftar lengkap terakhir
                jika oid == "551d1b" maka lempar("daftar pencabutan delta tidak didukung") akhir
                jika kritis == 1 dan oid != "551d14" dan oid != "551d23" maka lempar("daftar pencabutan memakai ekstensi asing") akhir
            akhir
        }
    akhir
    jika daftar == kosong maka kembali "baik" akhir
    larik seri = daun[16]
    angka ns = panjang(seri)
    untuk r dalam _derAnak(crl, daftar) {
        larik nomor = _derBaca(crl, r[1], r[2])
        jika nomor[0] == 2 dan nomor[2] - nomor[1] == ns maka
            angka k = 0
            angka sama = 1
            selama k < ns dan sama == 1 {
                jika crl[nomor[1] + k] != seri[k] maka sama = 0 akhir
                k += 1
            }
            jika sama == 1 maka kembali "dicabut" akhir
        akhir
    }
    kembali "baik"
}

fungsi _crlJadwal(crl) {
    // nextUpdate daftar, atau 0
    coba {
        larik tbs = _derAnak(crl, _derAnak(crl, _derBaca(crl, 0, panjang(crl)))[0])
        angka i = 0
        jika tbs[0][0] == 2 maka i = 1 akhir
        jika panjang(tbs) > i + 3 maka
            jika tbs[i + 3][0] == 23 atau tbs[i + 3][0] == 24 maka kembali _derWaktu(crl, tbs[i + 3]) akhir
        akhir
    } tangkap {
        kembali 0
    }
    kembali 0
}

fungsi _crlAmbil(url, t) {
    // isi daftar dari memori, cache berkas, atau diunduh; yang sudah lewat jadwalnya diunduh ulang
    untuk e dalam _crlIngat {
        jika e[0] == url dan e[2] >= t maka kembali e[1] akhir
    }
    teks berkas_ = _crlFolder()
    jika berkas_ != "" maka berkas_ = berkas_ + bytesKeHex(_sha256(_bytesDariTeks(url))) + ".der" akhir
    larik isi_ = []
    jika berkas_ != "" maka isi_ = _crlBaca(berkas_) akhir
    jika panjang(isi_) > 0 dan _crlJadwal(isi_) >= t maka
        _crlIngat = tambah(_crlIngat, [url, isi_, _crlJadwal(isi_)])
        kembali isi_
    akhir
    isi_ = _ambilByte(url, 20971520, 10)
    jika berkas_ != "" maka _crlTulis(berkas_, isi_) akhir
    _crlIngat = tambah(_crlIngat, [url, isi_, _crlJadwal(isi_)])
    kembali isi_
}

fungsi _crlFolder() {
    // ~/.cache/loop/crl/ (atau $XDG_CACHE_HOME/loop/crl/), dibuat bila belum ada; "" bila tidak bisa
    teks dasar = _sistemEnvGet("XDG_CACHE_HOME")
    jika dasar == "" maka
        teks rumah = _sistemEnvGet("HOME")
        jika rumah == "" maka kembali "" akhir
        dasar = rumah + "/.cache"
    akhir
    teks f = dasar + "/loop/crl/"
    _syscall(83, dasar, 448)
    _syscall(83, dasar + "/loop", 448)
    _syscall(83, f, 448)
    kembali f
}

fungsi _crlBaca(path) {
    // isi berkas sebagai larik byte, atau [] bila tidak ada
    mentah {
        angka64 fd = syscall(2, path, 524288, 0)
        jika fd < 0 maka kembali [] akhir
        penunjuk<angka64> st = alokasi(144)
        syscall(5, fd, st)
        angka64 n = st[6]
        bebas(st)
        jika n <= 0 atau n > 20971520 maka
            syscall(3, fd)
            kembali []
        akhir
        penunjuk<angka8> p = alokasi(n + 1)
        angka64 dapat = 0
        angka64 r = 1
        selama dapat < n dan r > 0 {
            r = syscall(0, fd, p + dapat, n - dapat)
            jika r > 0 maka dapat += r akhir
        }
        syscall(3, fd)
        larik h = []
        jika dapat == n maka h = bungkusLarik(p, n) akhir
        bebas(p)
        kembali h
    }
}

fungsi _crlTulis(path, isi_) {
    // tulis ke berkas sementara lalu ganti nama, supaya pembaca lain tidak melihat isi setengah jadi
    teks sementara = path + "." + _sistemPID()
    mentah {
        angka64 n = panjang(isi_)
        penunjuk<angka8> p = alokasi(n + 1)
        angka64 i = 0
        untuk x dalam isi_ {
            p[i] = x
            i += 1
        }
        angka64 fd = syscall(2, sementara, 577 + 524288 + 131072, 384)
        jika fd >= 0 maka
            angka64 tulis = 0
            angka64 r = 1
            selama tulis < n dan r > 0 {
                r = syscall(1, fd, p + tulis, n - tulis)
                jika r > 0 maka tulis += r akhir
            }
            syscall(3, fd)
            jika tulis == n maka syscall(82, sementara, path) selain syscall(87, sementara) akhir
        akhir
        bebas(p)
    }
    kembali 0
}

fungsi _tlsCekPemilik(kunci, skema, transkrip, sig) {
    // CertificateVerify: bukti server memegang kunci privat sertifikatnya, untuk percakapan ini
    larik isi_ = []
    ulang 64 { isi_ = tambah(isi_, 32) }
    untuk k dalam _bytesDariTeks("TLS 1.3, server CertificateVerify") { isi_ = tambah(isi_, k) }
    isi_ = tambah(isi_, 0)
    untuk h dalam _sha256(transkrip) { isi_ = tambah(isi_, h) }
    // di TLS 1.3 kurva terikat pada skemanya, dan PKCS#1 v1.5 dilarang di sini
    jika skema == 1027 dan kunci[0] == "p256" maka kembali _ecdsaCek(kunci, 256, isi_, sig) akhir
    jika skema == 1283 dan kunci[0] == "p384" maka kembali _ecdsaCek(kunci, 384, isi_, sig) akhir
    jika kunci[0] == "rsa" maka
        jika skema == 2052 maka kembali _rsaPss(kunci, 256, isi_, sig) akhir
        jika skema == 2053 maka kembali _rsaPss(kunci, 384, isi_, sig) akhir
        jika skema == 2054 maka kembali _rsaPss(kunci, 512, isi_, sig) akhir
    akhir
    kembali salah
}

// tanda tangan ECDSA P-256 dan kunci privat, untuk sisi server (peladen dengan HTTPS)

// Hitungan dengan kunci rahasia (tanda tangan ECDSA dan ECDHE di peladen) memakai versi waktu-tetap:
// tidak ada cabang atau perbandingan yang bergantung pada nilai rahasia, pilihan dibuat dengan hitungan.
// Penjumlahan titik memakai rumus lengkap Renes, Costello, dan Batina (2016) untuk a = -3, jadi
// titik tak hingga dan penggandaan tidak butuh jalan khusus

fungsi _ctKurangBawa(a, b) {
    // [a - b mod 2^(26 k), pinjam 0/1]
    larik h = []
    angka pinjam = 0
    angka i = 0
    selama i < panjang(a) {
        angka x = a[i] - b[i] - pinjam + 67108864
        h = _dorong(h, bitAND(x, 67108863))
        pinjam = 1 - bitKanan(x, 26)
        i += 1
    }
    kembali [h, pinjam]
}

fungsi _ctPilih(c, a, b) {
    // a bila c = 1, b bila c = 0
    larik h = []
    angka i = 0
    selama i < panjang(a) {
        h = _dorong(h, b[i] + c * (a[i] - b[i]))
        i += 1
    }
    kembali h
}

fungsi _ctTambah(n, a, b) {
    larik s = []
    angka bawa = 0
    angka i = 0
    selama i < panjang(n) {
        angka x = a[i] + b[i] + bawa
        s = _dorong(s, bitAND(x, 67108863))
        bawa = bitKanan(x, 26)
        i += 1
    }
    larik d = _ctKurangBawa(s, n)
    kembali _ctPilih(bitOR(bawa, 1 - d[1]), d[0], s)
}

fungsi _ctKurang(n, a, b) {
    larik d = _ctKurangBawa(a, b)
    larik e = []
    angka bawa = 0
    angka i = 0
    selama i < panjang(n) {
        angka x = d[0][i] + n[i] + bawa
        e = _dorong(e, bitAND(x, 67108863))
        bawa = bitKanan(x, 26)
        i += 1
    }
    kembali _ctPilih(d[1], e, d[0])
}

fungsi _ctKali(m, a, b) {
    // seperti _mgKali, tapi pengurangan terakhir selalu dihitung lalu dipilih
    larik n = m[0]
    angka inv = m[1]
    angka k = panjang(n)
    larik t = []
    ulang 2 * k + 1 { t = _dorong(t, 0) }
    angka i = 0
    selama i < k {
        angka x = a[i]
        angka j = 0
        angka p = i
        selama j < k {
            t[p] = t[p] + x * b[j]
            j += 1
            p += 1
        }
        angka q = bitAND(bitAND(t[i], 67108863) * inv, 67108863)
        j = 0
        p = i
        selama j < k {
            t[p] = t[p] + q * n[j]
            j += 1
            p += 1
        }
        t[i + 1] = t[i + 1] + bitKanan(t[i], 26)
        i += 1
    }
    larik h = []
    angka bawa = 0
    i = k
    selama i < 2 * k {
        angka y = t[i] + bawa
        bawa = bitKanan(y, 26)
        h = _dorong(h, bitAND(y, 67108863))
        i += 1
    }
    angka atas = bawa + t[2 * k]
    larik d = _ctKurangBawa(h, n)
    kembali _ctPilih(bitOR(atas, 1 - d[1]), d[0], h)
}

fungsi _ctPangkat(m, a, e) {
    // a (Montgomery) pangkat e, langkahnya sama untuk setiap bit
    larik h = m[3]
    angka i = panjang(e) * 26 - 1
    selama i >= 0 {
        h = _ctKali(m, h, h)
        h = _ctPilih(_bnBit(e, i), _ctKali(m, h, a), h)
        i -= 1
    }
    kembali h
}

fungsi _ctTitikTambah(kv, P, Q) {
    // rumus lengkap untuk a = -3, koordinat proyektif (X : Y : Z), x = X/Z
    larik mp = kv[0]
    larik n = mp[0]
    larik bb = kv[2]
    larik t0 = _ctKali(mp, P[0], Q[0])
    larik t1 = _ctKali(mp, P[1], Q[1])
    larik t2 = _ctKali(mp, P[2], Q[2])
    larik t3 = _ctTambah(n, P[0], P[1])
    larik t4 = _ctTambah(n, Q[0], Q[1])
    t3 = _ctKali(mp, t3, t4)
    t4 = _ctTambah(n, t0, t1)
    t3 = _ctKurang(n, t3, t4)
    t4 = _ctTambah(n, P[1], P[2])
    larik x3 = _ctTambah(n, Q[1], Q[2])
    t4 = _ctKali(mp, t4, x3)
    x3 = _ctTambah(n, t1, t2)
    t4 = _ctKurang(n, t4, x3)
    x3 = _ctTambah(n, P[0], P[2])
    larik y3 = _ctTambah(n, Q[0], Q[2])
    x3 = _ctKali(mp, x3, y3)
    y3 = _ctTambah(n, t0, t2)
    y3 = _ctKurang(n, x3, y3)
    larik z3 = _ctKali(mp, bb, t2)
    x3 = _ctKurang(n, y3, z3)
    z3 = _ctTambah(n, x3, x3)
    x3 = _ctTambah(n, x3, z3)
    z3 = _ctKurang(n, t1, x3)
    x3 = _ctTambah(n, t1, x3)
    y3 = _ctKali(mp, bb, y3)
    t1 = _ctTambah(n, t2, t2)
    t2 = _ctTambah(n, t1, t2)
    y3 = _ctKurang(n, y3, t2)
    y3 = _ctKurang(n, y3, t0)
    t1 = _ctTambah(n, y3, y3)
    y3 = _ctTambah(n, t1, y3)
    t1 = _ctTambah(n, t0, t0)
    t0 = _ctTambah(n, t1, t0)
    t0 = _ctKurang(n, t0, t2)
    t1 = _ctKali(mp, t4, y3)
    t2 = _ctKali(mp, t0, y3)
    y3 = _ctKali(mp, x3, z3)
    y3 = _ctTambah(n, y3, t2)
    x3 = _ctKali(mp, t3, x3)
    x3 = _ctKurang(n, x3, t1)
    z3 = _ctKali(mp, t4, z3)
    t1 = _ctKali(mp, t3, t0)
    z3 = _ctTambah(n, z3, t1)
    kembali [x3, y3, z3]
}

fungsi _ctKaliTitik(kv, kk, qx, qy) {
    // kk * (qx, qy) untuk kk rahasia: setiap bit selalu digandakan lalu ditambah, hasilnya dipilih
    larik mp = kv[0]
    larik nol = _bnPas([0], panjang(mp[0]))
    larik r = [nol, mp[3], nol]
    larik q = [qx, qy, mp[3]]
    angka i = kv[5] * 8 - 1
    selama i >= 0 {
        r = _ctTitikTambah(kv, r, r)
        larik t = _ctTitikTambah(kv, r, q)
        angka b = _bnBit(kk, i)
        r = [_ctPilih(b, t[0], r[0]), _ctPilih(b, t[1], r[1]), _ctPilih(b, t[2], r[2])]
        i -= 1
    }
    kembali r
}

fungsi _ctAffine(kv, t) {
    // [x, y] biasa dari koordinat proyektif
    larik mp = kv[0]
    larik zi = _ctPangkat(mp, t[2], _bnKurang(mp[0], _bnPas([2], panjang(mp[0]))))
    kembali [_mgKeluar(mp, _ctKali(mp, t[0], zi)), _mgKeluar(mp, _ctKali(mp, t[1], zi))]
}

fungsi _ecKaliG(kv, kk) {
    // kk * G dalam bentuk Jacobian
    kembali _ecKaliTitik(kv, kk, kv[3], kv[4])
}

fungsi _ecKaliTitik(kv, kk, qx, qy) {
    // kk * (qx, qy), titiknya affine dalam bentuk Montgomery; hasilnya Jacobian
    larik mp = kv[0]
    larik t = [mp[3], mp[3], _bnPas([0], panjang(mp[0]))]
    angka i = kv[5] * 8 - 1
    selama i >= 0 {
        t = _ecGanda(mp, t)
        jika _bnBit(kk, i) == 1 maka t = _ecTambah(mp, t, qx, qy) akhir
        i -= 1
    }
    kembali t
}

fungsi _ecAffine(kv, t) {
    // [x, y] biasa (bukan Montgomery)
    larik mp = kv[0]
    larik zi = _mgInvers(mp, t[2])
    larik zi2 = _mgKali(mp, zi, zi)
    kembali [_mgKeluar(mp, _mgKali(mp, t[0], zi2)), _mgKeluar(mp, _mgKali(mp, t[1], _mgKali(mp, zi2, zi)))]
}

fungsi _derInt(b) {
    angka i = 0
    selama i < panjang(b) - 1 dan b[i] == 0 { i += 1 }
    larik v = potongArray(b, i, panjang(b) - i)
    jika v[0] >= 128 maka v = _gabungB([0], v) akhir
    kembali _gabungB([2, panjang(v)], v)
}

fungsi _ecdsaTanda(d, isi_) {
    // tanda tangan ECDSA P-256 + SHA-256 atas isi_, dengan kunci privat d (32 byte), dalam DER
    larik kv = _ecKurva("p256")
    larik mn = kv[1]
    larik n = mn[0]
    angka k = panjang(n)
    larik hash = _sha256(isi_)
    larik z = _bnPas(_bnDariBytes(hash, 0, 32), k)
    jika _bnBanding(z, n) >= 0 maka z = _bnKurang(z, n) akhir
    larik db = _bnPas(_bnDariBytes(d, 0, 32), k)
    selama benar {
        // angka acak dicampur kunci dan pesan, jadi tetap aman bila sumber acaknya lemah
        larik kb = _sha256(_gabungB(_gabungB(d, hash), _acakBytes(32)))
        larik kk = _bnPas(_bnDariBytes(kb, 0, 32), k)
        jika _bnNol(kk) atau _bnBanding(kk, n) >= 0 maka lewati akhir
        larik r = _ctAffine(kv, _ctKaliTitik(kv, kk, kv[3], kv[4]))[0]
        r = _bnPas(r, k)
        jika _bnBanding(r, n) >= 0 maka r = _bnKurang(r, n) akhir
        jika _bnNol(r) maka lewati akhir
        larik kinv = _ctPangkat(mn, _ctKali(mn, kk, mn[2]), _bnKurang(n, _bnPas([2], k)))
        larik rd = _ctKali(mn, _mgMasuk(mn, r), db)
        larik s = _ctKali(mn, _ctTambah(n, z, rd), kinv)
        jika _bnNol(s) maka lewati akhir
        larik isi_rs = _gabungB(_derInt(_bnKeBytes(r, 32)), _derInt(_bnKeBytes(s, 32)))
        kembali _gabungB([48, panjang(isi_rs)], isi_rs)
    }
}

fungsi _pemBlok(s, label) {
    // byte DER blok PEM pertama berlabel itu, atau [] bila tidak ada
    teks awal_ = "-----BEGIN " + label + "-----"
    angka a = cariTeks(s, awal_)
    jika a < 0 maka kembali [] akhir
    a += panjang(awal_)
    angka b = cariTeks(potong(s, a, panjang(s) - a), "-----END " + label + "-----")
    jika b < 0 maka kembali [] akhir
    teks isi_ = potong(s, a, b)
    teks abjad = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    larik h = []
    angka kumpul = 0
    angka bit_ = 0
    angka i = 0
    selama i < panjang(isi_) {
        angka v = cariTeks(abjad, karakter(isi_, i))
        jika v >= 0 maka
            kumpul = bitAND(kumpul, 255) * 64 + v
            bit_ += 6
            jika bit_ >= 8 maka
                bit_ -= 8
                h = _dorong(h, bitAND(bitKanan(kumpul, bit_), 255))
            akhir
        akhir
        i += 1
    }
    kembali h
}

fungsi _pemKunciEc(s) {
    // kunci privat P-256 (32 byte) dari PEM "EC PRIVATE KEY" atau "PRIVATE KEY"
    teks saran = "Buat kunci ECDSA P-256, misalnya: openssl ecparam -name prime256v1 -genkey -noout -out kunci.pem, atau certbot --key-type ecdsa"
    jika cariTeks(s, "RSA PRIVATE KEY") >= 0 maka lempar("kunci RSA belum didukung. " + saran) akhir
    larik der = _pemBlok(s, "EC PRIVATE KEY")
    jika panjang(der) == 0 maka
        larik p8 = _pemBlok(s, "PRIVATE KEY")
        jika panjang(p8) == 0 maka lempar("berkas kunci tidak berisi kunci privat PEM") akhir
        larik luar = _derAnak(p8, _derTag(_derBaca(p8, 0, panjang(p8)), 48))
        jika panjang(luar) < 3 maka _derRusak() akhir
        larik algo = _derAnak(p8, _derTag(luar[1], 48))
        jika panjang(algo) > 0 dan _irisHex(p8, algo[0][1], algo[0][2]) == "2a864886f70d010101" maka lempar("kunci RSA belum didukung. " + saran) akhir
        jika panjang(algo) < 2 atau _irisHex(p8, algo[0][1], algo[0][2]) != "2a8648ce3d0201" maka lempar("kunci ini bukan kunci EC. " + saran) akhir
        jika _irisHex(p8, algo[1][1], algo[1][2]) != "2a8648ce3d030107" maka lempar("kurva kunci ini bukan P-256. " + saran) akhir
        larik isi_ = _derTag(luar[2], 4)
        der = _iris(p8, isi_[1], isi_[2])
    akhir
    larik sec = _derAnak(der, _derTag(_derBaca(der, 0, panjang(der)), 48))
    jika panjang(sec) < 2 maka _derRusak() akhir
    larik d = _derTag(sec[1], 4)
    angka n = d[2] - d[1]
    jika n < 1 atau n > 32 maka lempar("kunci privat bukan P-256. " + saran) akhir
    larik h = _iris(der, d[1], d[2])
    selama panjang(h) < 32 { h = _gabungB([0], h) }
    kembali h
}

fungsi _tlsServerSiapkan(path_sertif, path_kunci) {
    // [rantai sertifikat DER, kunci privat]; galat yang jelas bila berkasnya salah atau tidak cocok
    teks s = bacaFileTeks(path_sertif)
    jika s == "" maka lempar("peladen: sertifikat '" + path_sertif + "' tidak ada atau kosong") akhir
    larik rantai = _x509Pem(s)
    jika panjang(rantai) == 0 maka lempar("peladen: '" + path_sertif + "' tidak berisi sertifikat PEM") akhir
    larik daun = _x509Urai(rantai[0])
    larik pub = daun[6]
    jika pub[0] != "p256" maka lempar("peladen: sertifikat harus memakai kunci ECDSA P-256, kunci RSA dan kurva lain belum didukung") akhir
    teks k = bacaFileTeks(path_kunci)
    jika k == "" maka lempar("peladen: kunci '" + path_kunci + "' tidak ada atau kosong") akhir
    larik d = _pemKunciEc(k)
    larik kv = _ecKurva("p256")
    larik xy = _ecAffine(kv, _ecKaliG(kv, _bnPas(_bnDariBytes(d, 0, 32), panjang(kv[1][0]))))
    jika _bnKeBytes(xy[0], 32) != pub[1] atau _bnKeBytes(xy[1], 32) != pub[2] maka
        lempar("peladen: kunci privat '" + path_kunci + "' bukan pasangan sertifikat '" + path_sertif + "'")
    akhir
    kembali [rantai, d]
}

fungsi _ecdhP256(priv, titik) {
    // rahasia bersama ECDHE P-256: koordinat x dari priv * titik klien (65 byte, 04 x y), atau [] bila titiknya tidak sah
    larik kv = _ecKurva("p256")
    larik mp = kv[0]
    larik p = mp[0]
    angka k = panjang(p)
    jika panjang(titik) != 65 atau titik[0] != 4 maka kembali [] akhir
    larik qx = _bnPas(_bnDariBytes(titik, 1, 33), k)
    larik qy = _bnPas(_bnDariBytes(titik, 33, 65), k)
    jika _bnBanding(qx, p) >= 0 atau _bnBanding(qy, p) >= 0 maka kembali [] akhir
    qx = _mgMasuk(mp, qx)
    qy = _mgMasuk(mp, qy)
    larik kanan = _mgKali(mp, _mgKali(mp, qx, qx), qx)
    ulang 3 { kanan = _mgKurang(p, kanan, qx) }
    jika _mgKali(mp, qy, qy) != _mgTambah(p, kanan, kv[2]) maka kembali [] akhir
    larik t = _ctKaliTitik(kv, _bnPas(_bnDariBytes(priv, 0, 32), panjang(kv[1][0])), qx, qy)
    jika _bnNol(t[2]) maka kembali [] akhir
    kembali _bnKeBytes(_ctAffine(kv, t)[0], 32)
}

fungsi _ecPublikP256(priv) {
    // 65 byte: 04, x, y
    larik kv = _ecKurva("p256")
    larik xy = _ctAffine(kv, _ctKaliTitik(kv, _bnPas(_bnDariBytes(priv, 0, 32), panjang(kv[1][0])), kv[3], kv[4]))
    kembali _gabungB([4], _gabungB(_bnKeBytes(xy[0], 32), _bnKeBytes(xy[1], 32)))
}
