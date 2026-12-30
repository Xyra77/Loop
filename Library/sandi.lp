// Library/sandi.lp: hash SHA-2/SHA-3, HMAC, base64, hash password, ML-KEM-768. Pakai dengan: pakai sandi
//
// data boleh berupa teks atau larik byte (0..255). Hasil hash berupa teks heksadesimal.
// Untuk password selalu pakai sandiHashKata(), bukan sandiSha256(): hash biasa terlalu cepat ditebak.
// Untuk token dan kunci pakai sandiToken() atau sandiAcakByte(), bukan modul acak yang bisa ditebak.

// alamat tabel konstanta, diisi sekali saat pertama dipakai
angka64 _sandiK256 = 0
angka64 _sandiK512 = 0

tak_aman fungsi _sandiSiapkan() {
    jika _sandiK256 != 0 maka kembali 0 akhir
    penunjuk<angka32> k = alokasi(256)
    k[0] = 0x428a2f98 k[1] = 0x71374491 k[2] = 0xb5c0fbcf k[3] = 0xe9b5dba5
    k[4] = 0x3956c25b k[5] = 0x59f111f1 k[6] = 0x923f82a4 k[7] = 0xab1c5ed5
    k[8] = 0xd807aa98 k[9] = 0x12835b01 k[10] = 0x243185be k[11] = 0x550c7dc3
    k[12] = 0x72be5d74 k[13] = 0x80deb1fe k[14] = 0x9bdc06a7 k[15] = 0xc19bf174
    k[16] = 0xe49b69c1 k[17] = 0xefbe4786 k[18] = 0xfc19dc6 k[19] = 0x240ca1cc
    k[20] = 0x2de92c6f k[21] = 0x4a7484aa k[22] = 0x5cb0a9dc k[23] = 0x76f988da
    k[24] = 0x983e5152 k[25] = 0xa831c66d k[26] = 0xb00327c8 k[27] = 0xbf597fc7
    k[28] = 0xc6e00bf3 k[29] = 0xd5a79147 k[30] = 0x6ca6351 k[31] = 0x14292967
    k[32] = 0x27b70a85 k[33] = 0x2e1b2138 k[34] = 0x4d2c6dfc k[35] = 0x53380d13
    k[36] = 0x650a7354 k[37] = 0x766a0abb k[38] = 0x81c2c92e k[39] = 0x92722c85
    k[40] = 0xa2bfe8a1 k[41] = 0xa81a664b k[42] = 0xc24b8b70 k[43] = 0xc76c51a3
    k[44] = 0xd192e819 k[45] = 0xd6990624 k[46] = 0xf40e3585 k[47] = 0x106aa070
    k[48] = 0x19a4c116 k[49] = 0x1e376c08 k[50] = 0x2748774c k[51] = 0x34b0bcb5
    k[52] = 0x391c0cb3 k[53] = 0x4ed8aa4a k[54] = 0x5b9cca4f k[55] = 0x682e6ff3
    k[56] = 0x748f82ee k[57] = 0x78a5636f k[58] = 0x84c87814 k[59] = 0x8cc70208
    k[60] = 0x90befffa k[61] = 0xa4506ceb k[62] = 0xbef9a3f7 k[63] = 0xc67178f2
    penunjuk<angka64> q = alokasi(640)
    q[0] = 0x428a2f98d728ae22 q[1] = 0x7137449123ef65cd q[2] = 0xb5c0fbcfec4d3b2f q[3] = 0xe9b5dba58189dbbc
    q[4] = 0x3956c25bf348b538 q[5] = 0x59f111f1b605d019 q[6] = 0x923f82a4af194f9b q[7] = 0xab1c5ed5da6d8118
    q[8] = 0xd807aa98a3030242 q[9] = 0x12835b0145706fbe q[10] = 0x243185be4ee4b28c q[11] = 0x550c7dc3d5ffb4e2
    q[12] = 0x72be5d74f27b896f q[13] = 0x80deb1fe3b1696b1 q[14] = 0x9bdc06a725c71235 q[15] = 0xc19bf174cf692694
    q[16] = 0xe49b69c19ef14ad2 q[17] = 0xefbe4786384f25e3 q[18] = 0xfc19dc68b8cd5b5 q[19] = 0x240ca1cc77ac9c65
    q[20] = 0x2de92c6f592b0275 q[21] = 0x4a7484aa6ea6e483 q[22] = 0x5cb0a9dcbd41fbd4 q[23] = 0x76f988da831153b5
    q[24] = 0x983e5152ee66dfab q[25] = 0xa831c66d2db43210 q[26] = 0xb00327c898fb213f q[27] = 0xbf597fc7beef0ee4
    q[28] = 0xc6e00bf33da88fc2 q[29] = 0xd5a79147930aa725 q[30] = 0x6ca6351e003826f q[31] = 0x142929670a0e6e70
    q[32] = 0x27b70a8546d22ffc q[33] = 0x2e1b21385c26c926 q[34] = 0x4d2c6dfc5ac42aed q[35] = 0x53380d139d95b3df
    q[36] = 0x650a73548baf63de q[37] = 0x766a0abb3c77b2a8 q[38] = 0x81c2c92e47edaee6 q[39] = 0x92722c851482353b
    q[40] = 0xa2bfe8a14cf10364 q[41] = 0xa81a664bbc423001 q[42] = 0xc24b8b70d0f89791 q[43] = 0xc76c51a30654be30
    q[44] = 0xd192e819d6ef5218 q[45] = 0xd69906245565a910 q[46] = 0xf40e35855771202a q[47] = 0x106aa07032bbd1b8
    q[48] = 0x19a4c116b8d2d0c8 q[49] = 0x1e376c085141ab53 q[50] = 0x2748774cdf8eeb99 q[51] = 0x34b0bcb5e19b48a8
    q[52] = 0x391c0cb3c5c95a63 q[53] = 0x4ed8aa4ae3418acb q[54] = 0x5b9cca4f7763e373 q[55] = 0x682e6ff3d6b2b8a3
    q[56] = 0x748f82ee5defb2fc q[57] = 0x78a5636f43172f60 q[58] = 0x84c87814a1f0ab72 q[59] = 0x8cc702081a6439ec
    q[60] = 0x90befffa23631e28 q[61] = 0xa4506cebde82bde9 q[62] = 0xbef9a3f7b2c67915 q[63] = 0xc67178f2e372532b
    q[64] = 0xca273eceea26619c q[65] = 0xd186b8c721c0c207 q[66] = 0xeada7dd6cde0eb1e q[67] = 0xf57d4f7fee6ed178
    q[68] = 0x6f067aa72176fba q[69] = 0xa637dc5a2c898a6 q[70] = 0x113f9804bef90dae q[71] = 0x1b710b35131c471b
    q[72] = 0x28db77f523047d84 q[73] = 0x32caab7b40c72493 q[74] = 0x3c9ebe0a15c9bebc q[75] = 0x431d67c49c100d4c
    q[76] = 0x4cc5d4becb3e42b6 q[77] = 0x597f299cfc657e2a q[78] = 0x5fcb6fab3ad6faec q[79] = 0x6c44198c4a475817
    _sandiK256 = alamat(k)
    _sandiK512 = alamat(q)
    kembali 0
}

// keadaan hash: h = 8 kata, w = ruang kerja. Satu blok 64 byte
tak_aman fungsi _sandiBlok256(penunjuk<angka32> h, penunjuk<angka8> p, penunjuk<angka32> w) {
    penunjuk<angka32> k = _sandiK256
    angka64 i = 0
    selama i < 16 {
        w[i] = angka32(bitOR(bitOR(bitKiri(p[0], 24), bitKiri(p[1], 16)), bitOR(bitKiri(p[2], 8), p[3])))
        p = p + 4
        i += 1
    }
    angka32 x = 0
    angka32 y = 0
    selama i < 64 {
        x = w[i - 15]
        y = w[i - 2]
        x = bitXOR(bitXOR(bitOR(bitKanan(x, 7), bitKiri(x, 25)), bitOR(bitKanan(x, 18), bitKiri(x, 14))), bitKanan(x, 3))
        y = bitXOR(bitXOR(bitOR(bitKanan(y, 17), bitKiri(y, 15)), bitOR(bitKanan(y, 19), bitKiri(y, 13))), bitKanan(y, 10))
        w[i] = angka32(w[i - 16] + x + w[i - 7] + y)
        i += 1
    }
    angka32 a = h[0]
    angka32 b = h[1]
    angka32 c = h[2]
    angka32 d = h[3]
    angka32 e_ = h[4]
    angka32 f = h[5]
    angka32 g = h[6]
    angka32 t = h[7]
    i = 0
    selama i < 64 {
        x = bitXOR(bitXOR(bitOR(bitKanan(e_, 6), bitKiri(e_, 26)), bitOR(bitKanan(e_, 11), bitKiri(e_, 21))), bitOR(bitKanan(e_, 25), bitKiri(e_, 7)))
        x = t + x + bitXOR(g, bitAND(e_, bitXOR(f, g))) + k[i] + w[i]
        y = bitXOR(bitXOR(bitOR(bitKanan(a, 2), bitKiri(a, 30)), bitOR(bitKanan(a, 13), bitKiri(a, 19))), bitOR(bitKanan(a, 22), bitKiri(a, 10)))
        y = y + bitOR(bitAND(a, b), bitAND(c, bitOR(a, b)))
        t = g
        g = f
        f = e_
        e_ = d + x
        d = c
        c = b
        b = a
        a = x + y
        i += 1
    }
    h[0] = angka32(h[0] + a)
    h[1] = angka32(h[1] + b)
    h[2] = angka32(h[2] + c)
    h[3] = angka32(h[3] + d)
    h[4] = angka32(h[4] + e_)
    h[5] = angka32(h[5] + f)
    h[6] = angka32(h[6] + g)
    h[7] = angka32(h[7] + t)
    kembali 0
}

// satu blok 128 byte untuk SHA-384 dan SHA-512
tak_aman fungsi _sandiBlok512(penunjuk<angka64> h, penunjuk<angka8> p, penunjuk<angka64> w) {
    penunjuk<angka64> k = _sandiK512
    angka64 i = 0
    angka64 j = 0
    angka64 x = 0
    angka64 y = 0
    selama i < 16 {
        x = 0
        j = 0
        selama j < 8 {
            x = bitOR(bitKiri(x, 8), p[j])
            j += 1
        }
        w[i] = x
        p = p + 8
        i += 1
    }
    selama i < 80 {
        x = w[i - 15]
        y = w[i - 2]
        x = bitXOR(bitXOR(bitOR(bitKiri(x, 63), bitAND(bitKanan(x, 1), 0x7fffffffffffffff)), bitOR(bitKiri(x, 56), bitAND(bitKanan(x, 8), 0xffffffffffffff))), bitAND(bitKanan(x, 7), 0x1ffffffffffffff))
        y = bitXOR(bitXOR(bitOR(bitKiri(y, 45), bitAND(bitKanan(y, 19), 0x1fffffffffff)), bitOR(bitKiri(y, 3), bitAND(bitKanan(y, 61), 0x7))), bitAND(bitKanan(y, 6), 0x3ffffffffffffff))
        w[i] = w[i - 16] + x + w[i - 7] + y
        i += 1
    }
    angka64 a = h[0]
    angka64 b = h[1]
    angka64 c = h[2]
    angka64 d = h[3]
    angka64 e_ = h[4]
    angka64 f = h[5]
    angka64 g = h[6]
    angka64 t = h[7]
    i = 0
    selama i < 80 {
        x = bitXOR(bitXOR(bitOR(bitKiri(e_, 50), bitAND(bitKanan(e_, 14), 0x3ffffffffffff)), bitOR(bitKiri(e_, 46), bitAND(bitKanan(e_, 18), 0x3fffffffffff))), bitOR(bitKiri(e_, 23), bitAND(bitKanan(e_, 41), 0x7fffff)))
        x = t + x + bitXOR(g, bitAND(e_, bitXOR(f, g))) + k[i] + w[i]
        y = bitXOR(bitXOR(bitOR(bitKiri(a, 36), bitAND(bitKanan(a, 28), 0xfffffffff)), bitOR(bitKiri(a, 30), bitAND(bitKanan(a, 34), 0x3fffffff))), bitOR(bitKiri(a, 25), bitAND(bitKanan(a, 39), 0x1ffffff)))
        y = y + bitOR(bitAND(a, b), bitAND(c, bitOR(a, b)))
        t = g
        g = f
        f = e_
        e_ = d + x
        d = c
        c = b
        b = a
        a = x + y
        i += 1
    }
    h[0] = h[0] + a
    h[1] = h[1] + b
    h[2] = h[2] + c
    h[3] = h[3] + d
    h[4] = h[4] + e_
    h[5] = h[5] + f
    h[6] = h[6] + g
    h[7] = h[7] + t
    kembali 0
}

tak_aman fungsi _sandiAwal(penunjuk<angka64> s, angka64 bit_) {
    penunjuk<angka32> h = alamat(s)
    jika bit_ == 256 maka
        h[0] = 0x6a09e667     h[1] = 0xbb67ae85     h[2] = 0x3c6ef372     h[3] = 0xa54ff53a
        h[4] = 0x510e527f     h[5] = 0x9b05688c     h[6] = 0x1f83d9ab     h[7] = 0x5be0cd19
    akhir
    jika bit_ == 384 maka
        s[0] = 0xcbbb9d5dc1059ed8     s[1] = 0x629a292a367cd507     s[2] = 0x9159015a3070dd17     s[3] = 0x152fecd8f70e5939
        s[4] = 0x67332667ffc00b31     s[5] = 0x8eb44a8768581511     s[6] = 0xdb0c2e0d64f98fa7     s[7] = 0x47b5481dbefa4fa4
    akhir
    jika bit_ == 512 maka
        s[0] = 0x6a09e667f3bcc908     s[1] = 0xbb67ae8584caa73b     s[2] = 0x3c6ef372fe94f82b     s[3] = 0xa54ff53a5f1d36f1
        s[4] = 0x510e527fade682d1     s[5] = 0x9b05688c2b3e6c1f     s[6] = 0x1f83d9abfb41bd6b     s[7] = 0x5be0cd19137e2179
    akhir
    kembali 0
}

// Konteks: 0..63 keadaan, 64..191 sisa yang belum genap satu blok, 192..831 ruang kerja,
// lalu di elemen angka64 ke 104: jumlah sisa, 105: jumlah byte, 106: jenis (256/384/512)
tak_aman fungsi _sandiBuka(angka64 bit_) -> penunjuk<angka64> {
    _sandiSiapkan()
    penunjuk<angka64> s = alokasi(864)
    _sandiAwal(s, bit_)
    s[106] = bit_
    kembali s
}

tak_aman fungsi _sandiBlok(penunjuk<angka64> s, penunjuk<angka8> p) {
    jika s[106] == 256 maka kembali _sandiBlok256(alamat(s), p, alamat(s + 24)) akhir
    kembali _sandiBlok512(s, p, s + 24)
}

tak_aman fungsi _sandiMasuk(penunjuk<angka64> s, penunjuk<angka8> p, angka64 n) {
    angka64 blok = 128
    jika s[106] == 256 maka blok = 64 akhir
    penunjuk<angka8> sisa = alamat(s + 8)
    angka64 ada_ = s[104]
    angka64 i = 0
    s[105] = s[105] + n
    jika ada_ > 0 maka
        selama i < n dan ada_ < blok {
            sisa[ada_] = p[i]
            ada_ += 1
            i += 1
        }
        jika ada_ == blok maka
            _sandiBlok(s, sisa)
            ada_ = 0
        akhir
    akhir
    selama n - i >= blok {
        _sandiBlok(s, p + i)
        i += blok
    }
    selama i < n {
        sisa[ada_] = p[i]
        ada_ += 1
        i += 1
    }
    s[104] = ada_
    kembali 0
}

// tutup hash dan tulis hasilnya ke keluar_
tak_aman fungsi _sandiSelesai(penunjuk<angka64> s, penunjuk<angka8> keluar_) {
    angka64 blok = 128
    angka64 ekor = 16
    angka64 lebar = 8
    jika s[106] == 256 maka
        blok = 64
        ekor = 8
        lebar = 4
    akhir
    penunjuk<angka8> sisa = alamat(s + 8)
    angka64 n = s[104]
    angka64 bit_ = s[105] * 8
    sisa[n] = 128
    n += 1
    jika n > blok - ekor maka
        selama n < blok {
            sisa[n] = 0
            n += 1
        }
        _sandiBlok(s, sisa)
        n = 0
    akhir
    selama n < blok {
        sisa[n] = 0
        n += 1
    }
    angka64 i = 1
    selama i <= 8 {
        sisa[blok - i] = angka8(bit_)
        bit_ = bitKanan(bit_, 8)
        i += 1
    }
    _sandiBlok(s, sisa)
    penunjuk<angka32> h = alamat(s)
    angka64 v = 0
    angka64 total = s[106] / 8
    i = 0
    selama i < total {
        jika lebar == 4 maka v = h[i / 4] selain v = s[i / 8] akhir
        keluar_[i] = angka8(bitKanan(v, (lebar - 1 - i % lebar) * 8))
        i += 1
    }
    kembali 0
}

// salin data (teks atau larik byte) ke memori sendiri; jumlah bytenya ditaruh di _sandiN
angka64 _sandiN = 0

tak_aman fungsi _sandiData(data) -> penunjuk<angka8> {
    jika tipe(data) == "larik" maka
        angka64 n = panjang(data)
        penunjuk<angka8> p = alokasi(n + 1)
        angka64 i = 0
        untuk x dalam data {
            p[i] = x
            i += 1
        }
        _sandiN = n
        kembali p
    akhir
    teks s = "" + data
    angka64 m = panjang(s)
    penunjuk<angka8> q = alokasi(m + 1)
    penunjuk<angka8> asal = alamat(s)
    angka64 j = 0
    selama j < m {
        q[j] = asal[j]
        j += 1
    }
    _sandiN = m
    kembali q
}

tak_aman fungsi _sandiHeks(penunjuk<angka8> p, angka64 n) {
    penunjuk<angka8> digit = alamat("0123456789abcdef")
    penunjuk<angka8> q = alokasi(n * 2 + 1)
    angka64 i = 0
    selama i < n {
        q[i * 2] = digit[bitKanan(p[i], 4)]
        q[i * 2 + 1] = digit[bitAND(p[i], 15)]
        i += 1
    }
    teks h = bungkusTeks(q, n * 2)
    bebas(q)
    kembali h
}

fungsi _sandiHash(data, bit_) {
    mentah {
        penunjuk<angka8> p = _sandiData(data)
        penunjuk<angka64> s = _sandiBuka(bit_)
        penunjuk<angka8> h = alokasi(64)
        _sandiMasuk(s, p, _sandiN)
        _sandiSelesai(s, h)
        teks hasil = _sandiHeks(h, s[106] / 8)
        bebas(p)
        bebas(s)
        bebas(h)
        kembali hasil
    }
}

fungsi sandiSha256(data) {
    kembali _sandiHash(data, 256)
}

fungsi sandiSha384(data) {
    kembali _sandiHash(data, 384)
}

fungsi sandiSha512(data) {
    kembali _sandiHash(data, 512)
}

fungsi sandiSha256Berkas(path) {
    // dibaca sepotong demi sepotong, jadi berkas besar tidak memenuhi memori
    mentah {
        angka64 fd = syscall(2, path, 0, 0)
        jika fd < 0 maka lempar("sandiSha256Berkas(): tidak bisa membuka '" + path + "'") akhir
        penunjuk<angka8> buf = alokasi(65536)
        penunjuk<angka64> s = _sandiBuka(256)
        angka64 n = 1
        selama n > 0 {
            n = syscall(0, fd, buf, 65536)
            jika n > 0 maka _sandiMasuk(s, buf, n) akhir
        }
        syscall(3, fd)
        penunjuk<angka8> h = alokasi(32)
        _sandiSelesai(s, h)
        teks hasil = _sandiHeks(h, 32)
        bebas(buf)
        bebas(s)
        bebas(h)
        jika n < 0 maka lempar("sandiSha256Berkas(): gagal membaca '" + path + "'") akhir
        kembali hasil
    }
}

// HMAC

// isi blok kunci yang sudah di-XOR dengan nilai b
tak_aman fungsi _sandiKunciHmac(penunjuk<angka8> kunci, angka64 n, angka64 bit_, angka64 b) -> penunjuk<angka64> {
    angka64 blok = 128
    jika bit_ == 256 maka blok = 64 akhir
    penunjuk<angka8> k = alokasi(128)
    angka64 i = 0
    jika n > blok maka
        penunjuk<angka64> t = _sandiBuka(bit_)
        _sandiMasuk(t, kunci, n)
        _sandiSelesai(t, k)
        bebas(t)
    selain
        selama i < n {
            k[i] = kunci[i]
            i += 1
        }
    akhir
    i = 0
    selama i < blok {
        k[i] = angka8(bitXOR(k[i], b))
        i += 1
    }
    penunjuk<angka64> s = _sandiBuka(bit_)
    _sandiMasuk(s, k, blok)
    bebas(k)
    kembali s
}

fungsi sandiHmac(kunci, data, bit_) {
    // bit_ boleh dikosongkan (256), atau 384 dan 512
    jika bit_ == kosong maka bit_ = 256 akhir
    jika bit_ != 256 dan bit_ != 384 dan bit_ != 512 maka lempar("sandiHmac(): ukuran harus 256, 384, atau 512") akhir
    mentah {
        penunjuk<angka8> k = _sandiData(kunci)
        angka64 nk = _sandiN
        penunjuk<angka8> d = _sandiData(data)
        angka64 nd = _sandiN
        penunjuk<angka8> h = alokasi(64)
        penunjuk<angka64> dalam_ = _sandiKunciHmac(k, nk, bit_, 54)
        penunjuk<angka64> luar = _sandiKunciHmac(k, nk, bit_, 92)
        _sandiMasuk(dalam_, d, nd)
        _sandiSelesai(dalam_, h)
        _sandiMasuk(luar, h, luar[106] / 8)
        _sandiSelesai(luar, h)
        teks hasil = _sandiHeks(h, luar[106] / 8)
        bebas(k)
        bebas(d)
        bebas(h)
        bebas(dalam_)
        bebas(luar)
        kembali hasil
    }
}

fungsi sandiSama(a, b) {
    // membandingkan dua teks rahasia tanpa membocorkan posisi beda pertama lewat lama waktunya
    jika tipe(a) != "teks" atau tipe(b) != "teks" maka kembali salah akhir
    jika panjang(a) != panjang(b) maka kembali salah akhir
    mentah {
        penunjuk<angka8> p = alamat(a)
        penunjuk<angka8> q = alamat(b)
        angka64 n = panjang(a)
        angka64 beda = 0
        angka64 i = 0
        selama i < n {
            beda = bitOR(beda, bitXOR(p[i], q[i]))
            i += 1
        }
        kembali beda == 0
    }
}

// angka acak dari kernel

tak_aman fungsi _sandiAcak(angka64 n) -> penunjuk<angka8> {
    penunjuk<angka8> p = alokasi(n + 1)
    angka64 dapat = 0
    selama dapat < n {
        angka64 r = syscall(318, p + dapat, n - dapat, 0)
        jika r == 0 - 4 maka r = 0 akhir
        jika r < 0 maka lempar("gagal mengambil angka acak dari sistem") akhir
        dapat += r
    }
    kembali p
}

fungsi _sandiCekJumlah(n, nama) {
    jika tipe(n) != "angka" maka lempar(nama + " butuh jumlah byte") akhir
    jika n < 1 atau n > 1048576 atau n != lantai(n) maka lempar(nama + ": jumlah byte harus 1 sampai 1048576") akhir
}

fungsi sandiAcakByte(n) {
    // larik n byte yang tidak bisa ditebak
    _sandiCekJumlah(n, "sandiAcakByte()")
    mentah {
        penunjuk<angka8> p = _sandiAcak(n)
        larik h = bungkusLarik(p, n)
        bebas(p)
        kembali h
    }
}

fungsi sandiToken(n) {
    // teks acak aman untuk URL, dari n byte (bawaan 32)
    jika n == kosong maka n = 32 akhir
    _sandiCekJumlah(n, "sandiToken()")
    kembali sandiBase64(sandiAcakByte(n), "url")
}

fungsi sandiAcakBulat(bawah, atas) {
    // bilangan bulat acak dari bawah sampai atas, semuanya berpeluang sama
    angka rentang = atas - bawah + 1
    jika bawah != lantai(bawah) atau atas != lantai(atas) atau rentang < 1 atau rentang > 4294967296 maka
        lempar("sandiAcakBulat(): butuh dua bilangan bulat, bawah <= atas, selisih di bawah 2^32")
    akhir
    // buang nilai di ekor supaya sisa pembagiannya tidak berat sebelah
    angka batas = 4294967296 - 4294967296 % rentang
    angka x = batas
    selama x >= batas {
        larik b = sandiAcakByte(4)
        x = b[0] * 16777216 + b[1] * 65536 + b[2] * 256 + b[3]
    }
    kembali bawah + x % rentang
}

// base64

fungsi sandiBase64(data, jenis) {
    // jenis "url" memakai - dan _ tanpa pengisi =
    teks abjad = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
    angka url = 0
    jika jenis == "url" maka
        abjad = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_"
        url = 1
    akhir
    mentah {
        penunjuk<angka8> p = _sandiData(data)
        angka64 n = _sandiN
        penunjuk<angka8> q = alokasi((n + 2) / 3 * 4 + 1)
        penunjuk<angka8> t = alamat(abjad)
        angka64 i = 0
        angka64 o = 0
        angka64 v = 0
        selama i < n {
            // memori dari _sandiData selalu punya byte nol cadangan di ujung
            v = bitKiri(p[i], 16)
            jika i + 1 < n maka v += bitKiri(p[i + 1], 8) akhir
            jika i + 2 < n maka v += p[i + 2] akhir
            q[o] = t[bitKanan(v, 18)]
            q[o + 1] = t[bitAND(bitKanan(v, 12), 63)]
            q[o + 2] = t[bitAND(bitKanan(v, 6), 63)]
            q[o + 3] = t[bitAND(v, 63)]
            o += 4
            i += 3
        }
        angka64 lebih = i - n
        angka64 kurang = lebih
        jika url == 1 maka o -= lebih selain
            selama kurang > 0 {
                q[o - kurang] = 61
                kurang -= 1
            }
        akhir
        teks h = bungkusTeks(q, o)
        bebas(p)
        bebas(q)
        kembali h
    }
}

fungsi _sandiDariBase64(s, sebagaiTeks) {
    jika tipe(s) != "teks" maka lempar("sandiDariBase64() butuh teks") akhir
    teks sebab = ""
    milik hasil = kosong
    mentah {
        penunjuk<angka8> p = alamat(s)
        angka64 n = panjang(s)
        selama n > 0 dan p[n - 1] == 61 { n -= 1 }
        angka64 total = panjang(s)
        penunjuk<angka8> q = alokasi(n + 4)
        angka64 i = 0
        angka64 o = 0
        angka64 v = 0
        angka64 bit_ = 0
        angka64 c = 0
        jika n % 4 == 1 atau (total != n dan (total % 4 != 0 atau total - n > 2)) maka sebab = "panjangnya tidak pas" akhir
        selama i < n dan sebab == "" {
            c = p[i]
            angka64 d = 0 - 1
            jika c >= 65 dan c <= 90 maka d = c - 65 akhir
            jika c >= 97 dan c <= 122 maka d = c - 71 akhir
            jika c >= 48 dan c <= 57 maka d = c + 4 akhir
            jika c == 43 atau c == 45 maka d = 62 akhir
            jika c == 47 atau c == 95 maka d = 63 akhir
            jika d < 0 maka
                sebab = "ada karakter yang tidak dikenal"
            selain
                v = bitAND(v, 63) * 64 + d
                bit_ += 6
                jika bit_ >= 8 maka
                    bit_ -= 8
                    q[o] = angka8(bitKanan(v, bit_))
                    jika sebagaiTeks == 1 maka
                        jika q[o] == 0 maka sebab = "isinya biner, pakai sandiDariBase64Byte()" akhir
                    akhir
                    o += 1
                akhir
            akhir
            i += 1
        }
        // bit sisa harus nol supaya satu data hanya punya satu bentuk base64
        jika sebab == "" dan bitAND(v, bitKiri(1, bit_) - 1) != 0 maka sebab = "bit sisanya tidak nol" akhir
        jika sebab == "" maka
            jika sebagaiTeks == 1 maka hasil = bungkusTeks(q, o) selain hasil = bungkusLarik(q, o) akhir
        akhir
        bebas(q)
    }
    jika sebab != "" maka lempar("base64 tidak sah: " + sebab) akhir
    kembali hasil
}

fungsi sandiDariBase64(s) {
    // menerima bentuk biasa maupun url
    kembali _sandiDariBase64(s, 1)
}

fungsi sandiDariBase64Byte(s) {
    kembali _sandiDariBase64(s, 0)
}

// password: PBKDF2-HMAC-SHA256

fungsi _sandiPbkdf2(kata, garam, putaran) {
    // 32 byte pertama, heksadesimal. garam berupa larik byte
    larik g = salin(garam)
    untuk x dalam [0, 0, 0, 1] { g = tambah(g, x) }
    mentah {
        penunjuk<angka8> k = _sandiData(kata)
        angka64 nk = _sandiN
        penunjuk<angka8> d = _sandiData(g)
        angka64 nd = _sandiN
        penunjuk<angka64> dalam_ = _sandiKunciHmac(k, nk, 256, 54)
        penunjuk<angka64> luar = _sandiKunciHmac(k, nk, 256, 92)
        // keadaan setelah blok kunci disimpan, jadi tiap putaran cukup dua blok
        penunjuk<angka32> hd = alamat(dalam_)
        penunjuk<angka32> hl = alamat(luar)
        penunjuk<angka32> ad = alokasi(32)
        penunjuk<angka32> al = alokasi(32)
        angka64 i = 0
        selama i < 8 {
            ad[i] = hd[i]
            al[i] = hl[i]
            i += 1
        }
        penunjuk<angka8> b = alokasi(64)
        _sandiMasuk(dalam_, d, nd)
        _sandiSelesai(dalam_, b)
        _sandiMasuk(luar, b, 32)
        _sandiSelesai(luar, b)
        // b sekarang U1; ekor blok berikutnya selalu sama: 0x80 lalu panjang 96 byte
        b[32] = 128
        b[62] = 3
        b[63] = 0
        penunjuk<angka8> hasil = alokasi(32)
        i = 0
        selama i < 32 {
            hasil[i] = b[i]
            i += 1
        }
        penunjuk<angka32> w = alokasi(256)
        angka64 r = 1
        angka64 n = putaran
        selama r < n {
            i = 0
            selama i < 8 {
                hd[i] = ad[i]
                hl[i] = al[i]
                i += 1
            }
            _sandiBlok256(hd, b, w)
            _sandiTulis32(hd, b)
            _sandiBlok256(hl, b, w)
            _sandiTulis32(hl, b)
            penunjuk<angka64> a1 = alamat(hasil)
            penunjuk<angka64> b1 = alamat(b)
            a1[0] = bitXOR(a1[0], b1[0])
            a1[1] = bitXOR(a1[1], b1[1])
            a1[2] = bitXOR(a1[2], b1[2])
            a1[3] = bitXOR(a1[3], b1[3])
            r += 1
        }
        teks h = _sandiHeks(hasil, 32)
        bebas(k)
        bebas(d)
        bebas(dalam_)
        bebas(luar)
        bebas(ad)
        bebas(al)
        bebas(b)
        bebas(w)
        bebas(hasil)
        kembali h
    }
}

// delapan kata -> 32 byte, byte terbesar dulu
tak_aman fungsi _sandiTulis32(penunjuk<angka32> h, penunjuk<angka8> b) {
    angka64 i = 0
    angka32 x = 0
    selama i < 8 {
        x = h[i]
        b[0] = angka8(bitKanan(x, 24))
        b[1] = angka8(bitKanan(x, 16))
        b[2] = angka8(bitKanan(x, 8))
        b[3] = angka8(x)
        b = b + 4
        i += 1
    }
    kembali 0
}

fungsi sandiHashKata(kata, putaran) {
    // hasilnya memuat putaran dan garam, jadi simpan utuh di basis data. Bawaan 600000 putaran
    jika tipe(kata) != "teks" maka lempar("sandiHashKata() butuh teks") akhir
    jika putaran == kosong maka putaran = 600000 akhir
    jika putaran < 1000 atau putaran > 100000000 atau putaran != lantai(putaran) maka lempar("sandiHashKata(): putaran harus 1000 sampai 100 juta") akhir
    larik garam = sandiAcakByte(16)
    kembali "pbkdf2-sha256$" + putaran + "$" + sandiBase64(garam) + "$" + _sandiPbkdf2(kata, garam, putaran)
}

fungsi sandiCocokKata(kata, hash) {
    // benar bila kata sama dengan yang dulu dipakai di sandiHashKata()
    jika tipe(kata) != "teks" atau tipe(hash) != "teks" maka kembali salah akhir
    larik b = pisah(hash, "$")
    jika panjang(b) != 4 maka lempar("sandiCocokKata(): bentuk hash tidak dikenal") akhir
    jika b[0] != "pbkdf2-sha256" atau tidak regexCocok(b[1], "^[0-9]{4,9}$") maka
        lempar("sandiCocokKata(): bentuk hash tidak dikenal")
    akhir
    // hash dari basis data bisa diubah orang: 999 juta putaran membuat server sibuk menit-an
    jika teksAngka(b[1]) < 1000 atau teksAngka(b[1]) > 100000000 maka lempar("sandiCocokKata(): jumlah putaran di luar 1000 sampai 100 juta") akhir
    kembali sandiSama(_sandiPbkdf2(kata, sandiDariBase64Byte(b[2]), teksAngka(b[1])), b[3])
}

// SHA-3 dan SHAKE (FIPS 202)

// tabel konstanta ronde dan rotasi Keccak, diisi sekali
angka64 _sandiRC = 0
angka64 _sandiRot = 0

tak_aman fungsi _sandiKeccakSiapkan() {
    jika _sandiRC != 0 maka kembali 0 akhir
    penunjuk<angka64> rc = alokasi(192)
    rc[0] = 0x1 rc[1] = 0x8082 rc[2] = 0x800000000000808a rc[3] = 0x8000000080008000
    rc[4] = 0x808b rc[5] = 0x80000001 rc[6] = 0x8000000080008081 rc[7] = 0x8000000000008009
    rc[8] = 0x8a rc[9] = 0x88 rc[10] = 0x80008009 rc[11] = 0x8000000a
    rc[12] = 0x8000808b rc[13] = 0x800000000000008b rc[14] = 0x8000000000008089 rc[15] = 0x8000000000008003
    rc[16] = 0x8000000000008002 rc[17] = 0x8000000000000080 rc[18] = 0x800a rc[19] = 0x800000008000000a
    rc[20] = 0x8000000080008081 rc[21] = 0x8000000000008080 rc[22] = 0x80000001 rc[23] = 0x8000000080008008
    // rotasi per lajur, urutan x + 5y
    penunjuk<angka64> r = alokasi(200)
    r[0] = 0 r[1] = 1 r[2] = 62 r[3] = 28 r[4] = 27
    r[5] = 36 r[6] = 44 r[7] = 6 r[8] = 55 r[9] = 20
    r[10] = 3 r[11] = 10 r[12] = 43 r[13] = 25 r[14] = 39
    r[15] = 41 r[16] = 45 r[17] = 15 r[18] = 21 r[19] = 8
    r[20] = 18 r[21] = 2 r[22] = 61 r[23] = 56 r[24] = 14
    _sandiRC = alamat(rc)
    _sandiRot = alamat(r)
    kembali 0
}

tak_aman fungsi _sandiRotKiri(angka64 x, angka64 n) -> angka64 {
    jika n == 0 maka kembali x akhir
    kembali bitOR(bitKiri(x, n), bitAND(bitKanan(x, 64 - n), bitKiri(1, n) - 1))
}

// Keccak-f[1600] pada 25 lajur a; t = ruang kerja 30 lajur
tak_aman fungsi _sandiKeccakF(penunjuk<angka64> a, penunjuk<angka64> t) {
    penunjuk<angka64> rc = _sandiRC
    penunjuk<angka64> rot = _sandiRot
    penunjuk<angka64> c = t + 25
    angka64 ronde = 0
    angka64 x = 0
    angka64 y = 0
    angka64 i = 0
    selama ronde < 24 {
        // theta
        x = 0
        selama x < 5 {
            c[x] = bitXOR(bitXOR(bitXOR(a[x], a[x + 5]), bitXOR(a[x + 10], a[x + 15])), a[x + 20])
            x += 1
        }
        x = 0
        selama x < 5 {
            angka64 d = bitXOR(c[(x + 4) % 5], _sandiRotKiri(c[(x + 1) % 5], 1))
            y = 0
            selama y < 25 {
                a[x + y] = bitXOR(a[x + y], d)
                y += 5
            }
            x += 1
        }
        // rho dan pi: B[y, 2x+3y] = rot(A[x, y])
        y = 0
        selama y < 5 {
            x = 0
            selama x < 5 {
                i = x + 5 * y
                t[y + 5 * ((2 * x + 3 * y) % 5)] = _sandiRotKiri(a[i], rot[i])
                x += 1
            }
            y += 1
        }
        // chi
        y = 0
        selama y < 25 {
            x = 0
            selama x < 5 {
                a[x + y] = bitXOR(t[x + y], bitAND(bitNOT(t[(x + 1) % 5 + y]), t[(x + 2) % 5 + y]))
                x += 1
            }
            y += 5
        }
        // iota
        a[0] = bitXOR(a[0], rc[ronde])
        ronde += 1
    }
    kembali 0
}

// spons Keccak: serap n byte p dengan laju dan akhiran (0x06 SHA-3, 0x1f SHAKE), peras m byte ke keluar_
tak_aman fungsi _sandiSpons(penunjuk<angka8> p, angka64 n, angka64 laju, angka64 akhiran, penunjuk<angka8> keluar_, angka64 m) {
    _sandiKeccakSiapkan()
    penunjuk<angka64> a = alokasi(440)
    penunjuk<angka64> t = a + 25
    penunjuk<angka8> s = alamat(a)
    angka64 i = 0
    selama i < 200 {
        s[i] = 0
        i += 1
    }
    angka64 j = 0
    selama n - j >= laju {
        i = 0
        selama i < laju {
            s[i] = bitXOR(s[i], p[j + i])
            i += 1
        }
        _sandiKeccakF(a, t)
        j += laju
    }
    i = 0
    selama j < n {
        s[i] = bitXOR(s[i], p[j])
        i += 1
        j += 1
    }
    s[i] = bitXOR(s[i], akhiran)
    s[laju - 1] = bitXOR(s[laju - 1], 128)
    _sandiKeccakF(a, t)
    j = 0
    selama j < m {
        i = 0
        selama i < laju dan j < m {
            keluar_[j] = s[i]
            i += 1
            j += 1
        }
        jika j < m maka _sandiKeccakF(a, t) akhir
    }
    bebas(a)
    kembali 0
}

fungsi _sandiKeccak(data, laju, akhiran, m) {
    // data teks atau larik byte, hasil larik m byte
    mentah {
        penunjuk<angka8> p = _sandiData(data)
        penunjuk<angka8> h = alokasi(m + 1)
        _sandiSpons(p, _sandiN, laju, akhiran, h, m)
        larik hasil = bungkusLarik(h, m)
        bebas(p)
        bebas(h)
        kembali hasil
    }
}

fungsi _sandiHeksLarik(b) {
    teks digit = "0123456789abcdef"
    larik bagian = []
    untuk x dalam b { bagian = _dorong(bagian, karakter(digit, lantai(x / 16)) + karakter(digit, x % 16)) }
    kembali gabungTeks(bagian, "")
}

fungsi sandiSha3(data, bit_) {
    // SHA3-256 (bawaan), SHA3-384, atau SHA3-512 sebagai teks heksadesimal
    jika bit_ == kosong maka bit_ = 256 akhir
    jika bit_ != 256 dan bit_ != 384 dan bit_ != 512 maka lempar("sandiSha3(): bit harus 256, 384, atau 512") akhir
    kembali _sandiHeksLarik(_sandiKeccak(data, 200 - bit_ / 4, 6, bit_ / 8))
}

fungsi sandiShake(data, jenis, n) {
    // SHAKE128 atau SHAKE256: keluaran n byte sebagai larik byte
    jika jenis != 128 dan jenis != 256 maka lempar("sandiShake(): jenis harus 128 atau 256") akhir
    _sandiCekJumlah(n, "sandiShake()")
    kembali _sandiKeccak(data, 200 - jenis / 4, 31, n)
}

// ML-KEM-768 (FIPS 203)
//
// Pertukaran kunci pasca-quantum. Penerima membuat pasangan kunci; pengirim "membungkus" rahasia 32 byte untuk
// kunci publik itu; hanya pemilik kunci rahasia yang bisa "membuka" bungkusnya. Semua kunci dan bungkus berupa larik byte.
//   milik k = sandiMlkemKunci()           // [publik 1184 byte, rahasia 2400 byte]
//   milik b = sandiMlkemBungkus(k[0])     // [rahasia bersama 32 byte, bungkus 1088 byte]
//   larik r = sandiMlkemBuka(k[1], b[1])  // sama dengan b[0]

angka _MLKEM_Q = 3329
larik _mlkemZeta = []
larik _mlkemGamma = []

// Aritmetika mod q tanpa instruksi bagi dan tanpa cabang yang bergantung pada nilai rahasia: lama instruksi
// bagi bisa bergantung pada isinya dan membocorkan kunci lewat waktu (celah KyberSlash, 2024). Barrett:
// floor(x / q) ditaksir dengan x * floor(2^40 / q) >> 40 (paling kurang 1), lalu dibetulkan tanpa cabang.
// Berlaku untuk 0 <= x < 2^31.
fungsi _mlkemRed(x) {
    angka r = x - bitKanan(x * 330282856, 40) * 3329 - 3329
    kembali r + bitAND(bitKanan(r, 30), 3329)
}

fungsi _mlkemBagiQ(x) {
    angka t = bitKanan(x * 330282856, 40)
    kembali t + 1 + bitKanan(x - t * 3329 - 3329, 30)
}

// x - q bila x >= q, untuk 0 <= x < 2q
fungsi _mlkemKurangQ(x) {
    angka r = x - 3329
    kembali r + bitAND(bitKanan(r, 30), 3329)
}

fungsi _mlkemSiapkan() {
    jika panjang(_mlkemZeta) > 0 maka kembali 0 akhir
    // zeta[i] = 17^BitRev7(i), gamma[i] = 17^(2*BitRev7(i)+1), semua mod q
    larik pangkat = []
    angka x = 1
    ulang 256 {
        pangkat = _dorong(pangkat, x)
        x = (x * 17) % _MLKEM_Q
    }
    larik z = []
    larik g = []
    angka i = 0
    selama i < 128 {
        angka b = 0
        angka j = 0
        selama j < 7 {
            jika bitAND(bitKanan(i, j), 1) == 1 maka b = bitOR(b, bitKiri(1, 6 - j)) akhir
            j += 1
        }
        z = _dorong(z, pangkat[b])
        g = _dorong(g, pangkat[2 * b + 1])
        i += 1
    }
    _mlkemZeta = z
    _mlkemGamma = g
    kembali 0
}

fungsi _mlkemNol() {
    larik f = []
    ulang 256 { f = _dorong(f, 0) }
    kembali f
}

fungsi _mlkemIris(b, mulai, n) {
    larik h = []
    angka i = 0
    selama i < n {
        h = _dorong(h, b[mulai + i])
        i += 1
    }
    kembali h
}

fungsi _mlkemSambung(a, b) {
    larik h = []
    untuk x dalam a { h = _dorong(h, x) }
    untuk x dalam b { h = _dorong(h, x) }
    kembali h
}

fungsi _mlkemNtt(f) {
    angka k = 1
    angka len_ = 128
    selama len_ >= 2 {
        angka mulai = 0
        selama mulai < 256 {
            angka zeta = _mlkemZeta[k]
            k += 1
            angka j = mulai
            selama j < mulai + len_ {
                angka t = _mlkemRed(zeta * f[j + len_])
                f[j + len_] = _mlkemKurangQ(f[j] + 3329 - t)
                f[j] = _mlkemKurangQ(f[j] + t)
                j += 1
            }
            mulai += 2 * len_
        }
        len_ = len_ / 2
    }
    kembali f
}

fungsi _mlkemNttBalik(f) {
    angka k = 127
    angka len_ = 2
    selama len_ <= 128 {
        angka mulai = 0
        selama mulai < 256 {
            angka zeta = _mlkemZeta[k]
            k -= 1
            angka j = mulai
            selama j < mulai + len_ {
                angka t = f[j]
                f[j] = _mlkemKurangQ(t + f[j + len_])
                f[j + len_] = _mlkemRed(zeta * (f[j + len_] + 3329 - t))
                j += 1
            }
            mulai += 2 * len_
        }
        len_ = len_ * 2
    }
    angka i = 0
    selama i < 256 {
        f[i] = _mlkemRed(f[i] * 3303)
        i += 1
    }
    kembali f
}

// h += f * g di ranah NTT
fungsi _mlkemKaliTambah(h, f, g) {
    angka i = 0
    selama i < 128 {
        angka a0 = f[2 * i]
        angka a1 = f[2 * i + 1]
        angka b0 = g[2 * i]
        angka b1 = g[2 * i + 1]
        h[2 * i] = _mlkemRed(h[2 * i] + a0 * b0 + _mlkemRed(a1 * b1) * _mlkemGamma[i])
        h[2 * i + 1] = _mlkemRed(h[2 * i + 1] + a0 * b1 + a1 * b0)
        i += 1
    }
    kembali h
}

fungsi _mlkemTambah(f, g) {
    angka i = 0
    selama i < 256 {
        f[i] = _mlkemKurangQ(f[i] + g[i])
        i += 1
    }
    kembali f
}

// SampleNTT: koefisien seragam dari SHAKE128(rho || j || i)
fungsi _mlkemSampel(rho, j, i) {
    larik masuk = _mlkemSambung(rho, [j, i])
    angka n = 504
    selama benar {
        larik b = sandiShake(masuk, 128, n)
        larik a = []
        angka p = 0
        selama panjang(a) < 256 dan p + 3 <= n {
            angka d1 = b[p] + 256 * (b[p + 1] % 16)
            angka d2 = lantai(b[p + 1] / 16) + 16 * b[p + 2]
            jika d1 < 3329 maka a = _dorong(a, d1) akhir
            jika d2 < 3329 dan panjang(a) < 256 maka a = _dorong(a, d2) akhir
            p += 3
        }
        jika panjang(a) == 256 maka kembali a akhir
        // jarang sekali kurang: keluaran SHAKE yang lebih panjang punya awalan yang sama
        n += 168
    }
}

// SamplePolyCBD dengan eta = 2 dari PRF(s, N) = SHAKE256(s || N, 128)
fungsi _mlkemCbd(s, n) {
    larik b = sandiShake(_mlkemSambung(s, [n]), 256, 128)
    larik f = []
    untuk x dalam b {
        // tiap byte memberi dua koefisien, masing-masing dari 4 bit
        angka i = 0
        selama i < 2 {
            angka v = bitAND(bitKanan(x, 4 * i), 15)
            angka a = bitAND(v, 1) + bitAND(bitKanan(v, 1), 1)
            angka c = bitAND(bitKanan(v, 2), 1) + bitAND(bitKanan(v, 3), 1)
            f = _dorong(f, _mlkemKurangQ(a - c + 3329))
            i += 1
        }
    }
    kembali f
}

// ByteEncode_d dan ByteDecode_d: koefisien d bit, bit rendah dulu
fungsi _mlkemKodekan(f, d) {
    larik h = []
    angka tampung = 0
    angka bit_ = 0
    untuk x dalam f {
        tampung = bitOR(tampung, bitKiri(x, bit_))
        bit_ += d
        selama bit_ >= 8 {
            h = _dorong(h, bitAND(tampung, 255))
            tampung = bitKanan(tampung, 8)
            bit_ -= 8
        }
    }
    kembali h
}

fungsi _mlkemUraikan(b, d) {
    larik f = []
    angka tampung = 0
    angka bit_ = 0
    angka batas = bitKiri(1, d) - 1
    untuk x dalam b {
        tampung = bitOR(tampung, bitKiri(x, bit_))
        bit_ += 8
        selama bit_ >= d {
            angka v = bitAND(tampung, batas)
            // d = 12: ByteDecode mengurangi mod q (4095 < 2q); untuk d lain v selalu di bawah q
            jika d == 12 maka v = _mlkemKurangQ(v) akhir
            f = _dorong(f, v)
            tampung = bitKanan(tampung, d)
            bit_ -= d
        }
    }
    kembali f
}

fungsi _mlkemPadat(f, d) {
    // Compress_d: round(2^d * x / q) mod 2^d
    larik h = []
    angka batas = bitKiri(1, d) - 1
    untuk x dalam f { h = _dorong(h, bitAND(_mlkemBagiQ(bitKiri(x, d) + 1664), batas)) }
    kembali h
}

fungsi _mlkemUrai(f, d) {
    // Decompress_d: round(q * y / 2^d)
    larik h = []
    angka setengah = bitKiri(1, d - 1)
    untuk y dalam f { h = _dorong(h, bitKanan(3329 * y + setengah, d)) }
    kembali h
}

fungsi _mlkemMatriks(rho) {
    // A[i][j] = SampleNTT(rho || j || i)
    larik a = []
    angka i = 0
    selama i < 3 {
        larik baris = []
        angka j = 0
        selama j < 3 {
            baris = _dorong(baris, _mlkemSampel(rho, j, i))
            j += 1
        }
        a = _dorong(a, baris)
        i += 1
    }
    kembali a
}

// K-PKE.Encrypt(ek, m, r)
fungsi _mlkemSandikan(ek, m, r) {
    larik t = []
    angka i = 0
    selama i < 3 {
        t = _dorong(t, _mlkemUraikan(_mlkemIris(ek, 384 * i, 384), 12))
        i += 1
    }
    larik a = _mlkemMatriks(_mlkemIris(ek, 1152, 32))
    larik y = []
    larik e1 = []
    angka n = 0
    ulang 3 {
        y = _dorong(y, _mlkemNtt(_mlkemCbd(r, n)))
        n += 1
    }
    ulang 3 {
        e1 = _dorong(e1, _mlkemCbd(r, n))
        n += 1
    }
    larik e2 = _mlkemCbd(r, n)
    larik c = []
    i = 0
    selama i < 3 {
        // u[i] = NTT^-1(sum_j A[j][i] * y[j]) + e1[i]
        larik u = _mlkemNol()
        angka j = 0
        selama j < 3 {
            u = _mlkemKaliTambah(u, a[j][i], y[j])
            j += 1
        }
        u = _mlkemTambah(_mlkemNttBalik(u), e1[i])
        untuk b dalam _mlkemKodekan(_mlkemPadat(u, 10), 10) { c = _dorong(c, b) }
        i += 1
    }
    larik v = _mlkemNol()
    i = 0
    selama i < 3 {
        v = _mlkemKaliTambah(v, t[i], y[i])
        i += 1
    }
    v = _mlkemTambah(_mlkemTambah(_mlkemNttBalik(v), e2), _mlkemUrai(_mlkemUraikan(m, 1), 1))
    untuk b dalam _mlkemKodekan(_mlkemPadat(v, 4), 4) { c = _dorong(c, b) }
    kembali c
}

fungsi _mlkemCekByte(b, n, nama) {
    jika tipe(b) != "larik" atau panjang(b) != n maka lempar(nama + ": harus larik " + n + " byte") akhir
    untuk x dalam b {
        jika tipe(x) != "angka" atau x < 0 atau x > 255 atau x != lantai(x) maka lempar(nama + ": isinya harus byte 0..255") akhir
    }
}

fungsi _mlkemCekPublik(ek, nama) {
    _mlkemCekByte(ek, 1184, nama)
    // pemeriksaan modulus FIPS 203: setiap koefisien harus di bawah q
    angka i = 0
    selama i < 1152 {
        jika bitOR(ek[i], bitKiri(bitAND(ek[i + 1], 15), 8)) >= 3329 atau bitOR(bitKanan(ek[i + 1], 4), bitKiri(ek[i + 2], 4)) >= 3329 maka
            lempar(nama + ": kunci publik ML-KEM tidak sah")
        akhir
        i += 3
    }
}

fungsi sandiMlkemKunciDari(benih) {
    // pasangan kunci dari benih 64 byte (d || z), untuk tes dan kunci yang diturunkan; selebihnya pakai sandiMlkemKunci()
    _mlkemCekByte(benih, 64, "sandiMlkemKunciDari()")
    _mlkemSiapkan()
    larik d = _mlkemIris(benih, 0, 32)
    larik z = _mlkemIris(benih, 32, 32)
    larik g = _sandiKeccak(_mlkemSambung(d, [3]), 72, 6, 64)
    larik rho = _mlkemIris(g, 0, 32)
    larik sigma = _mlkemIris(g, 32, 32)
    larik a = _mlkemMatriks(rho)
    larik s = []
    larik e = []
    angka n = 0
    ulang 3 {
        s = _dorong(s, _mlkemNtt(_mlkemCbd(sigma, n)))
        n += 1
    }
    ulang 3 {
        e = _dorong(e, _mlkemNtt(_mlkemCbd(sigma, n)))
        n += 1
    }
    larik ek = []
    larik dk = []
    angka i = 0
    selama i < 3 {
        larik t = _mlkemNol()
        angka j = 0
        selama j < 3 {
            t = _mlkemKaliTambah(t, a[i][j], s[j])
            j += 1
        }
        t = _mlkemTambah(t, e[i])
        untuk b dalam _mlkemKodekan(t, 12) { ek = _dorong(ek, b) }
        untuk b dalam _mlkemKodekan(s[i], 12) { dk = _dorong(dk, b) }
        i += 1
    }
    untuk b dalam rho { ek = _dorong(ek, b) }
    // dk = dk_pke || ek || H(ek) || z
    untuk b dalam ek { dk = _dorong(dk, b) }
    untuk b dalam _sandiKeccak(ek, 136, 6, 32) { dk = _dorong(dk, b) }
    untuk b dalam z { dk = _dorong(dk, b) }
    kembali [ek, dk]
}

fungsi sandiMlkemKunci() {
    // [kunci publik 1184 byte, kunci rahasia 2400 byte]; kunci publik boleh dibagikan, kunci rahasia jangan
    kembali sandiMlkemKunciDari(sandiAcakByte(64))
}

fungsi sandiMlkemBungkusDari(ek, m) {
    // sandiMlkemBungkus() dengan 32 byte acak m yang ditentukan sendiri, hanya untuk tes
    _mlkemCekPublik(ek, "sandiMlkemBungkusDari()")
    _mlkemCekByte(m, 32, "sandiMlkemBungkusDari()")
    kembali _mlkemBungkus(ek, m)
}

fungsi _mlkemBungkus(ek, m) {
    _mlkemSiapkan()
    larik g = _sandiKeccak(_mlkemSambung(m, _sandiKeccak(ek, 136, 6, 32)), 72, 6, 64)
    kembali [_mlkemIris(g, 0, 32), _mlkemSandikan(ek, m, _mlkemIris(g, 32, 32))]
}

fungsi sandiMlkemBungkus(ek) {
    // [rahasia bersama 32 byte, bungkus 1088 byte]; kirim bungkusnya ke pemilik kunci
    _mlkemCekPublik(ek, "sandiMlkemBungkus()")
    kembali _mlkemBungkus(ek, sandiAcakByte(32))
}

fungsi sandiMlkemBuka(dk, c) {
    // rahasia bersama 32 byte dari bungkus. Bungkus yang diubah orang tidak menimbulkan galat, tetapi
    // menghasilkan rahasia acak yang tidak cocok (penolakan implisit FIPS 203), jadi tidak membocorkan apa pun
    _mlkemCekByte(dk, 2400, "sandiMlkemBuka()")
    _mlkemCekByte(c, 1088, "sandiMlkemBuka()")
    _mlkemSiapkan()
    larik ek = _mlkemIris(dk, 1152, 1184)
    larik h = _mlkemIris(dk, 2336, 32)
    // pemeriksaan kunci rahasia FIPS 203: H(ek) yang tersimpan harus cocok
    jika tidak sandiSama(_sandiHeksLarik(_sandiKeccak(ek, 136, 6, 32)), _sandiHeksLarik(h)) maka lempar("sandiMlkemBuka(): kunci rahasia ML-KEM rusak") akhir
    larik z = _mlkemIris(dk, 2368, 32)
    // K-PKE.Decrypt: w = v - NTT^-1(s . NTT(u))
    larik w = _mlkemNol()
    angka i = 0
    selama i < 3 {
        larik s = _mlkemUraikan(_mlkemIris(dk, 384 * i, 384), 12)
        larik u = _mlkemNtt(_mlkemUrai(_mlkemUraikan(_mlkemIris(c, 320 * i, 320), 10), 10))
        w = _mlkemKaliTambah(w, s, u)
        i += 1
    }
    w = _mlkemNttBalik(w)
    larik v = _mlkemUrai(_mlkemUraikan(_mlkemIris(c, 960, 128), 4), 4)
    i = 0
    selama i < 256 {
        w[i] = _mlkemKurangQ(v[i] + 3329 - w[i])
        i += 1
    }
    larik m = _mlkemKodekan(_mlkemPadat(w, 1), 1)
    larik g = _sandiKeccak(_mlkemSambung(m, h), 72, 6, 64)
    larik tolak = _sandiKeccak(_mlkemSambung(z, c), 136, 31, 32)
    larik c2 = _mlkemSandikan(ek, m, _mlkemIris(g, 32, 32))
    // perbandingan waktu tetap, lalu pilih tanpa cabang yang bergantung pada isi
    angka beda = 0
    i = 0
    selama i < 1088 {
        beda = bitOR(beda, bitXOR(c[i], c2[i]))
        i += 1
    }
    angka ganti_ = bitKanan(beda + 255, 8)  // 0 bila sama, 1 bila beda
    larik k = []
    i = 0
    selama i < 32 {
        k = _dorong(k, bitXOR(g[i], bitAND(ganti_ * 255, bitXOR(g[i], tolak[i]))))
        i += 1
    }
    kembali k
}
