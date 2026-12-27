// Library/sandi.lp: hash, HMAC, base64, angka acak aman, dan hash password. Pakai dengan: pakai sandi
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
