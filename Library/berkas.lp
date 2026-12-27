// Library/berkas.lp: berkas dan folder. Pakai dengan: pakai berkas
//
// Yang gagal melempar galat berisi path dan sebabnya, bisa ditangkap dengan coba/tangkap.

fungsi _berkasSebab(kode) {
    kode = 0 - kode
    jika kode == 1 maka kembali "tidak diizinkan" akhir
    jika kode == 2 maka kembali "tidak ada" akhir
    jika kode == 13 maka kembali "akses ditolak" akhir
    jika kode == 17 maka kembali "sudah ada" akhir
    jika kode == 18 maka kembali "beda sistem berkas" akhir
    jika kode == 20 maka kembali "bukan folder" akhir
    jika kode == 21 maka kembali "itu folder" akhir
    jika kode == 28 maka kembali "disk penuh" akhir
    jika kode == 30 maka kembali "hanya bisa dibaca" akhir
    jika kode == 39 maka kembali "folder tidak kosong" akhir
    kembali "galat sistem " + kode
}

fungsi _berkasCek(kode, aksi, path) {
    jika kode < 0 maka lempar(aksi + " '" + path + "': " + _berkasSebab(kode)) akhir
    kembali kode
}

// keterangan
fungsi _berkasStat(path) {
    teks buf = _alokasi(144)
    jika _syscall(4, path, buf) < 0 maka kembali kosong akhir
    kembali buf
}

fungsi berkasAda(path) {
    // benar untuk berkas maupun folder, termasuk berkas kosong
    kembali _syscall(21, path, 0) == 0
}

fungsi adalahFolder(path) {
    milik s = _berkasStat(path)
    jika s == kosong maka kembali salah akhir
    kembali _baca64(s, 24) % 65536 - _baca64(s, 24) % 4096 == 16384
}

fungsi berkasUkuran(path) {
    // dalam byte
    milik s = _berkasStat(path)
    jika s == kosong maka lempar("berkasUkuran '" + path + "': tidak ada") akhir
    kembali _baca64(s, 48)
}

fungsi berkasDiubah(path) {
    // detik Unix saat terakhir ditulis
    milik s = _berkasStat(path)
    jika s == kosong maka lempar("berkasDiubah '" + path + "': tidak ada") akhir
    kembali _baca64(s, 88)
}

// isi
fungsi berkasBaca(path) {
    // seperti bacaFileTeks(), tapi melempar galat bila berkas tidak ada
    angka fd = _berkasCek(_syscall(2, path, 0, 0), "berkasBaca", path)
    _syscall(3, fd)
    kembali bacaFileTeks(path)
}

fungsi berkasBaris(path) {
    // larik baris tanpa \n; baris kosong terakhir dibuang
    teks isi = berkasBaca(path)
    larik h = []
    angka n = panjang(isi)
    angka awal = 0
    angka i = 0
    selama i < n {
        jika karakter(isi, i) == "\n" maka
            h = tambah(h, potong(isi, awal, i - awal))
            awal = i + 1
        akhir
        i += 1
    }
    jika awal < n maka h = tambah(h, potong(isi, awal, n - awal)) akhir
    kembali h
}

fungsi _berkasTulis(path, isi, mode, aksi) {
    angka fd = _berkasCek(_syscall(2, path, mode, 420), aksi, path)
    angka n = panjang(isi)
    angka sudah = 0
    selama sudah < n {
        teks sisa = isi
        jika sudah > 0 maka sisa = _irisTeks(isi, sudah, n) akhir
        angka w = _syscall(1, fd, sisa, n - sudah)
        jika w < 0 maka
            _syscall(3, fd)
            _berkasCek(w, aksi, path)
        akhir
        sudah += w
    }
    _syscall(3, fd)
    kembali benar
}

fungsi berkasTulis(path, isi) {
    // menimpa isi lama
    kembali _berkasTulis(path, "" + isi, 577, "berkasTulis")
}

fungsi berkasTambah(path, isi) {
    // menambah di ujung
    kembali _berkasTulis(path, "" + isi, 1089, "berkasTambah")
}

fungsi berkasSalin(asal, tujuan) {
    // menyalin byte apa adanya, jadi aman untuk gambar dan arsip
    angka baca_ = _berkasCek(_syscall(2, asal, 0, 0), "berkasSalin", asal)
    angka tulis_ = _syscall(2, tujuan, 577, 420)
    jika tulis_ < 0 maka _syscall(3, baca_) akhir
    _berkasCek(tulis_, "berkasSalin", tujuan)
    angka n = 1
    selama n > 0 { n = _syscall(40, tulis_, baca_, 0, 1073741824) }
    _syscall(3, baca_)
    _syscall(3, tulis_)
    _berkasCek(n, "berkasSalin", asal)
    kembali benar
}

fungsi berkasPindah(asal, tujuan) {
    _berkasCek(_syscall(82, asal, tujuan), "berkasPindah", asal)
    kembali benar
}

fungsi berkasHapus(path) {
    _berkasCek(_syscall(87, path), "berkasHapus", path)
    kembali benar
}

// folder
fungsi folderIsi(path) {
    // nama isi folder, terurut, tanpa "." dan ".."
    angka fd = _berkasCek(_syscall(2, path, 65536, 0), "folderIsi", path)
    teks buf = _alokasi(32768)
    larik h = []
    angka n = _syscall(217, fd, buf, 32768)
    selama n > 0 {
        angka p = 0
        selama p < n {
            angka lebar = _baca8(buf, p + 16) + _baca8(buf, p + 17) * 256
            angka u = p + 19
            selama _baca8(buf, u) != 0 { u += 1 }
            teks nama = _irisTeks(buf, p + 19, u)
            jika nama != "." dan nama != ".." maka h = tambah(h, nama) akhir
            p += lebar
        }
        n = _syscall(217, fd, buf, 32768)
    }
    _syscall(3, fd)
    _berkasCek(n, "folderIsi", path)
    kembali _berkasUrut(h)
}

fungsi _berkasUrut(a) {
    // merge sort menurut byte
    angka n = panjang(a)
    jika n < 2 maka kembali a akhir
    angka t = lantai(n / 2)
    larik x = _berkasUrut(potongArray(a, 0, t))
    larik y = _berkasUrut(potongArray(a, t, n - t))
    larik h = []
    angka i = 0
    angka j = 0
    selama i < t dan j < n - t {
        jika _banding(x[i], y[j]) <= 0 maka
            h = tambah(h, x[i])
            i += 1
        selain
            h = tambah(h, y[j])
            j += 1
        akhir
    }
    selama i < t {
        h = tambah(h, x[i])
        i += 1
    }
    selama j < n - t {
        h = tambah(h, y[j])
        j += 1
    }
    kembali h
}

fungsi folderTelusur(path) {
    // semua berkas di dalam folder dan anak-anaknya, sebagai path lengkap
    larik h = []
    untuk nama dalam folderIsi(path) {
        teks p = pathGabung(path, nama)
        jika adalahFolder(p) maka
            untuk x dalam folderTelusur(p) { h = tambah(h, x) }
        selain
            h = tambah(h, p)
        akhir
    }
    kembali h
}

fungsi folderBuat(path) {
    // sekalian folder induknya; tidak masalah bila sudah ada
    jika path == "" atau adalahFolder(path) maka kembali benar akhir
    folderBuat(pathInduk(path))
    angka k = _syscall(83, path, 493)
    jika k == 0 - 17 dan adalahFolder(path) maka kembali benar akhir
    _berkasCek(k, "folderBuat", path)
    kembali benar
}

fungsi folderHapus(path) {
    // hanya folder kosong
    _berkasCek(_syscall(84, path), "folderHapus", path)
    kembali benar
}

// path
fungsi pathGabung(a, b) {
    jika a == "" atau mulaiDengan(b, "/") maka kembali b akhir
    jika akhiriDengan(a, "/") maka kembali a + b akhir
    kembali a + "/" + b
}

fungsi pathInduk(path) {
    // "a/b/c.txt" -> "a/b", "c.txt" -> "", "/a" -> "/"
    angka i = terakhirIndexDari(path, "/")
    jika i < 0 maka kembali "" akhir
    jika i == 0 maka
        jika panjang(path) == 1 maka kembali "" akhir
        kembali "/"
    akhir
    kembali potong(path, 0, i)
}

fungsi pathNama(path) {
    // "a/b/c.txt" -> "c.txt"
    angka i = terakhirIndexDari(path, "/")
    kembali potong(path, i + 1, panjang(path) - i - 1)
}

fungsi pathEkstensi(path) {
    // "foto.jpg" -> "jpg"; "" bila tidak ada
    teks n = pathNama(path)
    angka i = terakhirIndexDari(n, ".")
    jika i <= 0 maka kembali "" akhir
    kembali potong(n, i + 1, panjang(n) - i - 1)
}
