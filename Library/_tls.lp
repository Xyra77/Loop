// Klien TLS 1.3: jabat tangan, kunci sesi, dan enkripsi rekaman. Dipakai _net.lp, tidak untuk dipakai langsung.
pakai crypto
pakai _x509

// Primitif kripto untuk TLS 1.3, ditulis dengan Loop murni (dipakai overlay net di runtime native).
// Semua byte direpresentasikan sebagai larik angka 0..255.

fungsi _sha256K() {
    kembali [1116352408, 1899447441, 3049323471, 3921009573, 961987163, 1508970993, 2453635748, 2870763221, 3624381080, 310598401, 607225278, 1426881987, 1925078388, 2162078206, 2614888103, 3248222580, 3835390401, 4022224774, 264347078, 604807628, 770255983, 1249150122, 1555081692, 1996064986, 2554220882, 2821834349, 2952996808, 3210313671, 3336571891, 3584528711, 113926993, 338241895, 666307205, 773529912, 1294757372, 1396182291, 1695183700, 1986661051, 2177026350, 2456956037, 2730485921, 2820302411, 3259730800, 3345764771, 3516065817, 3600352804, 4094571909, 275423344, 430227734, 506948616, 659060556, 883997877, 958139571, 1322822218, 1537002063, 1747873779, 1955562222, 2024104815, 2227730452, 2361852424, 2428436474, 2756734187, 3204031479, 3329325298]
}

fungsi _salinB(a) {
    larik h = []
    angka i = 0
    selama i < panjang(a) {
        h = _dorong(h, a[i])
        i += 1
    }
    kembali h
}

fungsi _gabungB(a, b) {
    larik h = _salinB(a)
    angka i = 0
    selama i < panjang(b) {
        h = _dorong(h, b[i])
        i += 1
    }
    kembali h
}

fungsi _nolB(n) {
    larik h = []
    angka i = 0
    selama i < n {
        h = _dorong(h, 0)
        i += 1
    }
    kembali h
}

fungsi _bytesDariTeks(s) {
    larik h = []
    angka n = panjang(s)
    angka i = 0
    selama i < n {
        h = _dorong(h, kodeKarakter(karakter(s, i)))
        i += 1
    }
    kembali h
}

fungsi _rotr(x, n) {
    kembali bitOR(bitKanan(x, n), bitKiri(bitAND(x, bitKiri(1, n) - 1), 32 - n))
}

fungsi _sha256(data) {
    larik K = _sha256K()
    larik h = [1779033703, 3144134277, 1013904242, 2773480762, 1359893119, 2600822924, 528734635, 1541459225]
    larik m = _salinB(data)
    angka n = panjang(data)
    m = _dorong(m, 128)
    selama panjang(m) % 64 != 56 {
        m = _dorong(m, 0)
    }
    angka bitlen = n * 8
    angka sh = 56
    selama sh >= 0 {
        m = _dorong(m, bitAND(bitKanan(bitlen, sh), 255))
        sh -= 8
    }
    angka blok = 0
    selama blok < panjang(m) {
        larik w = []
        angka t = 0
        selama t < 16 {
            angka j = blok + t * 4
            w = _dorong(w, bitOR(bitOR(bitKiri(m[j], 24), bitKiri(m[j + 1], 16)), bitOR(bitKiri(m[j + 2], 8), m[j + 3])))
            t += 1
        }
        selama t < 64 {
            angka s0 = bitXOR(bitXOR(_rotr(w[t - 15], 7), _rotr(w[t - 15], 18)), bitKanan(w[t - 15], 3))
            angka s1 = bitXOR(bitXOR(_rotr(w[t - 2], 17), _rotr(w[t - 2], 19)), bitKanan(w[t - 2], 10))
            w = _dorong(w, bitAND(w[t - 16] + s0 + w[t - 7] + s1, 4294967295))
            t += 1
        }
        angka a = h[0]
        angka b = h[1]
        angka c = h[2]
        angka d = h[3]
        angka ee = h[4]
        angka f = h[5]
        angka g = h[6]
        angka hh = h[7]
        t = 0
        selama t < 64 {
            angka S1 = bitXOR(bitXOR(_rotr(ee, 6), _rotr(ee, 11)), _rotr(ee, 25))
            angka ch = bitXOR(bitAND(ee, f), bitAND(bitNOT(ee), g))
            angka tmp1 = bitAND(hh + S1 + ch + K[t] + w[t], 4294967295)
            angka S0 = bitXOR(bitXOR(_rotr(a, 2), _rotr(a, 13)), _rotr(a, 22))
            angka maj = bitXOR(bitXOR(bitAND(a, b), bitAND(a, c)), bitAND(b, c))
            angka tmp2 = bitAND(S0 + maj, 4294967295)
            hh = g
            g = f
            f = ee
            ee = bitAND(d + tmp1, 4294967295)
            d = c
            c = b
            b = a
            a = bitAND(tmp1 + tmp2, 4294967295)
            t += 1
        }
        h[0] = bitAND(h[0] + a, 4294967295)
        h[1] = bitAND(h[1] + b, 4294967295)
        h[2] = bitAND(h[2] + c, 4294967295)
        h[3] = bitAND(h[3] + d, 4294967295)
        h[4] = bitAND(h[4] + ee, 4294967295)
        h[5] = bitAND(h[5] + f, 4294967295)
        h[6] = bitAND(h[6] + g, 4294967295)
        h[7] = bitAND(h[7] + hh, 4294967295)
        blok += 64
    }
    larik hasil = []
    angka wi = 0
    selama wi < 8 {
        hasil = _dorong(hasil, bitAND(bitKanan(h[wi], 24), 255))
        hasil = _dorong(hasil, bitAND(bitKanan(h[wi], 16), 255))
        hasil = _dorong(hasil, bitAND(bitKanan(h[wi], 8), 255))
        hasil = _dorong(hasil, bitAND(h[wi], 255))
        wi += 1
    }
    kembali hasil
}

fungsi _hmacSha256(kunci, data) {
    larik k = _salinB(kunci)
    jika panjang(k) > 64 maka
        k = _sha256(k)
    akhir
    larik ik = []
    larik ok = []
    angka i = 0
    selama i < 64 {
        angka kb = 0
        jika i < panjang(k) maka
            kb = k[i]
        akhir
        ik = _dorong(ik, bitXOR(kb, 54))
        ok = _dorong(ok, bitXOR(kb, 92))
        i += 1
    }
    kembali _sha256(_gabungB(ok, _sha256(_gabungB(ik, data))))
}

fungsi _hkdfExtract(salt, ikm) {
    kembali _hmacSha256(salt, ikm)
}

fungsi _hkdfExpand32(prk, info, panjangOut) {
    larik t = _hmacSha256(prk, tambah(_salinB(info), 1))
    kembali potongArray(t, 0, panjangOut)
}

fungsi _expandLabel(secret, label, context, panjangOut) {
    larik lbl = _bytesDariTeks("tls13 " + label)
    larik info = [bitAND(bitKanan(panjangOut, 8), 255), bitAND(panjangOut, 255), panjang(lbl)]
    info = _gabungB(info, lbl)
    info = _dorong(info, panjang(context))
    info = _gabungB(info, context)
    kembali _hkdfExpand32(secret, info, panjangOut)
}

fungsi _deriveSecret(secret, label, hashPesan) {
    kembali _expandLabel(secret, label, hashPesan, 32)
}

// X25519 (aritmetika medan 16 limb, port tweetnacl)
fungsi _gfNol() {
    kembali _nolB(16)
}

fungsi _gfCar(o) {
    angka i = 0
    selama i < 16 {
        o[i] = o[i] + 65536
        angka c = bitKanan(o[i], 16)
        jika i < 15 maka
            o[i + 1] = o[i + 1] + c - 1
        selain
            o[0] = o[0] + 38 * (c - 1)
        akhir
        o[i] = o[i] - bitKiri(c, 16)
        i += 1
    }
    kembali o
}

fungsi _gfA(a, b) {
    larik o = []
    angka i = 0
    selama i < 16 {
        o = _dorong(o, a[i] + b[i])
        i += 1
    }
    kembali o
}

fungsi _gfZ(a, b) {
    larik o = []
    angka i = 0
    selama i < 16 {
        o = _dorong(o, a[i] - b[i])
        i += 1
    }
    kembali o
}

fungsi _gfM(a, b) {
    larik t = _nolB(31)
    angka i = 0
    selama i < 16 {
        angka ai = a[i]
        angka j = 0
        selama j < 16 {
            t[i + j] = t[i + j] + ai * b[j]
            j += 1
        }
        i += 1
    }
    i = 0
    selama i < 15 {
        t[i] = t[i] + 38 * t[i + 16]
        i += 1
    }
    larik o = []
    i = 0
    selama i < 16 {
        o = _dorong(o, t[i])
        i += 1
    }
    o = _gfCar(o)
    o = _gfCar(o)
    kembali o
}

fungsi _gfS(a) {
    kembali _gfM(a, a)
}

fungsi _gfSel(p, q, b) {
    jika b == 1 maka
        kembali [q, p]
    akhir
    kembali [p, q]
}

fungsi _gfUnpack(n) {
    larik o = []
    angka i = 0
    selama i < 16 {
        o = _dorong(o, n[2 * i] + bitKiri(n[2 * i + 1], 8))
        i += 1
    }
    o[15] = bitAND(o[15], 32767)
    kembali o
}

fungsi _gfPack(n) {
    larik t = _salinB(n)
    t = _gfCar(t)
    t = _gfCar(t)
    t = _gfCar(t)
    angka j = 0
    selama j < 2 {
        larik m = _nolB(16)
        m[0] = t[0] - 65517
        angka i = 1
        selama i < 15 {
            m[i] = t[i] - 65535 - bitAND(bitKanan(m[i - 1], 16), 1)
            m[i - 1] = bitAND(m[i - 1], 65535)
            i += 1
        }
        m[15] = t[15] - 32767 - bitAND(bitKanan(m[14], 16), 1)
        angka b = bitAND(bitKanan(m[15], 16), 1)
        m[14] = bitAND(m[14], 65535)
        larik s = _gfSel(t, m, 1 - b)
        t = s[0]
        j += 1
    }
    larik o = []
    angka k = 0
    selama k < 16 {
        o = _dorong(o, bitAND(t[k], 255))
        o = _dorong(o, bitAND(bitKanan(t[k], 8), 255))
        k += 1
    }
    kembali o
}

fungsi _gfInv(i) {
    larik c = _salinB(i)
    angka a = 253
    selama a >= 0 {
        c = _gfS(c)
        jika a != 2 dan a != 4 maka
            c = _gfM(c, i)
        akhir
        a -= 1
    }
    kembali c
}

fungsi _gf121665() {
    larik o = _nolB(16)
    o[0] = 56129
    o[1] = 1
    kembali o
}

fungsi _x25519(skalar, titik) {
    larik z = _salinB(skalar)
    z[31] = bitOR(bitAND(skalar[31], 127), 64)
    z[0] = bitAND(skalar[0], 248)
    larik x = _gfUnpack(titik)
    larik a = _gfNol()
    larik b = _salinB(x)
    larik c = _gfNol()
    larik d = _gfNol()
    a[0] = 1
    d[0] = 1
    larik ee = _gfNol()
    larik f = _gfNol()
    larik k121 = _gf121665()
    angka i = 254
    selama i >= 0 {
        angka r = bitAND(bitKanan(z[bitKanan(i, 3)], bitAND(i, 7)), 1)
        larik s1 = _gfSel(a, b, r)
        a = s1[0]
        b = s1[1]
        s1 = _gfSel(c, d, r)
        c = s1[0]
        d = s1[1]
        ee = _gfA(a, c)
        a = _gfZ(a, c)
        c = _gfA(b, d)
        b = _gfZ(b, d)
        d = _gfS(ee)
        f = _gfS(a)
        a = _gfM(c, a)
        c = _gfM(b, ee)
        ee = _gfA(a, c)
        a = _gfZ(a, c)
        b = _gfS(a)
        c = _gfZ(d, f)
        a = _gfM(c, k121)
        a = _gfA(a, d)
        c = _gfM(c, a)
        a = _gfM(d, f)
        d = _gfM(b, x)
        b = _gfS(ee)
        s1 = _gfSel(a, b, r)
        a = s1[0]
        b = s1[1]
        s1 = _gfSel(c, d, r)
        c = s1[0]
        d = s1[1]
        i -= 1
    }
    c = _gfInv(c)
    a = _gfM(a, c)
    kembali _gfPack(a)
}


// AES-128-GCM
// Tabel AES (gabungan SubBytes, ShiftRows, MixColumns) dibuat sekali dari SBOX, lalu dipakai terus.
// Isinya 4 x 256 kata untuk putaran biasa; putaran terakhir memakai SBOX yang disalin di belakangnya.
angka64 _aesTabel = 0

tak_aman fungsi _aesSiapkan() {
    jika _aesTabel != 0 maka kembali 0 akhir
    penunjuk<angka32> t = alokasi(5120)
    angka64 i = 0
    selama i < 256 {
        angka64 s = SBOX[i]
        angka64 d = bitXOR(bitKiri(s, 1), bitKanan(s, 7) * 283)
        angka32 x = bitOR(bitOR(bitKiri(d, 24), bitKiri(s, 16)), bitOR(bitKiri(s, 8), bitXOR(d, s)))
        t[i] = x
        t[256 + i] = angka32(bitOR(bitKanan(x, 8), bitKiri(x, 24)))
        t[512 + i] = angka32(bitOR(bitKanan(x, 16), bitKiri(x, 16)))
        t[768 + i] = angka32(bitOR(bitKanan(x, 24), bitKiri(x, 8)))
        t[1024 + i] = angka32(s)
        i += 1
    }
    _aesTabel = alamat(t)
    kembali 0
}

// satu blok AES-128. k = 44 kata kunci, masuk dan keluar 4 kata
tak_aman fungsi _aesBlok(penunjuk<angka32> k, penunjuk<angka32> m, penunjuk<angka32> o) {
    penunjuk<angka32> t = _aesTabel
    angka32 a = bitXOR(m[0], k[0])
    angka32 b = bitXOR(m[1], k[1])
    angka32 c = bitXOR(m[2], k[2])
    angka32 d = bitXOR(m[3], k[3])
    angka32 e_ = 0
    angka32 f = 0
    angka32 g = 0
    angka64 r = 4
    selama r < 40 {
        e_ = bitXOR(bitXOR(bitXOR(t[bitKanan(a, 24)], t[256 + bitAND(bitKanan(b, 16), 255)]), bitXOR(t[512 + bitAND(bitKanan(c, 8), 255)], t[768 + bitAND(d, 255)])), k[r])
        f = bitXOR(bitXOR(bitXOR(t[bitKanan(b, 24)], t[256 + bitAND(bitKanan(c, 16), 255)]), bitXOR(t[512 + bitAND(bitKanan(d, 8), 255)], t[768 + bitAND(a, 255)])), k[r + 1])
        g = bitXOR(bitXOR(bitXOR(t[bitKanan(c, 24)], t[256 + bitAND(bitKanan(d, 16), 255)]), bitXOR(t[512 + bitAND(bitKanan(a, 8), 255)], t[768 + bitAND(b, 255)])), k[r + 2])
        d = bitXOR(bitXOR(bitXOR(t[bitKanan(d, 24)], t[256 + bitAND(bitKanan(a, 16), 255)]), bitXOR(t[512 + bitAND(bitKanan(b, 8), 255)], t[768 + bitAND(c, 255)])), k[r + 3])
        a = e_
        b = f
        c = g
        r += 4
    }
    t = t + 1024
    o[0] = angka32(bitXOR(bitOR(bitOR(bitKiri(t[bitKanan(a, 24)], 24), bitKiri(t[bitAND(bitKanan(b, 16), 255)], 16)), bitOR(bitKiri(t[bitAND(bitKanan(c, 8), 255)], 8), t[bitAND(d, 255)])), k[40]))
    o[1] = angka32(bitXOR(bitOR(bitOR(bitKiri(t[bitKanan(b, 24)], 24), bitKiri(t[bitAND(bitKanan(c, 16), 255)], 16)), bitOR(bitKiri(t[bitAND(bitKanan(d, 8), 255)], 8), t[bitAND(a, 255)])), k[41]))
    o[2] = angka32(bitXOR(bitOR(bitOR(bitKiri(t[bitKanan(c, 24)], 24), bitKiri(t[bitAND(bitKanan(d, 16), 255)], 16)), bitOR(bitKiri(t[bitAND(bitKanan(a, 8), 255)], 8), t[bitAND(b, 255)])), k[42]))
    o[3] = angka32(bitXOR(bitOR(bitOR(bitKiri(t[bitKanan(d, 24)], 24), bitKiri(t[bitAND(bitKanan(a, 16), 255)], 16)), bitOR(bitKiri(t[bitAND(bitKanan(b, 8), 255)], 8), t[bitAND(c, 255)])), k[43]))
    kembali 0
}

// GHASH dengan tabel 4 bit. Bilangan 128 bit disimpan sebagai pasangan [atas, bawah];
// m = 16 kelipatan H diikuti 16 nilai reduksi
tak_aman fungsi _ghashTabel(penunjuk<angka64> m, angka64 ha, angka64 hb) {
    angka64 a = ha
    angka64 b = hb
    m[16] = a
    m[17] = b
    angka64 i = 4
    angka64 j = 0
    selama i > 0 {
        angka64 sisa = bitAND(b, 1)
        b = bitOR(bitKiri(a, 63), bitAND(bitKanan(b, 1), 0x7fffffffffffffff))
        a = bitXOR(bitAND(bitKanan(a, 1), 0x7fffffffffffffff), sisa * 0xe100000000000000)
        m[i * 2] = a
        m[i * 2 + 1] = b
        i = i / 2
    }
    i = 2
    selama i <= 8 {
        j = 1
        selama j < i {
            m[(i + j) * 2] = bitXOR(m[i * 2], m[j * 2])
            m[(i + j) * 2 + 1] = bitXOR(m[i * 2 + 1], m[j * 2 + 1])
            j += 1
        }
        i = i * 2
    }
    m[32] = 0
    m[33] = 0x1c20000000000000
    m[34] = 0x3840000000000000
    m[35] = 0x2460000000000000
    m[36] = 0x7080000000000000
    m[37] = 0x6ca0000000000000
    m[38] = 0x48c0000000000000
    m[39] = 0x54e0000000000000
    m[40] = 0xe100000000000000
    m[41] = 0xfd20000000000000
    m[42] = 0xd940000000000000
    m[43] = 0xc560000000000000
    m[44] = 0x9180000000000000
    m[45] = 0x8da0000000000000
    m[46] = 0xa9c0000000000000
    m[47] = 0xb5e0000000000000
    kembali 0
}

// y = (y xor blok) * H untuk n byte data; blok terakhir yang kurang dari 16 byte diisi nol
tak_aman fungsi _ghashData(penunjuk<angka64> m, penunjuk<angka8> y, penunjuk<angka8> p, angka64 n) {
    angka64 i = 0
    angka64 a = 0
    angka64 b = 0
    angka64 v = 0
    angka64 j = 0
    selama n > 0 {
        i = 0
        selama i < 16 dan i < n {
            y[i] = angka8(bitXOR(y[i], p[i]))
            i += 1
        }
        a = 0
        b = 0
        i = 15
        selama i >= 0 {
            v = y[i]
            j = 0
            selama j < 2 {
                jika j == 1 maka v = bitKanan(v, 4) akhir
                angka64 sisa = bitAND(b, 15)
                b = bitOR(bitKiri(a, 60), bitAND(bitKanan(b, 4), 0xfffffffffffffff))
                a = bitXOR(bitXOR(bitAND(bitKanan(a, 4), 0xfffffffffffffff), m[32 + sisa]), m[bitAND(v, 15) * 2])
                b = bitXOR(b, m[bitAND(v, 15) * 2 + 1])
                j += 1
            }
            i -= 1
        }
        i = 7
        selama i >= 0 {
            y[i] = angka8(a)
            y[i + 8] = angka8(b)
            a = bitKanan(a, 8)
            b = bitKanan(b, 8)
            i -= 1
        }
        p = p + 16
        n -= 16
    }
    kembali 0
}

// GCM dengan AES-NI dan PCLMULQDQ: tanpa tabel, jadi lama hitungnya tidak bergantung pada kunci atau isi.
// Perkalian GHASH mengikuti contoh Intel "Carry-Less Multiplication and Its Usage for Computing the GCM Mode"

tak_aman fungsi _ghashNiKali(penunjuk<angka8> y, penunjuk<angka8> h, penunjuk<angka8> topeng) {
    // y = y * H di GF(2^128)
    asm {
        "mov rdi, #{y}"
        "mov rsi, #{h}"
        "mov rdx, #{topeng}"
        "movdqu xmm15, [rdx]"
        "movdqu xmm0, [rdi]"
        "pshufb xmm0, xmm15"
        "movdqu xmm1, [rsi]"
        "pshufb xmm1, xmm15"
        "movdqa xmm3, xmm0"
        "pclmulqdq xmm3, xmm1, 0"
        "movdqa xmm4, xmm0"
        "pclmulqdq xmm4, xmm1, 16"
        "movdqa xmm5, xmm0"
        "pclmulqdq xmm5, xmm1, 1"
        "movdqa xmm6, xmm0"
        "pclmulqdq xmm6, xmm1, 17"
        "pxor xmm4, xmm5"
        "movdqa xmm5, xmm4"
        "psrldq xmm4, 8"
        "pslldq xmm5, 8"
        "pxor xmm3, xmm5"
        "pxor xmm6, xmm4"
        "movdqa xmm7, xmm3"
        "movdqa xmm14, xmm6"
        "pslld xmm3, 1"
        "pslld xmm6, 1"
        "psrld xmm7, 31"
        "psrld xmm14, 31"
        "movdqa xmm15, xmm7"
        "pslldq xmm14, 4"
        "pslldq xmm7, 4"
        "psrldq xmm15, 12"
        "por xmm3, xmm7"
        "por xmm6, xmm14"
        "por xmm6, xmm15"
        "movdqa xmm7, xmm3"
        "movdqa xmm14, xmm3"
        "movdqa xmm15, xmm3"
        "pslld xmm7, 31"
        "pslld xmm14, 30"
        "pslld xmm15, 25"
        "pxor xmm7, xmm14"
        "pxor xmm7, xmm15"
        "movdqa xmm14, xmm7"
        "pslldq xmm7, 12"
        "psrldq xmm14, 4"
        "pxor xmm3, xmm7"
        "movdqa xmm2, xmm3"
        "movdqa xmm4, xmm3"
        "movdqa xmm5, xmm3"
        "psrld xmm2, 1"
        "psrld xmm4, 2"
        "psrld xmm5, 7"
        "pxor xmm2, xmm4"
        "pxor xmm2, xmm5"
        "pxor xmm2, xmm14"
        "pxor xmm3, xmm2"
        "pxor xmm6, xmm3"
        "movdqu xmm7, [rdx]"
        "pshufb xmm6, xmm7"
        "movdqu [rdi], xmm6"
    }
    kembali 0
}

tak_aman fungsi _ghashNiData(penunjuk<angka8> y, penunjuk<angka8> h, penunjuk<angka8> topeng, penunjuk<angka8> p, angka64 n) {
    // y = GHASH lanjutan untuk n byte; blok terakhir yang kurang dari 16 byte diisi nol
    angka64 i = 0
    selama n > 0 {
        i = 0
        selama i < 16 dan i < n {
            y[i] = angka8(bitXOR(y[i], p[i]))
            i += 1
        }
        _ghashNiKali(y, h, topeng)
        p = p + 16
        n -= 16
    }
    kembali 0
}

tak_aman fungsi _gcmNiPanjang(penunjuk<angka8> b, angka64 a, angka64 c) {
    // blok penutup GHASH: panjang aad dan data dalam bit, angka terbesar dulu
    angka64 i = 7
    selama i >= 0 {
        b[i] = angka8(a)
        b[i + 8] = angka8(c)
        a = bitKanan(a, 8)
        c = bitKanan(c, 8)
        i -= 1
    }
    kembali 0
}

fungsi _gcmJalanNi(ke, iv12, aad, data, tag) {
    mentah {
        angka64 n = panjang(data)
        angka64 na = panjang(aad)
        penunjuk<angka8> kerja = alokasi(512)
        penunjuk<angka8> k = kerja
        penunjuk<angka8> h = kerja + 192
        penunjuk<angka8> y = kerja + 208
        penunjuk<angka8> j = kerja + 224
        penunjuk<angka8> s = kerja + 240
        penunjuk<angka8> ej0 = kerja + 256
        penunjuk<angka8> topeng = kerja + 272
        penunjuk<angka8> blok = kerja + 288
        penunjuk<angka8> d = alokasi(n + 16)
        penunjuk<angka8> ad = alokasi(na + 16)
        angka64 i = 0
        selama i < 512 {
            kerja[i] = 0
            i += 1
        }
        i = 0
        untuk x dalam ke {
            k[i] = x
            i += 1
        }
        i = 0
        untuk x dalam data {
            d[i] = x
            i += 1
        }
        i = 0
        untuk x dalam aad {
            ad[i] = x
            i += 1
        }
        i = 0
        selama i < 16 {
            topeng[i] = angka8(15 - i)
            i += 1
        }
        // H = AES(0), J0 = IV | 00000001
        _aesniEnkripsi(k, h, h)
        i = 0
        untuk x dalam iv12 {
            j[i] = x
            i += 1
        }
        j[15] = 1
        _aesniEnkripsi(k, j, ej0)
        _ghashNiData(y, h, topeng, ad, na)
        angka64 cocok = 1
        jika tag != kosong maka
            _ghashNiData(y, h, topeng, d, n)
            _gcmNiPanjang(blok, na * 8, n * 8)
            _ghashNiData(y, h, topeng, blok, 16)
            // dibandingkan semuanya tanpa berhenti di beda pertama
            angka64 beda = 0
            angka64 v = 0
            i = 0
            untuk x dalam tag {
                v = x
                jika i < 16 maka beda = bitOR(beda, bitXOR(v, bitXOR(y[i], ej0[i]))) akhir
                i += 1
            }
            jika beda != 0 atau i != 16 maka cocok = 0 akhir
        akhir
        jika cocok == 1 maka
            i = 0
            selama i < n {
                // penghitung 32 bit di ujung blok, angka terbesar dulu
                angka64 c = j[12] * 16777216 + j[13] * 65536 + j[14] * 256 + j[15] + 1
                j[12] = angka8(bitKanan(c, 24))
                j[13] = angka8(bitKanan(c, 16))
                j[14] = angka8(bitKanan(c, 8))
                j[15] = angka8(c)
                _aesniEnkripsi(k, j, s)
                angka64 m = 0
                selama m < 16 {
                    d[i + m] = angka8(bitXOR(d[i + m], s[m]))
                    m += 1
                }
                i += 16
            }
        akhir
        larik hasil = []
        jika tag == kosong maka
            _ghashNiData(y, h, topeng, d, n)
            _gcmNiPanjang(blok, na * 8, n * 8)
            _ghashNiData(y, h, topeng, blok, 16)
            i = 0
            selama i < 16 {
                y[i] = angka8(bitXOR(y[i], ej0[i]))
                i += 1
            }
            hasil = [bungkusLarik(d, n), bungkusLarik(y, 16)]
        selain
            hasil = [salah, []]
            jika cocok == 1 maka hasil = [benar, bungkusLarik(d, n)] akhir
        akhir
        bebas(d)
        bebas(ad)
        bebas(kerja)
        kembali hasil
    }
}

fungsi _gcmKunci(kunci16) {
    kembali ekspansiKunci(_salinB(kunci16), 10)
}

fungsi _gcmEnkripsi(ke, iv12, aad, plain) {
    kembali _gcmJalan(ke, iv12, aad, plain, kosong)
}

fungsi _gcmDekripsi(ke, iv12, aad, ct, tag) {
    kembali _gcmJalan(ke, iv12, aad, ct, tag)
}

// tag == kosong: enkripsi, hasilnya [data, tag]. Selain itu dekripsi, hasilnya [cocok, data]
fungsi _gcmJalan(ke, iv12, aad, data, tag) {
    // ke harus jadwal kunci AES-128 utuh: isinya disalin ke ruang kerja 176 byte
    jika panjang(ke) != 176 atau panjang(iv12) != 12 maka lempar("TLS: kunci rusak") akhir
    jika _aesniAda() maka kembali _gcmJalanNi(ke, iv12, aad, data, tag) akhir
    mentah {
        _aesSiapkan()
        angka64 n = panjang(data)
        // satu ruang kerja: kunci 176, tabel 384, y 16, penghitung 16, aliran 16, tag 16, aad 32
        penunjuk<angka8> kerja = alokasi(1024)
        penunjuk<angka32> k = alamat(kerja)
        penunjuk<angka64> m = alamat(kerja + 256)
        penunjuk<angka8> y = kerja + 640
        penunjuk<angka32> hitung = alamat(kerja + 656)
        penunjuk<angka32> alir = alamat(kerja + 672)
        penunjuk<angka8> bantu = kerja + 688
        penunjuk<angka8> d = alokasi(n + 16)
        angka64 i = 0
        angka64 v = 0
        angka64 j = 0
        untuk x dalam ke {
            v = x
            k[i / 4] = angka32(bitOR(bitKiri(k[i / 4], 8), v))
            i += 1
        }
        i = 0
        untuk x dalam data {
            d[i] = x
            i += 1
        }
        // H = AES(0)
        _aesBlok(k, hitung, alir)
        _ghashTabel(m, bitOR(bitKiri(alir[0], 32), alir[1]), bitOR(bitKiri(alir[2], 32), alir[3]))
        i = 0
        untuk x dalam aad {
            bantu[i] = x
            i += 1
        }
        _ghashData(m, y, bantu, i)
        angka64 bitAad = i * 8
        i = 0
        untuk x dalam iv12 {
            v = x
            hitung[i / 4] = angka32(bitOR(bitKiri(hitung[i / 4], 8), v))
            i += 1
        }
        angka64 cocok = 1
        jika tag != kosong maka
            _ghashData(m, y, d, n)
            _gcmTutup(m, y, bitAad, n * 8, bantu)
            hitung[3] = 1
            _aesBlok(k, hitung, alir)
            _gcmXorKata(y, alir)
            i = 0
            v = 0
            untuk x dalam tag {
                j = x
                v = bitOR(v, bitXOR(j, y[i]))
                i += 1
            }
            jika v != 0 atau i != 16 maka cocok = 0 akhir
        akhir
        jika cocok == 1 maka
            i = 0
            hitung[3] = 1
            selama i < n {
                hitung[3] = angka32(hitung[3] + 1)
                _aesBlok(k, hitung, alir)
                _gcmXorKata(d + i, alir)
                i += 16
            }
        akhir
        larik hasil = []
        jika tag == kosong maka
            _ghashData(m, y, d, n)
            _gcmTutup(m, y, bitAad, n * 8, bantu)
            hitung[3] = 1
            _aesBlok(k, hitung, alir)
            _gcmXorKata(y, alir)
            hasil = [bungkusLarik(d, n), bungkusLarik(y, 16)]
        selain
            hasil = [salah, []]
            jika cocok == 1 maka hasil = [benar, bungkusLarik(d, n)] akhir
        akhir
        bebas(d)
        bebas(kerja)
        kembali hasil
    }
}

// blok penutup GHASH: panjang aad dan data dalam bit
tak_aman fungsi _gcmTutup(penunjuk<angka64> m, penunjuk<angka8> y, angka64 a, angka64 b, penunjuk<angka8> bantu) {
    angka64 i = 7
    selama i >= 0 {
        bantu[i] = angka8(a)
        bantu[i + 8] = angka8(b)
        a = bitKanan(a, 8)
        b = bitKanan(b, 8)
        i -= 1
    }
    kembali _ghashData(m, y, bantu, 16)
}

// p[0..15] di-XOR dengan empat kata, byte terbesar dulu
tak_aman fungsi _gcmXorKata(penunjuk<angka8> p, penunjuk<angka32> w) {
    angka64 i = 0
    selama i < 4 {
        angka32 x = w[i]
        p[0] = angka8(bitXOR(p[0], bitKanan(x, 24)))
        p[1] = angka8(bitXOR(p[1], bitKanan(x, 16)))
        p[2] = angka8(bitXOR(p[2], bitKanan(x, 8)))
        p[3] = angka8(bitXOR(p[3], x))
        p = p + 4
        i += 1
    }
    kembali 0
}


// TLS 1.3 (klien)
// Sertifikat server selalu diverifikasi (lihat _x509.lp) dan tidak ada saklar untuk mematikannya.

larik _tlsTabel = []

fungsi _acakBytes(n) {
    teks b = _alokasi(n + 1)
    jika _syscall(318, b, n, 0) != n maka lempar("gagal mengambil angka acak dari sistem") akhir
    larik h = []
    angka i = 0
    selama i < n {
        h = _dorong(h, _baca8(b, i))
        i += 1
    }
    kembali h
}

// kirim semua byte ke soket. MSG_NOSIGNAL: lawan bicara yang sudah menutup koneksi tidak boleh
// mematikan program lewat SIGPIPE
tak_aman fungsi _soketTulis(angka64 fd, penunjuk<angka8> p, angka64 n) -> angka64 {
    angka64 i = 0
    selama i < n {
        angka64 w = syscall(44, fd, p + i, n - i, 16384, 0, 0)
        jika w <= 0 dan w != 0 - 4 maka kembali w - 1 akhir
        jika w > 0 maka i += w akhir
    }
    kembali 0
}

fungsi _tlsTulis(fd, arr) {
    mentah {
        angka64 n = panjang(arr)
        penunjuk<angka8> p = alokasi(n + 1)
        angka64 i = 0
        untuk x dalam arr {
            p[i] = x
            i += 1
        }
        i = _soketTulis(fd, p, n)
        bebas(p)
        jika i != 0 maka lempar("TLS: gagal menulis ke socket") akhir
    }
    kembali panjang(arr)
}

fungsi _tlsBaca(fd, n) {
    mentah {
        angka64 perlu = n
        penunjuk<angka8> p = alokasi(perlu + 1)
        angka64 i = 0
        angka64 r = 1
        selama i < perlu dan r != 0 {
            r = syscall(0, fd, p + i, perlu - i)
            jika r > 0 maka
                i += r
            selain
                jika r != 0 - 4 maka
                    bebas(p)
                    jika r == 0 - 11 maka lempar("TLS: waktu habis menunggu server") akhir
                    lempar("TLS: koneksi terputus")
                akhir
            akhir
        }
        larik hasil = bungkusLarik(p, perlu)
        bebas(p)
        kembali hasil
    }
}

fungsi _tlsBacaRekor(fd) {
    larik h = _tlsBaca(fd, 5)
    angka n = h[3] * 256 + h[4]
    larik isi = _tlsBaca(fd, n)
    kembali [h[0], isi]
}

fungsi _samaWaktu(a, b) {
    // dua larik byte rahasia (sidik Finished) dibandingkan utuh, tidak berhenti di beda pertama
    jika panjang(a) != panjang(b) maka kembali salah akhir
    angka beda = 0
    angka i = 0
    selama i < panjang(a) {
        beda = bitOR(beda, bitXOR(a[i], b[i]))
        i += 1
    }
    kembali beda == 0
}

fungsi _u16(n) {
    kembali [bitAND(bitKanan(n, 8), 255), bitAND(n, 255)]
}

fungsi _u24(n) {
    kembali [bitAND(bitKanan(n, 16), 255), bitAND(bitKanan(n, 8), 255), bitAND(n, 255)]
}

fungsi _tlsNonce(iv, seq) {
    larik n = _salinB(iv)
    angka s = seq
    angka i = 11
    selama i >= 4 {
        n[i] = bitXOR(n[i], bitAND(s, 255))
        s = bitKanan(s, 8)
        i -= 1
    }
    kembali n
}

fungsi _tlsEnkripsiRekor(kk, iv, seq, tipeInner, data) {
    larik inner = tambah(_salinB(data), tipeInner)
    angka n = panjang(inner) + 16
    larik aad = [23, 3, 3, bitAND(bitKanan(n, 8), 255), bitAND(n, 255)]
    larik r = _gcmEnkripsi(kk, _tlsNonce(iv, seq), aad, inner)
    kembali _gabungB(_gabungB(aad, r[0]), r[1])
}

fungsi _tlsDekripsiRekor(kk, iv, seq, isi) {
    angka n = panjang(isi)
    jika n < 17 maka
        kembali [0 - 1, []]
    akhir
    larik aad = [23, 3, 3, bitAND(bitKanan(n, 8), 255), bitAND(n, 255)]
    larik ct = potongArray(isi, 0, n - 16)
    larik tag = potongArray(isi, n - 16, 16)
    larik d = _gcmDekripsi(kk, _tlsNonce(iv, seq), aad, ct, tag)
    jika d[0] == salah maka
        kembali [0 - 1, []]
    akhir
    larik p = d[1]
    angka k = panjang(p) - 1
    selama k >= 0 dan p[k] == 0 {
        k -= 1
    }
    jika k < 0 maka
        kembali [0 - 1, []]
    akhir
    kembali [p[k], potongArray(p, 0, k)]
}

fungsi _tlsKunciDari(rahasia) {
    kembali [_gcmKunci(_expandLabel(rahasia, "key", [], 16)), _expandLabel(rahasia, "iv", [], 12)]
}

fungsi _tlsClientHello(host, pub, rnd, sess) {
    larik hb = _bytesDariTeks(host)
    larik entri = _gabungB([0], _gabungB(_u16(panjang(hb)), hb))
    larik daftar = _gabungB(_u16(panjang(entri)), entri)
    larik sni = _gabungB([0, 0], _gabungB(_u16(panjang(daftar)), daftar))
    // alamat IP tidak boleh dikirim sebagai nama server
    jika panjang(_hostIp(host)) > 0 maka sni = [] akhir
    larik grup = [0, 10, 0, 4, 0, 2, 0, 29]
    larik sigalg = [0, 13, 0, 18, 0, 16, 4, 3, 5, 3, 8, 4, 8, 5, 8, 6, 4, 1, 5, 1, 6, 1]
    larik versi = [0, 43, 0, 3, 2, 3, 4]
    larik ks = _gabungB([0, 51, 0, 38, 0, 36, 0, 29, 0, 32], pub)
    larik eks = _gabungB(_gabungB(_gabungB(sni, grup), _gabungB(sigalg, versi)), ks)
    larik badan = _gabungB([3, 3], rnd)
    badan = _dorong(badan, 32)
    badan = _gabungB(badan, sess)
    badan = _gabungB(badan, [0, 2, 19, 1, 1, 0])
    badan = _gabungB(badan, _u16(panjang(eks)))
    badan = _gabungB(badan, eks)
    larik hs = _gabungB([1], _gabungB(_u24(panjang(badan)), badan))
    larik rekor = _gabungB([22, 3, 1], _gabungB(_u16(panjang(hs)), hs))
    kembali [rekor, hs]
}

fungsi _tlsBacaServerHello(sh, sesi) {
    // kunci publik x25519 server, atau galat
    angka n = panjang(sh)
    jika n < 76 maka lempar("TLS: ServerHello rusak") akhir
    jika sh[0] != 2 atau sh[1] * 65536 + sh[2] * 256 + sh[3] != n - 4 maka lempar("TLS: ServerHello rusak") akhir
    jika bytesKeHex(potongArray(sh, 6, 32)) == "cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c" maka
        lempar("TLS: HelloRetryRequest tidak didukung")
    akhir
    jika sh[38] != 32 atau potongArray(sh, 39, 32) != sesi maka lempar("TLS: server tidak memakai TLS 1.3") akhir
    jika sh[71] * 256 + sh[72] != 4865 atau sh[73] != 0 maka lempar("TLS: cipher suite tidak didukung") akhir
    jika sh[74] * 256 + sh[75] != n - 76 maka lempar("TLS: ServerHello rusak") akhir
    angka p = 76
    angka versi = 0
    larik kunci = []
    selama p + 4 <= n {
        angka tipe = sh[p] * 256 + sh[p + 1]
        angka l = sh[p + 2] * 256 + sh[p + 3]
        p += 4
        jika p + l > n maka lempar("TLS: ServerHello rusak") akhir
        jika tipe == 43 dan l == 2 maka versi = sh[p] * 256 + sh[p + 1] akhir
        jika tipe == 51 dan l == 36 maka
            jika potongArray(sh, p, 4) == [0, 29, 0, 32] maka kunci = potongArray(sh, p + 4, 32) akhir
        akhir
        p += l
    }
    jika versi != 772 maka lempar("TLS: server tidak memakai TLS 1.3") akhir
    jika panjang(kunci) != 32 maka lempar("TLS: key_share server tidak ditemukan") akhir
    kembali kunci
}

fungsi _tlsBacaSertifikat(msg) {
    // isi pesan Certificate -> daftar byte DER, sertifikat server paling depan
    angka n = panjang(msg)
    jika n < 8 maka lempar("TLS: pesan Certificate rusak") akhir
    jika msg[4] != 0 atau msg[5] * 65536 + msg[6] * 256 + msg[7] != n - 8 maka
        lempar("TLS: pesan Certificate rusak")
    akhir
    larik hasil = []
    angka p = 8
    selama p < n {
        jika p + 3 > n maka lempar("TLS: pesan Certificate rusak") akhir
        angka l = msg[p] * 65536 + msg[p + 1] * 256 + msg[p + 2]
        p += 3
        jika l == 0 atau p + l + 2 > n maka lempar("TLS: pesan Certificate rusak") akhir
        hasil = tambah(hasil, potongArray(msg, p, l))
        p += l
        p += 2 + msg[p] * 256 + msg[p + 1]
        jika p > n maka lempar("TLS: pesan Certificate rusak") akhir
    }
    kembali hasil
}

fungsi _tlsJabat(fd, host) {
    larik priv = _acakBytes(32)
    larik dasar = _nolB(32)
    dasar[0] = 9
    larik pub = _x25519(priv, dasar)
    larik sesi = _acakBytes(32)
    larik ch = _tlsClientHello(host, pub, _acakBytes(32), sesi)
    _tlsTulis(fd, ch[0])
    larik transkrip = _salinB(ch[1])
    larik rs = _tlsBacaRekor(fd)
    jika rs[0] == 21 maka
        lempar("TLS: server menolak jabat tangan (hanya TLS 1.3 yang didukung)")
    akhir
    jika rs[0] != 22 maka lempar("TLS: balasan server bukan handshake") akhir
    larik serverPub = _tlsBacaServerHello(rs[1], sesi)
    transkrip = _gabungB(transkrip, rs[1])
    larik bersama = _x25519(priv, serverPub)
    // titik berorde kecil menghasilkan rahasia nol yang bisa ditebak siapa pun
    jika bersama == _nolB(32) maka lempar("TLS: kunci server tidak sah") akhir
    larik nol32 = _nolB(32)
    larik hashKosong = _sha256([])
    larik early = _hkdfExtract(nol32, nol32)
    larik turunan1 = _deriveSecret(early, "derived", hashKosong)
    larik hsRahasia = _hkdfExtract(turunan1, bersama)
    larik hashSh = _sha256(transkrip)
    larik cHs = _deriveSecret(hsRahasia, "c hs traffic", hashSh)
    larik sHs = _deriveSecret(hsRahasia, "s hs traffic", hashSh)
    larik kunciS = _tlsKunciDari(sHs)
    angka seqS = 0
    larik hbuf = []
    angka selesai = 0
    // Urutannya wajib: EncryptedExtensions, Certificate, CertificateVerify, Finished. Server yang
    // melewatkan salah satunya ditolak, sebab tanpa dua pesan tengah identitasnya tidak terbukti.
    larik urutan = [8, 11, 15, 20]
    larik sertifikat = []
    angka ccs = 0
    selama selesai < 4 {
        larik r = _tlsBacaRekor(fd)
        jika r[0] == 20 dan ccs == 0 maka
            ccs = 1
            lewati
        akhir
        jika r[0] != 23 maka lempar("TLS: record tanpa enkripsi di tengah jabat tangan") akhir
        larik dek = _tlsDekripsiRekor(kunciS[0], kunciS[1], seqS, r[1])
        seqS += 1
        jika dek[0] == 21 maka lempar("TLS: server mengirim alert saat handshake") akhir
        jika dek[0] != 22 atau panjang(dek[1]) == 0 maka lempar("TLS: record handshake tidak valid") akhir
        hbuf = _gabungB(hbuf, dek[1])
        jika panjang(hbuf) > 200000 maka lempar("TLS: jabat tangan terlalu besar") akhir
        selama panjang(hbuf) >= 4 dan selesai < 4 {
            angka ln = hbuf[1] * 65536 + hbuf[2] * 256 + hbuf[3]
            jika hbuf[0] == 13 maka lempar("TLS: server meminta sertifikat klien (tidak didukung)") akhir
            jika hbuf[0] != urutan[selesai] maka lempar("TLS: urutan jabat tangan server salah") akhir
            jika panjang(hbuf) < 4 + ln maka hentikan akhir
            larik msg = potongArray(hbuf, 0, 4 + ln)
            hbuf = potongArray(hbuf, 4 + ln, panjang(hbuf) - 4 - ln)
            jika selesai == 1 maka
                sertifikat = _x509Periksa(_tlsBacaSertifikat(msg), host, waktuSekarang())
            akhir
            jika selesai == 2 maka
                jika ln < 4 maka lempar("TLS: CertificateVerify rusak") akhir
                jika msg[6] * 256 + msg[7] != ln - 4 maka lempar("TLS: CertificateVerify rusak") akhir
                jika tidak _tlsCekPemilik(sertifikat[6], msg[4] * 256 + msg[5], transkrip, potongArray(msg, 8, ln - 4)) maka
                    lempar("TLS: server tidak bisa membuktikan sertifikat ini miliknya")
                akhir
            akhir
            jika selesai == 3 maka
                larik fk = _expandLabel(sHs, "finished", [], 32)
                jika tidak _samaWaktu(_hmacSha256(fk, _sha256(transkrip)), potongArray(msg, 4, ln)) maka
                    lempar("TLS: verifikasi Finished server gagal")
                akhir
            akhir
            transkrip = _gabungB(transkrip, msg)
            selesai += 1
        }
    }
    // kunci berganti tepat setelah Finished, jadi tidak boleh ada sisa di belakangnya
    jika panjang(hbuf) != 0 maka lempar("TLS: urutan jabat tangan server salah") akhir
    larik hashFin = _sha256(transkrip)
    larik turunan2 = _deriveSecret(hsRahasia, "derived", hashKosong)
    larik master = _hkdfExtract(turunan2, nol32)
    larik cAp = _deriveSecret(master, "c ap traffic", hashFin)
    larik sAp = _deriveSecret(master, "s ap traffic", hashFin)
    larik kunciC = _tlsKunciDari(cHs)
    larik cfk = _expandLabel(cHs, "finished", [], 32)
    larik verif = _hmacSha256(cfk, hashFin)
    larik finMsg = _gabungB([20, 0, 0, 32], verif)
    _tlsTulis(fd, [20, 3, 3, 0, 1, 1])
    _tlsTulis(fd, _tlsEnkripsiRekor(kunciC[0], kunciC[1], 0, 22, finMsg))
    larik kc = _tlsKunciDari(cAp)
    larik ks2 = _tlsKunciDari(sAp)
    kembali [fd, kc[0], kc[1], 0, ks2[0], ks2[1], 0, [], salah, 0]
}

fungsi _tlsCari(fd) {
    angka i = 0
    selama i < panjang(_tlsTabel) {
        jika _tlsTabel[i][0] == fd maka
            kembali _tlsTabel[i]
        akhir
        i += 1
    }
    kembali kosong
}

fungsi _tlsKirimData(k, s) {
    larik b = _bytesDariTeks("" + s)
    angka total = panjang(b)
    angka off = 0
    selama off < total {
        angka n = total - off
        jika n > 16000 maka
            n = 16000
        akhir
        larik potong = potongArray(b, off, n)
        larik rekor = _tlsEnkripsiRekor(k[1], k[2], k[3], 23, potong)
        k[3] = k[3] + 1
        _tlsTulis(k[0], rekor)
        off += n
    }
    kembali total
}

fungsi _tlsIsiBuf(k) {
    selama panjang(k[7]) == 0 dan k[8] == salah {
        larik r = []
        angka putus = 0
        coba {
            r = _tlsBacaRekor(k[0])
        } tangkap {
            putus = 1
        }
        jika putus == 1 maka
            // putus tanpa pamit (close_notify): bisa saja dipotong orang di tengah jalan
            k[8] = benar
            k[9] = 1
            kembali 0
        akhir
        jika r[0] == 23 maka
            larik dek = _tlsDekripsiRekor(k[4], k[5], k[6], r[1])
            k[6] = k[6] + 1
            jika dek[0] < 0 maka
                k[8] = benar
                k[9] = 1
                lempar("TLS: gagal dekripsi record")
                kembali 0
            akhir
            jika dek[0] == 23 maka
                k[7] = _gabungB(k[7], dek[1])
            akhir
            jika dek[0] == 21 maka
                k[8] = benar
                jika panjang(dek[1]) >= 2 dan dek[1][1] != 0 maka
                    lempar("TLS: alert dari server")
                    kembali 0
                akhir
            akhir
        akhir
        jika r[0] != 23 dan putus == 0 maka
            // record tanpa enkripsi tidak bisa dipercaya asalnya
            k[8] = benar
            k[9] = 1
        akhir
    }
    kembali 0
}

angka _tlsByte = 0

fungsi _tlsTerimaData(k, maks) {
    _tlsIsiBuf(k)
    larik buf = k[7]
    angka n = panjang(buf)
    jika n > maks maka
        n = maks
    akhir
    teks s = _alokasi(n + 1)
    angka i = 0
    selama i < n {
        _tulis8(s, i, buf[i])
        i += 1
    }
    k[7] = potongArray(buf, n, panjang(buf) - n)
    _tlsByte = n
    kembali s
}

fungsi _tlsTutup(k) {
    coba {
        _tlsTulis(k[0], _tlsEnkripsiRekor(k[1], k[2], k[3], 21, [1, 0]))
    } tangkap {
        k[8] = benar
    }
    kembali 0
}

fungsi _tlsAda(fd) {
    angka i = 0
    selama i < panjang(_tlsTabel) {
        jika _tlsTabel[i][0] == fd maka
            kembali benar
        akhir
        i += 1
    }
    kembali salah
}

fungsi _tlsLepas(fd) {
    larik baru = []
    angka i = 0
    selama i < panjang(_tlsTabel) {
        jika _tlsTabel[i][0] != fd maka
            baru = _dorong(baru, _tlsTabel[i])
        akhir
        i += 1
    }
    _tlsTabel = baru
    kembali 0
}

// TLS 1.3 sisi server, dipakai modul server. Hanya TLS_AES_128_GCM_SHA256, x25519, dan kunci ECDSA P-256.

fungsi _tlsBacaClientHello(ch) {
    // [id sesi, kunci x25519 atau [], kunci P-256 atau [], kenal x25519, kenal P-256]; galat bila tidak bisa dilayani
    angka n = panjang(ch)
    jika n < 42 atau ch[0] != 1 maka lempar("TLS: ClientHello rusak") akhir
    angka p = 38
    angka ls = ch[p]
    jika ls > 32 maka lempar("TLS: ClientHello rusak") akhir
    larik sesi = potongArray(ch, p + 1, ls)
    p += 1 + ls
    jika p + 2 > n maka lempar("TLS: ClientHello rusak") akhir
    angka lc = ch[p] * 256 + ch[p + 1]
    p += 2
    angka cocok_cipher = 0
    angka i = 0
    selama i + 1 < lc {
        jika p + i + 1 < n dan ch[p + i] == 19 dan ch[p + i + 1] == 1 maka cocok_cipher = 1 akhir
        i += 2
    }
    p += lc
    jika p >= n maka lempar("TLS: ClientHello rusak") akhir
    p += 1 + ch[p]
    jika p + 2 > n maka lempar("TLS: klien terlalu lama, butuh TLS 1.3") akhir
    angka ujung = p + 2 + ch[p] * 256 + ch[p + 1]
    p += 2
    jika ujung > n maka lempar("TLS: ClientHello rusak") akhir
    angka versi = 0
    angka sig = 0
    larik x25519 = []
    larik p256 = []
    angka kenal29 = 0
    angka kenal23 = 0
    selama p + 4 <= ujung {
        angka jenis = ch[p] * 256 + ch[p + 1]
        angka l = ch[p + 2] * 256 + ch[p + 3]
        p += 4
        jika p + l > ujung maka lempar("TLS: ClientHello rusak") akhir
        jika jenis == 43 dan l >= 1 maka
            i = 1
            selama i + 1 <= ch[p] dan i + 1 < l + 1 {
                jika ch[p + i] == 3 dan ch[p + i + 1] == 4 maka versi = 1 akhir
                i += 2
            }
        akhir
        jika jenis == 13 dan l >= 2 maka
            i = 2
            selama i + 1 < l {
                jika ch[p + i] == 4 dan ch[p + i + 1] == 3 maka sig = 1 akhir
                i += 2
            }
        akhir
        jika jenis == 10 dan l >= 2 maka
            i = 2
            selama i + 1 < l {
                angka gr = ch[p + i] * 256 + ch[p + i + 1]
                jika gr == 29 maka kenal29 = 1 akhir
                jika gr == 23 maka kenal23 = 1 akhir
                i += 2
            }
        akhir
        jika jenis == 51 dan l >= 2 maka
            i = 2
            selama i + 4 <= l {
                angka gk = ch[p + i] * 256 + ch[p + i + 1]
                angka lk = ch[p + i + 2] * 256 + ch[p + i + 3]
                jika i + 4 + lk > l maka lempar("TLS: ClientHello rusak") akhir
                jika gk == 29 dan lk == 32 maka x25519 = potongArray(ch, p + i + 4, 32) akhir
                jika gk == 23 dan lk == 65 maka p256 = potongArray(ch, p + i + 4, 65) akhir
                i += 4 + lk
            }
        akhir
        p += l
    }
    jika versi == 0 maka lempar("TLS: klien tidak mendukung TLS 1.3") akhir
    jika cocok_cipher == 0 maka lempar("TLS: klien tidak menawarkan TLS_AES_128_GCM_SHA256") akhir
    jika sig == 0 maka lempar("TLS: klien tidak menerima tanda tangan ECDSA P-256") akhir
    jika panjang(x25519) == 0 dan panjang(p256) == 0 dan kenal29 == 0 dan kenal23 == 0 maka
        lempar("TLS: klien tidak mendukung x25519 maupun P-256")
    akhir
    kembali [sesi, x25519, p256, kenal29, kenal23]
}

fungsi _tlsBacaCH(fd) {
    // satu pesan ClientHello utuh; ChangeCipherSpec di depannya dilewati
    larik r = _tlsBacaRekor(fd)
    jika r[0] == 20 maka r = _tlsBacaRekor(fd) akhir
    jika r[0] != 22 maka lempar("TLS: klien tidak memulai jabat tangan") akhir
    larik ch = r[1]
    selama panjang(ch) >= 4 dan panjang(ch) < 4 + ch[1] * 65536 + ch[2] * 256 + ch[3] {
        jika panjang(ch) > 65536 maka lempar("TLS: ClientHello terlalu besar") akhir
        larik r2 = _tlsBacaRekor(fd)
        jika r2[0] != 22 maka lempar("TLS: ClientHello rusak") akhir
        ch = _gabungB(ch, r2[1])
    }
    jika panjang(ch) < 4 maka lempar("TLS: ClientHello rusak") akhir
    kembali potongArray(ch, 0, 4 + ch[1] * 65536 + ch[2] * 256 + ch[3])
}

fungsi _tlsServerHello(sesi, acak, eks) {
    larik badan = _gabungB([3, 3], acak)
    badan = _dorong(badan, panjang(sesi))
    badan = _gabungB(badan, sesi)
    badan = _gabungB(badan, [19, 1, 0])
    badan = _gabungB(badan, _gabungB(_u16(panjang(eks)), eks))
    kembali _gabungB([2], _gabungB(_u24(panjang(badan)), badan))
}

fungsi _tlsKirimJabat(fd, kunci, seq, data) {
    // pesan jabat tangan terenkripsi, dipotong per 16000 byte -> seq berikutnya
    angka off = 0
    selama off < panjang(data) {
        angka n = panjang(data) - off
        jika n > 16000 maka n = 16000 akhir
        _tlsTulis(fd, _tlsEnkripsiRekor(kunci[0], kunci[1], seq, 22, potongArray(data, off, n)))
        seq += 1
        off += n
    }
    kembali seq
}

fungsi _tlsJabatServer(fd, siap) {
    // siap = hasil _tlsServerSiapkan. Hasilnya keadaan koneksi yang sama bentuknya dengan klien
    larik ch = _tlsBacaCH(fd)
    larik info = _tlsBacaClientHello(ch)
    larik transkrip = ch
    angka ccs_terkirim = 0
    jika panjang(info[1]) == 0 dan panjang(info[2]) == 0 maka
        // klien belum mengirim kunci untuk grup yang kita pakai: minta lagi (HelloRetryRequest)
        angka grup = 23
        jika info[3] == 1 maka grup = 29 akhir
        larik hrr = _tlsServerHello(info[0], hexKeBytes("cf21ad74e59a6111be1d8c021e65b891c2a211167abb8c5e079e09e2c8a8339c"), [0, 43, 0, 2, 3, 4, 0, 51, 0, 2, 0, grup])
        _tlsTulis(fd, _gabungB([22, 3, 3], _gabungB(_u16(panjang(hrr)), hrr)))
        _tlsTulis(fd, [20, 3, 3, 0, 1, 1])
        ccs_terkirim = 1
        transkrip = _gabungB(_gabungB([254, 0, 0, 32], _sha256(ch)), hrr)
        larik ch2 = _tlsBacaCH(fd)
        info = _tlsBacaClientHello(ch2)
        jika (grup == 29 dan panjang(info[1]) == 0) atau (grup == 23 dan panjang(info[2]) == 0) maka lempar("TLS: klien tidak mengirim kunci yang diminta") akhir
        jika grup == 23 maka info[1] = [] akhir
        transkrip = _gabungB(transkrip, ch2)
    akhir
    larik priv = _acakBytes(32)
    larik bersama = []
    larik ks_eks = []
    jika panjang(info[1]) == 32 maka
        larik dasar = _nolB(32)
        dasar[0] = 9
        bersama = _x25519(priv, info[1])
        ks_eks = _gabungB([0, 51, 0, 36, 0, 29, 0, 32], _x25519(priv, dasar))
        jika bersama == _nolB(32) maka lempar("TLS: kunci klien tidak sah") akhir
    selain
        bersama = _ecdhP256(priv, info[2])
        jika panjang(bersama) != 32 maka lempar("TLS: kunci klien tidak sah") akhir
        ks_eks = _gabungB([0, 51, 0, 69, 0, 23, 0, 65], _ecPublikP256(priv))
    akhir
    larik sh = _tlsServerHello(info[0], _acakBytes(32), _gabungB([0, 43, 0, 2, 3, 4], ks_eks))
    _tlsTulis(fd, _gabungB([22, 3, 3], _gabungB(_u16(panjang(sh)), sh)))
    jika ccs_terkirim == 0 maka _tlsTulis(fd, [20, 3, 3, 0, 1, 1]) akhir
    transkrip = _gabungB(transkrip, sh)

    larik nol32 = _nolB(32)
    larik hashKosong = _sha256([])
    larik early = _hkdfExtract(nol32, nol32)
    larik hsRahasia = _hkdfExtract(_deriveSecret(early, "derived", hashKosong), bersama)
    larik hashSh = _sha256(transkrip)
    larik cHs = _deriveSecret(hsRahasia, "c hs traffic", hashSh)
    larik sHs = _deriveSecret(hsRahasia, "s hs traffic", hashSh)

    larik ee = [8, 0, 0, 2, 0, 0]
    larik isi_sertif = []
    untuk der dalam siap[0] { isi_sertif = _gabungB(isi_sertif, _gabungB(_gabungB(_u24(panjang(der)), der), [0, 0])) }
    larik badan_sertif = _gabungB([0], _gabungB(_u24(panjang(isi_sertif)), isi_sertif))
    larik sertif = _gabungB([11], _gabungB(_u24(panjang(badan_sertif)), badan_sertif))
    transkrip = _gabungB(_gabungB(transkrip, ee), sertif)
    larik ditanda = []
    ulang 64 { ditanda = _dorong(ditanda, 32) }
    ditanda = _gabungB(ditanda, _bytesDariTeks("TLS 1.3, server CertificateVerify"))
    ditanda = _dorong(ditanda, 0)
    ditanda = _gabungB(ditanda, _sha256(transkrip))
    larik ttd = _ecdsaTanda(siap[1], ditanda)
    larik cv = _gabungB([15], _gabungB(_u24(4 + panjang(ttd)), _gabungB([4, 3], _gabungB(_u16(panjang(ttd)), ttd))))
    transkrip = _gabungB(transkrip, cv)
    larik fin = _gabungB([20, 0, 0, 32], _hmacSha256(_expandLabel(sHs, "finished", [], 32), _sha256(transkrip)))
    transkrip = _gabungB(transkrip, fin)
    _tlsKirimJabat(fd, _tlsKunciDari(sHs), 0, _gabungB(_gabungB(_gabungB(ee, sertif), cv), fin))

    larik hashFin = _sha256(transkrip)
    larik master = _hkdfExtract(_deriveSecret(hsRahasia, "derived", hashKosong), nol32)
    larik cAp = _deriveSecret(master, "c ap traffic", hashFin)
    larik sAp = _deriveSecret(master, "s ap traffic", hashFin)

    // Finished dari klien, boleh didahului ChangeCipherSpec
    larik kunciC = _tlsKunciDari(cHs)
    angka ccs = 0
    selama benar {
        larik rk = _tlsBacaRekor(fd)
        jika rk[0] == 20 dan ccs == 0 maka
            ccs = 1
            lewati
        akhir
        jika rk[0] == 21 maka lempar("TLS: klien membatalkan jabat tangan") akhir
        jika rk[0] != 23 maka lempar("TLS: record tanpa enkripsi di tengah jabat tangan") akhir
        larik dek = _tlsDekripsiRekor(kunciC[0], kunciC[1], 0, rk[1])
        jika dek[0] == 21 maka lempar("TLS: klien menolak sertifikat") akhir
        jika dek[0] != 22 maka lempar("TLS: Finished klien rusak") akhir
        larik harap = _gabungB([20, 0, 0, 32], _hmacSha256(_expandLabel(cHs, "finished", [], 32), hashFin))
        jika tidak _samaWaktu(dek[1], harap) maka lempar("TLS: verifikasi Finished klien gagal") akhir
        hentikan
    }
    larik ks = _tlsKunciDari(sAp)
    larik kc = _tlsKunciDari(cAp)
    kembali [fd, ks[0], ks[1], 0, kc[0], kc[1], 0, [], salah, 0]
}

fungsi _tlsKirimByte(k, data) {
    // seperti _tlsKirimData, tapi isinya larik byte (boleh berisi nol)
    angka off = 0
    selama off < panjang(data) {
        angka n = panjang(data) - off
        jika n > 16000 maka n = 16000 akhir
        _tlsTulis(k[0], _tlsEnkripsiRekor(k[1], k[2], k[3], 23, potongArray(data, off, n)))
        k[3] = k[3] + 1
        off += n
    }
}
