// Compiler Loop, ditulis dengan Loop: program.lp -> biner Linux x86-64 atau ARM64, tanpa gcc, nasm, atau ld.
//
// Urutan isinya sama dengan urutan kerjanya:
//   tokenisasi dan parser      teks program menjadi pohon
//   analisis                   jenis variabel, larik yang bisa ditaruh di stack atau ditambah di tempat
//   pembuat kode biasa (cg_)   semua fitur Loop, dengan nilai bertag
//   runtime                    alokasi, GC, cetak, dan galat, ditulis sebagai assembly
//   tingkat rendah (rd_)       tipe berukuran tetap, penunjuk, mentah { }, asm { }, eksternal
//   jalur cepat (nm_)          versi kedua fungsi hitungan: angka tanpa tag, alokasi register
//   perakit (rk_)              assembly menjadi biner, sesudah yang tidak terpakai dibuang
//   perintah loopc             argumen, pesan, dan menjalankan hasilnya
pakai struktur

fungsi adalah_angka(c) {
    angka k = kodeKarakter(c)
    kembali k >= 48 dan k <= 57
}

fungsi adalah_huruf(c) {
    angka k = kodeKarakter(c)
    jika k >= 97 dan k <= 122 maka
        kembali 1
    akhir
    jika k >= 65 dan k <= 90 maka
        kembali 1
    akhir
    jika c == "_" maka
        kembali 1
    akhir
    kembali 0
}

fungsi adalah_huruf_angka(c) {
    kembali adalah_huruf(c) atau adalah_angka(c)
}

// banyaknya huruf, angka, dan garis bawah berurutan mulai pos
fungsi panjang_kata(src, pos) {
    mentah {
        penunjuk<angka8> p = alamat(src)
        angka64 awal = pos
        angka64 i = awal
        selama (p[i] >= 97 dan p[i] <= 122) atau p[i] == 95 atau (p[i] >= 48 dan p[i] <= 57) atau (p[i] >= 65 dan p[i] <= 90) { i += 1 }
        kembali i - awal
    }
}

// banyaknya spasi dan tab berurutan mulai pos
fungsi panjang_spasi(src, pos) {
    mentah {
        penunjuk<angka8> p = alamat(src)
        angka64 awal = pos
        angka64 i = awal
        selama p[i] == 32 atau p[i] == 9 { i += 1 }
        kembali i - awal
    }
}

// posisi akhir baris (atau akhir teks) mulai pos
fungsi ujung_baris(src, pos) {
    mentah {
        penunjuk<angka8> p = alamat(src)
        angka64 i = pos
        selama p[i] != 10 dan p[i] != 0 { i += 1 }
        kembali i
    }
}

fungsi adalah_spasi(c) {
    kembali c == " " atau c == "\t" atau c == "\r" atau c == "\n"
}

fungsi proses_escape(esc) {
    jika esc == "n" maka kembali "\n" akhir
    jika esc == "t" maka kembali "\t" akhir
    jika esc == "r" maka kembali "\r" akhir
    jika esc == "\"" atau esc == "\\" maka kembali esc akhir
    jika esc == "0" maka kembali "" akhir
    // escape tak dikenal (mis. \. untuk regex): backslash dipertahankan, sama dengan loop.c
    kembali "\\" + esc
}

milik KATA_KUNCI = petaDari([
    ["fungsi", "FUNGSI"], ["kembali", "KEMBALI"], ["jika", "JIKA"],
    ["maka", "MAKA"], ["selain", "SELAIN"], ["akhir", "AKHIR"],
    ["selama", "SELAMA"], ["ulang", "ULANG"], ["hentikan", "HENTIKAN"],
    ["lewati", "LEWATI"], ["untuk", "UNTUK"], ["dalam", "DALAM"],
    ["dan", "DAN"], ["atau", "ATAU"], ["tidak", "TIDAK"],
    ["benar", "BENAR"], ["salah", "SALAH"], ["cetak", "CETAK"],
    ["angka", "KW_ANGKA"], ["teks", "KW_TEKS"], ["larik", "KW_LARIK"],
    ["bool", "KW_BOOL"], ["milik", "MILIK"], ["pakai", "PAKAI"],
    ["sebagai", "SEBAGAI"], ["jalankan", "JALANKAN"], ["pilih", "PILIH"],
    ["switch", "PILIH"], ["kasus", "KASUS"], ["kelompok", "KASUS"],
    ["coba", "COBA"], ["tangkap", "TANGKAP"], ["kalau", "TANGKAP"]
])

fungsi lookup_keyword(buf) {
    teks jenis = petaAmbil(KATA_KUNCI, buf, "")
    jika jenis == "" maka kembali "IDENTIFIKASI" akhir
    kembali jenis
}

fungsi cek_op2(c, c2) {
    jika c == "|" dan c2 == ">" maka kembali "PIPA"    akhir
    jika c == "-" dan c2 == ">" maka kembali "PANAH"   akhir
    jika c == "=" dan c2 == "=" maka kembali "EQ"      akhir
    jika c == "!" dan c2 == "=" maka kembali "NEQ"     akhir
    jika c == "<" dan c2 == "=" maka kembali "LEQ"     akhir
    jika c == ">" dan c2 == "=" maka kembali "GEQ"     akhir
    jika c == "+" dan c2 == "=" maka kembali "PLUSEQ"  akhir
    jika c == "-" dan c2 == "=" maka kembali "MINUSEQ" akhir
    jika c == "*" dan c2 == "=" maka kembali "STAREQ"  akhir
    jika c == "/" dan c2 == "=" maka kembali "SLASHEQ" akhir
    kembali ""
}

fungsi baca_token_op1(c, baris) {
    jika c == "+" maka kembali ["PLUS",     "+", baris] akhir
    jika c == "-" maka kembali ["MINUS",    "-", baris] akhir
    jika c == "*" maka kembali ["BINTANG",  "*", baris] akhir
    jika c == "/" maka kembali ["SLASH",    "/", baris] akhir
    jika c == "%" maka kembali ["PERSEN",   "%", baris] akhir
    jika c == "=" maka kembali ["ASSIGN",   "=", baris] akhir
    jika c == "<" maka kembali ["LT",       "<", baris] akhir
    jika c == ">" maka kembali ["GT",       ">", baris] akhir
    jika c == "(" maka kembali ["LPAREN",   "(", baris] akhir
    jika c == ")" maka kembali ["RPAREN",   ")", baris] akhir
    jika c == "{" maka kembali ["LBRACE",   "{", baris] akhir
    jika c == "}" maka kembali ["RBRACE",   "}", baris] akhir
    jika c == "[" maka kembali ["LBRACKET", "[", baris] akhir
    jika c == "]" maka kembali ["RBRACKET", "]", baris] akhir
    jika c == "," maka kembali ["COMMA",    ",", baris] akhir
    jika c == "." maka kembali ["DOT",      ".", baris] akhir
    kembali ["UNKNOWN", c, baris]
}

fungsi token_lanjutan(tp) {
    jika tp == "ASSIGN" atau tp == "PLUSEQ" atau tp == "MINUSEQ" atau tp == "STAREQ" atau tp == "SLASHEQ" maka kembali 1 akhir
    jika tp == "DOT" atau tp == "LBRACKET" atau tp == "RPAREN" atau tp == "RBRACKET" atau tp == "COMMA" maka kembali 1 akhir
    jika tp == "RBRACE" atau tp == "EOF" atau tp == "PANAH" atau tp == "PLUS" atau tp == "BINTANG" maka kembali 1 akhir
    jika tp == "SLASH" atau tp == "PERSEN" atau tp == "EQ" atau tp == "NEQ" atau tp == "LT" maka kembali 1 akhir
    jika tp == "GT" atau tp == "LEQ" atau tp == "GEQ" atau tp == "DAN" atau tp == "ATAU" atau tp == "MAKA" maka kembali 1 akhir
    kembali 0
}

angka KC_kosong_ada = 0         // 1 bila token terakhir memakai kosong sebagai nama variabel

fungsi lunakkan_token(toks) {
    angka n = panjang(toks)
    angka kosong_var = 0
    angka k = 0
    selama k < n {
        jika toks[k][0] == "IDENTIFIKASI" dan toks[k][1] == "kosong" maka
            teks pv = ""
            jika k >= 1 maka pv = toks[k - 1][0] akhir
            teks nx = "EOF"
            jika k + 1 < n maka nx = toks[k + 1][0] akhir
            jika pv == "KW_ANGKA" atau pv == "KW_TEKS" atau pv == "KW_LARIK" atau pv == "KW_BOOL" atau pv == "MILIK" atau nx == "ASSIGN" maka
                kosong_var = 1
            akhir
        akhir
        k += 1
    }
    jika KC_kosong_paksa == 1 maka kosong_var = 1 akhir
    KC_kosong_ada = kosong_var
    larik hasil = []
    angka coba_lama = 0
    angka i = 0
    selama i < n {
        larik tk = toks[i]
        teks tp = tk[0]
        teks nilai = tk[1]
        teks nxt = "EOF"
        jika i + 1 < n maka nxt = toks[i + 1][0] akhir
        teks nxt2 = "EOF"
        jika i + 2 < n maka nxt2 = toks[i + 2][0] akhir
        teks prv = ""
        jika i >= 1 maka prv = toks[i - 1][0] akhir
        teks prv2 = ""
        jika i >= 2 maka prv2 = toks[i - 2][0] akhir
        teks tipe_baru = tp
        jika tp == "UNTUK" maka
            jika nxt != "IDENTIFIKASI" atau nxt2 != "DALAM" maka tipe_baru = "IDENTIFIKASI" akhir
        akhir
        jika tp == "DALAM" maka
            jika prv != "IDENTIFIKASI" atau prv2 != "UNTUK" maka tipe_baru = "IDENTIFIKASI" akhir
        akhir
        jika tp == "SEBAGAI" maka
            jika prv != "IDENTIFIKASI" atau prv2 != "PAKAI" maka tipe_baru = "IDENTIFIKASI" akhir
        akhir
        jika tp == "KASUS" dan nilai == "kelompok" maka
            jika token_lanjutan(nxt) == 1 maka tipe_baru = "IDENTIFIKASI" akhir
        akhir
        jika tp == "PILIH" dan nilai == "switch" maka
            jika token_lanjutan(nxt) == 1 maka tipe_baru = "IDENTIFIKASI" akhir
        akhir
        jika tp == "COBA" maka
            jika nxt != "LBRACE" maka coba_lama += 1 akhir
        akhir
        jika tp == "TANGKAP" maka
            jika nilai == "kalau" maka
                jika coba_lama > 0 maka
                    coba_lama -= 1
                selain
                    tipe_baru = "IDENTIFIKASI"
                akhir
            selain
                jika nxt != "LBRACE" maka
                    jika coba_lama > 0 maka coba_lama -= 1 akhir
                akhir
            akhir
        akhir
        jika tp == "IDENTIFIKASI" dan nxt != "LPAREN" maka
            jika nilai == "null" maka tipe_baru = "KOSONGLIT" akhir
            jika nilai == "kosong" dan kosong_var == 0 maka tipe_baru = "KOSONGLIT" akhir
        akhir
        jika panjang(tk) > 3 atau tipe_baru == tp maka
            hasil = _dorong(hasil, tk)
        selain
            hasil = _dorong(hasil, [tipe_baru, nilai, tk[2]])
        akhir
        i += 1
    }
    kembali hasil
}

fungsi tokenisasi(src) {
    kembali lunakkan_token(tok_mentah(src))
}

fungsi tok_mentah(src) {
    angka pos   = 0
    angka baris = KC_baris_awal
    angka pjg   = panjang(src)
    larik hasil = []

    selama pos < pjg {
        teks c = karakter(src, pos)

        // Spasi
        jika adalah_spasi(c) maka
            jika c == "\n" maka baris += 1 akhir
            pos += 1
            pos += panjang_spasi(src, pos)
            lewati
        akhir

        jika c == "/" dan pos + 1 < pjg maka
            jika karakter(src, pos + 1) == "/" maka
                pos = ujung_baris(src, pos)
                lewati
            akhir
            jika karakter(src, pos + 1) == "*" maka
                pos += 2
                selama pos < pjg - 1 {
                    jika karakter(src, pos) == "*" dan karakter(src, pos + 1) == "/" maka
                        pos += 2
                        hentikan
                    akhir
                    jika karakter(src, pos) == "\n" maka baris += 1 akhir
                    pos += 1
                }
                lewati
            akhir
        akhir

        jika c == "\"" maka
            pos += 1
            teks buf = ""
            angka ditutup = 0
            angka kurung = 0
            selama pos < pjg {
                teks ch = karakter(src, pos)
                // di dalam #{...} boleh ada teks berkutip lagi; disalin mentah untuk diurai nanti
                jika kurung == 0 dan ch == "{" dan pos > 0 maka
                    jika karakter(src, pos - 1) == "#" maka kurung = 1 akhir
                selain
                    jika kurung > 0 dan ch == "{" maka kurung += 1 akhir
                    jika kurung > 0 dan ch == "}" maka kurung -= 1 akhir
                akhir
                jika kurung > 0 dan ch == "\"" maka
                    angka awal_kutip = pos
                    pos += 1
                    selama pos < pjg dan karakter(src, pos) != "\"" {
                        jika karakter(src, pos) == "\\" maka pos += 1 akhir
                        pos += 1
                    }
                    pos += 1
                    buf = buf + potong(src, awal_kutip, pos - awal_kutip)
                    lewati
                akhir
                jika ch == "\"" maka
                    ditutup = 1
                    hentikan
                akhir
                jika ch == "\n" maka baris += 1 akhir
                jika ch == "\\" maka
                    pos += 1
                    buf = _dorong(buf, proses_escape(karakter(src, pos)))
                selain
                    buf = _dorong(buf, ch)
                akhir
                pos += 1
            }
            jika ditutup == 0 maka
                p_gagal("string tidak ditutup - kurang tanda kutip penutup (\")", baris)
            akhir
            pos += 1
            hasil = _dorong(hasil, ["STR", buf, baris])
            lewati
        akhir

        jika c == "0" dan pos + 2 < pjg maka
            teks cx = karakter(src, pos + 1)
            jika cx == "x" atau cx == "X" maka
                jika nilai_hex(karakter(src, pos + 2)) >= 0 maka
                    pos += 2
                    angka nilaiHex = 0
                    angka awalHex = pos
                    selama pos < pjg dan nilai_hex(karakter(src, pos)) >= 0 {
                        nilaiHex = nilaiHex * 16 + nilai_hex(karakter(src, pos))
                        pos += 1
                    }
                    // teks aslinya ikut disimpan: di atas 62 bit nilainya hanya eksak untuk tipe tingkat rendah
                    hasil = _dorong(hasil, ["NUM", angkaTeks(nilaiHex), baris, "0x" + potong(src, awalHex, pos - awalHex)])
                    lewati
                akhir
            akhir
        akhir

        jika adalah_angka(c) maka
            teks buf = ""
            selama pos < pjg {
                teks ch = karakter(src, pos)
                jika adalah_angka(ch) maka
                    buf = _dorong(buf, ch)
                    pos += 1
                selain
                    jika ch == "." dan pos + 1 < pjg dan adalah_angka(karakter(src, pos + 1)) maka
                        buf = _dorong(buf, ch)
                        pos += 1
                    selain
                        hentikan
                    akhir
                akhir
            }
            hasil = _dorong(hasil, ["NUM", buf, baris])
            lewati
        akhir

        jika adalah_huruf(c) maka
            angka pk = panjang_kata(src, pos)
            teks buf = potong(src, pos, pk)
            pos += pk
            hasil = _dorong(hasil, [lookup_keyword(buf), buf, baris])
            lewati
        akhir

        teks c2 = ""
        jika pos + 1 < pjg maka c2 = karakter(src, pos + 1) akhir
        teks op2 = cek_op2(c, c2)
        jika op2 != "" maka
            hasil = _dorong(hasil, [op2, tambah(c, c2), baris])
            pos += 2
            lewati
        akhir

        hasil = _dorong(hasil, baca_token_op1(c, baris))
        pos += 1
    }

    hasil = _dorong(hasil, ["EOF", "", baris])
    kembali hasil
}

angka P_pos    = 0
larik P_tokens = []
larik P_tugas  = []     // [nama fungsi, baris] untuk tiap `tugas f(...)`, diperiksa oleh tg_cek
angka P_nomor  = 0      // nomor untuk nama variabel buatan compiler
teks  G_src    = ""

fungsi potong_substr(s, mulai, akhir_) {
    teks hasil = ""
    angka i = mulai
    selama i < akhir_ {
        hasil = _dorong(hasil, karakter(s, i))
        i += 1
    }
    kembali hasil
}

fungsi ambil_baris(s, target) {
    angka n = panjang(s)
    angka baris_ke = 1
    angka mulai = 0
    angka i = 0
    selama i < n {
        jika karakter(s, i) == "\n" maka
            jika baris_ke == target maka
                kembali potong_substr(s, mulai, i)
            akhir
            baris_ke += 1
            mulai = i + 1
        akhir
        i += 1
    }
    jika baris_ke == target maka
        kembali potong_substr(s, mulai, n)
    akhir
    kembali ""
}

fungsi p_gagal(pesan, baris) {
    jika KC_aman == 1 maka
        KC_pesan = kc_pesan_galat(pesan, baris)
        lempar(KC_pesan)
    akhir
    cetak "PARSE ERROR baris #{baris}: #{pesan}"
    jika baris >= 1 maka
        teks teks_baris = ambil_baris(G_src, baris)
        jika teks_baris != "" maka
            cetak "  #{teks_baris}"
        akhir
    akhir
    cg_gagal()
}

fungsi p_tipe()  { kembali P_tokens[P_pos][0] }
fungsi p_val()   { kembali P_tokens[P_pos][1] }
fungsi p_baris() { kembali P_tokens[P_pos][2] }

fungsi p_maju() {
    angka old = P_pos
    P_pos += 1
    kembali P_tokens[old]
}

fungsi p_makan(tipe_exp) {
    jika p_tipe() != tipe_exp maka
        p_gagal("harap '#{tipe_exp}' dapat '#{p_tipe()}' ('#{p_val()}')", p_baris())
    akhir
    kembali p_maju()
}

fungsi p_peek_tipe() {
    jika P_pos + 1 < panjang(P_tokens) maka
        kembali P_tokens[P_pos + 1][0]
    akhir
    kembali "EOF"
}

fungsi ada_interpolasi(s) {
    angka i = 0
    angka slen = panjang(s)
    selama i < slen - 1 {
        jika karakter(s, i) == "#" dan karakter(s, i + 1) == "{" maka
            kembali 1
        akhir
        i += 1
    }
    kembali 0
}

fungsi parse_fragmen(frag, baris) {
    angka simpan_pos    = P_pos
    larik simpan_tokens = P_tokens
    // baris di dalam #{...} dihitung dari baris teksnya
    angka simpan_baris = KC_baris_awal
    angka simpan_kosong = KC_kosong_ada
    KC_baris_awal = baris
    P_tokens = tokenisasi(frag)
    KC_baris_awal = simpan_baris
    KC_kosong_ada = simpan_kosong
    P_pos    = 0
    larik hasil = parse_expr()
    P_tokens = simpan_tokens
    P_pos    = simpan_pos
    kembali hasil
}

fungsi pecah_interpolasi(s, baris) {
    larik parts = []
    teks buf = ""
    angka i = 0
    angka slen = panjang(s)
    selama i < slen {
        teks c = karakter(s, i)
        jika c == "#" dan i + 1 < slen dan karakter(s, i + 1) == "{" maka
            jika panjang(buf) > 0 maka
                parts = _dorong(parts, ["LIT", buf])
                buf = ""
            akhir
            i += 2
            teks frag = ""
            angka depth = 1
            selama i < slen dan depth > 0 {
                teks fc = karakter(s, i)
                jika fc == "\"" maka
                    // kurung kurawal di dalam teks berkutip tidak dihitung
                    angka ak = i
                    i += 1
                    selama i < slen dan karakter(s, i) != "\"" {
                        jika karakter(s, i) == "\\" maka i += 1 akhir
                        i += 1
                    }
                    i += 1
                    frag = frag + potong(s, ak, i - ak)
                    lewati
                akhir
                jika fc == "{" maka
                    depth += 1
                    frag = _dorong(frag, fc)
                    i += 1
                selain
                    jika fc == "}" maka
                        depth -= 1
                        jika depth > 0 maka
                            frag = _dorong(frag, fc)
                        akhir
                        i += 1
                    selain
                        frag = _dorong(frag, fc)
                        i += 1
                    akhir
                akhir
            }
            parts = _dorong(parts, ["EXPR", parse_fragmen(frag, baris)])
        selain
            buf = _dorong(buf, c)
            i += 1
        akhir
    }
    jika panjang(buf) > 0 maka
        parts = _dorong(parts, ["LIT", buf])
    akhir
    kembali parts
}

fungsi adalah_desimal(v) {
    jika panjang(v) > 18 maka
        kembali 1
    akhir
    angka i = 0
    selama i < panjang(v) {
        jika karakter(v, i) == "." atau karakter(v, i) == "e" maka
            kembali 1
        akhir
        i += 1
    }
    kembali 0
}

fungsi nilai_hex(ch) {
    angka k = kodeKarakter(ch)
    jika k >= 48 dan k <= 57 maka kembali k - 48 akhir
    jika k >= 97 dan k <= 102 maka kembali k - 87 akhir
    jika k >= 65 dan k <= 70 maka kembali k - 55 akhir
    kembali 0 - 1
}

fungsi parse_blok_brace() {
    p_makan("LBRACE")
    larik stmts = []
    selama p_tipe() != "RBRACE" dan p_tipe() != "EOF" {
        stmts = _dorong(stmts, parse_stmt())
    }
    p_makan("RBRACE")
    kembali stmts
}

fungsi parse_jika_blok() {
    larik stmts = []
    selama p_tipe() != "EOF" dan p_tipe() != "AKHIR" dan p_tipe() != "SELAIN" {
        stmts = _dorong(stmts, parse_stmt())
    }
    kembali stmts
}

fungsi parse_stmt() {
    teks t  = p_tipe()
    angka bl = p_baris()

    jika t == "FUNGSI" maka
        p_makan("FUNGSI")
        teks nama = p_val()
        p_makan("IDENTIFIKASI")
        p_makan("LPAREN")
        larik params = []
        selama p_tipe() != "RPAREN" dan p_tipe() != "EOF" {
            params = _dorong(params, p_val())
            p_makan("IDENTIFIKASI")
            jika p_tipe() == "COMMA" maka p_makan("COMMA") akhir
        }
        p_makan("RPAREN")
        larik body = kt_badan(nama, params)
        kembali ["FUNGSI", nama, params, body, bl]
    akhir

    jika t == "KEMBALI" maka
        p_makan("KEMBALI")
        kembali ["KEMBALI", parse_expr(), bl]
    akhir

    jika t == "CETAK" maka
        p_makan("CETAK")
        kembali ["CETAK", parse_expr(), bl]
    akhir

    jika t == "HENTIKAN" maka
        p_makan("HENTIKAN")
        kembali ["HENTIKAN", bl]
    akhir

    jika t == "LEWATI" maka
        p_makan("LEWATI")
        kembali ["LEWATI", bl]
    akhir

    jika t == "JIKA" maka
        p_makan("JIKA")
        larik kond   = parse_expr()
        p_makan("MAKA")
        larik body_t = parse_jika_blok()
        larik body_f = []
        jika p_tipe() == "SELAIN" maka
            p_makan("SELAIN")
            body_f = parse_jika_blok()
        akhir
        p_makan("AKHIR")
        kembali ["JIKA", kond, body_t, body_f, bl]
    akhir

    jika t == "SELAMA" maka
        p_makan("SELAMA")
        larik kond = parse_expr()
        larik body = parse_blok_brace()
        kembali ["SELAMA", kond, body, bl]
    akhir

    jika t == "ULANG" maka
        p_makan("ULANG")
        larik hitungan = parse_expr()
        larik body     = parse_blok_brace()
        kembali ["ULANG", hitungan, body, bl]
    akhir

    jika t == "UNTUK" maka
        p_makan("UNTUK")
        teks var = p_val()
        p_makan("IDENTIFIKASI")
        p_makan("DALAM")
        larik iter = parse_expr()
        larik body = parse_blok_brace()
        kembali ["UNTUK", var, iter, body, bl]
    akhir

    jika t == "COBA" maka
        p_makan("COBA")
        jika p_tipe() == "LBRACE" maka
            larik cb_body = parse_blok_brace()
            larik tb_body = []
            jika p_tipe() == "TANGKAP" maka
                p_makan("TANGKAP")
                jika p_tipe() == "LBRACE" maka
                    tb_body = parse_blok_brace()
                akhir
            akhir
            kembali ["COBA", cb_body, tb_body, bl]
        akhir
        larik coba_body = []
        selama p_tipe() != "TANGKAP" dan p_tipe() != "AKHIR" dan p_tipe() != "EOF" {
            coba_body = _dorong(coba_body, parse_stmt())
        }
        larik tangkap_body = []
        jika p_tipe() == "TANGKAP" maka
            p_makan("TANGKAP")
            selama p_tipe() != "AKHIR" dan p_tipe() != "EOF" {
                tangkap_body = _dorong(tangkap_body, parse_stmt())
            }
        akhir
        p_makan("AKHIR")
        kembali ["COBA", coba_body, tangkap_body, bl]
    akhir

    jika t == "PILIH" dan ps_pilih_saluran() == 1 maka kembali ps_pilih_saluran_baca(bl) akhir

    jika t == "PILIH" maka
        p_makan("PILIH")
        larik eksp_pilih = parse_expr()
        p_makan("LBRACE")
        larik daftar_kasus = []
        milik default_stmt = 0
        selama p_tipe() != "RBRACE" dan p_tipe() != "EOF" {
            jika p_tipe() == "KASUS" maka
                p_makan("KASUS")
                larik val = parse_expr()
                p_makan("PANAH")
                larik stmt_kasus = parse_stmt()
                daftar_kasus = _dorong(daftar_kasus, [val, stmt_kasus])
            selain
                jika p_tipe() == "SELAIN" maka
                    p_makan("SELAIN")
                    p_makan("PANAH")
                    default_stmt = parse_stmt()
                selain
                    p_maju()
                akhir
            akhir
        }
        p_makan("RBRACE")
        kembali ["PILIH", eksp_pilih, daftar_kasus, default_stmt, bl]
    akhir

    jika t == "JALANKAN" maka
        p_makan("JALANKAN")
        larik ekspr_jalankan = parse_expr()
        kembali ["PANGGIL", "eksekusi", [ekspr_jalankan], bl]
    akhir

    jika t == "PAKAI" maka
        p_makan("PAKAI")
        teks modnama = p_val()
        p_makan("IDENTIFIKASI")
        teks alias_modul = ""
        jika p_tipe() == "SEBAGAI" maka
            p_makan("SEBAGAI")
            alias_modul = p_val()
            p_makan("IDENTIFIKASI")
        akhir
        kembali ["PAKAI", modnama, bl, alias_modul]
    akhir

    jika t == "KW_ANGKA" atau t == "KW_TEKS" atau t == "KW_LARIK" atau t == "MILIK" atau t == "KW_BOOL" maka
        teks tipe_decl = p_val()
        p_maju()
        teks nama = p_val()
        p_makan("IDENTIFIKASI")
        p_makan("ASSIGN")
        kembali ["ASSIGN", nama, parse_expr(), bl, 1, tipe_decl]
    akhir

    jika t == "IDENTIFIKASI" maka
        teks nxt = p_peek_tipe()
        jika nxt == "LBRACE" atau nxt == "FUNGSI" atau nxt == "IDENTIFIKASI" atau nxt == "LT" maka
            larik rendah = rd_parse_stmt(bl)
            jika panjang(rendah) > 0 maka kembali rendah akhir
        akhir
        jika nxt == "ASSIGN" maka
            teks nama = p_val()
            p_makan("IDENTIFIKASI")
            p_makan("ASSIGN")
            kembali ["ASSIGN", nama, parse_expr(), bl]
        akhir
        jika nxt == "PLUSEQ" atau nxt == "MINUSEQ" atau nxt == "STAREQ" atau nxt == "SLASHEQ" maka
            teks nama = p_val()
            p_makan("IDENTIFIKASI")
            teks op = p_val()
            p_maju()
            kembali ["COMPOUND", nama, op, parse_expr(), bl]
        akhir
    akhir

    larik e = parse_expr()
    jika e[0] == "INDEX" dan p_tipe() == "ASSIGN" maka
        p_makan("ASSIGN")
        kembali ["IDXASSIGN", e[1], e[2], parse_expr(), bl]
    akhir
    kembali e
}

fungsi ps_tok(i) {
    jika P_pos + i < panjang(P_tokens) maka kembali P_tokens[P_pos + i] akhir
    kembali ["EOF", "", 0]
}

fungsi ps_pilih_saluran() {
    // pilih saluran { kasus x dari s -> ...  kasus setelah 1000 -> ... }
    jika ps_tok(1)[1] != "saluran" atau ps_tok(2)[0] != "LBRACE" atau ps_tok(3)[0] != "KASUS" maka kembali 0 akhir
    jika ps_tok(4)[0] == "IDENTIFIKASI" dan ps_tok(4)[1] == "setelah" maka kembali 1 akhir
    jika ps_tok(4)[0] == "IDENTIFIKASI" dan ps_tok(5)[0] == "IDENTIFIKASI" dan ps_tok(5)[1] == "dari" maka kembali 1 akhir
    kembali 0
}

fungsi ps_isi_kasus() {
    // satu pernyataan, atau beberapa di dalam { }
    jika p_tipe() == "LBRACE" maka kembali parse_blok_brace() akhir
    kembali [parse_stmt()]
}

fungsi ps_pilih_saluran_baca(bl) {
    // diubah menjadi: _pk = _pilihSaluran([s1, s2], batas), lalu jika _pk[0] == 0 ... selain jika _pk[0] == 1 ...
    p_makan("PILIH")
    p_maju()
    p_makan("LBRACE")
    larik kanal = []
    larik nama = []
    larik isi_ = []
    milik batas = ["NUM", -1]
    larik isi_waktu = []
    angka ada_waktu = 0
    selama p_tipe() != "RBRACE" dan p_tipe() != "EOF" {
        angka bk = p_baris()
        p_makan("KASUS")
        jika p_tipe() == "IDENTIFIKASI" dan p_val() == "setelah" maka
            jika ada_waktu == 1 maka p_gagal("pilih saluran: 'kasus setelah' hanya boleh satu", bk) akhir
            p_maju()
            batas = parse_expr()
            p_makan("PANAH")
            isi_waktu = ps_isi_kasus()
            ada_waktu = 1
        selain
            teks nm = p_val()
            p_makan("IDENTIFIKASI")
            jika p_val() != "dari" maka p_gagal("pilih saluran: tulis 'kasus nama dari saluran ->' atau 'kasus setelah milidetik ->'", bk) akhir
            p_maju()
            kanal = _dorong(kanal, parse_expr())
            p_makan("PANAH")
            nama = _dorong(nama, nm)
            isi_ = _dorong(isi_, ps_isi_kasus())
        akhir
    }
    p_makan("RBRACE")
    jika panjang(kanal) == 0 maka p_gagal("pilih saluran butuh paling sedikit satu 'kasus nama dari saluran'", bl) akhir
    teks k = "_pk#{P_nomor}"
    P_nomor += 1
    larik vk = ["VAR", k, bl, 0]
    larik lain = isi_waktu
    angka i = panjang(kanal) - 1
    selama i >= 0 {
        larik badan = [["ASSIGN", nama[i], ["INDEX", vk, ["NUM", 1], bl], bl]]
        untuk s dalam isi_[i] { badan = _dorong(badan, s) }
        lain = [["JIKA", ["BINOP", "==", ["INDEX", vk, ["NUM", 0], bl], ["NUM", i]], badan, lain, bl]]
        i -= 1
    }
    larik awal = ["ASSIGN", k, ["PANGGIL", "_pilihSaluran", [["ARRAY", kanal, 0], batas], bl], bl]
    kembali ["JIKA", ["BOOL", 1], _dorong([awal], lain[0]), [], bl]
}

// untuk x dalam s, bila s ternyata saluran: dipasang hanya pada program yang memakai saluran
fungsi ps_untuk_saluran(daftar) {
    larik h = []
    untuk st dalam daftar { h = _dorong(h, ps_untuk_saluran_satu(st)) }
    kembali h
}

fungsi ps_untuk_saluran_satu(st) {
    jika tipe(st) != "larik" atau panjang(st) == 0 maka kembali st akhir
    teks tp = st[0]
    jika tp == "JIKA" maka kembali ["JIKA", st[1], ps_untuk_saluran(st[2]), ps_untuk_saluran(st[3]), st[4]] akhir
    jika tp == "SELAMA" atau tp == "ULANG" maka kembali [tp, st[1], ps_untuk_saluran(st[2]), st[3]] akhir
    jika tp == "COBA" maka kembali ["COBA", ps_untuk_saluran(st[1]), ps_untuk_saluran(st[2]), st[3]] akhir
    jika tp != "UNTUK" maka kembali st akhir
    angka bl = st[4]
    larik badan = ps_untuk_saluran(st[3])
    teks k = "_us#{P_nomor}"
    teks r = "_ur#{P_nomor}"
    P_nomor += 1
    larik vk = ["VAR", k, bl, 0]
    larik vr = ["VAR", r, bl, 0]
    larik isi_saluran = [["ASSIGN", r, ["PANGGIL", "_saluranUntuk", [vk], bl], bl],
        ["JIKA", ["BINOP", "==", ["INDEX", vr, ["NUM", 0], bl], ["NUM", 0]], [["HENTIKAN", bl]], [], bl],
        ["ASSIGN", st[1], ["INDEX", vr, ["NUM", 1], bl], bl]]
    untuk s dalam badan { isi_saluran = _dorong(isi_saluran, s) }
    larik cabang = ["JIKA", ["PANGGIL", "_adalahSaluran", [vk], bl], [["SELAMA", ["BOOL", 1], isi_saluran, bl]], [["UNTUK", st[1], vk, badan, bl]], bl]
    kembali ["JIKA", ["BOOL", 1], [["ASSIGN", k, st[2], bl], cabang], [], bl]
}

// fungsi yang dijalankan lewat tugas tidak boleh menulis variabel global (prosesnya terpisah, jadi tulisannya hilang)
fungsi tg_kumpul(node, h) {
    jika tipe(node) != "larik" maka kembali 0 akhir
    angka n = panjang(node)
    jika n == 0 maka kembali 0 akhir
    jika tipe(node[0]) == "teks" maka
        teks tp = node[0]
        jika (tp == "ASSIGN" atau tp == "COMPOUND") dan n > 1 maka
            jika tp == "ASSIGN" dan n > 4 maka petaIsi(h, "d:" + node[1], 1) selain petaIsi(h, "w:" + node[1], node[3]) akhir
        akhir
        jika tp == "COMPOUND" dan n > 4 maka petaIsi(h, "w:" + node[1], node[4]) akhir
        jika tp == "IDXASSIGN" dan n > 4 maka
            jika tipe(node[1]) == "larik" dan panjang(node[1]) > 1 dan node[1][0] == "VAR" maka petaIsi(h, "w:" + node[1][1], node[4]) akhir
        akhir
        jika tp == "PANGGIL" dan n > 1 maka petaIsi(h, "c:" + node[1], 1) akhir
    akhir
    untuk anak dalam node { tg_kumpul(anak, h) }
    kembali 0
}

fungsi tg_cek(fungsi_nodes, top_stmts) {
    jika panjang(P_tugas) == 0 maka kembali 0 akhir
    milik global_ = petaBaru()
    untuk st dalam top_stmts {
        jika st[0] == "ASSIGN" maka petaIsi(global_, st[1], 1) akhir
    }
    milik fn = petaBaru()
    untuk f dalam fungsi_nodes {
        jika f[0] == "FUNGSI" dan cg_strict(f[1]) == 1 maka petaIsi(fn, f[1], f) akhir
    }
    untuk tg dalam P_tugas {
        larik antre = [tg[0]]
        milik sudah = petaBaru()
        angka i = 0
        selama i < panjang(antre) {
            teks nm = antre[i]
            i += 1
            jika petaAda(sudah, nm) atau tidak petaAda(fn, nm) maka lewati akhir
            petaIsi(sudah, nm, 1)
            larik f = petaAmbil(fn, nm)
            milik h = petaBaru()
            untuk prm dalam f[2] { petaIsi(h, "d:" + prm, 1) }
            tg_kumpul(f[3], h)
            untuk kunci dalam petaKunci(h) {
                teks isi_k = potong(kunci, 2, panjang(kunci))
                jika mulaiDengan(kunci, "w:") dan petaAda(global_, isi_k) dan tidak petaAda(h, "d:" + isi_k) maka
                    teks lewat = ""
                    jika nm != tg[0] maka lewat = " (lewat fungsi '#{nm}')" akhir
                    p_gagal("fungsi '#{tg[0]}' dijalankan lewat tugas, jadi tidak boleh menulis variabel global '#{isi_k}'#{lewat}. Tugas jalan di proses terpisah, jadi tulisannya tidak akan terlihat. Kirim hasilnya lewat kembali atau saluran", tg[1])
                akhir
                jika mulaiDengan(kunci, "c:") maka antre = _dorong(antre, isi_k) akhir
            }
        }
    }
    kembali 0
}

fungsi parse_expr() {
    // x |> f(a, b)  sama dengan  f(x, a, b);  x |> modul.f()  juga boleh
    larik kiri = parse_logika()
    selama p_tipe() == "PIPA" {
        angka bl = p_baris()
        p_makan("PIPA")
        teks nama = p_val()
        p_makan("IDENTIFIKASI")
        jika p_tipe() == "DOT" maka
            p_makan("DOT")
            nama = "#{nama}_#{p_val()}"
            p_makan("IDENTIFIKASI")
        akhir
        larik args = [kiri]
        jika p_tipe() == "LPAREN" maka
            p_makan("LPAREN")
            larik sisa = parse_arglist()
            p_makan("RPAREN")
            angka i = 0
            selama i < panjang(sisa) {
                args = _dorong(args, sisa[i])
                i += 1
            }
        akhir
        kiri = parse_index_chain(["PANGGIL", nama, args, bl])
    }
    kembali kiri
}

fungsi parse_logika() {
    larik kiri = parse_perbandingan()
    selama p_tipe() == "DAN" atau p_tipe() == "ATAU" {
        teks op = p_val()
        p_maju()
        kiri = ["BINOP", op, kiri, parse_perbandingan()]
    }
    kembali kiri
}

fungsi parse_perbandingan() {
    larik kiri = parse_tambah_kurang()
    selama p_tipe() == "EQ" atau p_tipe() == "NEQ" atau
           p_tipe() == "LT" atau p_tipe() == "GT"  atau
           p_tipe() == "LEQ" atau p_tipe() == "GEQ" {
        teks op = p_val()
        p_maju()
        kiri = ["BINOP", op, kiri, parse_tambah_kurang()]
    }
    kembali kiri
}

fungsi parse_tambah_kurang() {
    larik kiri = parse_kali_bagi()
    selama p_tipe() == "PLUS" atau p_tipe() == "MINUS" {
        teks op = p_val()
        p_maju()
        kiri = ["BINOP", op, kiri, parse_kali_bagi()]
    }
    kembali kiri
}

fungsi parse_kali_bagi() {
    larik kiri = parse_unary()
    selama p_tipe() == "BINTANG" atau p_tipe() == "SLASH" atau p_tipe() == "PERSEN" {
        teks op = p_val()
        p_maju()
        kiri = ["BINOP", op, kiri, parse_unary()]
    }
    kembali kiri
}

fungsi parse_unary() {
    jika p_tipe() == "TIDAK" maka
        p_maju()
        kembali ["UNIOP", "tidak", parse_unary()]
    akhir
    jika p_tipe() == "MINUS" maka
        p_maju()
        kembali ["UNIOP", "-", parse_unary()]
    akhir
    kembali parse_primer()
}

fungsi parse_arglist() {
    larik args = []
    selama p_tipe() != "RPAREN" dan p_tipe() != "EOF" {
        args = _dorong(args, parse_expr())
        jika p_tipe() == "COMMA" maka p_makan("COMMA") akhir
    }
    kembali args
}

fungsi parse_index_chain(basis) {
    selama p_tipe() == "LBRACKET" {
        angka baris_idx = p_baris()
        p_makan("LBRACKET")
        larik idx = parse_expr()
        p_makan("RBRACKET")
        basis = ["INDEX", basis, idx, baris_idx]
    }
    kembali basis
}

fungsi parse_primer() {
    teks t  = p_tipe()
    teks v  = p_val()
    angka bl = p_baris()

    jika t == "NUM"   maka
        larik tk_num = p_maju()
        jika adalah_desimal(v) == 1 maka
            jika panjang(tk_num) > 3 maka kembali ["DNUM", v, tk_num[3]] akhir
            kembali ["DNUM", v]
        akhir
        kembali ["NUM", teksAngka(v)]
    akhir
    jika t == "STR"   maka
        angka bs = p_baris()
        p_maju()
        jika ada_interpolasi(v) maka
            kembali ["STRINTERP", pecah_interpolasi(v, bs)]
        akhir
        kembali ["STR", v]
    akhir
    jika t == "BENAR" maka p_maju() kembali ["BOOL", 1]            akhir
    jika t == "SALAH" maka p_maju() kembali ["BOOL", 0]            akhir

    jika t == "LBRACKET" maka
        p_makan("LBRACKET")
        larik elems = []
        selama p_tipe() != "RBRACKET" dan p_tipe() != "EOF" {
            elems = _dorong(elems, parse_expr())
            jika p_tipe() == "COMMA" maka p_makan("COMMA") akhir
        }
        p_makan("RBRACKET")
        kembali parse_index_chain(["ARRAY", elems, 0])
    akhir

    jika t == "LPAREN" maka
        p_makan("LPAREN")
        larik e = parse_expr()
        p_makan("RPAREN")
        kembali e
    akhir

    jika t == "KOSONGLIT" maka
        p_maju()
        kembali ["NULL"]
    akhir

    jika t == "IDENTIFIKASI" dan v == "tugas" dan p_peek_tipe() == "IDENTIFIKASI" maka
        // tugas f(a, b): jalankan f bersamaan, lihat Library/_bawaan.lp bagian tugas dan saluran
        p_maju()
        larik pg = parse_primer()
        jika pg[0] != "PANGGIL" maka p_gagal("tugas harus diikuti pemanggilan fungsi, misalnya tugas hitung(x)", bl) akhir
        P_tugas = _dorong(P_tugas, [pg[1], bl])
        kembali ["PANGGIL", "_tugasMulai", [["VAR", pg[1], bl, 0], ["ARRAY", pg[2], 0]], bl]
    akhir

    jika t == "IDENTIFIKASI" maka
        p_maju()
        jika p_tipe() == "DOT" maka
            p_makan("DOT")
            teks anggota = p_val()
            p_makan("IDENTIFIKASI")
            p_makan("LPAREN")
            larik args_ns = parse_arglist()
            p_makan("RPAREN")
            kembali parse_index_chain(["PANGGIL", "#{v}_#{anggota}", args_ns, bl])
        akhir
        jika p_tipe() == "LPAREN" maka
            p_makan("LPAREN")
            larik args = parse_arglist()
            p_makan("RPAREN")
            kembali parse_index_chain(["PANGGIL", v, args, bl])
        akhir
        kembali parse_index_chain(["VAR", v, bl, 0])
    akhir

    p_gagal("token tak dikenal '#{v}' (#{t})", bl)
    p_maju()
    kembali ["NULL"]
}

fungsi parse_program(tokens) {
    P_tokens = tokens
    P_pos    = 0
    larik body = []
    selama p_tipe() != "EOF" {
        body = _dorong(body, parse_stmt())
    }
    kembali ["PROGRAM", body]
}

angka  CG_label    = 0
larik  CG_data     = []
larik  CG_bss      = []
larik  CG_bss_besar = []
larik  CG_text     = []
angka  CG_stack    = 0
larik  CG_vars     = []
milik  PT_global   = petaBaru()
milik  PT_arity    = petaBaru()
milik  PT_strict   = petaBaru()
milik  PT_bawaan   = petaBaru()
milik  PT_dikenal  = petaBaru()
angka  PT_dikenal_n = 0      // banyaknya isi CG_known_funcs yang sudah masuk PT_dikenal
angka  CG_in_fungsi = 0
teks   CG_err_target = "__fatal"
fungsi cg_fungsi_dasar() {
    // fungsi yang ditulis langsung sebagai assembly di runtime
    kembali ["cetak", "cetakAngka", "cetakTeks", "panjang", "tambah",
    "eksekusi", "irisLarik", "gabungTeks", "kodeKarakter", "karakter",
    "angkaTeks", "teksAngka", "bacaFileTeks", "tulisFileTeks", "cetakTanpaBaris",
    "_sistemKeluar", "tidur", "masukan", "tipe", "acakAngka", "lempar",
    "bitAND", "bitOR", "bitXOR", "bitNOT", "bitKiri", "bitKanan", "dariKode", "cariTeks",
    "_syscall", "_alokasi", "_baca64", "_salinTeks", "_envp", "_argvMentah",
    "_tulis64", "_setEnvp", "_keTeks",
    "_fFloor", "_fCeil", "_fAbs", "_fSqrt", "_fSin", "_fCos", "_fLn", "_fPow", "_fPi", "_fNaN", "_fInf",
    "_dblDecompose", "_dblKelas", "_dblInt64", "_keAngka", "_baca8", "_tulis8", "_irisTeks", "_dorong", "_tandaObjek", "_sidik", "_urutBulat", "_petaCari", "_banding", "_dblSkala"]
}
larik  CG_known_funcs = cg_fungsi_dasar()

fungsi cg_fungsi_dikenal(nama) {
    selama PT_dikenal_n < panjang(CG_known_funcs) {
        petaIsi(PT_dikenal, CG_known_funcs[PT_dikenal_n], 1)
        PT_dikenal_n += 1
    }
    kembali petaAmbil(PT_dikenal, nama, 0)
}

larik CG_pakai_loaded = []
larik CG_nama_pengguna = []
larik CG_nama_modul = []

fungsi cg_sudah_dimuat(nama) {
    angka i = 0
    selama i < panjang(CG_pakai_loaded) {
        jika CG_pakai_loaded[i] == nama maka
            kembali 1
        akhir
        i += 1
    }
    kembali 0
}

// Pecah body program jadi fungsi_nodes vs top_stmts, sambil ngerekursi ke dalam
// modul yang di-'pakai' (load-once, sama kayak semantik loop.c). fn/ts adalah
// akumulator (larik) - dikembalikan sebagai pasangan [fn_baru, ts_baru] karena
// Loop gak punya parameter-by-reference.
fungsi cg_label_fn(nama) {
    jika nama != "acakAngka" dan cg_arity(nama) >= 0 maka
        kembali "f_#{nama}"
    akhir
    kembali nama
}

fungsi cg_daftar_arity(nama, jumlah) {
    // yang pertama didaftarkan yang berlaku
    jika tidak petaAda(PT_arity, nama) maka petaIsi(PT_arity, nama, jumlah) akhir
}

fungsi cg_arity(nama) {
    kembali petaAmbil(PT_arity, nama, -1)
}

fungsi cg_nama_bawaan(nama) {
    kembali petaAmbil(PT_bawaan, nama, 0)
}

// folder Library dicari berurutan: $LOOP_PUSTAKA, folder kerja, lalu di sekitar biner loopc
teks CG_dir_pustaka = ""
teks CG_dir_program = ""
teks CG_biner = ""

fungsi cg_induk(path) {
    angka i = panjang(path) - 1
    selama i >= 0 {
        jika karakter(path, i) == "/" maka
            kembali potong(path, 0, i + 1)
        akhir
        i -= 1
    }
    kembali ""
}

// fungsi yang menyentuh memori atau kernel tanpa pemeriksaan
milik CG_rendah = petaBaru()
untuk nm_r dalam ["syscall", "_syscall", "_alokasi", "_baca64", "_tulis64", "_baca8", "_tulis8", "_salinTeks", "_irisTeks", "_envp", "_argvMentah", "_setEnvp", "_petaCari", "_tandaObjek", "_urutBulat", "_banding", "_dblSkala"] { petaIsi(CG_rendah, nm_r, 1) }

fungsi cg_pesan_rendah(nama) {
    kembali "'#{nama}' menyentuh memori langsung, jadi hanya boleh di dalam mentah { } atau fungsi tak_aman"
}

// nama berawalan _ milik Library: bagian dalam yang memegang alamat memori dan tabel internal
milik CG_dalam_pustaka = petaBaru()
larik CG_modul_pengguna = []      // [program, sumber] modul di samping program dan paket tanpa izin
larik CG_alias_modul = []         // nama setelah `sebagai`: a.f() menjadi a_f

fungsi cg_dalam_boleh(nm) {
    // bagian dalam yang aman dipakai langsung: pembungkus sistem dan nama yang ditulis compiler sendiri
    jika mulaiDengan(nm, "_sistem") maka kembali 1 akhir
    untuk b dalam ["_terimaByte", "_urlPecah", "_resolusi", "_ipv6Literal", "_ipv6Teks", "_hostIp", "_terminalMentah",
            "_adalahSaluran", "_pilihSaluran", "_saluranUntuk", "_tugasMulai", "_primaBanyak"] {
        jika b == nm maka kembali 1 akhir
    }
    kembali 0
}

fungsi cg_catat_dalam(isi_prog) {
    // fungsi dan variabel tingkat atas berawalan _ di satu berkas Library
    untuk nd dalam isi_prog {
        jika tipe(nd) == "larik" dan panjang(nd) > 1 maka
            jika (nd[0] == "FUNGSI" atau nd[0] == "ASSIGN") dan tipe(nd[1]) == "teks" maka
                jika mulaiDengan(nd[1], "_") maka petaIsi(CG_dalam_pustaka, nd[1], 1) akhir
            akhir
        akhir
    }
    kembali 0
}

fungsi cg_tolak_dalam(node) {
    // kode biasa tidak boleh menyentuh bagian dalam pustaka: lewat sana alamat memori bisa dipalsukan
    jika panjang(node) == 0 maka kembali 0 akhir
    milik t = node[0]
    jika tipe(t) == "teks" maka
        jika t == "MENTAH" maka kembali 0 akhir
        jika t == "FUNGSI" dan panjang(node) > 5 maka kembali 0 akhir
        jika (t == "PANGGIL" atau t == "VAR" atau t == "ASSIGN" atau t == "COMPOUND") dan panjang(node) > 1 maka
            jika tipe(node[1]) == "teks" maka
                teks nm = node[1]
                angka ti = panjang(nm) - 1
                selama ti >= 0 dan karakter(nm, ti) != "." { ti -= 1 }
                jika ti >= 0 maka nm = potong(nm, ti + 1, panjang(nm) - ti - 1) akhir
                untuk al dalam CG_alias_modul {
                    jika mulaiDengan(nm, al + "__") maka nm = potong(nm, panjang(al) + 1, panjang(nm) - panjang(al) - 1) akhir
                }
                jika mulaiDengan(nm, "_") dan petaAda(CG_dalam_pustaka, nm) dan cg_dalam_boleh(nm) == 0 dan cg_pengguna(nm) == 0 maka
                    p_gagal("'#{nm}' adalah bagian dalam pustaka; memakainya langsung bisa merusak memori, jadi hanya boleh di dalam mentah { }", rd_cari_baris(node))
                akhir
            akhir
        akhir
    akhir
    untuk x dalam node {
        jika tipe(x) == "larik" maka cg_tolak_dalam(x) akhir
    }
    kembali 0
}

fungsi cg_tolak_rendah(node) {
    // kode biasa program ini tidak boleh memakai fungsi di CG_rendah
    jika panjang(node) == 0 maka kembali 0 akhir
    milik t = node[0]
    jika tipe(t) == "teks" maka
        jika t == "MENTAH" maka kembali 0 akhir
        jika t == "FUNGSI" dan panjang(node) > 5 maka kembali 0 akhir
        jika t == "PANGGIL" atau t == "VAR" maka
            jika petaAda(CG_rendah, node[1]) maka
                // program boleh punya fungsi sendiri dengan nama yang sama
                jika cg_pengguna(node[1]) == 0 maka p_gagal(cg_pesan_rendah(node[1]), rd_cari_baris(node)) akhir
            akhir
        akhir
    akhir
    untuk x dalam node {
        jika tipe(x) == "larik" maka cg_tolak_rendah(x) akhir
    }
    kembali 0
}

fungsi cg_lebih_besar(a, b) {
    // dua deret angka yang sama panjang
    angka i = 0
    selama i < panjang(a) {
        angka x = kodeKarakter(karakter(a, i))
        angka y = kodeKarakter(karakter(b, i))
        jika x != y maka kembali cg_ya(x > y) akhir
        i += 1
    }
    kembali 0
}

fungsi cg_jalur_biner() {
    // letak berkas loopc yang sedang berjalan
    teks hasil = ""
    mentah {
        penunjuk<angka8> buf = alokasi(4096)
        angka64 n = syscall(89, "/proc/self/exe", alamat(buf), 4095)
        jika n > 0 maka hasil = bungkusTeks(buf, n) akhir
        bebas(buf)
    }
    kembali hasil
}

fungsi cg_cari_pustaka() {
    CG_biner = cg_jalur_biner()
    teks rumah = cg_induk(CG_biner)
    larik calon = [_sistemEnvGet("LOOP_PUSTAKA") + "/", "Library/", "#{rumah}Library/", "#{rumah}../Library/", "#{rumah}../lib/loop/Library/"]
    angka i = 0
    selama i < panjang(calon) {
        jika bacaFileTeks("#{calon[i]}_bawaan.lp") != "" maka
            kembali calon[i]
        akhir
        i += 1
    }
    p_gagal("folder Library tidak ditemukan. Taruh di samping loopc atau isi LOOP_PUSTAKA", 0)
}

// nama yang dideklarasikan di badan fungsi (parameter, isi, untuk): menutupi nama fungsi modul
fungsi cg_nama_lokal(node, daftar) {
    jika tipe(node) != "larik" maka
        kembali daftar
    akhir
    angka n = panjang(node)
    jika n > 1 maka
        jika node[0] == "ASSIGN" atau node[0] == "UNTUK" maka
            daftar = _dorong(daftar, node[1])
        akhir
    akhir
    angka i = 0
    selama i < n {
        daftar = cg_nama_lokal(node[i], daftar)
        i += 1
    }
    kembali daftar
}

// pakai modul sebagai alias: panggilan antarfungsi di dalam modul ikut diberi awalan alias
fungsi cg_beri_awalan(node, awalan, milik_modul, lokal) {
    jika tipe(node) != "larik" maka
        kembali 0
    akhir
    angka n = panjang(node)
    jika n == 0 maka
        kembali 0
    akhir
    jika tipe(node[0]) == "teks" maka
        jika node[0] == "STR" atau node[0] == "LIT" maka
            kembali 0
        akhir
        jika node[0] == "PANGGIL" atau node[0] == "VAR" maka
            jika petaAda(milik_modul, node[1]) dan cg_ud_ada(lokal, node[1]) == 0 maka
                node[1] = "#{awalan}_#{node[1]}"
            akhir
        akhir
    akhir
    angka i = 0
    selama i < n {
        cg_beri_awalan(node[i], awalan, milik_modul, lokal)
        i += 1
    }
    kembali 0
}

fungsi cg_awali_modul(body, awalan) {
    milik milik_modul = petaBaru()
    angka i = 0
    selama i < panjang(body) {
        jika body[i][0] == "FUNGSI" atau body[i][0] == "EKSTERNAL" maka
            petaIsi(milik_modul, body[i][1], 1)
        akhir
        i += 1
    }
    i = 0
    selama i < panjang(body) {
        jika body[i][0] == "FUNGSI" maka
            larik lokal = cg_nama_lokal(body[i][3], [])
            angka p = 0
            selama p < panjang(body[i][2]) {
                lokal = _dorong(lokal, body[i][2][p])
                p += 1
            }
            cg_beri_awalan(body[i][3], awalan, milik_modul, lokal)
        selain
            cg_beri_awalan(body[i], awalan, milik_modul, [])
        akhir
        i += 1
    }
    kembali 0
}

teks  CG_dir_modul = ""      // folder modul yang sedang dimuat, untuk modul di sampingnya

fungsi cg_nama_paket(path) {
    // nama paket bila path ada di paket/nama/ milik program, selain itu ""
    teks awal = "#{CG_dir_program}paket/"
    jika tidak mulaiDengan(path, awal) maka kembali "" akhir
    teks sisa = potong(path, panjang(awal), panjang(path) - panjang(awal))
    angka g = cariTeks(sisa, "/")
    jika g <= 0 maka kembali "" akhir
    kembali potong(sisa, 0, g)
}

// izin paket
// Bit: 1 perintah (execve), 2 berkas, 4 jaringan, 8 lingkungan (variabel env). Kebutuhan tiap fungsi
// dihitung dari panggilan sistem, fungsi bawaan, dan semua fungsi yang bisa dicapainya
larik CG_paket_modul = []          // [nama paket, isi program, sumber]
larik CG_izin_nama = ["perintah", "berkas", "jaringan", "lingkungan"]

fungsi cg_paket_izin(nama) {
    // bit izin paket ini menurut `izin = [["nama", "berkas", ...]]` di paket.lp proyek
    larik tk = tokenisasi(bacaFileTeks("#{CG_dir_program}paket.lp"))
    angka h = 0
    angka i = 0
    selama i + 2 < panjang(tk) {
        jika tk[i][1] == "izin" dan tk[i + 1][0] == "ASSIGN" maka
            angka j = i + 2
            angka dalam_ = 0
            angka milik_ini = 0
            angka pertama = 0
            selama j < panjang(tk) {
                teks tt = tk[j][0]
                jika tt == "LBRACKET" maka
                    dalam_ += 1
                    pertama = 1
                    milik_ini = 0
                akhir
                jika tt == "RBRACKET" maka
                    dalam_ -= 1
                    jika dalam_ <= 0 maka hentikan akhir
                akhir
                jika tt == "STR" dan dalam_ == 2 maka
                    jika pertama == 1 maka
                        jika tk[j][1] == nama maka milik_ini = 1 akhir
                        pertama = 0
                    selain
                        jika milik_ini == 1 maka
                            angka b = cari(CG_izin_nama, tk[j][1])
                            jika b >= 0 maka h = bitOR(h, bitKiri(1, b)) akhir
                        akhir
                    akhir
                akhir
                j += 1
            }
        akhir
        i += 1
    }
    kembali h
}

fungsi cg_izin_syscall(arg) {
    // bit untuk syscall(nomor, ...); nomor yang bukan angka tetap dianggap butuh semuanya
    jika tipe(arg) != "larik" maka kembali 15 akhir
    jika panjang(arg) < 2 maka kembali 15 akhir
    jika arg[0] != "NUM" maka kembali 15 akhir
    angka n = arg[1]
    jika n == 59 atau n == 322 maka kembali 1 akhir
    untuk b dalam [2, 4, 6, 21, 76, 77, 78, 80, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 132, 217, 235, 257, 258, 259, 260, 262, 263, 264, 265, 266, 267, 268, 269, 280, 316, 332, 437, 439] {
        jika n == b maka kembali 2 akhir
    }
    untuk j dalam [41, 42, 43, 49, 50, 53, 288] {
        jika n == j maka kembali 4 akhir
    }
    kembali 0
}

fungsi cg_izin_bawaan(nm) {
    jika nm == "eksekusi" maka kembali 1 akhir
    jika nm == "bacaFileTeks" atau nm == "tulisFileTeks" maka kembali 2 akhir
    jika nm == "_envp" atau nm == "_setEnvp" maka kembali 8 akhir
    kembali 0
}

fungsi cg_izin_kecuali(nm) {
    // pustaka yang hanya membaca berkas sistem yang tetap (daftar CA, /etc/hosts, resolv.conf), bukan pilihan pemanggil
    untuk k dalam ["_x509MuatToko", "_resolusi", "_resolusiIPv4", "_dnsServers", "_aesniAda", "_crlFolder", "_crlBaca", "_crlTulis"] {
        jika k == nm maka kembali 1 akhir
    }
    kembali 0
}

fungsi cg_izin_tambah(h, bb, jalan) {
    // h = [bit, jalan tiap bit (4)]: catat jalan untuk bit yang baru
    angka b = 0
    selama b < 4 {
        jika bitAND(bb, bitKiri(1, b)) != 0 dan bitAND(h[0], bitKiri(1, b)) == 0 maka h[1][b] = jalan akhir
        b += 1
    }
    h[0] = bitOR(h[0], bb)
    kembali 0
}

fungsi cg_izin_kumpul(node, fpeta, h) {
    // h = [bit langsung, jalan tiap bit, daftar fungsi yang disebut]
    jika tipe(node) != "larik" maka kembali 0 akhir
    jika panjang(node) == 0 maka kembali 0 akhir
    milik t = node[0]
    jika tipe(t) == "teks" maka
        jika t == "ASM" maka
            untuk baris_ dalam node[1] {
                jika cariTeks("" + baris_, "syscall") >= 0 maka cg_izin_tambah(h, 15, "asm") akhir
            }
            kembali 0
        akhir
        jika (t == "PANGGIL" atau t == "VAR") dan panjang(node) > 1 maka
            jika tipe(node[1]) == "teks" maka
                teks nm = node[1]
                angka bb = cg_izin_bawaan(nm)
                teks sebut = nm
                jika t == "PANGGIL" dan (nm == "syscall" atau nm == "_syscall") maka
                    milik args_ = node[2]
                    milik a0 = kosong
                    jika tipe(args_) == "larik" dan panjang(args_) > 0 maka a0 = args_[0] akhir
                    bb = cg_izin_syscall(a0)
                    jika tipe(a0) == "larik" dan panjang(a0) > 1 dan a0[0] == "NUM" maka sebut = "#{nm}(#{a0[1]})" akhir
                akhir
                jika bb != 0 maka cg_izin_tambah(h, bb, sebut) akhir
                jika petaAda(fpeta, nm) dan cg_izin_kecuali(nm) == 0 maka h[2] = _dorong(h[2], nm) akhir
            akhir
        akhir
    akhir
    untuk x dalam node { cg_izin_kumpul(x, fpeta, h) }
    kembali 0
}

fungsi cg_izin_sambung(h, c, rc) {
    // tambahkan kebutuhan fungsi c (rc) ke h; 1 bila ada yang berubah
    jika bitOR(h[0], rc[0]) == h[0] maka kembali 0 akhir
    angka b = 0
    selama b < 4 {
        jika bitAND(rc[0], bitKiri(1, b)) != 0 dan bitAND(h[0], bitKiri(1, b)) == 0 maka
            teks j = c + " > " + rc[1][b]
            jika panjang(j) > 200 maka j = potong(j, 0, 200) + "..." akhir
            h[1][b] = j
        akhir
        b += 1
    }
    h[0] = bitOR(h[0], rc[0])
    kembali 1
}

fungsi cg_izin_hitung(fungsi_nodes) {
    // peta nama -> [bit, jalan tiap bit]: kebutuhan yang bisa dicapai tiap fungsi, sampai tidak berubah lagi
    milik fpeta = petaBaru()
    untuk f dalam fungsi_nodes { petaIsi(fpeta, f[1], f) }
    milik hasil = petaBaru()
    larik nama_ = []
    larik panggil = []
    untuk f2 dalam fungsi_nodes {
        larik h = [0, ["", "", "", ""], []]
        cg_izin_kumpul(f2[3], fpeta, h)
        petaIsi(hasil, f2[1], [h[0], h[1]])
        nama_ = _dorong(nama_, f2[1])
        panggil = _dorong(panggil, h[2])
    }
    angka berubah = 1
    selama berubah == 1 {
        berubah = 0
        angka i = 0
        selama i < panjang(nama_) {
            larik r = petaAmbil(hasil, nama_[i])
            untuk c dalam panggil[i] {
                jika cg_izin_sambung(r, c, petaAmbil(hasil, c)) == 1 maka berubah = 1 akhir
            }
            i += 1
        }
    }
    kembali [hasil, fpeta]
}

fungsi cg_izin_periksa(fungsi_nodes) {
    // paket tanpa izin yang cukup ditolak, dengan nama izin dan jalannya
    jika panjang(CG_paket_modul) == 0 maka kembali 0 akhir
    larik hf = cg_izin_hitung(fungsi_nodes)
    milik hasil = hf[0]
    untuk pm dalam CG_paket_modul {
        angka boleh = cg_paket_izin(pm[0])
        untuk nd dalam pm[1] {
            larik h = [0, ["", "", "", ""], []]
            angka bl = 0
            jika nd[0] == "FUNGSI" maka
                jika petaAda(hasil, nd[1]) maka
                    larik r0 = petaAmbil(hasil, nd[1])
                    h = [r0[0], r0[1], []]
                akhir
                bl = nd[4]
            selain
                cg_izin_kumpul(nd, hf[1], h)
                untuk c dalam h[2] { cg_izin_sambung(h, c, petaAmbil(hasil, c)) }
                bl = rd_cari_baris(nd)
            akhir
            angka kurang = bitAND(h[0], bitNOT(boleh))
            jika kurang != 0 maka
                larik daftar_ = []
                teks jalan = ""
                angka b = 0
                selama b < 4 {
                    jika bitAND(kurang, bitKiri(1, b)) != 0 maka
                        daftar_ = _dorong(daftar_, "\"" + CG_izin_nama[b] + "\"")
                        jika jalan == "" maka jalan = CG_izin_nama[b] + " lewat " + h[1][b] akhir
                    akhir
                    b += 1
                }
                G_src = pm[2]
                p_gagal("paket '#{pm[0]}' butuh izin #{gabungTeks(daftar_, ", ")} (#{jalan}). Kalau kamu percaya, tulis di paket.lp: izin = [[\"#{pm[0]}\", #{gabungTeks(daftar_, ", ")}]]", bl)
            akhir
        }
    }
    kembali 0
}

fungsi cg_paket_rendah(nama) {
    // 1 bila paket.lp proyek mengizinkan paket ini memakai kode tingkat rendah
    larik tk = tokenisasi(bacaFileTeks("#{CG_dir_program}paket.lp"))
    angka i = 0
    selama i + 2 < panjang(tk) {
        jika tk[i][1] == "izinkan_rendah" dan tk[i + 1][0] == "ASSIGN" maka
            angka j = i + 2
            selama j < panjang(tk) dan tk[j][0] != "RBRACKET" {
                jika tk[j][0] == "STR" dan tk[j][1] == nama maka kembali 1 akhir
                j += 1
            }
        akhir
        i += 1
    }
    kembali 0
}

fungsi cg_muat_modul(modnama, alias_baru, baris, fn, ts, mode) {
    teks kunci_muat = "#{modnama}::#{alias_baru}"
    jika cg_sudah_dimuat(kunci_muat) == 1 maka
        kembali [fn, ts]
    akhir
    CG_pakai_loaded = _dorong(CG_pakai_loaded, kunci_muat)
    // pustaka bawaan dulu, baru modul di samping berkas program. Dengan urutan ini program bernama
    // csv.lp yang memakai csv tetap mendapat pustakanya, bukan dirinya sendiri.
    teks path = "#{CG_dir_pustaka}#{modnama}.lp"
    teks kode = bacaFileTeks(path)
    // lalu paket yang dipasang loopc paket, lalu berkas di samping modul yang memakainya, lalu di samping program
    jika kode == "" maka
        path = "#{CG_dir_program}paket/#{modnama}/#{modnama}.lp"
        kode = bacaFileTeks(path)
    akhir
    jika kode == "" dan CG_dir_modul != "" maka
        path = "#{CG_dir_modul}#{modnama}.lp"
        kode = bacaFileTeks(path)
    akhir
    jika kode == "" maka
        path = "#{CG_dir_program}#{modnama}.lp"
        kode = bacaFileTeks(path)
    akhir
    jika kode == "" maka
        p_gagal("pakai: modul '#{modnama}' tidak ditemukan (dicari di #{path})", baris)
    akhir
    larik simpan_tok = P_tokens
    angka simpan_pos = P_pos
    teks  simpan_src = G_src
    G_src = kode
    angka rd_lama = RD_ada
    RD_ada = 0
    larik modprog  = parse_program(tokenisasi(kode))
    teks nama_paket = cg_nama_paket(path)
    angka paket_boleh = 0
    jika nama_paket != "" maka paket_boleh = cg_paket_rendah(nama_paket) akhir
    jika RD_ada == 1 dan nama_paket != "" dan paket_boleh == 0 maka
        p_gagal("paket '#{nama_paket}' memakai mentah, asm, atau eksternal. Kalau kamu percaya isinya, tambahkan \"#{nama_paket}\" ke izinkan_rendah di paket.lp", baris)
    akhir
    // modul milik program dan paket mengikuti aturan yang sama dengan berkas utamanya: _baca64,
    // _syscall, dan kawan-kawan hanya di dalam mentah { }. Dulu aturan ini hanya untuk berkas utama
    jika mulaiDengan(path, CG_dir_pustaka) == salah dan paket_boleh == 0 maka
        cg_tolak_rendah(modprog)
        CG_modul_pengguna = _dorong(CG_modul_pengguna, [modprog, kode])
    akhir
    jika mulaiDengan(path, CG_dir_pustaka) dan CG_dir_program != CG_dir_pustaka maka cg_catat_dalam(modprog[1]) akhir
    jika rd_lama == 1 maka RD_ada = 1 akhir
    jika alias_baru != "" maka
        cg_awali_modul(modprog[1], alias_baru)
        CG_alias_modul = _dorong(CG_alias_modul, alias_baru)
    akhir
    // paket yang diizinkan tingkat rendah sudah bisa berbuat apa saja, jadi izinnya tidak diperiksa lagi
    jika nama_paket != "" dan paket_boleh == 0 maka CG_paket_modul = _dorong(CG_paket_modul, [nama_paket, modprog[1], kode]) akhir
    jika mulaiDengan(path, CG_dir_pustaka) == salah atau CG_dir_program == CG_dir_pustaka maka
        jika path == "#{CG_dir_program}#{modnama}.lp" maka
            untuk nm_ dalam modprog[1] {
                teks asal_ = nm_[1]
                jika alias_baru != "" maka asal_ = "#{alias_baru}_#{asal_}" akhir
                jika nm_[0] == "FUNGSI" dan cg_nama_bawaan(asal_) + cg_pengguna(asal_) == 0 maka petaIsi(PT_asal, asal_, path) akhir
            }
        akhir
    akhir
    teks dir_modul_lama = CG_dir_modul
    CG_dir_modul = ""
    jika mulaiDengan(path, CG_dir_pustaka) == salah maka CG_dir_modul = cg_induk(path) akhir
    larik pasangan = cg_proses_body(modprog[1], fn, ts, alias_baru, mode)
    CG_dir_modul = dir_modul_lama
    G_src    = simpan_src
    P_tokens = simpan_tok
    P_pos    = simpan_pos
    kembali pasangan
}

fungsi cg_ast_memuat(node, nama) {
    // benar bila ada pemanggilan salah satu nama di peta itu
    angka n = panjang(node)
    jika n >= 2 maka
        jika node[0] == "PANGGIL" maka
            jika petaAda(nama, node[1]) maka kembali benar akhir
        akhir
    akhir
    angka i = 0
    selama i < n {
        jika tipe(node[i]) == "larik" maka
            jika cg_ast_memuat(node[i], nama) maka kembali benar akhir
        akhir
        i += 1
    }
    kembali salah
}

fungsi cg_ast_ambil_url(node) {
    jika tipe(node) != "larik" maka
        kembali salah
    akhir
    jika panjang(node) >= 3 maka
        jika node[0] == "PANGGIL" dan node[1] == "ambil" maka
            jika panjang(node[2]) == 1 maka
                kembali benar
            akhir
        akhir
    akhir
    angka i = 0
    selama i < panjang(node) {
        jika cg_ast_ambil_url(node[i]) maka
            kembali benar
        akhir
        i += 1
    }
    kembali salah
}

fungsi cg_butuh_net(body) {
    jika cg_ast_ambil_url(body) maka
        kembali 1
    akhir
    milik daftar = petaBaru()
    untuk nm dalam ["sambung", "tlsSambung", "tlsPercaya", "tlsCabut", "kirim", "terima", "tutupKoneksi", "telusuri"] { petaIsi(daftar, nm, 1) }
    jika cg_ast_memuat(body, daftar) maka kembali 1 akhir
    kembali 0
}

fungsi cg_proses_body(body, fn, ts, alias_awalan, dalam_modul) {
    angka i = 0
    selama i < panjang(body) {
        larik nd = body[i]
        jika nd[0] == "FUNGSI" maka
            teks nama_final = nd[1]
            jika alias_awalan != "" maka
                nama_final = "#{alias_awalan}_#{nd[1]}"
            akhir
            angka lewati_fn = 0
            jika dalam_modul == 1 dan alias_awalan == "" dan cg_nama_bawaan(nd[1]) == 1 maka
                lewati_fn = 1
            akhir
            jika dalam_modul >= 1 dan cg_pengguna(nama_final) == 1 maka
                lewati_fn = 1
            akhir
            jika lewati_fn == 0 dan cg_nama_dari_modul(nama_final) == 1 maka
                p_gagal("fungsi '#{nama_final}' didefinisikan dua kali. Kalau asalnya dari dua modul, pakai salah satunya dengan 'sebagai'", nd[4])
            akhir
            jika lewati_fn == 0 maka
                CG_nama_modul = _dorong(CG_nama_modul, nama_final)
                larik nd_baru = ["FUNGSI", nama_final, nd[2], nd[3], nd[4]]
                // argumen dikirim lewat 6 register; yang lebih dari itu akan hilang, jadi ditolak di sini
                jika panjang(nd[2]) > 6 maka p_gagal("fungsi '#{nama_final}' punya " + panjang(nd[2]) + " parameter, paling banyak 6. Kumpulkan sisanya dalam satu larik", nd[4]) akhir
                jika panjang(nd) > 5 maka
                    nd_baru = ["FUNGSI", nama_final, nd[2], nd[3], nd[4], nd[5], nd[6]]
                    jika panjang(nd[2]) > 6 maka p_gagal("fungsi tak_aman paling banyak 6 parameter", nd[4]) akhir
                    rs_daftar(nama_final, nd[2], nd[5], nd[6], "", "")
                akhir
                fn = _dorong(fn, nd_baru)
                CG_known_funcs = _dorong(CG_known_funcs, nama_final)
                cg_daftar_arity(nama_final, panjang(nd[2]))
                jika dalam_modul == 0 dan alias_awalan == "" maka
                    petaIsi(PT_strict, nama_final, 1)
                akhir
            akhir
        selain
            jika nd[0] == "PAKAI" maka
                teks modnama = nd[1]
                teks alias_baru = nd[3]
                jika modnama == "net" maka
                    larik po = cg_muat_modul("_net", "", nd[2], fn, ts, 2)
                    fn = po[0]
                    ts = po[1]
                akhir
                larik pm = cg_muat_modul(modnama, alias_baru, nd[2], fn, ts, 1)
                fn = pm[0]
                ts = pm[1]
            selain
                jika nd[0] == "EKSTERNAL" maka
                    teks nama_luar = nd[1]
                    jika alias_awalan != "" maka nama_luar = "#{alias_awalan}_#{nd[1]}" akhir
                    jika cg_nama_dari_modul(nama_luar) == 1 maka
                        p_gagal("fungsi '#{nama_luar}' didefinisikan dua kali", nd[6])
                    akhir
                    rs_eksternal(nd, nama_luar)
                selain
                    ts = _dorong(ts, nd)
                akhir
            akhir
        akhir
        i += 1
    }
    kembali [fn, ts]
}

fungsi cg_is_global(nama) {
    kembali petaAmbil(PT_global, nama, 0)
}

fungsi cg_global_daftar(nama) {
    jika cg_is_global(nama) maka
        kembali 0
    akhir
    petaIsi(PT_global, nama, 1)
    cg_emit_bss("    gv_#{nama}: resq 1")
    kembali 0
}
teks   CG_func_end = ""
angka  CG_tampil_kontrak = 0     // 1 bila dijalankan dengan --kontrak
angka  CG_str_cnt  = 0
larik  CG_break_stk    = []
larik  CG_continue_stk = []
larik  CG_dingin   = []
larik  CG_kd       = []
larik  CG_ki       = []
larik  CG_bebas    = []
angka  CG_xd       = 0
teks   CG_L        = "rax"
teks   CG_R        = "rcx"
angka  CG_R_imm    = 0
angka  CG_op_imm   = 0
angka  CG_kn       = 0

fungsi cg_label_baru() {
    CG_label += 1
    kembali angkaTeks(CG_label)
}

fungsi cg_emit(baris)    { CG_text = _dorong(CG_text, baris) }
fungsi cg_emit_data(row) { CG_data = _dorong(CG_data, row)   }
fungsi cg_emit_bss(row)  { CG_bss  = _dorong(CG_bss, row)    }
fungsi cg_emit_bss_besar(row) { CG_bss_besar = _dorong(CG_bss_besar, row) }
// jalur lambat dikumpulkan di sini lalu ditaruh di ujung fungsi, supaya jalur cepat lurus
fungsi cg_dingin(baris)  { CG_dingin = _dorong(CG_dingin, baris) }

fungsi cg_tuang_dingin() {
    angka i = 0
    selama i < panjang(CG_dingin) {
        CG_text = _dorong(CG_text, CG_dingin[i])
        i += 1
    }
    CG_dingin = []
    kembali 0
}

fungsi cg_escape_str(s) {
    teks hasil = ""
    teks buf = ""
    angka pertama = 1
    angka i = 0
    angka slen = panjang(s)
    selama i < slen {
        teks ch = karakter(s, i)
        angka kode = kodeKarakter(ch)
        jika kode == 10 atau kode == 9 atau kode == 13 atau kode == 39 maka
            jika panjang(buf) > 0 maka
                jika pertama == 0 maka hasil = _dorong(hasil, ", ") akhir
                hasil = _dorong(hasil, "'#{buf}'")
                pertama = 0
                buf = ""
            akhir
            jika pertama == 0 maka hasil = _dorong(hasil, ", ") akhir
            jika kode == 10 maka hasil = _dorong(hasil, "0xA") akhir
            jika kode == 9 maka hasil = _dorong(hasil, "0x9") akhir
            jika kode == 13 maka hasil = _dorong(hasil, "0xD") akhir
            jika kode == 39 maka hasil = _dorong(hasil, "0x27") akhir
            pertama = 0
        selain
            buf = _dorong(buf, ch)
        akhir
        i += 1
    }
    jika panjang(buf) > 0 maka
        jika pertama == 0 maka hasil = _dorong(hasil, ", ") akhir
        hasil = _dorong(hasil, "'#{buf}'")
        pertama = 0
    akhir
    jika panjang(hasil) == 0 maka
        hasil = "''"
    akhir
    kembali hasil
}

milik PT_teks = petaBaru()

fungsi cg_data_string(s) {
    teks lbl = petaAmbil(PT_teks, s, "")
    jika lbl != "" maka kembali lbl akhir
    CG_str_cnt += 1
    lbl = "__s#{angkaTeks(CG_str_cnt)}"
    petaIsi(PT_teks, s, lbl)
    teks esc = cg_escape_str(s)
    cg_emit_data("    align 8
    #{lbl}:     db #{esc}, 0")
    kembali lbl
}

// analisis per fungsi
// Tiap nama yang muncul di badan fungsi dicatat sekali di larik-larik AN_* (satu indeks per nama).
//   AN_awal : sebutan pertama. 1 = dibaca/dipanggil, 2 = diisi tanpa tipe, 3 = dideklarasikan (parameter, bertipe, untuk, e)
//   AN_murni: 1 bila pasti variabel lokal, jadi boleh dipindah ke register
//   AN_jenis: 0 belum tahu, 1 bilangan bulat kecil, 2 pecahan, 3 angka, 4 apa saja, 5 teks, 6 larik
//   AN_nol  : 1 bila mungkin dibaca sebelum diisi (diawali kosong)
larik AN_nama  = []
milik AN_peta  = petaBaru()
larik AN_bobot = []
larik AN_awal  = []
larik AN_tulis = []
larik AN_murni = []
larik AN_jenis = []
larik AN_nol   = []
larik AN_lok   = []
larik AN_st    = []
larik AN_tugas = []

fungsi an_idx(nama) {
    kembali petaAmbil(AN_peta, nama, -1)
}

fungsi an_catat(nama, awal, bobot, tulis) {
    angka i = an_idx(nama)
    jika i < 0 maka
        petaIsi(AN_peta, nama, panjang(AN_nama))
        AN_nama  = _dorong(AN_nama, nama)
        AN_bobot = _dorong(AN_bobot, bobot)
        AN_awal  = _dorong(AN_awal, awal)
        AN_tulis = _dorong(AN_tulis, tulis)
        AN_murni = _dorong(AN_murni, 0)
        AN_jenis = _dorong(AN_jenis, 0)
        AN_nol   = _dorong(AN_nol, 0)
        AN_lok   = _dorong(AN_lok, "")
        AN_st    = _dorong(AN_st, 0)
        kembali panjang(AN_nama) - 1
    akhir
    AN_bobot[i] = AN_bobot[i] + bobot
    jika tulis == 1 maka
        AN_tulis[i] = 1
    akhir
    kembali i
}

fungsi an_bobot_dalam(b) {
    jika b >= 32768 maka
        kembali b
    akhir
    kembali b * 8
}

// urutannya sengaja sama dengan urutan codegen, karena sebutan pertama menentukan lokal atau global
fungsi an_kumpul(node, b) {
    jika tipe(node) != "larik" maka
        kembali 0
    akhir
    angka n = panjang(node)
    jika n == 0 maka
        kembali 0
    akhir
    angka i = 0
    jika tipe(node[0]) == "teks" maka
        teks t = node[0]
        jika t == "VAR" maka
            kembali an_catat(node[1], 1, b, 0)
        akhir
        jika t == "NUM" atau t == "STR" atau t == "DNUM" atau t == "BOOL" atau t == "LIT" atau t == "FUNGSI" maka
            kembali 0
        akhir
        jika t == "BINOP" maka
            an_kumpul(node[2], b)
            kembali an_kumpul(node[3], b)
        akhir
        jika t == "ASSIGN" maka
            an_kumpul(node[2], b)
            angka aw = 2
            teks td = ""
            jika n > 5 maka
                td = node[5]
                jika CG_in_fungsi == 1 maka
                    aw = 3
                akhir
            akhir
            angka ka = an_catat(node[1], aw, b, 1)
            AN_tugas = _dorong(AN_tugas, [ka, node[2], td])
            kembali 0
        akhir
        jika t == "COMPOUND" maka
            an_kumpul(node[3], b)
            angka kc = an_catat(node[1], 1, b + b, 1)
            AN_tugas = _dorong(AN_tugas, [kc, ["BINOP", karakter(node[2], 0), ["VAR", node[1], node[4]], node[3]], ""])
            kembali 0
        akhir
        jika t == "IDXASSIGN" maka
            an_kumpul(node[3], b)
            an_kumpul(node[2], b)
            kembali an_kumpul(node[1], b)
        akhir
        jika t == "INDEX" maka
            an_kumpul(node[2], b)
            kembali an_kumpul(node[1], b)
        akhir
        jika t == "PANGGIL" maka
            an_catat(node[1], 1, 0, 0)
            kembali an_kumpul(node[2], b)
        akhir
        jika t == "UNTUK" maka
            an_kumpul(node[2], b)
            angka ku = an_catat(node[1], 3, an_bobot_dalam(b), 1)
            AN_tugas = _dorong(AN_tugas, [ku, ["NULL"], ""])
            kembali an_kumpul(node[3], an_bobot_dalam(b))
        akhir
        jika t == "SELAMA" maka
            an_kumpul(node[1], an_bobot_dalam(b))
            kembali an_kumpul(node[2], an_bobot_dalam(b))
        akhir
        jika t == "ULANG" maka
            an_kumpul(node[1], b)
            kembali an_kumpul(node[2], an_bobot_dalam(b))
        akhir
        jika t == "COBA" maka
            an_kumpul(node[1], b)
            angka ke = an_catat("e", CG_in_fungsi + 2, b, 1)
            AN_tugas = _dorong(AN_tugas, [ke, ["NULL"], ""])
            kembali an_kumpul(node[2], b)
        akhir
        i = 1
    akhir
    selama i < n {
        an_kumpul(node[i], b)
        i += 1
    }
    kembali 0
}

// alur: variabel mana yang mungkin dibaca sebelum diisi
fungsi an_baca(node) {
    jika tipe(node) != "larik" maka
        kembali 0
    akhir
    angka n = panjang(node)
    jika n == 0 maka
        kembali 0
    akhir
    jika tipe(node[0]) == "teks" maka
        teks t = node[0]
        jika t == "NUM" atau t == "STR" atau t == "DNUM" atau t == "BOOL" atau t == "LIT" maka
            kembali 0
        akhir
        jika t == "VAR" atau t == "PANGGIL" maka
            angka k = an_idx(node[1])
            jika k >= 0 maka
                jika AN_st[k] == 0 maka
                    AN_nol[k] = 1
                akhir
            akhir
        akhir
    akhir
    angka i = 0
    selama i < n {
        an_baca(node[i])
        i += 1
    }
    kembali 0
}

fungsi an_isi(nama) {
    angka k = an_idx(nama)
    jika k >= 0 maka
        AN_st[k] = 1
    akhir
    kembali 0
}

fungsi an_putus(daftar) {
    angka n = panjang(daftar)
    jika n == 0 maka
        kembali 0
    akhir
    teks t = daftar[n - 1][0]
    jika t == "KEMBALI" atau t == "HENTIKAN" atau t == "LEWATI" maka
        kembali 1
    akhir
    kembali 0
}

fungsi an_irisan(a, b) {
    larik h = []
    angka i = 0
    selama i < panjang(a) {
        jika a[i] == 1 dan b[i] == 1 maka
            h = _dorong(h, 1)
        selain
            h = _dorong(h, 0)
        akhir
        i += 1
    }
    kembali h
}

fungsi an_salin_st() {
    kembali irisLarik(AN_st, 0, panjang(AN_st) - 1)
}

fungsi an_alir(daftar) {
    angka i = 0
    selama i < panjang(daftar) {
        an_alir_satu(daftar[i])
        i += 1
    }
    kembali 0
}

fungsi an_alir_satu(node) {
    teks t = node[0]
    jika t == "FUNGSI" maka
        kembali 0
    akhir
    jika t == "ASSIGN" maka
        an_baca(node[2])
        kembali an_isi(node[1])
    akhir
    jika t == "COMPOUND" maka
        an_baca(node[3])
        an_baca(["VAR", node[1]])
        kembali an_isi(node[1])
    akhir
    jika t == "JIKA" maka
        an_baca(node[1])
        larik awal = an_salin_st()
        an_alir(node[2])
        larik sesudah = AN_st
        AN_st = awal
        an_alir(node[3])
        jika an_putus(node[2]) == 1 maka
            kembali 0
        akhir
        jika an_putus(node[3]) == 1 maka
            AN_st = sesudah
            kembali 0
        akhir
        AN_st = an_irisan(AN_st, sesudah)
        kembali 0
    akhir
    jika t == "SELAMA" atau t == "ULANG" maka
        an_baca(node[1])
        larik awal2 = an_salin_st()
        an_alir(node[2])
        AN_st = awal2
        kembali 0
    akhir
    jika t == "UNTUK" maka
        an_baca(node[2])
        larik awal3 = an_salin_st()
        an_isi(node[1])
        an_alir(node[3])
        AN_st = awal3
        kembali 0
    akhir
    jika t == "MENTAH" maka
        kembali an_alir(node[1])
    akhir
    jika t == "COBA" maka
        larik awal4 = an_salin_st()
        an_alir(node[1])
        larik sesudah4 = AN_st
        AN_st = awal4
        an_isi("e")
        an_alir(node[2])
        AN_st = an_irisan(AN_st, sesudah4)
        kembali 0
    akhir
    jika t == "PILIH" maka
        an_baca(node[1])
        larik awal5 = an_salin_st()
        angka i = 0
        selama i < panjang(node[2]) {
            an_baca(node[2][i][0])
            an_alir_satu(node[2][i][1])
            AN_st = irisLarik(awal5, 0, panjang(awal5) - 1)
            i += 1
        }
        jika node[3] != 0 maka
            an_alir_satu(node[3])
        akhir
        AN_st = awal5
        kembali 0
    akhir
    kembali an_baca(node)
}

// tipe
fungsi an_gabung_jenis(a, b) {
    jika a == b atau b == 0 maka
        kembali a
    akhir
    jika a == 0 maka
        kembali b
    akhir
    jika a <= 3 dan b <= 3 maka
        jika a == 3 atau b == 3 maka
            kembali 3
        akhir
        kembali 2
    akhir
    kembali 4
}

// akarKuadrat(x) bawaan ditulis langsung sebagai instruksi
fungsi cg_akar(node) {
    jika node[0] != "PANGGIL" atau CG_akar_bawaan == 0 maka kembali 0 akhir
    jika node[1] != "akarKuadrat" atau panjang(node[2]) != 1 maka kembali 0 akhir
    kembali 1
}

fungsi cg_bawaan_asli(nama) {
    jika cg_arity(nama) >= 0 maka
        kembali 0
    akhir
    kembali cg_fungsi_dikenal(nama)
}

// jenis hasil ekspresi; kode sama dengan AN_jenis
fungsi cg_tipe(node) {
    teks t = node[0]
    jika RD_ada == 1 dan t != "VAR" maka
        teks jr = rd_jenis(node)
        jika rd_bulat(jr) == 1 maka kembali 3 akhir
        jika rd_pecahan(jr) == 1 maka kembali 2 akhir
    akhir
    jika t == "NUM" maka
        jika node[1] < 4503599627370496 maka
            kembali 1
        akhir
        kembali 3
    akhir
    jika t == "VAR" maka
        angka k = an_idx(node[1])
        jika k >= 0 maka
            jika AN_murni[k] == 1 maka
                kembali AN_jenis[k]
            akhir
        akhir
        kembali 4
    akhir
    jika t == "BINOP" maka
        teks op = node[1]
        jika op == "%" maka
            kembali 3
        akhir
        // penghitung: konstanta kecil yang hanya ditambah atau dikurangi paling banyak 16 tiap langkah
        // butuh waktu berhari-hari untuk mendekati 2^53, jadi tetap bilangan bulat kecil
        jika (op == "+" atau op == "-") dan node[3][0] == "NUM" maka
            jika node[3][1] <= 16 maka
                angka tp = cg_tipe(node[2])
                jika tp <= 1 maka kembali tp akhir
            akhir
        akhir
        jika op == "+" maka
            angka a = cg_tipe(node[2])
            jika a == 5 maka
                kembali 5
            akhir
            angka b = cg_tipe(node[3])
            jika b == 5 maka
                kembali 5
            akhir
            jika a == 4 atau b == 4 atau a == 6 atau b == 6 maka
                kembali 4
            akhir
            jika a == 2 atau b == 2 maka
                kembali 2
            akhir
            jika a == 0 atau b == 0 maka
                kembali 0
            akhir
            kembali 3
        akhir
        jika op == "-" atau op == "*" atau op == "/" maka
            angka c = cg_tipe(node[2])
            angka d = cg_tipe(node[3])
            jika c == 2 atau d == 2 maka
                kembali 2
            akhir
            jika c == 0 atau d == 0 maka
                kembali 0
            akhir
            kembali 3
        akhir
        kembali 4
    akhir
    jika t == "STR" atau t == "STRINTERP" maka
        kembali 5
    akhir
    jika t == "DNUM" maka
        jika panjang(node[1]) <= 16 maka
            kembali 2
        akhir
        kembali 3
    akhir
    jika t == "UNIOP" maka
        jika node[1] == "-" maka
            angka u = cg_tipe(node[2])
            jika u <= 2 maka
                kembali u
            akhir
            kembali 3
        akhir
        kembali 4
    akhir
    jika t == "ARRAY" maka kembali 6 akhir
    jika t == "PANGGIL" maka
        jika (node[1] == "tambah" atau node[1] == "_dorong") dan panjang(node[2]) == 2 maka
            jika cg_bawaan_asli(node[1]) == 1 maka
                angka tl = cg_tipe(node[2][0])
                jika tl == 6 atau tl == 0 maka kembali tl akhir
            akhir
        akhir
        jika node[1] == "panjang" dan panjang(node[2]) == 1 maka
            jika cg_bawaan_asli("panjang") == 1 maka kembali 1 akhir
        akhir
        jika node[1] == "panjang" atau node[1] == "kodeKarakter" atau node[1] == "teksAngka" atau cg_bit_nama(node[1]) == 1 maka
            jika cg_bawaan_asli(node[1]) == 1 maka
                kembali 3
            akhir
        akhir
    akhir
    kembali 4
}

fungsi an_tentukan_jenis() {
    angka ubah = 1
    selama ubah == 1 {
        ubah = 0
        angka i = 0
        selama i < panjang(AN_tugas) {
            larik tg = AN_tugas[i]
            angka k = tg[0]
            jika AN_murni[k] == 1 dan AN_jenis[k] != 4 dan rt_tipe(AN_nama[k]) == "" maka
                angka j = cg_tipe(tg[1])
                jika tg[2] == "angka" dan j >= 4 maka
                    j = 3
                akhir
                jika tg[2] == "teks" dan j != 0 maka
                    j = 5
                akhir
                jika tg[2] == "larik" maka j = 6 akhir
                angka baru = an_gabung_jenis(AN_jenis[k], j)
                jika baru != AN_jenis[k] maka
                    AN_jenis[k] = baru
                    ubah = 1
                akhir
            akhir
            i += 1
        }
    }
    angka m = 0
    selama m < panjang(AN_jenis) {
        jika AN_jenis[m] == 0 maka
            AN_jenis[m] = 4
        akhir
        m += 1
    }
    kembali 0
}

fungsi an_pilih_register(daftar, pecahan, batas) {
    angka r = 0
    selama r < panjang(daftar) {
        angka terbaik = 0 - 1
        angka nilai = batas - 1
        angka i = 0
        selama i < panjang(AN_nama) {
            jika AN_murni[i] == 1 dan AN_tulis[i] == 1 dan AN_bobot[i] > nilai maka
                jika AN_lok[i] == "" maka
                    jika (AN_jenis[i] == 2) == pecahan maka
                        terbaik = i
                        nilai = AN_bobot[i]
                    akhir
                akhir
            akhir
            i += 1
        }
        jika terbaik < 0 maka
            kembali r
        akhir
        AN_lok[terbaik] = daftar[r]
        r += 1
    }
    kembali r
}

fungsi an_reset() {
    AN_nama  = []
    AN_peta  = petaBaru()
    AN_bobot = []
    AN_awal  = []
    AN_tulis = []
    AN_murni = []
    AN_jenis = []
    AN_nol   = []
    AN_lok   = []
    AN_st    = []
    AN_tugas = []
    kembali 0
}

// params & badan -> isi semua AN_*; kembalian [jumlah register umum, jumlah register pecahan]
fungsi an_siapkan(params, body) {
    an_reset()
    angka p = 0
    selama p < panjang(params) {
        an_catat(params[p], 3, 1, 1)
        p += 1
    }
    an_kumpul(body, 1)
    angka i = 0
    selama i < panjang(AN_nama) {
        angka murni = 0
        jika AN_awal[i] == 3 maka
            murni = 1
        selain
            jika CG_in_fungsi == 1 maka
                jika AN_tulis[i] == 1 dan cg_is_global(AN_nama[i]) == 0 maka
                    murni = 1
                akhir
            selain
                jika AN_tulis[i] == 1 dan cg_ud_ada(CG_bebas, AN_nama[i]) == 0 maka
                    murni = 1
                akhir
            akhir
        akhir
        AN_murni[i] = murni
        i += 1
    }
    p = 0
    selama p < panjang(params) {
        AN_st[p] = 1
        p += 1
    }
    an_alir(body)
    i = 0
    selama i < panjang(AN_nama) {
        jika i < panjang(params) atau AN_nol[i] == 1 atau AN_murni[i] == 0 maka
            AN_jenis[i] = 4
        akhir
        jika AN_murni[i] == 0 maka
            AN_nol[i] = 1
        akhir
        teks tr = ""
        jika AN_murni[i] == 1 maka tr = rt_tipe(AN_nama[i]) akhir
        jika tr != "" maka
            AN_jenis[i] = 3
            jika rd_pecahan(tr) == 1 maka
                AN_jenis[i] = 2
                jika AN_nol[i] == 1 maka AN_jenis[i] = 4 akhir
            akhir
        akhir
        i += 1
    }
    an_tentukan_jenis()
    angka batas = 1
    jika CG_in_fungsi == 1 maka
        batas = 3
    akhir
    angka nr = an_pilih_register(["rbx", "r12", "r13", "r14", "r15"], salah, batas)
    angka nx = an_pilih_register(["xmm8", "xmm9", "xmm10", "xmm11", "xmm12", "xmm13"], benar, batas + 1)
    kembali [nr, nx]
}

// teks dan larik milik tunggal
// `s = s + x` dan `a = tambah(a, x)` boleh menambah langsung di ujung penyangga bila cuma satu
// variabel yang memegang alamatnya. Itu dicatat saat jalan: bit 4 di kepala objek ("milik").
//   - objek mendapat bit itu waktu disalin pertama kali oleh __plus_milik / __tambah_milik
//   - bit dilepas (__lepas) persis di tempat alamatnya bocor: diisi ke variabel lain, masuk larik,
//     jadi argumen, dikembalikan. Sesudah itu penambahan berikutnya menyalin dulu, jadi aman.
// tk_jalan menandai simpul VAR: node[3] = 1 bocor; 2 = alamat dipegang selama ada pemanggilan
// fungsi (bocor hanya bila variabelnya global dan ada fungsi yang mengisinya).
larik TK_titik    = []
larik TK_g_titik  = []
larik CG_ditulis  = []

fungsi cg_ada_panggil(node, semua) {
    jika tipe(node) != "larik" maka
        kembali 0
    akhir
    angka n = panjang(node)
    jika n == 0 maka
        kembali 0
    akhir
    jika tipe(node[0]) == "teks" maka
        jika node[0] == "STR" atau node[0] == "LIT" atau node[0] == "VAR" atau node[0] == "NUM" atau node[0] == "DNUM" maka
            kembali 0
        akhir
        jika node[0] == "PANGGIL" maka
            jika semua == 1 maka
                kembali 1
            akhir
            jika cg_bawaan_asli(node[1]) == 0 maka
                kembali 1
            akhir
        akhir
    akhir
    angka i = 0
    selama i < n {
        jika cg_ada_panggil(node[i], semua) == 1 maka
            kembali 1
        akhir
        i += 1
    }
    kembali 0
}

fungsi tk_tandai(node, m) {
    jika panjang(node) < 4 maka
        kembali 0
    akhir
    jika m == 1 atau node[3] == 0 maka
        node[3] = m
    akhir
    kembali 0
}

// operan yang isinya langsung disalin/dibaca: VAR di sini tidak bocor
fungsi tk_operan(node, bahaya) {
    jika node[0] == "VAR" maka
        jika bahaya == 1 maka
            tk_tandai(node, 2)
        akhir
        kembali 0
    akhir
    kembali tk_jalan(node, bahaya)
}

// [operan...] bila e berbentuk nama + a + b ... atau "#{nama}..."; selain itu []
fungsi cg_rantai(nama, e) {
    larik balik_ = []
    larik cur = e
    selama cur[0] == "BINOP" {
        jika cur[1] != "+" maka
            kembali []
        akhir
        balik_ = _dorong(balik_, cur[3])
        cur = cur[2]
    }
    larik hasil = []
    jika cur[0] == "VAR" dan panjang(balik_) > 0 maka
        jika cur[1] != nama maka
            kembali []
        akhir
        angka i = panjang(balik_) - 1
        selama i >= 0 {
            hasil = _dorong(hasil, balik_[i])
            i -= 1
        }
        kembali hasil
    akhir
    jika e[0] == "STRINTERP" maka
        larik ps = e[1]
        jika panjang(ps) < 2 maka
            kembali []
        akhir
        jika ps[0][0] != "EXPR" atau ps[1][0] != "LIT" maka
            kembali []
        akhir
        jika ps[0][1][0] != "VAR" maka
            kembali []
        akhir
        jika ps[0][1][1] != nama maka
            kembali []
        akhir
        angka j = 1
        selama j < panjang(ps) {
            jika ps[j][0] == "LIT" maka
                hasil = _dorong(hasil, ["STR", ps[j][1]])
            selain
                hasil = _dorong(hasil, ps[j][1])
            akhir
            j += 1
        }
    akhir
    kembali hasil
}

fungsi cg_bentuk_dorong(nama, e) {
    jika e[0] != "PANGGIL" maka
        kembali 0
    akhir
    jika e[1] != "tambah" dan e[1] != "_dorong" maka
        kembali 0
    akhir
    jika panjang(e[2]) != 2 maka
        kembali 0
    akhir
    jika cg_bawaan_asli(e[1]) == 0 maka
        kembali 0
    akhir
    jika e[2][0][0] != "VAR" maka
        kembali 0
    akhir
    jika e[2][0][1] != nama maka
        kembali 0
    akhir
    kembali 1
}

fungsi tk_sambung(nama, ops) {
    angka i = 0
    angka bahaya = cg_ada_panggil(ops, 0)
    selama i < panjang(ops) {
        jika ops[i][0] == "VAR" maka
            jika ops[i][1] == nama maka
                tk_tandai(ops[i], 1)
            akhir
        akhir
        tk_operan(ops[i], bahaya)
        i += 1
    }
    TK_titik = _dorong(TK_titik, nama)
    kembali bahaya
}

fungsi tk_jalan(node, bahaya) {
    jika tipe(node) != "larik" maka
        kembali 0
    akhir
    angka n = panjang(node)
    jika n == 0 maka
        kembali 0
    akhir
    angka i = 0
    jika tipe(node[0]) == "teks" maka
        teks t = node[0]
        jika t == "NUM" atau t == "STR" atau t == "DNUM" atau t == "BOOL" atau t == "LIT" atau t == "FUNGSI" maka
            kembali 0
        akhir
        jika t == "VAR" maka
            kembali tk_tandai(node, 1)
        akhir
        jika t == "ASSIGN" maka
            jika n <= 4 maka
                larik ops = cg_rantai(node[1], node[2])
                jika panjang(ops) > 0 maka
                    jika tk_sambung(node[1], ops) == 1 maka
                        larik kiri = node[2]
                        jika kiri[0] == "STRINTERP" maka
                            kiri = kiri[1][0][1]
                        akhir
                        selama kiri[0] == "BINOP" {
                            kiri = kiri[2]
                        }
                        tk_tandai(kiri, 2)
                    akhir
                    kembali 0
                akhir
                jika cg_bentuk_dorong(node[1], node[2]) == 1 maka
                    // nilai yang didorong ke larik disimpan apa adanya: VAR di situ bocor
                    larik nv = node[2][2][1]
                    jika nv[0] == "VAR" maka
                        tk_tandai(nv, 1)
                    akhir
                    jika tk_sambung(node[1], [nv]) == 1 maka
                        tk_tandai(node[2][2][0], 2)
                    akhir
                    kembali 0
                akhir
            akhir
            kembali tk_jalan(node[2], 0)
        akhir
        jika t == "COMPOUND" maka
            jika node[2] == "+=" maka
                tk_sambung(node[1], [node[3]])
                kembali 0
            akhir
            kembali tk_jalan(node[3], 0)
        akhir
        jika t == "CETAK" maka
            kembali tk_operan(node[1], 0)
        akhir
        jika t == "BINOP" atau t == "STRINTERP" atau t == "PANGGIL" maka
            jika bahaya == 0 maka
                bahaya = cg_ada_panggil(node, 0)
            akhir
        akhir
        jika t == "BINOP" maka
            tk_operan(node[2], bahaya)
            kembali tk_operan(node[3], bahaya)
        akhir
        jika t == "UNIOP" maka
            kembali tk_operan(node[2], bahaya)
        akhir
        jika t == "INDEX" maka
            tk_operan(node[1], bahaya)
            kembali tk_operan(node[2], bahaya)
        akhir
        jika t == "IDXASSIGN" maka
            tk_operan(node[1], 0)
            tk_operan(node[2], 0)
            kembali tk_jalan(node[3], 0)
        akhir
        jika t == "STRINTERP" maka
            larik ps = node[1]
            jika panjang(ps) >= 2 maka
                selama i < panjang(ps) {
                    jika ps[i][0] == "EXPR" maka
                        tk_operan(ps[i][1], bahaya)
                    akhir
                    i += 1
                }
                kembali 0
            akhir
        akhir
        jika t == "PANGGIL" maka
            teks nm = node[1]
            jika nm == "panjang" atau nm == "tipe" atau nm == "karakter" atau nm == "kodeKarakter" atau nm == "cariTeks" atau nm == "tulisFileTeks" atau nm == "cetakTanpaBaris" atau nm == "cetak" maka
                jika cg_bawaan_asli(nm) == 1 maka
                    selama i < panjang(node[2]) {
                        tk_operan(node[2][i], bahaya)
                        i += 1
                    }
                    kembali 0
                akhir
            akhir
        akhir
        i = 1
    akhir
    selama i < n {
        tk_jalan(node[i], bahaya)
        i += 1
    }
    kembali 0
}

// 1 bila variabel ini bukan bilangan, jadi mungkin memegang teks/larik miliknya sendiri
fungsi cg_milik(nama) {
    angka i = cg_cari(nama)
    jika i >= 0 maka
        jika CG_vars[i][2] < 4 maka
            kembali 0
        akhir
        kembali 1
    akhir
    jika cg_is_global(nama) maka
        kembali 1
    akhir
    kembali 0
}

// 1 bila membaca VAR ini harus melepas status milik lebih dulu
fungsi cg_bocor(node) {
    jika panjang(node) < 4 maka
        kembali 0
    akhir
    angka m = node[3]
    jika m == 0 maka
        kembali 0
    akhir
    teks nama = node[1]
    angka i = cg_cari(nama)
    jika i >= 0 maka
        jika m == 2 atau CG_vars[i][2] < 4 maka
            kembali 0
        akhir
        kembali cg_ud_ada(TK_titik, nama)
    akhir
    jika cg_ud_ada(TK_g_titik, nama) == 0 maka
        kembali 0
    akhir
    jika m == 2 maka
        kembali cg_ud_ada(CG_ditulis, nama)
    akhir
    kembali 1
}

// operan boleh dihitung sebelum `nama` dibaca (lihat cg_sambung)
fungsi cg_boleh_sambung(nama, ops) {
    jika cg_cari(nama) >= 0 maka
        kembali 1
    akhir
    jika cg_ud_ada(CG_ditulis, nama) == 0 maka
        kembali 1
    akhir
    kembali 1 - cg_ada_panggil(ops, 0)
}

// larik yang tidak keluar dari fungsinya
// Larik literal yang alamatnya tidak pernah disimpan di luar bingkai fungsi ditaruh di stack,
// jadi tidak menyentuh heap dan tidak menambah kerja GC. es_jalan mencatat variabel yang bocor;
// simpul ARRAY yang aman ditandai node[2] = 1.
//   bocor : dikembalikan, disalin ke variabel lain, jadi elemen larik lain, dilempar,
//           atau dikirim ke parameter yang di fungsi tujuannya bocor
//   aman  : dibaca lewat indeks, diisi lewat indeks, panjang(), dibandingkan, dicetak, diulang
// ES_param[f][j] = 1 bila parameter ke-j fungsi f bocor; dihitung berulang sampai tetap.
milik ES_nama  = petaBaru()
larik ES_param = []
larik ES_bocor = []
larik ES_situs = []
angka ES_tanda = 0
angka CG_tumpuk = 0

fungsi es_bocor(nama) {
    jika cg_ud_ada(ES_bocor, nama) == 0 maka
        ES_bocor = _dorong(ES_bocor, nama)
    akhir
    kembali 0
}

fungsi es_daftar(daftar) {
    angka i = 0
    selama i < panjang(daftar) {
        es_jalan(daftar[i])
        i += 1
    }
    kembali 0
}

// node hanya dibaca di tempat: VAR tidak bocor, larik literal boleh di stack
fungsi es_baca(node) {
    jika node[0] == "VAR" maka
        kembali 0
    akhir
    jika node[0] == "ARRAY" maka
        jika ES_tanda == 1 dan panjang(node) > 2 maka
            node[2] = 1
        akhir
        kembali es_daftar(node[1])
    akhir
    kembali es_jalan(node)
}

fungsi es_diisi(node, nama) {
    jika tipe(node) != "larik" maka
        kembali 0
    akhir
    angka n = panjang(node)
    jika n == 0 maka
        kembali 0
    akhir
    jika tipe(node[0]) == "teks" dan n > 1 maka
        teks t = node[0]
        jika t == "ASSIGN" atau t == "COMPOUND" atau t == "UNTUK" maka
            jika node[1] == nama maka
                kembali 1
            akhir
        akhir
        jika t == "STR" atau t == "LIT" atau t == "VAR" maka
            kembali 0
        akhir
    akhir
    angka i = 0
    selama i < n {
        jika es_diisi(node[i], nama) == 1 maka
            kembali 1
        akhir
        i += 1
    }
    kembali 0
}

// larik flag parameter fungsi `nama`, atau [] bila tidak dikenal
fungsi es_flag(nama) {
    angka i = petaAmbil(ES_nama, nama, -1)
    jika i < 0 maka kembali [] akhir
    kembali ES_param[i]
}

fungsi es_panggil(node) {
    teks nm = node[1]
    larik args = node[2]
    angka i = 0
    jika nm == "panjang" atau nm == "tipe" atau nm == "cetak" atau nm == "cetakTanpaBaris" atau nm == "gabungTeks" atau nm == "irisLarik" maka
        jika cg_bawaan_asli(nm) == 1 maka
            selama i < panjang(args) {
                es_baca(args[i])
                i += 1
            }
            kembali 0
        akhir
    akhir
    // gabung() dan prima() bisa berubah jadi larik berisi semua argumennya
    jika nm == "gabung" atau nm == "prima" maka
        kembali es_daftar(args)
    akhir
    larik fl = es_flag(nm)
    selama i < panjang(args) {
        angka bocor = 1
        jika i < 6 dan i < panjang(fl) maka
            bocor = fl[i]
        akhir
        jika bocor == 1 maka
            es_jalan(args[i])
        selain
            es_baca(args[i])
        akhir
        i += 1
    }
    kembali 0
}

fungsi es_jalan(node) {
    jika tipe(node) != "larik" maka
        kembali 0
    akhir
    angka n = panjang(node)
    jika n == 0 maka
        kembali 0
    akhir
    angka i = 0
    jika tipe(node[0]) == "teks" maka
        teks t = node[0]
        jika t == "NUM" atau t == "STR" atau t == "DNUM" atau t == "BOOL" atau t == "LIT" atau t == "FUNGSI" maka
            kembali 0
        akhir
        jika t == "VAR" maka
            kembali es_bocor(node[1])
        akhir
        jika t == "ASSIGN" maka
            larik e = node[2]
            jika e[0] == "ARRAY" maka
                ES_situs = _dorong(ES_situs, [node[1], e])
                kembali es_daftar(e[1])
            akhir
            jika n <= 4 maka
                jika cg_bentuk_dorong(node[1], e) == 1 maka
                    kembali es_jalan(e[2][1])
                akhir
            akhir
            kembali es_jalan(e)
        akhir
        jika t == "COMPOUND" maka
            kembali es_baca(node[3])
        akhir
        jika t == "BINOP" atau t == "INDEX" atau t == "UNIOP" maka
            jika t == "INDEX" maka
                es_baca(node[1])
            selain
                jika t == "BINOP" maka
                    es_baca(node[3])
                akhir
            akhir
            kembali es_baca(node[2])
        akhir
        jika t == "IDXASSIGN" maka
            es_baca(node[1])
            es_baca(node[2])
            kembali es_jalan(node[3])
        akhir
        jika t == "CETAK" maka
            kembali es_baca(node[1])
        akhir
        jika t == "STRINTERP" maka
            selama i < panjang(node[1]) {
                jika node[1][i][0] == "EXPR" maka
                    es_baca(node[1][i][1])
                akhir
                i += 1
            }
            kembali 0
        akhir
        jika t == "UNTUK" maka
            larik iter = node[2]
            jika iter[0] == "VAR" maka
                // badan loop yang mengisi ulang variabelnya akan menimpa larik yang sedang diulang
                jika es_diisi(node[3], iter[1]) == 1 atau node[1] == iter[1] maka
                    es_bocor(iter[1])
                akhir
            selain
                es_baca(iter)
            akhir
            kembali es_daftar(node[3])
        akhir
        jika t == "PANGGIL" maka
            kembali es_panggil(node)
        akhir
        i = 1
    akhir
    selama i < n {
        es_jalan(node[i])
        i += 1
    }
    kembali 0
}

fungsi es_satu(body) {
    ES_bocor = []
    ES_situs = []
    es_jalan(body)
    angka i = 0
    selama i < panjang(ES_situs) dan ES_tanda == 1 {
        larik st = ES_situs[i]
        jika cg_ud_ada(ES_bocor, st[0]) == 0 dan panjang(st[1]) > 2 maka
            st[1][2] = 1
        akhir
        i += 1
    }
    kembali 0
}

fungsi es_siapkan(fungsi_nodes, top_stmts) {
    ES_nama = petaBaru()
    ES_param = []
    ES_tanda = 0
    angka f = 0
    angka j = 0
    selama f < panjang(fungsi_nodes) {
        larik fl = []
        j = 0
        selama j < panjang(fungsi_nodes[f][2]) {
            fl = _dorong(fl, 0)
            j += 1
        }
        jika tidak petaAda(ES_nama, fungsi_nodes[f][1]) maka petaIsi(ES_nama, fungsi_nodes[f][1], f) akhir
        ES_param = _dorong(ES_param, fl)
        f += 1
    }
    angka ubah = 1
    selama ubah == 1 {
        ubah = 0
        f = 0
        selama f < panjang(fungsi_nodes) {
            es_satu(fungsi_nodes[f][3])
            j = 0
            selama j < panjang(fungsi_nodes[f][2]) {
                jika ES_param[f][j] == 0 maka
                    jika cg_ud_ada(ES_bocor, fungsi_nodes[f][2][j]) == 1 maka
                        ES_param[f][j] = 1
                        ubah = 1
                    akhir
                akhir
                j += 1
            }
            f += 1
        }
    }
    ES_tanda = 1
    f = 0
    selama f < panjang(fungsi_nodes) {
        es_satu(fungsi_nodes[f][3])
        f += 1
    }
    es_satu(top_stmts)
    kembali 0
}

// lokasi variabel
// CG_vars: [nama, lokasi, jenis]. Lokasi berupa operan NASM: "rbx", "xmm8", atau "qword [rbp-16]".
// Jenis 2 berarti isinya double mentah (bukan nilai bertag).
fungsi cg_slot() {
    CG_stack += 8
    kembali "qword [rbp-#{angkaTeks(CG_stack)}]"
}

fungsi cg_cari(nama) {
    angka i = panjang(CG_vars) - 1
    selama i >= 0 {
        jika CG_vars[i][0] == nama maka
            kembali i
        akhir
        i -= 1
    }
    kembali 0 - 1
}

fungsi cg_var_baru(nama) {
    angka i = cg_cari(nama)
    jika i >= 0 maka
        kembali i
    akhir
    teks lok = ""
    angka jn = 4
    angka k = an_idx(nama)
    jika k >= 0 maka
        jika AN_murni[k] == 1 maka
            jn  = AN_jenis[k]
            lok = AN_lok[k]
        akhir
    akhir
    jika lok == "" maka
        lok = cg_slot()
    akhir
    CG_vars = _dorong(CG_vars, [nama, lok, jn])
    kembali panjang(CG_vars) - 1
}

// indeks CG_vars tempat `nama` disimpan, atau -1 bila global
fungsi cg_tujuan(nama) {
    angka i = cg_cari(nama)
    jika i >= 0 maka
        kembali i
    akhir
    jika cg_is_global(nama) maka
        kembali 0 - 1
    akhir
    jika CG_in_fungsi == 1 maka
        kembali cg_var_baru(nama)
    akhir
    angka k = an_idx(nama)
    jika k >= 0 maka
        jika AN_murni[k] == 1 maka
            kembali cg_var_baru(nama)
        akhir
    akhir
    cg_global_daftar(nama)
    kembali 0 - 1
}

fungsi cg_muat_dbl(reg, lok) {
    jika karakter(lok, 0) == "x" maka
        cg_emit("    movapd #{reg}, #{lok}")
    selain
        cg_emit("    movsd #{reg}, #{lok}")
    akhir
    kembali 0
}

fungsi cg_simpan_dbl(lok) {
    jika karakter(lok, 0) == "x" maka
        cg_emit("    movapd #{lok}, xmm0")
    selain
        cg_emit("    movsd #{lok}, xmm0")
    akhir
    kembali 0
}

fungsi cg_var_load(nama, baris) {
    angka i = cg_cari(nama)
    jika RD_ada == 1 maka
        teks tr = rt_tipe(nama)
        jika rd_bulat(tr) == 1 atau rd_penunjuk(tr) == 1 maka kembali rd_kotak(["VAR", nama, baris], tr) akhir
    akhir
    jika i >= 0 maka
        jika CG_vars[i][2] == 2 maka
            cg_muat_dbl("xmm0", CG_vars[i][1])
            cg_emit("    call __norm_dbl")
        selain
            cg_emit("    mov  rax, #{CG_vars[i][1]}")
        akhir
        kembali 0
    akhir
    jika cg_is_global(nama) maka
        cg_emit("    mov  rax, qword [rel gv_#{nama}]")
        kembali 0
    akhir
    jika cg_fungsi_dikenal(nama) == 1 maka
        jika rs_cari(nama) >= 0 maka
            p_gagal("fungsi tak_aman dan eksternal hanya bisa dipanggil langsung, bukan dijadikan nilai", baris)
        akhir
        cg_emit("    lea  rax, [rel #{cg_label_fn(nama)}]   ; nilai fungsi (first-class)")
        kembali 0
    akhir
    p_gagal("variabel '#{nama}' belum pernah di-assign", baris)
}

fungsi cg_simpan_ke(i, nama) {
    jika i >= 0 maka
        cg_emit("    mov  #{CG_vars[i][1]}, rax")
    selain
        cg_emit("    mov  qword [rel gv_#{nama}], rax")
    akhir
    kembali 0
}

fungsi cg_var_store(nama) {
    kembali cg_simpan_ke(cg_tujuan(nama), nama)
}

larik ABI_REGS = ["rdi", "rsi", "rdx", "rcx", "r8", "r9"]

// operan sederhana
fungsi cg_r32(r) {
    angka c = kodeKarakter(karakter(r, 1))
    jika c >= 97 maka kembali "e" + potong(r, 1, 2) akhir
    kembali r + "d"
}

fungsi cg_r8(r) {
    jika r == "rax" maka kembali "al" akhir
    jika r == "rbx" maka kembali "bl" akhir
    jika r == "rcx" maka kembali "cl" akhir
    jika r == "rdx" maka kembali "dl" akhir
    // rsi, rdi, rbp, rsp -> sil, dil, bpl, spl
    teks huruf = karakter(r, 1)
    jika huruf == "s" atau huruf == "d" atau huruf == "b" maka kembali potong(r, 1, 2) + "l" akhir
    kembali r + "b"
}

// 1 bila ekspresi berupa bilangan bulat kecil yang nilainya tetap; nilainya di CG_kn
fungsi cg_konst(node) {
    teks t = node[0]
    jika t == "NUM" maka
        CG_kn = node[1]
        jika CG_kn < 1000000000 maka
            kembali 1
        akhir
        kembali 0
    akhir
    jika t == "UNIOP" maka
        jika node[1] == "-" maka
            jika cg_konst(node[2]) == 1 maka
                CG_kn = 0 - CG_kn
                kembali 1
            akhir
        akhir
        kembali 0
    akhir
    jika t == "BINOP" maka
        teks op = node[1]
        jika op == "+" atau op == "-" atau op == "*" maka
            jika cg_konst(node[2]) == 0 maka
                kembali 0
            akhir
            angka a = CG_kn
            jika cg_konst(node[3]) == 0 maka
                kembali 0
            akhir
            angka b = CG_kn
            jika op == "+" maka CG_kn = a + b akhir
            jika op == "-" maka CG_kn = a - b akhir
            jika op == "*" maka CG_kn = a * b akhir
            jika CG_kn < 1000000000 dan CG_kn > 0 - 1000000000 maka
                kembali 1
            akhir
        akhir
    akhir
    kembali 0
}

// operan NASM langsung (konstanta, register, memori) tanpa kode tambahan, atau "" bila perlu dihitung
fungsi cg_operan(node) {
    CG_op_imm = 0
    teks t = node[0]
    jika t == "VAR" maka
        jika cg_bocor(node) == 1 maka
            kembali ""
        akhir
        jika RD_ada == 1 maka
            teks tr = rt_tipe(node[1])
            jika rd_bulat(tr) == 1 atau rd_penunjuk(tr) == 1 maka kembali "" akhir
        akhir
        angka i = cg_cari(node[1])
        jika i >= 0 maka
            jika CG_vars[i][2] == 2 maka
                kembali ""
            akhir
            kembali CG_vars[i][1]
        akhir
        jika cg_is_global(node[1]) maka
            kembali "qword [rel gv_#{node[1]}]"
        akhir
        kembali ""
    akhir
    jika t == "BOOL" maka
        CG_op_imm = 1
        kembali angkaTeks(node[1] * 2 + 2)
    akhir
    jika t == "NULL" maka
        CG_op_imm = 1
        kembali "0"
    akhir
    jika cg_konst(node) == 1 maka
        CG_op_imm = 1
        kembali angkaTeks(CG_kn * 2 + 1)
    akhir
    kembali ""
}

fungsi cg_reg_var(op) {
    jika CG_op_imm == 1 atau op == "" maka
        kembali 0
    akhir
    jika karakter(op, 0) == "r" maka
        kembali 1
    akhir
    kembali 0
}

// node boleh dibaca belakangan (setelah node lain dihitung) tanpa mengubah hasil
fungsi cg_bisa_tunda(node, lain) {
    jika node[0] != "VAR" maka
        kembali 1
    akhir
    jika cg_cari(node[1]) >= 0 maka
        kembali 1
    akhir
    kembali 1 - cg_ada_panggil(lain, 1)
}

// kiri -> register CG_L, kanan -> register CG_R (atau konstanta bila CG_R_imm == 1)
fungsi cg_dua(l, r) {
    teks ol = cg_operan(l)
    angka lreg = cg_reg_var(ol)
    teks orr = cg_operan(r)
    angka rimm = CG_op_imm
    angka rreg = cg_reg_var(orr)
    CG_R_imm = 0
    jika orr != "" maka
        jika lreg == 1 maka
            CG_L = ol
        selain
            cg_expr(l)
            CG_L = "rax"
        akhir
        // bool dan kosong bukan bilangan: jangan ikut jalur cepat bilangan bulat
        jika rimm == 1 maka
            rimm = cg_konst(r)
        akhir
        CG_R_imm = rimm
        CG_R = orr
        jika rimm == 0 dan rreg == 0 maka
            cg_emit("    mov  rcx, #{orr}")
            CG_R = "rcx"
        akhir
        kembali 0
    akhir
    jika ol != "" maka
        jika cg_bisa_tunda(l, r) == 1 maka
            cg_expr(r)
            cg_emit("    mov  rcx, rax")
            jika lreg == 1 maka
                CG_L = ol
            selain
                cg_emit("    mov  rax, #{ol}")
                CG_L = "rax"
            akhir
            CG_R = "rcx"
            CG_R_imm = 0
            kembali 0
        akhir
    akhir
    cg_expr(l)
    // membaca satu elemen larik tidak menyentuh r8, jadi tidak perlu lewat stack
    angka ringan = 0
    jika r[0] == "INDEX" maka
        jika cg_operan(r[1]) != "" dan cg_operan(r[2]) != "" maka ringan = 1 akhir
    akhir
    jika ringan == 1 maka
        cg_emit("    mov  r8, rax")
    selain
        cg_emit("    push rax")
    akhir
    cg_expr(r)
    cg_emit("    mov  rcx, rax")
    jika ringan == 1 maka
        cg_emit("    mov  rax, r8")
    selain
        cg_emit("    pop  rax")
    akhir
    CG_L = "rax"
    CG_R = "rcx"
    CG_R_imm = 0
    kembali 0
}

// 1 bila kiri pasti bilangan bulat, 2 bila kanan, 3 bila keduanya
fungsi cg_pasti_int(kiri, kanan) {
    angka h = 0
    jika cg_tipe(kiri) == 1 maka h = 1 akhir
    jika cg_tipe(kanan) == 1 maka h += 2 akhir
    kembali h
}

// lompat ke llambat bila bukan dua-duanya bilangan bulat. 0 bila tidak perlu diuji sama sekali
fungsi cg_uji_int(l, r, rimm, llambat, pasti) {
    jika rimm == 1 maka pasti = bitOR(pasti, 2) akhir
    jika pasti == 3 maka kembali 0 akhir
    jika pasti == 1 maka
        cg_emit("    test #{cg_r8(r)}, 1")
        cg_emit("    jz   #{llambat}")
        kembali 1
    akhir
    jika pasti == 2 maka
        cg_emit("    test #{cg_r8(l)}, 1")
        cg_emit("    jz   #{llambat}")
        kembali 1
    akhir
    cg_emit("    mov  edx, #{cg_r32(l)}")
    cg_emit("    and  edx, #{cg_r32(r)}")
    cg_emit("    test dl, 1
    jz   #{llambat}")
    kembali 1
}

// pecahan tanpa kotak
fungsi cg_const_dbl(teks_) {
    angka i = 0
    selama i < panjang(CG_kd) {
        jika CG_kd[i] == teks_ maka
            kembali i
        akhir
        i += 1
    }
    CG_kd = _dorong(CG_kd, teks_)
    kembali panjang(CG_kd) - 1
}

// bilangan bulat sebagai isi pecahan 64 bit, ditulis heksadesimal
fungsi cg_bit_pecahan(nilai) {
    teks h = "0x"
    mentah {
        penunjuk<angka64> p = alokasi(8)
        penunjuk<mengambang64> d = alamat(p)
        angka64 n = nilai
        d[0] = mengambang64(n)
        n = p[0]
        bebas(p)
        angka64 geser = 60
        selama geser >= 0 {
            h = h + karakter("0123456789ABCDEF", bitAND(bitKanan(n, geser), 15))
            geser -= 4
        }
    }
    kembali h
}

fungsi cg_const_int_dbl(nilai) {
    angka i = 0
    selama i < panjang(CG_ki) {
        jika CG_ki[i] == nilai maka
            kembali i
        akhir
        i += 1
    }
    CG_ki = _dorong(CG_ki, nilai)
    cg_emit_data("    align 8")
    cg_emit_data("    __ki#{angkaTeks(i)}: dq " + cg_bit_pecahan(nilai))
    kembali i
}

// operan double siap pakai ("xmm8" / "qword [...]"), atau "" bila perlu dihitung
fungsi cg_dbl_operan(node) {
    teks t = node[0]
    jika t == "VAR" maka
        angka i = cg_cari(node[1])
        jika i >= 0 maka
            jika CG_vars[i][2] == 2 maka
                kembali CG_vars[i][1]
            akhir
        akhir
        kembali ""
    akhir
    jika t == "DNUM" maka
        kembali "qword [rel __kd_r + #{angkaTeks(cg_const_dbl(node[1]) * 8)}]"
    akhir
    jika cg_konst(node) == 1 maka
        kembali "qword [rel __ki#{angkaTeks(cg_const_int_dbl(CG_kn))}]"
    akhir
    kembali ""
}

// 1 bila menghitung node tidak pernah memanggil kode Loop lain (xmm4..xmm7 aman)
fungsi cg_murni_dbl(node) {
    teks t = node[0]
    jika t == "NUM" atau t == "DNUM" atau t == "VAR" maka
        kembali 1
    akhir
    jika t == "UNIOP" maka
        kembali cg_murni_dbl(node[2])
    akhir
    jika t == "INDEX" maka
        jika cg_murni_dbl(node[1]) == 1 maka
            kembali cg_murni_dbl(node[2])
        akhir
        kembali 0
    akhir
    jika t == "BINOP" maka
        teks op = node[1]
        jika op == "+" dan cg_tipe(node) >= 4 maka
            kembali 0
        akhir
        jika op == "+" atau op == "-" atau op == "*" atau op == "/" atau op == "%" maka
            jika cg_murni_dbl(node[2]) == 1 maka
                kembali cg_murni_dbl(node[3])
            akhir
        akhir
    akhir
    kembali 0
}

teks CG_DR = "xmm1"

// kiri -> xmm0, kanan -> CG_DR (xmm1, register variabel, atau memori).
// tukar = 1 bila urutannya bebas (+ dan *)
fungsi cg_dbl_dua(l, r, tukar) {
    CG_DR = "xmm1"
    teks mr = cg_dbl_operan(r)
    jika mr != "" maka
        cg_dbl(l)
        CG_DR = mr
        kembali 0
    akhir
    teks ml = cg_dbl_operan(l)
    jika ml != "" maka
        cg_dbl(r)
        jika tukar == 1 maka
            CG_DR = ml
            kembali 0
        akhir
        cg_emit("    movapd xmm1, xmm0")
        cg_muat_dbl("xmm0", ml)
        CG_DR = "xmm1"
        kembali 0
    akhir
    cg_dbl(l)
    jika CG_xd < 4 dan cg_murni_dbl(r) == 1 maka
        teks tmp = "xmm#{angkaTeks(CG_xd + 4)}"
        cg_emit("    movapd #{tmp}, xmm0")
        CG_xd += 1
        cg_dbl(r)
        CG_xd -= 1
        CG_DR = "xmm1"
        jika tukar == 1 maka
            CG_DR = tmp
            kembali 0
        akhir
        cg_emit("    movapd xmm1, xmm0
    movapd xmm0, #{tmp}")
        kembali 0
    akhir
    cg_emit("    sub  rsp, 8
    movsd qword [rsp], xmm0")
    cg_dbl(r)
    cg_emit("    movapd xmm1, xmm0
    movsd xmm0, qword [rsp]
    add  rsp, 8")
    CG_DR = "xmm1"
    kembali 0
}

// nilai bertag di rax -> xmm0. Jalur lurusnya untuk pecahan bila utama = 2, bilangan bulat bila 1.
// Bila `tolak` diisi, nilai yang bukan bilangan atau terlalu besar untuk pecahan 64 bit lompat ke sana
fungsi cg_buka_dbl(utama, tolak) {
    teks id = cg_label_baru()
    jika utama == 1 maka
        cg_emit("    test al, 1
    jz   __cz_#{id}
    sar  rax, 1
    pxor xmm0, xmm0
    cvtsi2sd xmm0, rax
__co_#{id}:")
        cg_dingin("__cz_#{id}:
    mov  rdi, rax
    call __to_dbl
    jmp  __co_#{id}")
        kembali 0
    akhir
    cg_emit("    mov  ecx, eax
    and  ecx, 3
    cmp  ecx, 2
    jne  __cz_#{id}
    cmp  rax, 4096
    jb   __cz_#{id}
    ror  rax, 3
    sub  rax, qword [rel __k_fl]
    movq xmm0, rax
__co_#{id}:")
    cg_dingin("__cz_#{id}:
    test al, 1")
    jika tolak != "" maka
        cg_dingin("    jz   #{tolak}")
    selain
        cg_dingin("    jz   __cy_#{id}")
    akhir
    cg_dingin("    sar  rax, 1")
    jika tolak != "" maka
        // |n| <= 2^53 supaya nilainya tetap eksak sebagai pecahan
        cg_dingin("    mov  rcx, 0x20000000000000
    add  rcx, rax
    shr  rcx, 54
    jnz  #{tolak}")
    akhir
    cg_dingin("    pxor xmm0, xmm0
    cvtsi2sd xmm0, rax
    jmp  __co_#{id}")
    jika tolak == "" maka
        cg_dingin("__cy_#{id}:
    mov  rdi, rax
    call __to_dbl
    jmp  __co_#{id}")
    akhir
    kembali 0
}

// Hitungan + - * dari nilai yang jenisnya baru ketahuan saat jalan, dan hasilnya diminta sebagai
// pecahan. Dihitung langsung sebagai pecahan tanpa bolak-balik memberi tag. Supaya bilangan bulat
// besar tetap eksak seperti biasa, begitu ada hasil antara mencapai 2^53 seluruh hitungan diulang
// lewat jalur bertag. Daunnya hanya variabel, elemen larik, dan konstanta, jadi aman diulang.
fungsi dm_boleh(node, dalam_) {
    // banyaknya operasi, atau -1 bila ada bagian yang tidak bisa
    teks t = node[0]
    jika RD_ada == 1 maka
        jika rd_eksak(rd_jenis(node)) == 1 maka kembali 0 - 1 akhir
    akhir
    jika t == "NUM" maka
        jika node[1] < 4503599627370496 maka kembali 0 akhir
        kembali 0 - 1
    akhir
    jika t == "VAR" maka
        angka j = cg_tipe(node)
        jika j == 5 atau j == 6 atau cg_bocor(node) == 1 maka kembali 0 - 1 akhir
        jika cg_cari(node[1]) < 0 dan cg_is_global(node[1]) == 0 maka kembali 0 - 1 akhir
        kembali 0
    akhir
    jika t == "INDEX" maka kembali cg_murni_dbl(node) - 1 akhir
    jika t == "BINOP" dan dalam_ < 4 maka
        teks op = node[1]
        jika op != "+" dan op != "-" dan op != "*" maka kembali 0 - 1 akhir
        angka tb = cg_tipe(node)
        jika tb != 3 dan tb != 4 maka kembali 0 - 1 akhir
        angka a = dm_boleh(node[2], dalam_ + 1)
        jika a < 0 maka kembali a akhir
        angka b = dm_boleh(node[3], dalam_ + 1)
        jika b < 0 maka kembali b akhir
        kembali a + b + 1
    akhir
    kembali 0 - 1
}

fungsi dm_hitung(node, tolak, akar) {
    jika node[0] != "BINOP" maka
        jika node[0] == "NUM" maka kembali cg_dbl(node) akhir
        cg_expr(node)
        jika cg_tipe(node) == 1 maka
            cg_emit("    sar  rax, 1
    pxor xmm0, xmm0")
            kembali cg_emit("    cvtsi2sd xmm0, rax")
        akhir
        kembali cg_buka_dbl(2, tolak)
    akhir
    teks op = node[1]
    larik l = node[2]
    larik r = node[3]
    teks kanan = "xmm0"
    dm_hitung(l, tolak, 0)
    // x * x cukup dibaca sekali
    jika dm_sama(l, r) == 0 maka
        kanan = ""
        jika r[0] == "NUM" maka kanan = cg_dbl_operan(r) akhir
        jika kanan == "" maka
            teks tmp = "xmm#{angkaTeks(CG_xd + 4)}"
            cg_emit("    movapd #{tmp}, xmm0")
            CG_xd += 1
            dm_hitung(r, tolak, 0)
            CG_xd -= 1
            kanan = tmp
            jika op == "-" maka
                cg_emit("    movapd xmm1, xmm0
    movapd xmm0, #{tmp}")
                kanan = "xmm1"
            akhir
        akhir
    akhir
    jika op == "+" maka cg_emit("    addsd xmm0, #{kanan}") akhir
    jika op == "-" maka cg_emit("    subsd xmm0, #{kanan}") akhir
    jika op == "*" maka cg_emit("    mulsd xmm0, #{kanan}") akhir
    jika akar == 0 maka
        cg_emit("    movapd xmm1, xmm0
    andpd xmm1, oword [rel __k_mutlak]
    ucomisd xmm1, qword [rel __k_2p53]
    jae  #{tolak}")
    akhir
    kembali 0
}

fungsi dm_sama(l, r) {
    jika l[0] != "VAR" atau r[0] != "VAR" maka kembali 0 akhir
    jika l[1] == r[1] maka kembali 1 akhir
    kembali 0
}

fungsi dm_sementara(node) {
    // banyaknya register sementara yang dibutuhkan dm_hitung
    jika node[0] != "BINOP" maka kembali 0 akhir
    angka a = dm_sementara(node[2])
    jika dm_sama(node[2], node[3]) == 1 maka kembali a akhir
    angka b = dm_sementara(node[3]) + 1
    jika b > a maka kembali b akhir
    kembali a
}

fungsi dm_coba(node) {
    // 1 bila node sudah dihitung ke xmm0 dengan cara di atas
    angka n = dm_boleh(node, 0)
    jika n < 1 atau n > 8 maka kembali 0 akhir
    jika CG_xd + dm_sementara(node) > 4 maka kembali 0 akhir
    teks id = cg_label_baru()
    teks tolak = "__dt_#{id}"
    larik kl = KL_nama
    dm_hitung(node, tolak, 1)
    cg_emit("__ds_#{id}:")
    larik kl_sesudah = KL_nama
    // jalur ulang ditulis di bagian dingin
    larik utama = CG_text
    CG_text = []
    KL_nama = kl
    cg_expr(node)
    cg_buka_dbl(1, "")
    larik ulang_ = CG_text
    CG_text = utama
    KL_nama = kl_sesudah
    cg_dingin("#{tolak}:")
    untuk b dalam ulang_ { cg_dingin(b) }
    cg_dingin("    jmp  __ds_#{id}")
    kembali 1
}

// hitung node langsung sebagai double mentah di xmm0
fungsi cg_dbl(node) {
    teks m = cg_dbl_operan(node)
    jika m != "" maka
        kembali cg_muat_dbl("xmm0", m)
    akhir
    teks t = node[0]
    jika RD_ada == 1 maka
        teks jr = rd_jenis(node)
        jika rd_bulat(jr) == 1 maka
            rd_int(node)
            cg_emit("    pxor xmm0, xmm0
    cvtsi2sd xmm0, rax")
            kembali 0
        akhir
        jika rd_pecahan(jr) == 1 dan (t == "PANGGIL" atau t == "INDEX") maka kembali rd_dbl(node) akhir
    akhir
    jika t == "BINOP" maka
        teks op = node[1]
        jika op == "/" atau (cg_tipe(node) == 2 dan op != "%") maka
            angka tukar = 0
            jika op == "+" atau op == "*" maka tukar = 1 akhir
            cg_dbl_dua(node[2], node[3], tukar)
            jika op == "+" maka cg_emit("    addsd xmm0, #{CG_DR}") akhir
            jika op == "-" maka cg_emit("    subsd xmm0, #{CG_DR}") akhir
            jika op == "*" maka cg_emit("    mulsd xmm0, #{CG_DR}") akhir
            jika op == "/" maka
                teks id = cg_label_baru()
                cg_emit("    xorpd xmm3, xmm3
    ucomisd xmm3, #{CG_DR}
    je   __dz_#{id}
__do_#{id}:
    divsd xmm0, #{CG_DR}")
                cg_dingin("__dz_#{id}:   ; bendera 7
    jp   __do_#{id}
    call __galat_bagi_nol
    jmp  #{CG_err_target}")
            akhir
            kembali 0
        akhir
    akhir
    jika t == "UNIOP" dan cg_tipe(node) == 2 maka
        cg_dbl(node[2])
        cg_emit("    xorpd xmm0, oword [rel __k_tanda]")
        kembali 0
    akhir
    jika cg_akar(node) == 1 maka
        // bilangan negatif diserahkan ke fungsi aslinya, supaya galatnya sama
        larik arg = node[2]
        cg_dbl(arg[0])
        teks ida = cg_label_baru()
        cg_emit("    xorpd xmm3, xmm3
    ucomisd xmm3, xmm0
    ja   __aq_#{ida}
    sqrtsd xmm0, xmm0")
        cg_dingin("__aq_#{ida}:
    mov  rdi, -1")
        cg_dingin("    call #{cg_label_fn("akarKuadrat")}")
        cg_dingin("    jmp  #{CG_err_target}")
        kembali 0
    akhir
    jika t == "BINOP" maka
        jika dm_coba(node) == 1 maka kembali 0 akhir
    akhir
    angka utama = 1
    jika t == "INDEX" atau t == "VAR" maka utama = 2 akhir
    cg_expr(node)
    kembali cg_buka_dbl(utama, "")
}

// teks
fungsi cg_teks(node) {
    jika node[0] == "LIT" maka
        cg_emit("    lea  rax, [rel #{cg_data_string(node[1])}]")
        kembali 0
    akhir
    larik nd = node
    jika node[0] == "EXPR" maka
        nd = node[1]
    akhir
    cg_expr(nd)
    jika cg_tipe(nd) != 5 maka
        cg_emit("    mov  rdi, rax
    call __ke_teks")
    akhir
    kembali 0
}

fungsi cg_bagian_teks(daftar, node) {
    jika node[0] == "STRINTERP" maka
        angka i = 0
        selama i < panjang(node[1]) {
            daftar = _dorong(daftar, node[1][i])
            i += 1
        }
        kembali daftar
    akhir
    kembali _dorong(daftar, node)
}

// a + b + c ... yang hasilnya pasti teks: panjang dihitung dulu, alokasi sekali saja
fungsi cg_rangkai(node) {
    larik balik_ = []
    larik cur = node
    angka lanjut = 1
    selama lanjut == 1 {
        lanjut = 0
        jika cur[0] == "BINOP" maka
            jika cur[1] == "+" dan cg_tipe(cur) == 5 maka
                balik_ = _dorong(balik_, cur[3])
                jika cg_tipe(cur[2]) == 5 maka
                    lanjut = 1
                akhir
                cur = cur[2]
            akhir
        akhir
    }
    larik bagian = cg_bagian_teks([], cur)
    angka i = panjang(balik_) - 1
    selama i >= 0 {
        bagian = cg_bagian_teks(bagian, balik_[i])
        i -= 1
    }
    angka n = panjang(bagian)
    jika n == 0 maka
        cg_emit("    lea  rax, [rel __tabel_kar]")
        kembali 0
    akhir
    cg_teks(bagian[0])
    jika n == 1 maka
        kembali 0
    akhir
    i = 1
    selama i < n {
        cg_emit("    push rax")
        cg_teks(bagian[i])
        i += 1
    }
    jika n == 2 maka
        cg_emit("    mov  rsi, rax
    pop  rdi
    call __str_concat")
        kembali 0
    akhir
    cg_emit("    push rax")
    cg_emit("    mov  edi, #{angkaTeks(n)}")
    cg_emit("    mov  rsi, rsp
    call __gabung_n")
    cg_emit("    add  rsp, #{angkaTeks(n * 8)}")
    kembali 0
}

// nama = nama + ops[0] + ops[1] ... dengan penyangga milik `nama` sendiri
fungsi cg_sambung(nama, ops, baris, rutin) {
    angka n = panjang(ops)
    angka i = 0
    teks tujuan = cg_operan(["VAR", nama, baris])
    jika tujuan == "" maka
        cg_var_load(nama, baris)
        kembali 0
    akhir
    selama i < n {
        cg_expr(ops[i])
        jika n > 1 maka
            cg_emit("    push rax")
        akhir
        i += 1
    }
    i = 0
    selama i < n {
        jika n > 1 maka
            cg_emit("    mov  rsi, qword [rsp + #{angkaTeks((n - 1 - i) * 8)}]")
        selain
            cg_emit("    mov  rsi, rax")
        akhir
        cg_emit("    mov  rdi, #{tujuan}
    call #{rutin}
    mov  #{tujuan}, rax")
        i += 1
    }
    jika n > 1 maka
        cg_emit("    add  rsp, #{angkaTeks(n * 8)}")
    akhir
    kembali 0
}

// ekspresi
fungsi cg_expr(node) {
    teks tip = node[0]
    jika RD_ada == 1 dan tip != "VAR" maka
        teks jr = rd_jenis(node)
        jika rd_eksak(jr) == 1 maka kembali rd_kotak(node, jr) akhir
    akhir

    jika tip == "VAR" maka
        cg_var_load(node[1], node[2])
        jika cg_bocor(node) == 1 maka
            cg_emit("    mov  rdi, rax
    call __lepas")
        akhir
        kembali 0
    akhir

    jika tip == "NUM" maka
        cg_emit("    mov  rax, #{angkaTeks(node[1] * 2 + 1)}")
        kembali 0
    akhir

    jika tip == "BINOP" maka
        jika cg_konst(node) == 1 maka
            cg_emit("    mov  rax, #{angkaTeks(CG_kn * 2 + 1)}")
            kembali 0
        akhir
        cg_binop(node)
        kembali 0
    akhir

    jika tip == "PANGGIL" maka
        jika cg_akar(node) == 1 maka
            cg_dbl(node)
            cg_emit("    call __norm_dbl")
            kembali 0
        akhir
        cg_panggil(node)
        kembali 0
    akhir

    jika tip == "STR" maka
        teks lbl = cg_data_string(node[1])
        cg_emit("    lea  rax, [rel #{lbl}]")
        kembali 0
    akhir

    jika tip == "INDEX" maka
        cg_index(node)
        kembali 0
    akhir

    jika tip == "STRINTERP" maka
        cg_rangkai(node)
        kembali 0
    akhir

    jika tip == "ARRAY" maka
        cg_array(node)
        kembali 0
    akhir

    jika tip == "BOOL" maka
        cg_emit("    mov  eax, #{angkaTeks(node[1] * 2 + 2)}")
        kembali 0
    akhir

    jika tip == "DNUM" maka
        cg_emit("    mov  rax, qword [rel __kd_b + #{angkaTeks(cg_const_dbl(node[1]) * 8)}]")
        kembali 0
    akhir

    jika tip == "NULL" maka
        cg_emit("    xor  eax, eax")
        kembali 0
    akhir

    jika tip == "UNIOP" maka
        jika node[1] == "-" maka
            jika cg_konst(node) == 1 maka
                cg_emit("    mov  rax, #{angkaTeks(CG_kn * 2 + 1)}")
                kembali 0
            akhir
            jika cg_tipe(node) == 2 maka
                cg_dbl(node)
                cg_emit("    call __norm_dbl")
                kembali 0
            akhir
            cg_expr(node[2])
            cg_emit("    mov  rdi, rax
    call __op_neg")
            kembali 0
        akhir
        cg_nilai_kond(node)
        kembali 0
    akhir

    cg_emit("    ; expr tak dikenal: #{tip}
    xor  eax, eax")
}

// kondisi sebagai nilai: benar = 4, salah = 2
fungsi cg_nilai_kond(node) {
    teks id = cg_label_baru()
    cg_kond(node, "__vs_#{id}", 0)
    cg_emit("    mov  eax, 4
    jmp  __ve_#{id}
__vs_#{id}:
    mov  eax, 2
__ve_#{id}:")
    kembali 0
}

// lompat ke lb bila kebenaran node == arah, selain itu jatuh ke bawah
fungsi cg_kond(node, lb, arah) {
    teks tip = node[0]
    jika tip == "UNIOP" maka
        jika node[1] == "tidak" maka
            kembali cg_kond(node[2], lb, 1 - arah)
        akhir
    akhir
    jika tip == "BOOL" maka
        jika node[1] == arah maka
            cg_emit("    jmp  #{lb}")
        akhir
        kembali 0
    akhir
    jika tip == "BINOP" maka
        teks op = node[1]
        jika op == "dan" atau op == "atau" maka
            angka henti = 0
            jika op == "atau" maka
                henti = 1
            akhir
            // sisi kanan belum tentu dihitung, jadi yang dipelajari di sana dilupakan lagi
            jika arah == henti maka
                cg_kond(node[2], lb, arah)
                larik kl1 = KL_nama
                cg_kond(node[3], lb, arah)
                KL_nama = kl1
                kembali 0
            akhir
            teks ls = "__kp_#{cg_label_baru()}"
            cg_kond(node[2], ls, henti)
            larik kl2 = KL_nama
            cg_kond(node[3], lb, arah)
            KL_nama = kl2
            cg_emit("#{ls}:")
            kembali 0
        akhir
        jika RD_mode == 1 dan rd_hitungan(op) == 0 maka
            jika rd_banding(node, lb, arah) == 1 maka kembali 0 akhir
        akhir
        jika op == "==" maka
            kembali cg_kond_setara(node, lb, arah)
        akhir
        jika op == "!=" maka
            kembali cg_kond_setara(node, lb, 1 - arah)
        akhir
        jika op == "<" atau op == ">" atau op == "<=" atau op == ">=" maka
            kembali cg_kond_banding(node, lb, arah)
        akhir
    akhir
    cg_expr(node)
    cg_emit("    cmp  rax, 2")
    jika arah == 1 maka
        cg_emit("    ja   #{lb}")
    selain
        cg_emit("    jbe  #{lb}")
    akhir
    kembali 0
}

fungsi cg_kond_banding(node, lb, arah) {
    teks op = node[1]
    jika cg_tipe(node[2]) == 2 atau cg_tipe(node[3]) == 2 maka
        cg_dbl_dua(node[2], node[3], 0)
        jika op == "<" atau op == "<=" maka
            jika CG_DR != "xmm1" maka cg_muat_dbl("xmm1", CG_DR) akhir
            cg_emit("    ucomisd xmm1, xmm0")
        selain
            cg_emit("    ucomisd xmm0, #{CG_DR}")
        akhir
        teks jd = "jb  "
        jika op == "<" atau op == ">" maka
            jd = "jbe "
            jika arah == 1 maka jd = "ja  " akhir
        selain
            jika arah == 1 maka jd = "jae " akhir
        akhir
        cg_emit("    #{jd} #{lb}")
        kembali 0
    akhir
    teks ya = "jl  "
    teks bukan = "jge "
    teks rutin = "__op_lt"
    jika op == ">" maka
        ya = "jg  "
        bukan = "jle "
        rutin = "__op_gt"
    akhir
    jika op == "<=" maka
        ya = "jle "
        bukan = "jg  "
        rutin = "__op_le"
    akhir
    jika op == ">=" maka
        ya = "jge "
        bukan = "jl  "
        rutin = "__op_ge"
    akhir
    teks id = cg_label_baru()
    cg_dua(node[2], node[3])
    teks l = CG_L
    teks r = CG_R
    angka diuji = cg_uji_int(l, r, CG_R_imm, "__kl_#{id}", cg_pasti_int(node[2], node[3]))
    cg_emit("    cmp  #{l}, #{r}")
    jika arah == 1 maka
        cg_emit("    #{ya} #{lb}")
    selain
        cg_emit("    #{bukan} #{lb}")
    akhir
    jika diuji == 0 maka kembali 0 akhir
    cg_emit("__kn_#{id}:")
    cg_dingin("__kl_#{id}:
    mov  rdi, #{l}
    mov  rsi, #{r}
    call #{rutin}
    cmp  eax, 4")
    jika arah == 1 maka
        cg_dingin("    je   #{lb}")
    selain
        cg_dingin("    jne  #{lb}")
    akhir
    cg_dingin("    jmp  __kn_#{id}")
    kembali 0
}

// byte ke-mulai sampai mulai + 7 dari s sebagai angka heksadesimal, byte pertama di bawah
fungsi cg_byte_lit(s, n) {
    teks h = "0x"
    mentah {
        penunjuk<angka8> p = alamat(s)
        angka64 i = n
        selama i > 0 {
            i -= 1
            angka64 b = p[i]
            h = h + karakter("0123456789ABCDEF", bitKanan(b, 4)) + karakter("0123456789ABCDEF", bitAND(b, 15))
        }
    }
    kembali h
}

// a (register) dibandingkan dengan teks tetap s: lompat ke lbeda bila tidak sama, selain itu jatuh ke
// bawah. Sampai 7 byte selesai dengan satu kali baca, tanpa memanggil apa pun
fungsi cg_uji_lit(a, s, lbeda, pasti_teks) {
    angka n = panjang(s)
    jika pasti_teks == 0 maka
        cg_emit("    test #{cg_r8(a)}, 7")
        cg_emit("    jnz  #{lbeda}
    test #{a}, #{a}
    jz   #{lbeda}")
    akhir
    jika n < 8 maka
        // byte nol di ujung ikut dibandingkan, jadi panjangnya juga harus sama
        jika n == 0 maka cg_emit("    cmp  byte [#{a}], 0") akhir
        jika n == 1 maka cg_emit("    cmp  word [#{a}], #{cg_byte_lit(s, 1)}") akhir
        jika n == 2 maka
            cg_emit("    mov  ecx, dword [#{a}]
    and  ecx, 0xFFFFFF")
            cg_emit("    cmp  ecx, #{cg_byte_lit(s, 2)}")
        akhir
        jika n == 3 maka cg_emit("    cmp  dword [#{a}], #{cg_byte_lit(s, 3)}") akhir
        jika n > 3 maka
            cg_emit("    mov  rdx, #{cg_byte_lit(s, n)}")
            jika n == 7 maka
                cg_emit("    cmp  qword [#{a}], rdx")
            selain
                cg_emit("    mov  rcx, qword [#{a}]
    xor  rcx, rdx")
                cg_emit("    shl  rcx, #{angkaTeks(56 - n * 8)}")
            akhir
        akhir
        kembali cg_emit("    jne  #{lbeda}")
    akhir
    teks id = cg_label_baru()
    cg_emit("    lea  rsi, [rel #{cg_data_string(s)}]")
    cg_emit("    cmp  #{a}, rsi
    je   __sl_#{id}")
    cg_emit("    mov  rdx, #{cg_byte_lit(s, 8)}")
    cg_emit("    cmp  qword [#{a}], rdx
    jne  #{lbeda}
    mov  rdi, #{a}
    call __setara
    cmp  eax, 4
    jne  #{lbeda}")
    kembali cg_emit("__sl_#{id}:")
}

// tipe(x) == "larik" atau "teks": periksa kepala objeknya langsung. 0 bila bentuknya lain
fungsi cg_uji_tipe(l, s, lbeda) {
    jika l[0] != "PANGGIL" atau (s != "larik" dan s != "teks") maka kembali 0 akhir
    jika l[1] != "tipe" atau panjang(l[2]) != 1 maka kembali 0 akhir
    jika cg_bawaan_asli("tipe") == 0 maka kembali 0 akhir
    jika RD_ada == 1 maka
        jika rd_eksak(rd_jenis(l[2][0])) == 1 maka kembali 0 akhir
    akhir
    cg_expr(l[2][0])
    cg_emit("    test al, 3
    jnz  #{lbeda}
    cmp  rax, 4096
    jb   #{lbeda}
    cmp  qword [rax], TANDA_LARIK")
    jika s == "teks" maka
        cg_emit("    je   #{lbeda}
    cmp  qword [rax], TANDA_PECAHAN
    je   #{lbeda}")
        kembali 1
    akhir
    cg_emit("    jne  #{lbeda}")
    // peta, koneksi, dan sejenisnya juga larik di dalamnya, tapi diawali tanda khusus
    teks ls = "__sl_#{cg_label_baru()}"
    cg_emit("    cmp  qword [rax + 8], 3
    jl   #{ls}
    lea  rcx, [rel __s_tanda]
    cmp  qword [rax + 24], rcx
    je   #{lbeda}
#{ls}:")
    kembali 1
}

fungsi cg_kond_setara(node, lb, arah) {
    teks lompat = "jne "
    jika arah == 1 maka
        lompat = "je  "
    akhir
    larik l = node[2]
    larik r = node[3]
    jika l[0] == "STR" maka
        l = node[3]
        r = node[2]
    akhir
    jika r[0] == "STR" dan l[0] != "STR" maka
        teks lt = lb
        jika arah == 1 maka lt = "__sn_#{cg_label_baru()}" akhir
        jika cg_uji_tipe(l, r[1], lt) == 1 maka
            jika arah == 1 maka
                cg_emit("    jmp  #{lb}
#{lt}:")
            akhir
            kembali 0
        akhir
        angka pasti_teks = 0
        jika cg_tipe(l) == 5 maka pasti_teks = 1 akhir
        teks al = cg_operan(l)
        jika al == "" atau cg_reg_var(al) == 0 maka
            cg_expr(l)
            al = "rax"
        akhir
        jika arah == 0 maka kembali cg_uji_lit(al, r[1], lb, pasti_teks) akhir
        cg_uji_lit(al, r[1], lt, pasti_teks)
        cg_emit("    jmp  #{lb}")
        kembali cg_emit("#{lt}:")
    akhir
    l = node[2]
    r = node[3]
    // konstanta bulat/bool/kosong hanya setara dengan nilai yang bitnya sama persis
    cg_operan(l)
    jika CG_op_imm == 1 maka
        l = node[3]
        r = node[2]
    akhir
    teks orr = cg_operan(r)
    jika CG_op_imm == 1 maka
        teks ol = cg_operan(l)
        jika ol == "" atau CG_op_imm == 1 maka
            cg_expr(l)
            ol = "rax"
        akhir
        cg_emit("    cmp  #{ol}, #{orr}
    #{lompat} #{lb}")
        kembali 0
    akhir
    cg_dua(l, r)
    teks a = CG_L
    teks b = CG_R
    angka ta = cg_tipe(l)
    angka tb = cg_tipe(r)
    jika ta == 5 atau tb == 5 maka
        cg_emit("    mov  rdi, #{a}
    mov  rsi, #{b}
    call __setara
    cmp  eax, 4
    #{lompat} #{lb}")
        kembali 0
    akhir
    jika cg_pasti_int(l, r) > 0 maka
        // bilangan bulat hanya setara dengan nilai yang bitnya sama persis
        cg_emit("    cmp  #{a}, #{b}
    #{lompat} #{lb}")
        kembali 0
    akhir
    teks id = cg_label_baru()
    cg_emit("    mov  edx, #{cg_r32(a)}")
    cg_emit("    or   edx, #{cg_r32(b)}")
    cg_emit("    test dl, 1
    jz   __kl_#{id}
    cmp  #{a}, #{b}
    #{lompat} #{lb}
__kn_#{id}:")
    cg_dingin("__kl_#{id}:
    mov  rdi, #{a}
    mov  rsi, #{b}
    call __setara
    cmp  eax, 4
    #{lompat} #{lb}
    jmp  __kn_#{id}")
    kembali 0
}

fungsi cg_binop(node) {
    teks op = node[1]
    jika op == "dan" atau op == "atau" atau op == "==" atau op == "!=" atau op == "<" atau op == ">" atau op == "<=" atau op == ">=" maka
        cg_nilai_kond(node)
        kembali 0
    akhir
    angka t = cg_tipe(node)
    jika t == 5 maka
        cg_rangkai(node)
        kembali 0
    akhir
    jika t == 2 maka
        cg_dbl(node)
        cg_emit("    call __norm_dbl")
        kembali 0
    akhir
    cg_hitung(node[1], node[2], node[3], "__plus")
    kembali 0
}

// aritmatika bertag: jalur cepat untuk bilangan bulat, sisanya ke rutin runtime
fungsi cg_hitung(op, kiri, kanan, rutin_plus) {
    teks id = cg_label_baru()
    teks lambat = "__al_#{id}"
    teks selesai = "__as_#{id}"
    cg_dua(kiri, kanan)
    teks l = CG_L
    teks r = CG_R
    angka imm = CG_R_imm
    angka pasti = cg_pasti_int(kiri, kanan)
    angka n = 0
    jika imm == 1 maka
        cg_konst(kanan)
        n = CG_kn
    akhir

    jika op == "/" atau op == "%" maka
        teks rutin_b = "__op_mod"
        jika op == "/" maka
            rutin_b = "__op_div"
        akhir
        cg_emit("    mov  rdi, #{l}")
        angka pangkat = 0
        jika imm == 1 dan n > 1 dan op == "%" maka
            jika bitAND(n, n - 1) == 0 maka
                pangkat = 1
            akhir
        akhir
        jika imm == 1 dan n > 1 maka
            jika bitAND(pasti, 1) == 0 maka
                cg_emit("    test dil, 1
    jz   #{lambat}")
            akhir
            jika pangkat == 1 maka
                cg_emit("    test rdi, rdi
    js   #{lambat}
    mov  rax, rdi")
                cg_emit("    and  rax, #{angkaTeks(n * 2 - 1)}")
            selain
                // hasil bagi = 64 bit teratas dari x * (2^64/n + 1), eksak untuk 0 <= x < 2^32
                cg_emit("    mov  rcx, rdi
    shr  rcx, 1
    mov  rdx, rcx
    shr  rdx, 32
    jnz  #{lambat}")
                cg_emit("    mov  rax, 0xFFFFFFFFFFFFFFFF / #{angkaTeks(n)} + 1")
                cg_emit("    mul  rcx")
                jika op == "%" maka
                    cg_emit("    imul rdx, rdx, #{angkaTeks(n)}")
                    cg_emit("    sub  rcx, rdx
    lea  rax, [rcx*2 + 1]")
                selain
                    cg_emit("    imul rax, rdx, #{angkaTeks(n)}")
                    cg_emit("    cmp  rax, rcx
    jne  #{lambat}
    lea  rax, [rdx*2 + 1]")
                akhir
            akhir
            cg_emit("#{selesai}:")
            cg_dingin("#{lambat}:
    mov  rsi, #{r}
    call #{rutin_b}
    jmp  #{selesai}")
            kembali 0
        akhir
        cg_emit("    mov  rsi, #{r}
    call #{rutin_b}")
        jika op == "/" maka
            jika imm == 0 atau n == 0 maka
                cg_emit("    cmp  byte [rel __g_error], 0
    jne  #{CG_err_target}")
            akhir
        akhir
        kembali 0
    akhir

    teks rutin = rutin_plus
    jika op == "-" maka rutin = "__op_sub" akhir
    jika op == "*" maka rutin = "__op_mul" akhir

    jika imm == 1 maka
        jika l != "rax" maka
            cg_emit("    mov  rax, #{l}")
        akhir
        angka diuji = 0
        jika bitAND(pasti, 1) == 0 maka
            cg_emit("    test al, 1
    jz   #{lambat}")
            diuji = 1
        akhir
        jika op == "*" maka
            cg_emit("    mov  rdx, rax
    sar  rdx, 1")
            cg_emit("    imul rdx, rdx, #{angkaTeks(n * 2)}")
            cg_emit("    jo   #{lambat}
    lea  rax, [rdx + 1]")
        selain
            teks ins = "add "
            teks balik_ = "sub "
            jika op == "-" maka
                ins = "sub "
                balik_ = "add "
            akhir
            cg_emit("    #{ins} rax, #{angkaTeks(n * 2)}")
            // bilangan bulat kecil digeser sedikit: tidak mungkin meluap
            jika diuji == 0 dan n >= 0 dan n <= 16 maka kembali 0 akhir
            cg_emit("    jo   __ao_#{id}")
            cg_dingin("__ao_#{id}:")
            cg_dingin("    #{balik_} rax, #{angkaTeks(n * 2)}")
        akhir
        cg_emit("#{selesai}:")
        cg_dingin("#{lambat}:
    mov  rdi, rax
    mov  rsi, #{r}
    call #{rutin}
    jmp  #{selesai}")
        kembali 0
    akhir

    cg_uji_int(l, r, 0, lambat, pasti)
    jika op == "+" maka
        cg_emit("    lea  rdx, [#{l} - 1]
    add  rdx, #{r}
    jo   #{lambat}
    mov  rax, rdx")
    akhir
    jika op == "-" maka
        cg_emit("    mov  rdx, #{l}
    sub  rdx, #{r}
    jo   #{lambat}
    lea  rax, [rdx + 1]")
    akhir
    jika op == "*" maka
        cg_emit("    mov  rdx, #{l}
    sar  rdx, 1
    lea  rsi, [#{r} - 1]
    imul rdx, rsi
    jo   #{lambat}
    lea  rax, [rdx + 1]")
    akhir
    cg_emit("#{selesai}:")
    cg_dingin("#{lambat}:
    mov  rdi, #{l}
    mov  rsi, #{r}
    call #{rutin}
    jmp  #{selesai}")
    kembali 0
}

angka CG_gabung_bawaan = 0
angka CG_prima_bawaan = 0
angka CG_akar_bawaan = 0

// hitung semua argumen lalu taruh di register ABI
fungsi cg_argumen(args) {
    angka n = panjang(args)
    angka i = 0
    jika n > 6 maka
        selama i < n {
            cg_expr(args[i])
            cg_emit("    push rax")
            i += 1
        }
        i = n - 1
        selama i >= 0 {
            jika i < 6 maka
                cg_emit("    pop  #{ABI_REGS[i]}")
            selain
                cg_emit("    pop  rax   ; arg >6 - dibuang")
            akhir
            i -= 1
        }
        kembali 0
    akhir
    // argumen sederhana dimuat langsung ke registernya setelah yang rumit selesai dihitung
    larik rumit = []
    larik mudah = []
    angka ekor = 1
    i = n - 1
    selama i >= 0 {
        teks o = ""
        jika args[i][0] == "STR" maka
            o = "STR"
        selain
            o = cg_operan(args[i])
            jika o != "" dan ekor == 0 maka
                jika cg_bisa_tunda(args[i], args) == 0 maka
                    o = ""
                akhir
            akhir
        akhir
        jika o == "" maka
            ekor = 0
            rumit = _dorong(rumit, i)
        selain
            mudah = _dorong(mudah, [i, o])
        akhir
        i -= 1
    }
    angka nr = panjang(rumit)
    i = nr - 1
    selama i >= 0 {
        cg_expr(args[rumit[i]])
        jika i > 0 maka
            cg_emit("    push rax")
        selain
            cg_emit("    mov  #{ABI_REGS[rumit[0]]}, rax")
        akhir
        i -= 1
    }
    i = 1
    selama i < nr {
        cg_emit("    pop  #{ABI_REGS[rumit[i]]}")
        i += 1
    }
    i = 0
    selama i < panjang(mudah) {
        teks rg = ABI_REGS[mudah[i][0]]
        jika mudah[i][1] == "STR" maka
            cg_emit("    lea  #{rg}, [rel #{cg_data_string(args[mudah[i][0]][1])}]")
        selain
            cg_emit("    mov  #{rg}, #{mudah[i][1]}")
        akhir
        i += 1
    }
    kembali 0
}

fungsi cg_galat_dingin(lb, pesan) {
    cg_dingin("#{lb}:")
    jika mulaiDengan(pesan, "Baris ") maka
        angka p = cariTeks(pesan, ": ")
        teks nomor = potong(pesan, 6, p - 6)
        cg_dingin("    lea  rcx, [rel #{cg_data_string(iris(pesan, p + 2, panjang(pesan)))}]")
        cg_dingin("    mov  edx, #{nomor}
    call __galat_baris
    jmp  #{CG_err_target}")
        kembali 0
    akhir
    cg_dingin("    lea  rdi, [rel #{cg_data_string(pesan)}]")
    cg_dingin("    call __galat_pesan
    jmp  #{CG_err_target}")
    kembali 0
}

fungsi cg_bit_nama(nama) {
    jika nama == "bitAND" atau nama == "bitOR" atau nama == "bitXOR" atau nama == "bitKiri" atau nama == "bitKanan" maka kembali 1 akhir
    kembali 0
}

// operasi bit pada dua bilangan bulat ditulis langsung; selain itu lewat pemeriksaan dan rutin runtime
fungsi cg_bit(nama, args, baris) {
    teks id = cg_label_baru()
    cg_konst(args[1])
    angka geser = CG_kn
    angka tetap = cg_konst(args[1])
    cg_argumen(args)
    cg_emit("    mov  edx, edi
    and  edx, esi
    test dl, 1
    jz   __bl_#{id}
    mov  rax, rdi")
    jika nama == "bitAND" maka cg_emit("    and  rax, rsi") akhir
    jika nama == "bitOR" maka cg_emit("    or   rax, rsi") akhir
    jika nama == "bitXOR" maka
        cg_emit("    xor  rax, rsi
    or   rax, 1")
    akhir
    jika nama == "bitKiri" atau nama == "bitKanan" maka
        jika tetap == 0 atau geser < 0 atau geser > 60 maka
            // besar geseran baru diketahui saat jalan: hanya 0..60 yang lewat jalur cepat
            cg_emit("    mov  rcx, rsi
    sar  rcx, 1
    cmp  rcx, 60
    ja   __bl_#{id}")
        selain
            cg_emit("    mov  ecx, #{angkaTeks(geser)}")
        akhir
        jika nama == "bitKanan" maka
            cg_emit("    sar  rax, cl
    or   rax, 1")
        selain
            cg_emit("    dec  rax
    mov  rdx, rax
    shl  rax, cl
    mov  r8, rax
    sar  r8, cl
    cmp  r8, rdx
    jne  __bl_#{id}
    inc  rax")
        akhir
    akhir
    cg_emit("__bs_#{id}:")
    cg_dingin("__bl_#{id}:
    mov  rax, rdi
    call __ck_N
    test eax, eax
    jnz  __gb_#{id}
    mov  rax, rsi
    call __ck_N
    test eax, eax
    jnz  __gb_#{id}
    call #{nama}
    jmp  __bs_#{id}")
    cg_galat_dingin("__gb_#{id}", cg_pesan_guard(nama, baris))
    kembali 0
}

fungsi cg_panggil(node) {
    teks  nama  = node[1]
    larik args  = node[2]
    angka n_arg = panjang(args)

    jika RD_ada == 1 atau rd_nama_bawaan(nama) == 1 maka
        jika rd_coba_panggil(node) == 1 maka kembali 0 akhir
    akhir

    // syscall(nomor, a1..a6) mentah; dipakai bila program tidak mendefinisikan sendiri
    jika nama == "syscall" dan cg_fungsi_dikenal(nama) == 0 maka
        jika n_arg < 1 atau n_arg > 7 maka
            p_gagal("syscall() butuh (nomor, a1..a6)", node[3])
        akhir
        larik sreg = ["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"]
        angka sa = 0
        selama sa < n_arg {
            cg_expr(args[sa])
            cg_emit("    push rax")
            sa += 1
        }
        angka sr = 6
        selama sr >= 0 {
            jika sr < n_arg maka
                teks ls = "__sy_#{cg_label_baru()}"
                cg_emit("    pop  #{sreg[sr]}")
                cg_emit("    test #{sreg[sr]}, 1")
                cg_emit("    jz   #{ls}")
                cg_emit("    sar  #{sreg[sr]}, 1")
                cg_emit("#{ls}:")
            selain
                cg_emit("    xor  #{sreg[sr]}, #{sreg[sr]}")
            akhir
            sr -= 1
        }
        cg_emit("    syscall
    call __pj_hapus
    lea  rax, [rax*2 + 1]")
        kembali 0
    akhir

    // gabung() selain 2 argumen = larik dari semua argumen
    jika nama == "prima" dan CG_prima_bawaan == 1 dan n_arg >= 2 maka
        cg_expr(["PANGGIL", "_primaBanyak", [["ARRAY", args]], 0])
        kembali 0
    akhir
    jika nama == "gabung" dan CG_gabung_bawaan == 1 dan n_arg != 2 maka
        cg_expr(["ARRAY", args])
        kembali 0
    akhir

    jika cg_strict(nama) == 1 dan cg_arity(nama) != n_arg maka
        angka bl_p = 0
        jika panjang(node) > 3 maka
            bl_p = node[3]
        akhir
        teks lm_p = cg_data_string("Baris #{bl_p}: Fungsi '#{nama}' butuh #{cg_arity(nama)} argumen, dapat #{n_arg}")
        cg_emit("    lea  rdi, [rel #{lm_p}]
    call __galat_pesan
    jmp  #{CG_err_target}")
        kembali 0
    akhir

    angka arity_fn = cg_arity(nama)
    angka bl_g = 0
    jika panjang(node) > 3 maka
        bl_g = node[3]
    akhir

    // panjang() larik: baca langsung dari kepala larik
    jika nama == "panjang" dan arity_fn < 0 dan n_arg == 1 maka
        teks id_p = cg_label_baru()
        cg_argumen(args)
        cg_emit("    test dil, 7
    jnz  __pl_#{id_p}
    test rdi, rdi
    jz   __pl_#{id_p}
    cmp  qword [rdi], TANDA_LARIK
    jne  __pl_#{id_p}
    mov  rax, qword [rdi + 8]
    lea  rax, [rax*2 + 1]
__ps_#{id_p}:")
        cg_dingin("__pl_#{id_p}:
    mov  edx, #{bl_g}
    call __panjang_uji
    jne  #{CG_err_target}
    jmp  __ps_#{id_p}")
        kembali 0
    akhir
    // masukan("pertanyaan"): tampilkan pertanyaannya dulu
    jika nama == "masukan" dan arity_fn < 0 dan n_arg == 1 maka
        cg_argumen(args)
        cg_emit("    call cetakTanpaBaris
    call masukan")
        kembali 0
    akhir
    jika nama == "karakter" dan arity_fn < 0 dan n_arg == 2 maka
        teks id_k = cg_label_baru()
        cg_argumen(args)
        cg_emit("    call __karakter
    test rax, rax
    jz   __gb_#{id_k}")
        cg_galat_dingin("__gb_#{id_k}", cg_pesan_guard(nama, bl_g))
        kembali 0
    akhir

    jika n_arg == 2 dan arity_fn < 0 maka
        jika cg_bit_nama(nama) == 1 maka
            jika cg_fungsi_dikenal(nama) == 1 maka
                cg_bit(nama, args, bl_g)
                kembali 0
            akhir
        akhir
    akhir

    cg_argumen(args)

    jika arity_fn > n_arg maka
        angka jk = n_arg
        selama jk < arity_fn dan jk < 6 {
            cg_emit("    xor  #{ABI_REGS[jk]}, #{ABI_REGS[jk]}   ; parameter tak diisi = kosong")
            jk += 1
        }
    akhir

    teks kode_g = cg_kode_guard(nama)
    jika kode_g != "" dan (arity_fn < 0 atau nama == "acakAngka") maka
        teks lbad_g = "__gb_#{cg_label_baru()}"
        angka gi = 0
        selama gi < panjang(kode_g) dan gi < n_arg dan gi < 6 {
            teks ck = karakter(kode_g, gi)
            teks fn_ck = "__ck_N"
            jika ck == "S" maka fn_ck = "__ck_S" akhir
            jika ck == "A" maka fn_ck = "__ck_A" akhir
            jika ck == "P" maka fn_ck = "__ck_SA" akhir
            jika ck == "O" maka fn_ck = "__ck_O" akhir
            cg_emit("    mov  rax, #{ABI_REGS[gi]}")
            cg_emit("    call #{fn_ck}
    test eax, eax
    jnz  #{lbad_g}")
            gi += 1
        }
        cg_galat_dingin(lbad_g, cg_pesan_guard(nama, bl_g))
    akhir

    jika nama == "cetak" maka
        cg_emit("    call __print_auto")
        kembali 0
    akhir
    jika nama == "cetakAngka" maka
        cg_emit("    call __print_int")
        kembali 0
    akhir
    jika nama == "cetakTeks" maka
        cg_emit("    call __print_str_nl")
        kembali 0
    akhir
    jika nama == "panjang" maka
        cg_emit("    call __panjang")
        kembali 0
    akhir
    jika nama == "tambah" maka
        cg_emit("    call __tambah")
        kembali 0
    akhir
    jika nama == "eksekusi" maka
        cg_emit("    call __eksekusi")
        kembali 0
    akhir
    jika nama == "lempar" maka
        cg_emit("    call __lempar
    jmp  #{CG_err_target}")
        kembali 0
    akhir

    jika cg_fungsi_dikenal(nama) == 1 maka
        cg_emit("    call #{cg_label_fn(nama)}")
        // fungsi Loop sudah menguji __g_error tepat sebelum ret, jadi pemanggil cukup membaca ZF
        jika arity_fn >= 0 maka
            jika potong(cg_label_fn(nama), 0, 2) != "f_" maka cg_emit("    cmp  byte [rel __g_error], 0") akhir
            cg_emit("    jne  #{CG_err_target}")
        akhir
        kembali 0
    akhir

    teks o_cb = cg_operan(["VAR", nama, bl_g])
    jika o_cb != "" maka
        // yang bukan fungsi ditolak, dan parameter yang tidak diisi dijadikan kosong
        teks lbad_f = "__gb_#{cg_label_baru()}"
        cg_emit("    mov  rax, #{o_cb}   ; nilai fungsi (callback)
    call __ck_F
    jne  #{lbad_f}")
        angka kf = n_arg
        selama kf < 6 {
            cg_emit("    xor  #{ABI_REGS[kf]}, #{ABI_REGS[kf]}")
            kf += 1
        }
        cg_emit("    call rax
    cmp  byte [rel __g_error], 0
    jne  #{CG_err_target}")
        cg_galat_dingin(lbad_f, "Baris #{bl_g}: '#{nama}' bukan fungsi, jadi tidak bisa dipanggil")
        kembali 0
    akhir

    p_gagal("fungsi '#{nama}' tidak dikenal", bl_g)
}

fungsi cg_array(node) {
    larik elems = node[1]
    angka n     = panjang(elems)
    // elemen rumit dihitung dulu ke stack, baru larik dialokasikan sekali dan diisi penuh
    larik rumit = []
    larik lok = []
    angka i = 0
    selama i < n {
        teks o = cg_operan(elems[i])
        jika o != "" maka
            jika cg_bisa_tunda(elems[i], elems) == 0 maka
                o = ""
            akhir
        akhir
        jika elems[i][0] == "STR" maka
            o = "STR"
        akhir
        jika o == "" maka
            cg_expr(elems[i])
            cg_emit("    push rax")
            rumit = _dorong(rumit, i)
        akhir
        lok = _dorong(lok, o)
        i += 1
    }
    angka di_stack = 0
    jika panjang(node) > 2 dan n > 0 dan n <= 16 dan CG_tumpuk + n * 8 + 32 <= 512 maka
        di_stack = node[2]
    akhir
    jika di_stack == 1 maka
        // satu kata di depan meniru kepala objek heap (nol = bukan milik siapa pun)
        CG_tumpuk += n * 8 + 32
        CG_stack += n * 8 + 32
        cg_emit("    lea  rax, [rbp - #{angkaTeks(CG_stack - 8)}]")
        cg_emit("    mov  qword [rax - 8], 0")
    selain
        cg_emit("    mov  edi, #{angkaTeks(24 + n * 8)}")
        cg_emit("    call __alloc_mentah")
    akhir
    cg_emit("    mov  qword [rax], TANDA_LARIK")
    cg_emit("    mov  qword [rax + 8], #{angkaTeks(n)}")
    cg_emit("    mov  qword [rax + 16], #{angkaTeks(n)}")
    i = panjang(rumit) - 1
    selama i >= 0 {
        cg_emit("    pop  qword [rax + #{angkaTeks(24 + rumit[i] * 8)}]")
        i -= 1
    }
    i = 0
    selama i < n {
        teks o2 = lok[i]
        teks tuj = "qword [rax + #{angkaTeks(24 + i * 8)}]"
        jika o2 == "STR" maka
            cg_emit("    lea  rcx, [rel #{cg_data_string(elems[i][1])}]")
            cg_emit("    mov  #{tuj}, rcx")
        selain
            jika o2 != "" maka
                jika karakter(o2, 0) == "q" maka
                    cg_emit("    mov  rcx, #{o2}")
                    o2 = "rcx"
                akhir
                cg_emit("    mov  #{tuj}, #{o2}")
            akhir
        akhir
        i += 1
    }
    kembali 0
}

// KL_nama: variabel lokal yang di titik ini sudah pasti larik, karena baru saja berhasil diindeks.
// Codegen berjalan searah alur program, jadi daftar ini cukup disimpan dan dipulihkan di percabangan.
larik KL_nama = []

fungsi kl_ada(nama) {
    untuk k dalam KL_nama {
        jika k == nama maka kembali 1 akhir
    }
    kembali 0
}

fungsi kl_lokal(nama) {
    angka k = an_idx(nama)
    jika k < 0 maka kembali 0 akhir
    kembali AN_murni[k]
}

fungsi kl_pasti_larik(node) {
    jika node[0] != "VAR" maka kembali 0 akhir
    jika cg_tipe(node) == 6 maka kembali 1 akhir
    kembali kl_ada(node[1])
}

fungsi kl_catat(node) {
    jika node[0] == "VAR" maka
        jika kl_ada(node[1]) == 0 dan kl_lokal(node[1]) == 1 maka KL_nama = tambah(KL_nama, node[1]) akhir
    akhir
    kembali 0
}

fungsi kl_hapus(nama) {
    jika kl_ada(nama) == 0 maka kembali 0 akhir
    larik h = []
    untuk k dalam KL_nama {
        jika k != nama maka h = tambah(h, k) akhir
    }
    KL_nama = h
    kembali 0
}

// hapus semua variabel yang diisi di dalam daftar pernyataan
fungsi kl_buang(node) {
    jika panjang(KL_nama) == 0 maka kembali 0 akhir
    jika tipe(node) != "larik" maka kembali 0 akhir
    angka n = panjang(node)
    jika n == 0 maka kembali 0 akhir
    angka i = 0
    jika tipe(node[0]) == "teks" maka
        teks t = node[0]
        jika t == "ASSIGN" atau t == "COMPOUND" maka kembali kl_hapus(node[1]) akhir
        jika t == "VAR" atau t == "STR" atau t == "NUM" atau t == "PANGGIL" atau t == "BINOP" atau t == "CETAK" atau t == "KEMBALI" maka kembali 0 akhir
        jika t == "UNTUK" maka kl_hapus(node[1]) akhir
        jika t == "COBA" maka kl_hapus("e") akhir
        i = 1
    akhir
    selama i < n {
        kl_buang(node[i])
        i += 1
    }
    kembali 0
}

// 1 bila indeksnya angka tetap yang kecil: cukup satu perbandingan dan satu bacaan
fungsi cg_indeks_tetap(idx) {
    jika idx[0] != "NUM" maka kembali 0 akhir
    kembali cg_ya(idx[1] < 16777216)
}

fungsi cg_ya(b) {
    jika b maka kembali 1 akhir
    kembali 0
}

fungsi cg_tempat_elemen(idx) {
    jika cg_indeks_tetap(idx) == 1 maka kembali "[rdi + #{angkaTeks(24 + idx[1] * 8)}]" akhir
    kembali "[rdi + rcx*8 + 24]"
}

milik CG_label_galat = petaBaru()   // "baris:indeks:tujuan" -> label galat indeks yang sudah ditulis

fungsi cg_galat_indeks(id, idx, baris) {
    // Bila indeksnya pasti bilangan bulat, gagal di jalur cepat berarti pasti galat: tidak perlu kembali ke
    // tengah, dan baris yang sama cukup satu. Hasil: label tujuannya
    jika cg_indeks_tetap(idx) == 0 maka
        jika cg_tipe(idx) != 1 maka kembali "__xl_#{id}" akhir
        teks kb = "#{baris}:#{CG_err_target}"
        teks lb = petaAmbil(CG_label_galat, kb, "")
        jika lb != "" maka kembali lb akhir
        lb = "__xb_#{id}"
        petaIsi(CG_label_galat, kb, lb)
        cg_dingin("#{lb}:
    mov  edx, #{baris}
    call __idx_ambil
    jmp  #{CG_err_target}")
        kembali lb
    akhir
    jika idx[1] > 1000 atau baris > 1000000 maka kembali "__xl_#{id}" akhir
    teks kt = "#{baris}:#{angkaTeks(idx[1])}:#{CG_err_target}"
    teks lt = petaAmbil(CG_label_galat, kt, "")
    jika lt != "" maka kembali lt akhir
    lt = "__xt_#{id}"
    petaIsi(CG_label_galat, kt, lt)
    // nomor dan baris dijadikan satu angka: nomor * 2^21 + baris
    cg_dingin("#{lt}:
    mov  edx, #{angkaTeks(idx[1] * 2097152 + baris)}
    call __idx_tetap
    jmp  #{CG_err_target}")
    kembali lt
}

fungsi cg_jalur_lambat(id, idx, register, baris, rutin) {
    cg_dingin("__xl_#{id}:")
    jika cg_indeks_tetap(idx) == 1 maka cg_dingin("    mov  esi, #{angkaTeks(idx[1] * 2 + 1)}") akhir
    cg_dingin("    mov  #{register}, #{baris}
    call #{rutin}
    jne  #{CG_err_target}
    jmp  __xs_#{id}")
    kembali 0
}

// siapkan rdi = larik, rsi = indeks (indeks dihitung lebih dulu)
fungsi cg_basis_indeks(basis, idx) {
    jika cg_indeks_tetap(idx) == 1 maka
        // rsi baru diisi di jalur lambat
        teks obt = cg_operan(basis)
        jika obt != "" maka kembali cg_emit("    mov  rdi, #{obt}") akhir
        cg_expr(basis)
        kembali cg_emit("    mov  rdi, rax")
    akhir
    teks oi = cg_operan(idx)
    jika oi != "" maka
        jika cg_bisa_tunda(idx, basis) == 1 maka
            teks ob0 = cg_operan(basis)
            jika ob0 != "" maka
                cg_emit("    mov  rdi, #{ob0}")
            selain
                cg_expr(basis)
                cg_emit("    mov  rdi, rax")
            akhir
            cg_emit("    mov  rsi, #{oi}")
            kembali 0
        akhir
    akhir
    cg_expr(idx)
    teks ob = cg_operan(basis)
    jika ob != "" maka
        cg_emit("    mov  rsi, rax
    mov  rdi, #{ob}")
        kembali 0
    akhir
    cg_emit("    push rax")
    cg_expr(basis)
    cg_emit("    pop  rsi
    mov  rdi, rax")
    kembali 0
}

// uji larik dan indeks; hasilnya rcx = posisi. Yang sudah pasti tidak diuji lagi
fungsi cg_uji_indeks(lb, basis, idx) {
    jika kl_pasti_larik(basis) == 0 maka
        cg_emit("    test dil, 7
    jnz  #{lb}
    test rdi, rdi
    jz   #{lb}
    cmp  qword [rdi], TANDA_LARIK
    jne  #{lb}")
        kl_catat(basis)
    akhir
    jika cg_indeks_tetap(idx) == 1 maka
        kembali cg_emit("    cmp  qword [rdi + 8], #{angkaTeks(idx[1])}
    jbe  #{lb}")
    akhir
    jika cg_tipe(idx) != 1 maka
        cg_emit("    test sil, 1
    jz   #{lb}")
    akhir
    cg_emit("    mov  rcx, rsi
    sar  rcx, 1
    cmp  rcx, qword [rdi + 8]
    jae  #{lb}")
    kembali 0
}

fungsi cg_index(node) {
    angka bi = 0
    jika panjang(node) > 3 maka
        bi = node[3]
    akhir
    teks id = cg_label_baru()
    cg_basis_indeks(node[1], node[2])
    teks lb = cg_galat_indeks(id, node[2], bi)
    cg_uji_indeks(lb, node[1], node[2])
    teks tempat = cg_tempat_elemen(node[2])
    cg_emit("    mov  rax, qword #{tempat}
__xs_#{id}:")
    jika lb != "__xl_#{id}" maka kembali 0 akhir
    kembali cg_jalur_lambat(id, node[2], "edx", bi, "__idx_ambil")
}

fungsi cg_idxassign(node) {
    larik basis = node[1]
    larik idx   = node[2]
    larik val   = node[3]
    angka bli   = 0
    jika panjang(node) > 4 maka
        bli = node[4]
    akhir
    teks id = cg_label_baru()
    teks ov = cg_operan(val)
    jika ov != "" maka
        jika cg_bisa_tunda(val, [basis, idx]) == 0 maka
            ov = ""
        akhir
    akhir
    jika ov != "" maka
        cg_basis_indeks(basis, idx)
        cg_emit("    mov  rdx, #{ov}")
    selain
        cg_expr(val)
        jika cg_operan(basis) != "" dan cg_operan(idx) != "" maka
            cg_emit("    mov  rdx, rax")
            cg_basis_indeks(basis, idx)
        selain
            cg_emit("    push rax")
            cg_basis_indeks(basis, idx)
            cg_emit("    pop  rdx")
        akhir
    akhir
    cg_uji_indeks("__xl_#{id}", basis, idx)
    teks tempat = cg_tempat_elemen(idx)
    cg_emit("    mov  qword #{tempat}, rdx
__xs_#{id}:")
    kembali cg_jalur_lambat(id, idx, "ecx", bli, "__idx_isi")
}

// pernyataan
fungsi cg_stmt(node) {
    cg_stmt_inti(node)
}

// variabel di register, ditambah/dikurangi konstanta: satu instruksi
fungsi cg_geser_reg(lok, n, op, rutin_plus, bulat) {
    teks ins = "add "
    teks balik_ = "sub "
    teks rutin = rutin_plus
    jika op == "-" maka
        ins = "sub "
        balik_ = "add "
        rutin = "__op_sub"
    akhir
    jika bulat == 1 maka
        cg_emit("    #{ins} #{lok}, #{angkaTeks(n * 2)}")
        kembali 0
    akhir
    teks id = cg_label_baru()
    cg_emit("    test #{cg_r8(lok)}, 1")
    cg_emit("    jz   __al_#{id}")
    cg_emit("    #{ins} #{lok}, #{angkaTeks(n * 2)}")
    cg_emit("    jo   __ao_#{id}
__as_#{id}:")
    cg_dingin("__ao_#{id}:")
    cg_dingin("    #{balik_} #{lok}, #{angkaTeks(n * 2)}")
    cg_dingin("__al_#{id}:
    mov  rdi, #{lok}")
    cg_dingin("    mov  rsi, #{angkaTeks(n * 2 + 1)}")
    cg_dingin("    call #{rutin}
    mov  #{lok}, rax
    jmp  __as_#{id}")
    kembali 0
}

fungsi cg_coba_geser(nama, op, kanan, rutin_plus) {
    jika op != "+" dan op != "-" maka
        kembali 0
    akhir
    angka i = cg_cari(nama)
    jika i < 0 maka
        kembali 0
    akhir
    jika CG_vars[i][2] == 2 maka
        kembali 0
    akhir
    teks lok = CG_vars[i][1]
    jika karakter(lok, 0) != "r" maka
        kembali 0
    akhir
    jika cg_konst(kanan) == 0 maka
        kembali 0
    akhir
    angka bulat = 0
    jika CG_vars[i][2] == 1 dan CG_kn >= 0 dan CG_kn <= 16 maka bulat = 1 akhir
    cg_geser_reg(lok, CG_kn, op, rutin_plus, bulat)
    kembali 1
}

// operan yang tidak bisa galat dan tidak menyebut `nama`
fungsi cg_operan_polos(node, nama) {
    teks t = node[0]
    jika t == "NUM" atau t == "STR" atau t == "DNUM" atau t == "BOOL" maka
        kembali 1
    akhir
    jika t == "VAR" maka
        jika node[1] == nama maka
            kembali 0
        akhir
        kembali 1
    akhir
    jika t == "BINOP" maka
        jika node[1] == "+" atau node[1] == "-" atau node[1] == "*" maka
            jika cg_operan_polos(node[2], nama) == 1 maka
                kembali cg_operan_polos(node[3], nama)
            akhir
        akhir
    akhir
    kembali 0
}

fungsi cg_assign(node) {
    teks nama = node[1]
    larik e = node[2]
    angka bl = 0
    jika panjang(node) > 3 maka
        bl = node[3]
    akhir
    teks td = ""
    jika panjang(node) > 5 maka
        td = node[5]
    akhir
    jika RD_ada == 1 maka
        teks tr = rt_tipe(nama)
        jika tr != "" maka kembali rd_isi_variabel(nama, tr, e, bl) akhir
    akhir
    angka lokal_baru = 0
    jika panjang(node) > 4 dan CG_in_fungsi == 1 maka
        lokal_baru = 1
    akhir
    angka i = 0

    angka k = an_idx(nama)
    jika k >= 0 maka
        jika AN_murni[k] == 1 dan AN_jenis[k] == 2 maka
            cg_dbl(e)
            i = cg_var_baru(nama)
            cg_simpan_dbl(CG_vars[i][1])
            kembali 0
        akhir
    akhir

    jika e[0] == "ARRAY" dan panjang(e) > 2 maka
        angka lokal_pasti = 0
        jika k >= 0 maka
            lokal_pasti = AN_murni[k]
        akhir
        jika lokal_pasti == 0 maka
            e[2] = 0
        akhir
    akhir

    angka t = cg_tipe(e)
    jika td == "" maka
        jika t >= 4 dan (e[0] == "BINOP" atau e[0] == "STRINTERP") maka
            larik ops = cg_rantai(nama, e)
            angka no = panjang(ops)
            jika no > 0 dan cg_milik(nama) == 1 dan cg_boleh_sambung(nama, ops) == 1 maka
                jika no == 1 dan t == 4 maka
                    jika cg_coba_geser(nama, "+", ops[0], "__plus_milik") == 1 maka
                        kembali 0
                    akhir
                    cg_hitung("+", e[2], e[3], "__plus_milik")
                    cg_var_store(nama)
                    kembali 0
                akhir
                kembali cg_sambung(nama, ops, bl, "__plus_milik")
            akhir
        akhir
        jika cg_bentuk_dorong(nama, e) == 1 maka
            jika cg_milik(nama) == 1 dan cg_boleh_sambung(nama, e[2][1]) == 1 maka
                teks rt = "__tambah_milik"
                jika e[1] == "_dorong" maka
                    rt = "__dorong_milik"
                akhir
                kembali cg_sambung(nama, [e[2][1]], bl, rt)
            akhir
        akhir
        jika e[0] == "BINOP" maka
            jika e[2][0] == "VAR" maka
                jika e[2][1] == nama maka
                    jika cg_coba_geser(nama, e[1], e[3], "__plus") == 1 maka
                        kembali 0
                    akhir
                akhir
            akhir
        akhir
    akhir

    cg_expr(e)
    angka kode_t = 0
    jika td == "angka" dan t > 3 maka kode_t = 1 akhir
    jika td == "teks" dan t != 5 maka kode_t = 2 akhir
    jika td == "bool" dan e[0] != "BOOL" maka kode_t = 3 akhir
    jika td == "larik" dan e[0] != "ARRAY" maka kode_t = 4 akhir
    jika kode_t > 0 maka
        teks id = cg_label_baru()
        jika kode_t == 1 maka
            cg_emit("    test al, 1
    jz   __tk_#{id}")
        selain
            jika kode_t == 3 maka
                cg_emit("    cmp  rax, 4
    jne  __tk_#{id}")
            selain
                cg_emit("    test al, 7
    jnz  __tk_#{id}
    test rax, rax
    jz   __tk_#{id}
    cmp  qword [rax], TANDA_LARIK")
                jika kode_t == 2 maka
                    cg_emit("    je   __tk_#{id}
    cmp  qword [rax], TANDA_PECAHAN
    je   __tk_#{id}")
                selain
                    cg_emit("    jne  __tk_#{id}")
                akhir
            akhir
        akhir
        cg_emit("__to_#{id}:")
        teks lp = cg_data_string(nama)
        jika kode_t == 2 atau kode_t == 4 maka
            // pemeriksaan di atas sudah lengkap: sampai ke sini berarti pasti salah jenis
            cg_dingin("__tk_#{id}:
    mov  edx, #{bl}
    lea  rcx, [rel #{lp}]
    call __galat_#{td}
    jmp  #{CG_err_target}")
            kode_t = 0
        akhir
    akhir
    jika kode_t > 0 maka
        cg_dingin("__tk_#{id}:
    mov  esi, #{kode_t}
    mov  edx, #{bl}
    lea  rcx, [rel #{lp}]
    call __cek_tipe
    je   __to_#{id}
    jmp  #{CG_err_target}")
    akhir
    jika lokal_baru == 1 maka
        i = cg_var_baru(nama)
        cg_simpan_ke(i, nama)
    selain
        cg_var_store(nama)
    akhir
    kembali 0
}

fungsi cg_compound(node) {
    teks nama = node[1]
    teks op = karakter(node[2], 0)
    larik e = node[3]
    larik v = ["VAR", nama, node[4]]
    jika RD_ada == 1 maka
        teks tr = rt_tipe(nama)
        jika tr != "" maka kembali rd_isi_variabel(nama, tr, ["BINOP", op, v, e], node[4]) akhir
        jika RD_mode == 1 maka
            jika rd_eksak(rd_jenis(e)) == 1 maka rd_campur(["BINOP", op, v, e], "", rd_jenis(e)) akhir
        akhir
    akhir
    angka i = cg_cari(nama)
    jika i >= 0 maka
        jika CG_vars[i][2] == 2 maka
            jika op == "/" maka
                teks id = cg_label_baru()
                cg_dbl_dua(v, e, 0)
                cg_emit("    xorpd xmm3, xmm3
    ucomisd xmm3, #{CG_DR}
    je   __dz_#{id}
__do_#{id}:
    divsd xmm0, #{CG_DR}
__ds_#{id}:")
                cg_dingin("__dz_#{id}:   ; bendera 7
    jp   __do_#{id}
    xorpd xmm0, xmm0
    jmp  __ds_#{id}")
            selain
                cg_dbl(["BINOP", op, v, e])
            akhir
            cg_simpan_dbl(CG_vars[i][1])
            kembali 0
        akhir
    akhir
    teks rutin = "__plus"
    jika op == "+" dan cg_milik(nama) == 1 maka
        rutin = "__plus_milik"
        jika cg_tipe(e) == 5 maka
            kembali cg_sambung(nama, [e], node[4], rutin)
        akhir
    akhir
    jika cg_coba_geser(nama, op, e, rutin) == 1 maka
        kembali 0
    akhir
    jika op != "/" dan cg_bisa_tunda(v, e) == 1 maka
        jika op != "+" atau cg_tipe(e) != 5 maka
            cg_hitung(op, v, e, rutin)
            cg_var_store(nama)
            kembali 0
        akhir
    akhir
    cg_expr(e)
    cg_emit("    push rax")
    cg_var_load(nama, node[4])
    cg_emit("    pop  rsi
    mov  rdi, rax")
    jika op == "-" maka rutin = "__op_sub" akhir
    jika op == "*" maka rutin = "__op_mul" akhir
    jika op == "/" maka rutin = "__op_divk" akhir
    cg_emit("    call #{rutin}")
    cg_var_store(nama)
    kembali 0
}

fungsi cg_stmt_inti(node) {
    teks tip = node[0]

    jika tip == "ASSIGN" maka
        cg_assign(node)
        kl_hapus(node[1])
        kembali 0
    akhir

    jika tip == "COMPOUND" maka
        cg_compound(node)
        kl_hapus(node[1])
        kembali 0
    akhir

    jika tip == "MENTAH" maka kembali rd_mentah(node) akhir
    jika tip == "ASM" maka kembali rd_asm(node) akhir
    jika tip == "EKSTERNAL" maka p_gagal("eksternal harus ditulis di tingkat teratas program", node[6]) akhir

    jika tip == "IDXASSIGN" maka
        jika RD_ada == 1 maka
            jika rd_penunjuk(rd_jenis(node[1])) == 1 maka
                jika RD_mode == 0 maka p_gagal("penunjuk hanya boleh dipakai di dalam mentah { } atau fungsi tak_aman", node[4]) akhir
                kembali rd_tulis(node[1], node[2], node[3], node[4])
            akhir
        akhir
        cg_idxassign(node)
        kembali 0
    akhir

    jika tip == "CETAK" maka
        // pasti bilangan bulat: pencetak kecil, tanpa membuat teks dulu
        larik isi_c = node[1]
        jika isi_c[0] == "EXPR" maka isi_c = isi_c[1] akhir
        jika isi_c[0] != "LIT" maka
            jika cg_tipe(isi_c) == 1 maka
                cg_expr(isi_c)
                cg_emit("    mov  rdi, rax
    call __print_int")
                kembali 0
            akhir
        akhir
        cg_teks(node[1])
        cg_emit("    mov  rdi, rax
    call __print_str_nl")
        kembali 0
    akhir

    jika tip == "JIKA" maka
        cg_jika(node)
        kembali 0
    akhir

    jika tip == "PILIH" maka
        cg_pilih(node)
        kembali 0
    akhir

    jika tip == "COBA" maka
        cg_coba(node)
        kembali 0
    akhir

    jika tip == "SELAMA" maka
        cg_selama(node)
        kembali 0
    akhir

    jika tip == "ULANG" maka
        cg_ulang(node)
        kembali 0
    akhir

    jika tip == "UNTUK" maka
        cg_untuk(node)
        kembali 0
    akhir

    jika tip == "KEMBALI" maka
        cg_nilai_kembali(node[1])
        jika CG_func_end != "" maka
            cg_emit("    jmp  #{CG_func_end}")
        akhir
        kembali 0
    akhir

    jika tip == "HENTIKAN" maka
        angka bsz = panjang(CG_break_stk)
        jika bsz > 0 maka
            teks blbl = CG_break_stk[bsz - 1]
            cg_emit("    jmp  #{blbl}")
        selain
            cg_emit("    ; hentikan di luar loop - diabaikan")
        akhir
        kembali 0
    akhir

    jika tip == "LEWATI" maka
        angka csz = panjang(CG_continue_stk)
        jika csz > 0 maka
            teks clbl = CG_continue_stk[csz - 1]
            cg_emit("    jmp  #{clbl}")
        selain
            cg_emit("    ; lewati di luar loop - diabaikan")
        akhir
        kembali 0
    akhir

    jika tip == "FUNGSI" maka
        cg_fungsi(node)
        kembali 0
    akhir

    cg_expr(node)
}

fungsi cg_blok(daftar) {
    angka i = 0
    selama i < panjang(daftar) {
        cg_stmt(daftar[i])
        i += 1
    }
    kembali 0
}

fungsi cg_coba(node) {
    teks  lid    = cg_label_baru()
    teks  lcatch = "__cc_#{lid}"
    teks  lend   = "__ce_#{lid}"
    teks  target_lama = CG_err_target

    cg_emit("    mov  byte [rel __g_error], 0")
    teks slot_rsp = cg_slot()
    cg_emit("    mov  #{slot_rsp}, rsp   ; simpan rsp untuk pemulihan saat galat")

    jika rt_tipe("e") != "" maka p_gagal("'e' dipakai tangkap untuk pesan galat, jadi tidak boleh bertipe eksak", node[3]) akhir
    CG_err_target = lcatch
    kl_buang(node[1])
    larik kl = KL_nama
    cg_blok(node[1])
    KL_nama = kl
    CG_err_target = target_lama
    cg_emit("    jmp  #{lend}
#{lcatch}:
    mov  rsp, #{slot_rsp}   ; buang sisa push dari ekspresi yang terpotong
    mov  byte [rel __g_error], 0")

    teks lada = "__cm_#{lid}"
    cg_emit("    mov  rax, qword [rel __g_msg]
    test rax, rax
    jnz  #{lada}
    lea  rax, [rel __tabel_kar]
#{lada}:
    mov  qword [rel __g_msg], 0")
    jika CG_in_fungsi == 1 maka
        angka ie = cg_var_baru("e")
        cg_simpan_ke(ie, "e")
    selain
        cg_var_store("e")
    akhir

    kl_buang(node[2])
    kl_hapus("e")
    kl = KL_nama
    cg_blok(node[2])
    KL_nama = kl
    cg_emit("#{lend}:")
}

fungsi cg_pilih(node) {
    larik daftar_ks   = node[2]
    milik default_    = node[3]
    teks  lid  = cg_label_baru()
    teks  lend = "__pe_#{lid}"

    cg_expr(node[1])
    teks tmp = cg_slot()
    cg_emit("    mov  #{tmp}, rax")

    angka i = 0
    angka n = panjang(daftar_ks)
    larik kl = KL_nama
    selama i < n {
        KL_nama = kl
        larik pasangan  = daftar_ks[i]
        larik val_node  = pasangan[0]
        larik stmt_node = pasangan[1]
        teks  lnext = "__pn_#{lid}_#{angkaTeks(i)}"

        teks o = cg_operan(val_node)
        jika CG_op_imm == 1 maka
            cg_emit("    cmp  #{tmp}, #{o}
    jne  #{lnext}")
        selain
        jika val_node[0] == "STR" maka
            cg_emit("    mov  rax, #{tmp}")
            cg_uji_lit("rax", val_node[1], lnext, 0)
        selain
            cg_expr(val_node)
            cg_emit("    mov  rsi, rax
    mov  rdi, #{tmp}
    call __setara
    cmp  eax, 2
    je   #{lnext}")
        akhir
        akhir
        cg_stmt(stmt_node)
        cg_emit("    jmp  #{lend}
#{lnext}:")
        i += 1
    }

    KL_nama = kl
    jika default_ != 0 maka
        cg_stmt(default_)
    akhir
    KL_nama = kl
    kl_buang(daftar_ks)
    kl_buang(default_)
    cg_emit("#{lend}:")
}

fungsi cg_jika(node) {
    larik body_t = node[2]
    larik body_f = node[3]
    teks lid     = cg_label_baru()
    teks lelse   = "__else_#{lid}"
    teks lend    = "__fi_#{lid}"

    jika panjang(body_f) > 0 maka
        cg_kond(node[1], lelse, 0)
    selain
        cg_kond(node[1], lend, 0)
    akhir
    larik kl = KL_nama
    cg_blok(body_t)
    KL_nama = kl
    jika panjang(body_f) > 0 maka
        jika an_putus(body_t) == 0 maka
            cg_emit("    jmp  #{lend}")
        akhir
        cg_emit("#{lelse}:")
        cg_blok(body_f)
        KL_nama = kl
        kl_buang(body_f)
    akhir
    kl_buang(body_t)
    cg_emit("#{lend}:")
}

fungsi cg_ukuran(node) {
    jika tipe(node) != "larik" maka
        kembali 0
    akhir
    angka i = 0
    angka h = 1
    selama i < panjang(node) {
        h += cg_ukuran(node[i])
        i += 1
    }
    kembali h
}

fungsi cg_loop_masuk(lend, lcont) {
    CG_break_stk    = _dorong(CG_break_stk, lend)
    CG_continue_stk = _dorong(CG_continue_stk, lcont)
    kembali 0
}

fungsi cg_loop_keluar() {
    CG_break_stk    = irisLarik(CG_break_stk, 0, panjang(CG_break_stk) - 2)
    CG_continue_stk = irisLarik(CG_continue_stk, 0, panjang(CG_continue_stk) - 2)
    kembali 0
}

fungsi cg_selama(node) {
    larik kond = node[1]
    teks lid   = cg_label_baru()
    teks lcek  = "__wl_#{lid}"
    teks lend  = "__we_#{lid}"
    teks lisi  = "__wb_#{lid}"

    cg_loop_masuk(lend, lcek)
    kl_buang(node[2])
    larik kl = KL_nama
    jika cg_ukuran(kond) <= 14 maka
        // syarat dicek sekali di depan lalu di ujung, jadi tiap putaran cuma satu lompatan
        cg_kond(kond, lend, 0)
        kl = KL_nama
        cg_emit("    align 16
#{lisi}:")
        cg_blok(node[2])
        KL_nama = kl
        cg_emit("#{lcek}:")
        cg_kond(kond, lisi, 1)
    selain
        cg_emit("    align 16
#{lcek}:")
        cg_kond(kond, lend, 0)
        cg_blok(node[2])
        cg_emit("    jmp  #{lcek}")
    akhir
    KL_nama = kl
    cg_emit("#{lend}:")
    cg_loop_keluar()
}

fungsi cg_ulang(node) {
    teks lid       = cg_label_baru()
    teks lcek      = "__ul_#{lid}"
    teks lnext     = "__un_#{lid}"
    teks lend      = "__ue_#{lid}"

    cg_expr(node[1])
    cg_emit("    mov  rdi, rax
    call __ke_int")
    teks slot = cg_slot()
    cg_emit("    mov  #{slot}, rax")

    cg_loop_masuk(lend, lnext)
    cg_emit("#{lcek}:
    cmp  #{slot}, 0
    jle  #{lend}")
    kl_buang(node[2])
    larik kl = KL_nama
    cg_blok(node[2])
    KL_nama = kl
    cg_emit("#{lnext}:
    dec  #{slot}
    jmp  #{lcek}
#{lend}:")
    cg_loop_keluar()
}

fungsi cg_untuk(node) {
    teks var_nm = node[1]
    teks lid    = cg_label_baru()
    teks lcek   = "__ul_#{lid}"
    teks lnext  = "__un_#{lid}"
    teks lnol   = "__u0_#{lid}"
    teks lend   = "__ue_#{lid}"

    cg_expr(node[2])
    teks s_ptr = cg_slot()
    teks s_n   = cg_slot()
    teks s_i   = cg_slot()
    cg_emit("    mov  #{s_ptr}, rax
    xor  edx, edx
    test al, 7
    jnz  #{lnol}
    test rax, rax
    jz   #{lnol}
    cmp  qword [rax], TANDA_LARIK
    jne  #{lnol}
    mov  rdx, qword [rax + 8]   ; panjang larik (mentah), dibaca saat runtime
#{lnol}:
    mov  #{s_n}, rdx
    mov  #{s_i}, 0")

    cg_loop_masuk(lend, lnext)
    cg_emit("#{lcek}:
    mov  rcx, #{s_i}
    cmp  rcx, #{s_n}
    jge  #{lend}
    mov  rax, #{s_ptr}
    mov  rax, qword [rax + rcx*8 + 24]   ; lewati header [TANDA][PANJANG][KAPASITAS]")
    jika rt_tipe(var_nm) != "" maka p_gagal("variabel 'untuk' (#{var_nm}) tidak boleh bertipe eksak", node[4]) akhir
    angka iv = cg_var_baru(var_nm)
    cg_simpan_ke(iv, var_nm)
    kl_hapus(var_nm)
    kl_buang(node[3])
    larik kl = KL_nama
    cg_blok(node[3])
    KL_nama = kl
    cg_emit("#{lnext}:
    inc  #{s_i}
    jmp  #{lcek}
#{lend}:")
    cg_loop_keluar()
}

// nolkan variabel yang mungkin dibaca sebelum diisi
fungsi cg_kode_nol() {
    teks h = ""
    angka i = 0
    selama i < panjang(CG_vars) {
        angka k = an_idx(CG_vars[i][0])
        jika k >= 0 maka
            jika AN_nol[k] == 1 maka
                teks lok = CG_vars[i][1]
                h = h + "\n    mov  " + lok + ", 0"
            akhir
        akhir
        i += 1
    }
    kembali h
}

fungsi cg_fungsi(node) {
    teks nama    = node[1]
    larik params = node[2]
    larik body   = node[3]

    larik vars_lama  = CG_vars
    angka stack_lama = CG_stack
    teks  fend_lama  = CG_func_end
    teks  err_lama   = CG_err_target
    larik bstk_lama  = CG_break_stk
    larik cstk_lama  = CG_continue_stk
    larik dingin_lama = CG_dingin
    angka dalam_lama = CG_in_fungsi
    angka tumpuk_lama = CG_tumpuk
    larik an_lama = [AN_nama, AN_bobot, AN_awal, AN_tulis, AN_murni, AN_jenis, AN_nol, AN_lok, AN_st, AN_tugas, AN_peta]
    larik tk_lama = TK_titik
    larik kl_lama = KL_nama
    KL_nama = []
    larik rt_lama = [RT_nama, RT_tipe]
    angka mode_lama = RD_mode
    teks  ret_lama = CG_ret

    CG_vars         = []
    CG_stack        = 0
    CG_tumpuk       = 0
    CG_func_end     = "__fe_#{nama}"
    CG_err_target   = "__fx_#{nama}"
    CG_break_stk    = []
    CG_continue_stk = []
    CG_dingin       = []
    CG_in_fungsi    = 1

    RD_mode = 0
    CG_ret = ""
    larik tipe_p = []
    jika panjang(node) > 5 maka
        RD_mode = 1
        tipe_p = node[5]
        CG_ret = node[6]
    akhir
    rt_siapkan(params, tipe_p, body)
    angka mode_ini = RD_mode
    RD_mode = 0
    larik jml = an_siapkan(params, body)
    RD_mode = mode_ini
    TK_titik = []
    tk_jalan(body, 0)

    // register yang dipakai fungsi ini disimpan dulu, dipulihkan di ujung
    teks simpan = ""
    teks pulih = ""
    larik regs = ["rbx", "r12", "r13", "r14", "r15"]
    larik xregs = ["xmm8", "xmm9", "xmm10", "xmm11", "xmm12", "xmm13"]
    angka ri = 0
    selama ri < jml[0] {
        teks sl = cg_slot()
        simpan = simpan + "\n    mov  " + sl + ", " + regs[ri]
        pulih = pulih + "    mov  " + regs[ri] + ", " + sl + "\n"
        ri += 1
    }
    ri = 0
    selama ri < jml[1] {
        teks sx = cg_slot()
        simpan = simpan + "\n    movsd " + sx + ", " + xregs[ri]
        pulih = pulih + "    movsd " + xregs[ri] + ", " + sx + "\n"
        ri += 1
    }

    cg_emit("
; fungsi #{nama}
    align 16")
    cg_emit("#{cg_label_fn(nama)}:")
    jika nm_ada(nama) maka nm_stub(nama, petaAmbil(NM_info, nama)) akhir
    cg_emit("    push rbp
    mov  rbp, rsp")
    angka pos_pembuka = panjang(CG_text)
    cg_emit("")

    angka i = 0
    selama i < panjang(params) dan i < 6 {
        angka pv = cg_var_baru(params[i])
        jika karakter(CG_vars[pv][1], 0) == "x" maka
            cg_emit("    movq #{CG_vars[pv][1]}, #{ABI_REGS[i]}")
        selain
            cg_emit("    mov  #{CG_vars[pv][1]}, #{ABI_REGS[i]}")
        akhir
        i += 1
    }

    angka nb = panjang(body)
    angka j = 0
    selama j < nb {
        jika j == nb - 1 dan body[j][0] == "KEMBALI" maka
            cg_nilai_kembali(body[j][1])
        selain
            cg_stmt(body[j])
        akhir
        j += 1
    }
    jika nb == 0 maka
        cg_emit("    xor  eax, eax")
    selain
        jika body[nb - 1][0] != "KEMBALI" maka
            cg_emit("    xor  eax, eax")
        akhir
    akhir

    teks buka = simpan + cg_kode_nol()
    jika CG_stack > 0 maka
        buka = "    sub  rsp, " + angkaTeks(CG_stack) + buka
    akhir
    CG_text[pos_pembuka] = buka

    cg_emit("#{CG_func_end}:")
    jika pulih != "" maka
        cg_emit(pulih)
    akhir
    cg_emit("    cmp  byte [rel __g_error], 0
    leave
    ret
__fx_#{nama}:
    mov  eax, 1
    jmp  #{CG_func_end}")
    cg_tuang_dingin()

    CG_err_target   = err_lama
    CG_vars         = vars_lama
    CG_stack        = stack_lama
    CG_func_end     = fend_lama
    CG_break_stk    = bstk_lama
    CG_continue_stk = cstk_lama
    CG_dingin       = dingin_lama
    CG_in_fungsi    = dalam_lama
    CG_tumpuk       = tumpuk_lama
    KL_nama = kl_lama
    AN_nama  = an_lama[0]
    AN_bobot = an_lama[1]
    AN_awal  = an_lama[2]
    AN_tulis = an_lama[3]
    AN_murni = an_lama[4]
    AN_jenis = an_lama[5]
    AN_nol   = an_lama[6]
    AN_lok   = an_lama[7]
    AN_st    = an_lama[8]
    AN_tugas = an_lama[9]
    AN_peta  = an_lama[10]
    TK_titik = tk_lama
    RT_nama = rt_lama[0]
    RT_tipe = rt_lama[1]
    RD_mode = mode_lama
    CG_ret = ret_lama
}

// buang fungsi pustaka yang tidak dipakai
larik CG_sebut = []
milik PT_sebut = petaBaru()

fungsi cg_sebutan(node) {
    jika tipe(node) != "larik" maka
        kembali 0
    akhir
    angka n = panjang(node)
    jika n == 0 maka
        kembali 0
    akhir
    jika tipe(node[0]) == "teks" maka
        jika node[0] == "STR" atau node[0] == "LIT" atau node[0] == "NUM" atau node[0] == "DNUM" maka
            kembali 0
        akhir
        jika node[0] == "VAR" atau node[0] == "PANGGIL" maka
            jika tidak petaAda(PT_sebut, node[1]) maka
                petaIsi(PT_sebut, node[1], 1)
                CG_sebut = _dorong(CG_sebut, node[1])
                jika node[1] == "prima" maka
                    CG_sebut = _dorong(CG_sebut, "_primaBanyak")
                akhir
            akhir
        akhir
    akhir
    angka i = 0
    selama i < n {
        cg_sebutan(node[i])
        i += 1
    }
    kembali 0
}

// fungsi buatan pengguna selalu ikut (supaya galatnya tetap ketahuan); sisanya hanya bila tercapai
fungsi cg_ada_nama(fungsi_nodes, nama) {
    untuk f dalam fungsi_nodes {
        jika f[1] == nama maka kembali 1 akhir
    }
    kembali 0
}

fungsi cg_saring_fungsi(fungsi_nodes, top_stmts) {
    angka n = panjang(fungsi_nodes)
    larik ikut = []
    angka i = 0
    // nama -> nomor fungsi. Nama yang sama lebih dari sekali disambung lewat larik lanjut
    milik nomor = petaBaru()
    larik lanjut = []
    selama i < n {
        lanjut = _dorong(lanjut, petaAmbil(nomor, fungsi_nodes[i][1], -1))
        petaIsi(nomor, fungsi_nodes[i][1], i)
        i += 1
    }
    i = 0
    CG_sebut = ["_fmtDouble"]
    cg_sebutan(top_stmts)
    selama i < n {
        jika cg_strict(fungsi_nodes[i][1]) == 1 maka
            ikut = _dorong(ikut, 1)
            cg_sebutan(fungsi_nodes[i][3])
        selain
            ikut = _dorong(ikut, 0)
        akhir
        i += 1
    }
    angka k = 0
    selama k < panjang(CG_sebut) {
        teks nm = CG_sebut[k]
        i = petaAmbil(nomor, nm, -1)
        selama i >= 0 {
            jika ikut[i] == 0 maka
                ikut[i] = 1
                cg_sebutan(fungsi_nodes[i][3])
            akhir
            i = lanjut[i]
        }
        k += 1
    }
    larik hasil = []
    i = 0
    selama i < n {
        jika ikut[i] == 1 maka
            hasil = _dorong(hasil, fungsi_nodes[i])
        akhir
        i += 1
    }
    kembali hasil
}

// nama yang mungkin dipakai fungsi sebagai variabel global, dan teks global yang bocor
fungsi cg_siapkan_global(fungsi_nodes, top_stmts) {
    CG_bebas = []
    CG_ditulis = []
    TK_titik = []
    CG_in_fungsi = 1
    angka f = 0
    selama f < panjang(fungsi_nodes) {
        an_reset()
        larik params = fungsi_nodes[f][2]
        angka p = 0
        selama p < panjang(params) {
            an_catat(params[p], 3, 1, 1)
            p += 1
        }
        an_kumpul(fungsi_nodes[f][3], 1)
        angka i = 0
        selama i < panjang(AN_nama) {
            jika AN_awal[i] != 3 maka
                jika cg_ud_ada(CG_bebas, AN_nama[i]) == 0 maka
                    CG_bebas = _dorong(CG_bebas, AN_nama[i])
                akhir
                jika AN_tulis[i] == 1 dan cg_ud_ada(CG_ditulis, AN_nama[i]) == 0 maka
                    CG_ditulis = _dorong(CG_ditulis, AN_nama[i])
                akhir
            akhir
            i += 1
        }
        tk_jalan(fungsi_nodes[f][3], 0)
        f += 1
    }
    CG_in_fungsi = 0
    larik titik_fn = TK_titik
    TK_titik = []
    tk_jalan(top_stmts, 0)
    TK_g_titik = titik_fn
    angka q = 0
    selama q < panjang(TK_titik) {
        TK_g_titik = _dorong(TK_g_titik, TK_titik[q])
        q += 1
    }
    es_siapkan(fungsi_nodes, top_stmts)
    rt_siapkan([], [], top_stmts)
    RG_nama = RT_nama
    RG_tipe = RT_tipe
    an_siapkan([], top_stmts)
    kembali 0
}


fungsi cg_emit_runtime_angka() {
    cg_emit_data("    align 16")
    // 10^0 sampai 10^27 sebagai pecahan 80 bit: 64 bit isi lalu 16 bit pangkat
    cg_emit_data("    __p10:")
    larik isi_p10 = [
        "0x8000000000000000, 0x3FFF", "0xA000000000000000, 0x4002", "0xC800000000000000, 0x4005", "0xFA00000000000000, 0x4008", 
        "0x9C40000000000000, 0x400C", "0xC350000000000000, 0x400F", "0xF424000000000000, 0x4012", "0x9896800000000000, 0x4016", 
        "0xBEBC200000000000, 0x4019", "0xEE6B280000000000, 0x401C", "0x9502F90000000000, 0x4020", "0xBA43B74000000000, 0x4023", 
        "0xE8D4A51000000000, 0x4026", "0x9184E72A00000000, 0x402A", "0xB5E620F480000000, 0x402D", "0xE35FA931A0000000, 0x4030", 
        "0x8E1BC9BF04000000, 0x4034", "0xB1A2BC2EC5000000, 0x4037", "0xDE0B6B3A76400000, 0x403A", "0x8AC7230489E80000, 0x403E", 
        "0xAD78EBC5AC620000, 0x4041", "0xD8D726B7177A8000, 0x4044", "0x878678326EAC9000, 0x4048", "0xA968163F0A57B400, 0x404B", 
        "0xD3C21BCECCEDA100, 0x404E", "0x84595161401484A0, 0x4052", "0xA56FA5B99019A5C8, 0x4055", "0xCECB8F27F4200F3A, 0x4058"]
    untuk ip dalam isi_p10 {
        larik pasang = pisah(ip, ", ")
        cg_emit_data("    dq " + pasang[0])
        cg_emit_data("    dw " + pasang[1])
    }
    cg_emit_data("    __k_2p62: dq 0x43D0000000000000
    align 8
    __k_2p63: dq 0x43E0000000000000
    align 8
    __k_1e5: dq 0x40F86A0000000000
    align 8
    __k_1e6: dq 0x412E848000000000
    align 8
    __k_nan: dq 0xFFF8000000000000
    align 8
    __k_pi: dq 0x400921FB54442D18")
    cg_emit("__to_dbl:
    test dil, 1
    jz   .td_p
    mov  rax, rdi
    sar  rax, 1
    pxor xmm0, xmm0
    cvtsi2sd xmm0, rax
    ret
.td_p:
    cmp  rdi, 4096
    jb   .td_n
    test dil, 2
    jz   .td_kotak
    mov  rax, rdi
    ror  rax, 3
    sub  rax, qword [rel __k_fl]
    movq xmm0, rax
    ret
.td_kotak:
    cmp  qword [rdi], TANDA_PECAHAN
    jne  .td_n
    movsd xmm0, qword [rdi + 8]
    ret
.td_n:
    xorpd xmm0, xmm0
    ret

__norm_dbl:
    cvttsd2si rcx, xmm0
    pxor xmm1, xmm1
    cvtsi2sd xmm1, rcx
    ucomisd xmm0, xmm1
    jne  .nd_p
    jp   .nd_p
    mov  rax, rcx
    add  rax, rcx
    jo   .nd_p
    or   rax, 1
    ret
.nd_p:
    movq rax, xmm0
    add  rax, qword [rel __k_fl]
    rol  rax, 3
    mov  ecx, eax
    and  ecx, 3
    cmp  ecx, 2
    jne  .nd_kotak
    cmp  rax, 4096
    jb   .nd_kotak
    ret
.nd_kotak:
    push rdi
    sub  rsp, 8
    movsd qword [rsp], xmm0
    mov  rdi, 16
    call __alloc_teks
    mov  qword [rax], TANDA_PECAHAN
    mov  rcx, qword [rsp]
    mov  qword [rax + 8], rcx
    add  rsp, 8
    pop  rdi
    ret

__op_add:
    mov  rax, rdi
    and  rax, rsi
    test al, 1
    jz   .oa_s
    lea  rax, [rdi - 1]
    add  rax, rsi
    jo   .oa_s
    ret
.oa_s:
    DBL2F
    addsd xmm1, xmm0
    movapd xmm0, xmm1
    jmp  __norm_dbl

__op_sub:
    mov  rax, rdi
    and  rax, rsi
    test al, 1
    jz   .os_s
    mov  rax, rdi
    sub  rax, rsi
    jo   .os_s
    or   rax, 1
    ret
.os_s:
    DBL2F
    subsd xmm0, xmm1
    jmp  __norm_dbl

__op_mul:
    mov  rax, rdi
    and  rax, rsi
    test al, 1
    jz   .om_s
    mov  rax, rdi
    sar  rax, 1
    lea  rcx, [rsi - 1]
    imul rax, rcx
    jo   .om_s
    or   rax, 1
    ret
.om_s:
    DBL2F
    mulsd xmm1, xmm0
    movapd xmm0, xmm1
    jmp  __norm_dbl

__op_div:
    mov  rax, rdi
    and  rax, rsi
    test al, 1
    jz   .od_s
    cmp  rsi, 1
    je   .od_nol
    mov  rax, rdi
    sar  rax, 1
    mov  rcx, rsi
    sar  rcx, 1
    mov  rdx, rax
    or   rdx, rcx
    shr  rdx, 32
    jnz  .od_64
    div  ecx
    test edx, edx
    jnz  .od_s
    lea  rax, [rax*2 + 1]
    ret
.od_64:
    cqo
    idiv rcx
    test rdx, rdx
    jnz  .od_s
    add  rax, rax
    jo   .od_s
    or   rax, 1
    ret
.od_s:
    DBL2
    xorpd xmm3, xmm3
    ucomisd xmm1, xmm3
    jne  .od_ok
    jnp  .od_nol
.od_ok:
    divsd xmm0, xmm1
    jmp  __norm_dbl
.od_nol:
    call __galat_bagi_nol
    mov  rax, 1
    ret

__op_divk:
    mov  r9, rdi
    mov  rdi, rsi
    call __to_dbl
    xorpd xmm1, xmm1
    ucomisd xmm0, xmm1
    jne  .dk_ok
    jnp  .dk_nol
.dk_ok:
    mov  rdi, r9
    jmp  __op_div
.dk_nol:
    mov  rax, 1
    ret

__op_mod:
    mov  rax, rdi
    and  rax, rsi
    test al, 1
    jz   .oq_s
    cmp  rsi, 1
    je   .oq_nan
    mov  rax, rdi
    sar  rax, 1
    mov  rcx, rsi
    sar  rcx, 1
    mov  rdx, rax
    or   rdx, rcx
    shr  rdx, 32
    jnz  .oq_64
    div  ecx
    lea  rax, [rdx*2 + 1]
    ret
.oq_64:
    cqo
    idiv rcx
    lea  rax, [rdx*2 + 1]
    ret
.oq_nan:
    movsd xmm0, qword [rel __k_nan]
    jmp  __norm_dbl
.oq_s:
    DBL2
    sub  rsp, 16
    movsd qword [rsp], xmm0
    movsd qword [rsp + 8], xmm1
    fld  qword [rsp + 8]
    fld  qword [rsp]
.oq_l:
    fprem
    fnstsw ax
    test ah, 4
    jnz  .oq_l
    fstp qword [rsp]
    fstp st0
    movsd xmm0, qword [rsp]
    add  rsp, 16
    jmp  __norm_dbl

__op_neg:
    test dil, 1
    jz   .on_s
    mov  rax, 2
    sub  rax, rdi
    jo   .on_s
    ret
.on_s:
    call __to_dbl
    movq rax, xmm0
    btc  rax, 63
    movq xmm0, rax
    jmp  __norm_dbl

__op_lt:
    mov  rax, rdi
    and  rax, rsi
    test al, 1
    jz   .lt_s
    mov  eax, 2
    mov  ecx, 4
    cmp  rdi, rsi
    cmovl eax, ecx
    ret
.lt_s:
    DBL2F
    mov  eax, 2
    mov  ecx, 4
    ucomisd xmm1, xmm0
    cmova eax, ecx
    ret

__op_gt:
    mov  rax, rdi
    and  rax, rsi
    test al, 1
    jz   .gt_s
    mov  eax, 2
    mov  ecx, 4
    cmp  rdi, rsi
    cmovg eax, ecx
    ret
.gt_s:
    DBL2F
    mov  eax, 2
    mov  ecx, 4
    ucomisd xmm0, xmm1
    cmova eax, ecx
    ret

__op_le:
    mov  rax, rdi
    and  rax, rsi
    test al, 1
    jz   .le_s
    mov  eax, 2
    mov  ecx, 4
    cmp  rdi, rsi
    cmovle eax, ecx
    ret
.le_s:
    DBL2F
    mov  eax, 2
    mov  ecx, 4
    ucomisd xmm1, xmm0
    cmovae eax, ecx
    ret

__op_ge:
    mov  rax, rdi
    and  rax, rsi
    test al, 1
    jz   .ge_s
    mov  eax, 2
    mov  ecx, 4
    cmp  rdi, rsi
    cmovge eax, ecx
    ret
.ge_s:
    DBL2F
    mov  eax, 2
    mov  ecx, 4
    ucomisd xmm0, xmm1
    cmovae eax, ecx
    ret

__x87_skala10:
    test eax, eax
    jns  .sk_p
    neg  eax
.sk_nl:
    cmp  eax, 27
    jle  .sk_na
    fld  tword [rel __p10 + 270]
    fdivp st1, st0
    sub  eax, 27
    jmp  .sk_nl
.sk_na:
    lea  rdx, [rax + rax*4]
    add  rdx, rdx
    lea  rsi, [rel __p10]
    fld  tword [rsi + rdx]
    fdivp st1, st0
    ret
.sk_p:
    cmp  eax, 27
    jle  .sk_pa
    fld  tword [rel __p10 + 270]
    fmulp st1, st0
    sub  eax, 27
    jmp  .sk_p
.sk_pa:
    lea  rdx, [rax + rax*4]
    add  rdx, rdx
    lea  rsi, [rel __p10]
    fld  tword [rsi + rdx]
    fmulp st1, st0
    ret

__parse_dbl:
    push rbx
    push r12
    push r13
    push r14
    sub  rsp, 16
.pd_ws:
    movzx eax, byte [rdi]
    cmp  eax, 32
    je   .pd_wn
    cmp  eax, 9
    jb   .pd_s0
    cmp  eax, 13
    ja   .pd_s0
.pd_wn:
    inc  rdi
    jmp  .pd_ws
.pd_s0:
    xor  r12, r12
    xor  r13d, r13d
    xor  r14d, r14d
    cmp  byte [rdi], 45
    jne  .pd_s1
    mov  r14d, 1
    inc  rdi
    jmp  .pd_int
.pd_s1:
    cmp  byte [rdi], 43
    jne  .pd_int
    inc  rdi
.pd_int:
    movzx eax, byte [rdi]
    sub  eax, 48
    cmp  eax, 9
    ja   .pd_dot
    mov  rcx, 900000000000000000
    cmp  r12, rcx
    jae  .pd_il
    imul r12, r12, 10
    add  r12, rax
    jmp  .pd_in
.pd_il:
    inc  r13d
.pd_in:
    inc  rdi
    jmp  .pd_int
.pd_dot:
    cmp  byte [rdi], 46
    jne  .pd_exp
    inc  rdi
.pd_fr:
    movzx eax, byte [rdi]
    sub  eax, 48
    cmp  eax, 9
    ja   .pd_exp
    mov  rcx, 900000000000000000
    cmp  r12, rcx
    jae  .pd_fn
    imul r12, r12, 10
    add  r12, rax
    dec  r13d
.pd_fn:
    inc  rdi
    jmp  .pd_fr
.pd_exp:
    movzx eax, byte [rdi]
    or   eax, 32
    cmp  eax, 101
    jne  .pd_fin
    inc  rdi
    xor  ebx, ebx
    cmp  byte [rdi], 45
    jne  .pd_e1
    mov  ebx, 1
    inc  rdi
    jmp  .pd_e2
.pd_e1:
    cmp  byte [rdi], 43
    jne  .pd_e2
    inc  rdi
.pd_e2:
    xor  ecx, ecx
.pd_e3:
    movzx eax, byte [rdi]
    sub  eax, 48
    cmp  eax, 9
    ja   .pd_e4
    cmp  ecx, 10000
    jae  .pd_e3n
    imul ecx, ecx, 10
    add  ecx, eax
.pd_e3n:
    inc  rdi
    jmp  .pd_e3
.pd_e4:
    test ebx, ebx
    jz   .pd_e5
    neg  ecx
.pd_e5:
    add  r13d, ecx
.pd_fin:
    test r12, r12
    jz   .pd_nol
    test r13d, r13d
    jnz  .pd_dbl
    mov  rax, 0x4000000000000000
    cmp  r12, rax
    jae  .pd_dbl
    mov  rax, r12
    test r14d, r14d
    jz   .pd_ip
    neg  rax
.pd_ip:
    lea  rax, [rax*2 + 1]
    add  rsp, 16
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    ret
.pd_dbl:")
    // Pangkat 10 sampai 27 eksak di 80 bit, jadi cuma ada satu pembulatan. Hasilnya dipotong lalu
    // bit terakhir diisi 1 bila tidak eksak (bulat ke ganjil), supaya pembulatan kedua ke 64 bit tetap benar.
    cg_emit("    mov  qword [rsp], r12
    fild qword [rsp]
    mov  eax, r13d
    lea  ecx, [r13d + 27]
    cmp  ecx, 54
    ja   .pd_jauh
    fnstcw word [rsp + 12]
    movzx ecx, word [rsp + 12]
    or   ecx, 0x0C00
    mov  word [rsp + 14], cx
    fldcw word [rsp + 14]
    fnclex
    call __x87_skala10
    fnstsw ax
    fstp tword [rsp]
    fldcw word [rsp + 12]
    test al, 0x20
    jz   .pd_pas
    or   byte [rsp], 1
.pd_pas:
    fld  tword [rsp]
    jmp  .pd_tanda
.pd_jauh:
    call __x87_skala10
.pd_tanda:
    test r14d, r14d
    jz   .pd_s
    fchs
.pd_s:
    fstp qword [rsp]
    movsd xmm0, qword [rsp]
    add  rsp, 16
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    jmp  __norm_dbl
.pd_nol:
    add  rsp, 16
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    mov  rax, 1
    ret

teksAngka:
    jmp  __parse_dbl

_keAngka:
    test dil, 1
    jnz  .ka_s
    cmp  rdi, 4096
    jb   .ka_b
    test dil, 2
    jnz  .ka_s
    mov  rax, qword [rdi]
    cmp  rax, TANDA_PECAHAN
    je   .ka_s
    cmp  rax, TANDA_LARIK
    je   .ka_n
    jmp  __parse_dbl
.ka_b:
    cmp  rdi, 4
    jne  .ka_n
    mov  eax, 3
    ret
.ka_n:
    mov  eax, 1
    ret
.ka_s:
    mov  rax, rdi
    ret

_dblDecompose:
    push rbx
    sub  rsp, 48
    call __to_dbl
    movsd qword [rsp + 8], xmm0
    fld  qword [rsp + 8]
    fabs
    fnstcw word [rsp]
    mov  ax, word [rsp]
    or   ax, 0x0400
    mov  word [rsp + 2], ax
    fldlg2
    fld  st1
    fyl2x
    fldcw word [rsp + 2]
    frndint
    fistp dword [rsp + 16]
    fldcw word [rsp]
    movsxd rbx, dword [rsp + 16]
    mov  ecx, 3
.dd_u:
    mov  eax, 5
    sub  eax, ebx
    fld  st0
    call __x87_skala10
    test ecx, ecx
    jz   .dd_ok
    dec  ecx
    fld  qword [rel __k_1e5]
    fcomip st0, st1
    ja   .dd_k
    fld  qword [rel __k_1e6]
    fcomip st0, st1
    jbe  .dd_b
    jmp  .dd_ok
.dd_k:
    fstp st0
    dec  ebx
    jmp  .dd_u
.dd_b:
    fstp st0
    inc  ebx
    jmp  .dd_u
.dd_ok:
    frndint
    fistp qword [rsp + 8]
    fstp st0
    mov  rax, qword [rsp + 8]
    cmp  rax, 1000000
    jne  .dd_f
    mov  rax, 100000
    inc  ebx
.dd_f:
    imul rax, rax, 2048
    movsxd rcx, ebx
    lea  rax, [rax + rcx + 1024]
    lea  rax, [rax*2 + 1]
    add  rsp, 48
    pop  rbx
    ret

_dblKelas:
    call __to_dbl
    movq rax, xmm0
    mov  rcx, rax
    btr  rcx, 63
    mov  rdx, 0x7FF0000000000000
    cmp  rcx, rdx
    ja   .dk_nan
    je   .dk_inf
    movq xmm0, rcx
    ucomisd xmm0, qword [rel __k_2p63]
    jae  .dk_n
    cvttsd2si rdx, xmm0
    cvtsi2sd xmm1, rdx
    ucomisd xmm0, xmm1
    jne  .dk_n
    jp   .dk_n
    mov  eax, 11
    ret
.dk_n:
    mov  eax, 1
    ret
.dk_nan:
    bt   rax, 63
    jc   .dk_nn
    mov  eax, 3
    ret
.dk_nn:
    mov  eax, 9
    ret
.dk_inf:
    bt   rax, 63
    jc   .dk_in
    mov  eax, 5
    ret
.dk_in:
    mov  eax, 7
    ret

_dblInt64:
    call __to_dbl
    movq rax, xmm0
    btr  rax, 63
    movq xmm0, rax
    cvttsd2si rax, xmm0
    xor  edx, edx
    mov  rcx, 1000000000
    div  rcx
    sar  rsi, 1
    test rsi, rsi
    jz   .di_q
    mov  rax, rdx
.di_q:
    lea  rax, [rax*2 + 1]
    ret

_fNaN:
    movsd xmm0, qword [rel __k_nan]
    jmp  __norm_dbl

_fInf:
    mov  rax, 0x7FF0000000000000
    movq xmm0, rax
    jmp  __norm_dbl

_fPi:
    movsd xmm0, qword [rel __k_pi]
    jmp  __norm_dbl

_fSqrt:
    call __to_dbl
    sqrtsd xmm0, xmm0
    jmp  __norm_dbl

_fAbs:
    test dil, 1
    jz   .fa_s
    cmp  rdi, 0
    jge  .fa_r
    jmp  __op_neg
.fa_r:
    mov  rax, rdi
    ret
.fa_s:
    call __to_dbl
    movq rax, xmm0
    btr  rax, 63
    movq xmm0, rax
    jmp  __norm_dbl

_fFloor:
    test dil, 1
    jz   .ff_s
    mov  rax, rdi
    ret
.ff_s:
    call __to_dbl
    sub  rsp, 16
    movsd qword [rsp], xmm0
    fld  qword [rsp]
    fnstcw word [rsp + 8]
    mov  ax, word [rsp + 8]
    or   ax, 0x0400
    mov  word [rsp + 10], ax
    fldcw word [rsp + 10]
    frndint
    fldcw word [rsp + 8]
    fstp qword [rsp]
    movsd xmm0, qword [rsp]
    add  rsp, 16
    jmp  __norm_dbl

_fCeil:
    test dil, 1
    jz   .fc_s
    mov  rax, rdi
    ret
.fc_s:
    call __to_dbl
    sub  rsp, 16
    movsd qword [rsp], xmm0
    fld  qword [rsp]
    fnstcw word [rsp + 8]
    mov  ax, word [rsp + 8]
    or   ax, 0x0800
    mov  word [rsp + 10], ax
    fldcw word [rsp + 10]
    frndint
    fldcw word [rsp + 8]
    fstp qword [rsp]
    movsd xmm0, qword [rsp]
    add  rsp, 16
    jmp  __norm_dbl

_fLn:
    call __to_dbl
    sub  rsp, 8
    movsd qword [rsp], xmm0
    fldln2
    fld  qword [rsp]
    fyl2x
    fstp qword [rsp]
    movsd xmm0, qword [rsp]
    add  rsp, 8
    jmp  __norm_dbl

_fSin:
    call __to_dbl
    sub  rsp, 8
    movsd qword [rsp], xmm0
    fld  qword [rsp]
    fsin
    fstp qword [rsp]
    movsd xmm0, qword [rsp]
    add  rsp, 8
    jmp  __norm_dbl

_fCos:
    call __to_dbl
    sub  rsp, 8
    movsd qword [rsp], xmm0
    fld  qword [rsp]
    fcos
    fstp qword [rsp]
    movsd xmm0, qword [rsp]
    add  rsp, 8
    jmp  __norm_dbl

_fPow:
    mov  r8, rsi
    call __to_dbl
    movapd xmm2, xmm0
    mov  rdi, r8
    call __to_dbl
    sub  rsp, 32
    movsd qword [rsp], xmm2
    movsd qword [rsp + 8], xmm0
    fld  qword [rsp + 8]
    fld  qword [rsp]
    fyl2x
    fld  st0
    fnstcw word [rsp + 16]
    mov  ax, word [rsp + 16]
    or   ax, 0x0400
    mov  word [rsp + 18], ax
    fldcw word [rsp + 18]
    frndint
    fldcw word [rsp + 16]
    fsub st1, st0
    fxch
    f2xm1
    fld1
    faddp st1, st0
    fscale
    fstp st1
    fstp qword [rsp]
    movsd xmm0, qword [rsp]
    add  rsp, 32
    jmp  __norm_dbl
")
}


fungsi cg_emit_runtime_tipe() {
    cg_emit_data("    align 8
    __s_baris: db 'Baris ', 0
    align 8
    __s_dp: db ': ', 0
    __s_panjang: db 'panjang() tidak bisa untuk tipe ini', 0
    __s_var: db 'Variabel ', 0x27, 0
    __s_hangka: db 0x27, ' harus angka', 0
    __s_hteks: db 0x27, ' harus teks', 0
    __s_hbool: db 0x27, ' harus bool', 0
    __s_hlarik: db 0x27, ' harus larik', 0
    align 8
    __s_idx1: db 'Indeks hanya untuk larik', 0
    align 8
    __s_idx2a: db 'Indeks ', 0
    align 8
    __s_idx2b: db ' di luar batas (panjang ', 0
    align 8
    __s_idx2c: db ')', 0")
    cg_emit("__galat_pesan:
    mov  qword [rel __g_msg], rdi
    mov  byte [rel __g_error], 1
    mov  eax, 1
    ret

__ck_N:
    test al, 1
    jnz  .cn_ok
    cmp  rax, 4096
    jb   .cn_bad
    test al, 2
    jnz  .cn_ok
    cmp  qword [rax], TANDA_PECAHAN
    jne  .cn_bad
.cn_ok:
    xor  eax, eax
    ret
.cn_bad:
    mov  eax, 1
    ret

__ck_O:
    test rax, rax
    jnz  __ck_N
    xor  eax, eax
    ret

__ck_S:
    test al, 3
    jnz  .cs_bad
    cmp  rax, 4096
    jb   .cs_bad
    cmp  qword [rax], TANDA_LARIK
    je   .cs_bad
    cmp  qword [rax], TANDA_PECAHAN
    je   .cs_bad
    call __ck_F
    je   .cs_bad
    xor  eax, eax
    ret
.cs_bad:
    mov  eax, 1
    ret

__ck_A:
    test al, 3
    jnz  .ca_bad
    cmp  rax, 4096
    jb   .ca_bad
    cmp  qword [rax], TANDA_LARIK
    jne  .ca_bad
    xor  eax, eax
    ret
.ca_bad:
    mov  eax, 1
    ret

__ck_SA:
    test al, 3
    jnz  .cp_bad
    cmp  rax, 4096
    jb   .cp_bad
    cmp  qword [rax], TANDA_PECAHAN
    je   .cp_bad
    call __ck_F
    je   .cp_bad
    xor  eax, eax
    ret
.cp_bad:
    mov  eax, 1
    ret

__chk_tipe:
    cmp  byte [rel __g_error], 0
    jne  .ct_ok
    cmp  esi, 3
    je   .ct_bool
    mov  rax, rdi
    cmp  esi, 1
    je   .ct_ang
    cmp  esi, 2
    je   .ct_str
    jmp  __ck_A
.ct_ang:
    jmp  __ck_N
.ct_str:
    jmp  __ck_S
.ct_bool:
    xor  eax, eax
    cmp  rdi, 2
    je   .ct_r
    cmp  rdi, 4
    je   .ct_r
    mov  eax, 1
.ct_r:
    ret
.ct_ok:
    xor  eax, eax
    ret

; rax = nilai, esi = jenis, edx = baris, rcx = nama -> ZF = 1 bila cocok (rax tetap), kalau tidak galat dipasang
__cek_tipe:
    push rax
    push rcx
    push rdx
    push rsi
    mov  rdi, rax
    call __chk_tipe
    pop  rsi
    pop  rdx
    pop  rcx
    test eax, eax
    pop  rax
    jnz  .salah
    ret
.salah:
    cmp  esi, 1
    lea  rsi, [rel __s_hangka]
    je   __galat_harus
    lea  rsi, [rel __s_hbool]
    jmp  __galat_harus

; edx = baris, rcx = nama variabel: nama itu salah jenis, ZF = 0
__galat_teks:
    lea  rsi, [rel __s_hteks]
    jmp  __galat_harus

__galat_larik:
    lea  rsi, [rel __s_hlarik]
__galat_harus:
    push rsi
    push rcx
    call __msg_baris
    mov  rdi, rax
    lea  rsi, [rel __s_var]
    call __str_concat
    mov  rdi, rax
    pop  rsi
    call __str_concat
    mov  rdi, rax
    pop  rsi
    call __str_concat
    mov  rdi, rax
    call __galat_pesan
    test eax, eax
    ret

; edx = baris, rcx = pesan: pasang galat dengan nomor barisnya, ZF = 0
__galat_baris:
    push rcx
    call __msg_baris
    mov  rdi, rax
    pop  rsi
    call __str_concat
    mov  rdi, rax
    call __galat_pesan
    test eax, eax
    ret

__idx_ambil:
    call __idx_get
    cmp  byte [rel __g_error], 0
    ret

; rdi = nilai apa saja, edx = baris -> rax = panjangnya, ZF = 0 bila tidak punya panjang
__panjang_uji:
    mov  rax, rdi
    call __ck_SA
    test eax, eax
    lea  rcx, [rel __s_panjang]
    jnz  __galat_baris
    call __panjang
    cmp  eax, eax
    ret

; edx = nomor * 2^21 + baris, rdi = larik: selalu galat
__idx_tetap:
    mov  esi, edx
    shr  esi, 21
    lea  esi, [rsi*2 + 1]
    and  edx, 2097151
    jmp  __idx_get

__idx_isi:
    call __idx_set
    cmp  byte [rel __g_error], 0
    ret

__msg_baris:
    push rbx
    lea  rdi, [rdx*2 + 1]
    call angkaTeks
    mov  rsi, rax
    lea  rdi, [rel __s_baris]
    call __str_concat
    mov  rdi, rax
    lea  rsi, [rel __s_dp]
    call __str_concat
    pop  rbx
    ret

__idx_get:
    push rbx
    push r12
    push r13
    push r14
    mov  r12, rdi
    mov  r13, rsi
    mov  r14, rdx
    test dil, 3
    jnz  .ig_e1
    cmp  rdi, 4096
    jb   .ig_e1
    cmp  qword [rdi], TANDA_LARIK
    jne  .ig_e1
    mov  rbx, rsi
    test bl, 1
    jnz  .ig_int
    mov  rdi, rsi
    call __to_dbl
    cvttsd2si rbx, xmm0
    jmp  .ig_cek
.ig_int:
    sar  rbx, 1
.ig_cek:
    test rbx, rbx
    js   .ig_e2
    cmp  rbx, qword [r12 + 8]
    jge  .ig_e2
    mov  rax, qword [r12 + rbx*8 + 24]
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    ret
.ig_e1:
    mov  rdx, r14
    call __msg_baris
    mov  rdi, rax
    lea  rsi, [rel __s_idx1]
    call __str_concat
    mov  rdi, rax
    jmp  .ig_fin
.ig_e2:
    mov  rdx, r14
    call __msg_baris
    mov  r14, rax
    mov  rdi, r14
    lea  rsi, [rel __s_idx2a]
    call __str_concat
    mov  r14, rax
    lea  rdi, [rbx*2 + 1]
    call angkaTeks
    mov  rsi, rax
    mov  rdi, r14
    call __str_concat
    mov  r14, rax
    mov  rdi, r14
    lea  rsi, [rel __s_idx2b]
    call __str_concat
    mov  r14, rax
    mov  rax, qword [r12 + 8]
    lea  rdi, [rax*2 + 1]
    call angkaTeks
    mov  rsi, rax
    mov  rdi, r14
    call __str_concat
    mov  rdi, rax
    lea  rsi, [rel __s_idx2c]
    call __str_concat
    mov  rdi, rax
.ig_fin:
    call __galat_pesan
    xor  eax, eax
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    ret

__idx_set:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov  r12, rdi
    mov  r13, rsi
    mov  r14, rcx
    mov  r15, rdx
    test dil, 3
    jnz  .is_e1
    cmp  rdi, 4096
    jb   .is_e1
    cmp  qword [rdi], TANDA_LARIK
    jne  .is_e1
    mov  rbx, rsi
    test bl, 1
    jnz  .is_int
    mov  rdi, rsi
    call __to_dbl
    cvttsd2si rbx, xmm0
    jmp  .is_cek
.is_int:
    sar  rbx, 1
.is_cek:
    test rbx, rbx
    js   .is_e2
    cmp  rbx, qword [r12 + 8]
    jge  .is_e2
    mov  qword [r12 + rbx*8 + 24], r15
    xor  eax, eax
    pop  r15
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    ret
.is_e1:
    mov  rdx, r14
    call __msg_baris
    mov  rdi, rax
    lea  rsi, [rel __s_idx1]
    call __str_concat
    mov  rdi, rax
    jmp  .is_fin
.is_e2:
    mov  rdx, r14
    call __msg_baris
    mov  r14, rax
    mov  rdi, r14
    lea  rsi, [rel __s_idx2a]
    call __str_concat
    mov  r14, rax
    lea  rdi, [rbx*2 + 1]
    call angkaTeks
    mov  rsi, rax
    mov  rdi, r14
    call __str_concat
    mov  r14, rax
    mov  rdi, r14
    lea  rsi, [rel __s_idx2b]
    call __str_concat
    mov  r14, rax
    mov  rax, qword [r12 + 8]
    lea  rdi, [rax*2 + 1]
    call angkaTeks
    mov  rsi, rax
    mov  rdi, r14
    call __str_concat
    mov  rdi, rax
    lea  rsi, [rel __s_idx2c]
    call __str_concat
    mov  rdi, rax
.is_fin:
    call __galat_pesan
    xor  eax, eax
    pop  r15
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    ret
")
}

fungsi cg_kode_guard(nama) {
    jika nama == "panjang" maka kembali "P" akhir
    jika nama == "karakter" maka kembali "SN" akhir
    jika nama == "kodeKarakter" maka kembali "S" akhir
    jika nama == "irisLarik" maka kembali "ANN" akhir
    jika nama == "cariTeks" maka kembali "SS" akhir
    jika nama == "gabungTeks" maka kembali "AS" akhir
    jika nama == "bacaFileTeks" maka kembali "S" akhir
    jika nama == "tulisFileTeks" maka kembali "SS" akhir
    jika nama == "eksekusi" maka kembali "S" akhir
    jika nama == "dariKode" maka kembali "N" akhir
    jika nama == "bitAND" atau nama == "bitOR" atau nama == "bitXOR" atau nama == "bitKiri" atau nama == "bitKanan" maka kembali "NN" akhir
    jika nama == "bitNOT" atau nama == "tidur" maka kembali "N" akhir
    jika nama == "acakAngka" maka kembali "NO" akhir
    jika nama == "teksAngka" maka kembali "S" akhir
    kembali ""
}

fungsi cg_pesan_guard(nama, baris) {
    jika nama == "panjang" maka kembali "Baris #{baris}: panjang() tidak bisa untuk tipe ini" akhir
    jika nama == "karakter" maka kembali "karakter() butuh (teks, indeks)" akhir
    jika nama == "irisLarik" maka kembali "irisLarik() butuh (larik, awal, akhir)" akhir
    jika nama == "cariTeks" maka kembali "cariTeks() butuh (teks, cari)" akhir
    jika nama == "gabungTeks" maka kembali "gabungTeks() butuh (larik, pemisah)" akhir
    jika nama == "tulisFileTeks" maka kembali "tulisFileTeks() butuh (path, isi)" akhir
    jika nama == "bacaFileTeks" maka kembali "bacaFileTeks() butuh path teks" akhir
    jika nama == "tidur" maka kembali "tidur() butuh angka (milidetik)" akhir
    jika nama == "bitNOT" maka kembali "bitNOT() butuh 1 angka" akhir
    jika nama == "bitAND" atau nama == "bitOR" atau nama == "bitXOR" atau nama == "bitKiri" atau nama == "bitKanan" maka kembali "#{nama}() butuh 2 angka" akhir
    jika nama == "kodeKarakter" atau nama == "eksekusi" atau nama == "teksAngka" maka kembali "#{nama}() butuh teks" akhir
    kembali "#{nama}() butuh angka"
}

milik PT_asal = petaBaru()      // fungsi dari modul buatan sendiri -> berkasnya
milik PT_pengguna = petaBaru()  // fungsi yang ditulis di berkas programnya sendiri
milik PT_modul = petaBaru()     // isi CG_nama_modul
angka PT_modul_n = 0
angka PT_pengguna_n = 0

fungsi cg_pengguna(nama) {
    jika PT_pengguna_n > panjang(CG_nama_pengguna) maka PT_pengguna_n = 0 akhir
    selama PT_pengguna_n < panjang(CG_nama_pengguna) {
        petaIsi(PT_pengguna, CG_nama_pengguna[PT_pengguna_n], 1)
        PT_pengguna_n += 1
    }
    kembali cg_ya(petaAda(PT_pengguna, nama))
}

fungsi cg_nama_dari_modul(nama) {
    jika PT_modul_n > panjang(CG_nama_modul) maka PT_modul_n = 0 akhir
    selama PT_modul_n < panjang(CG_nama_modul) {
        petaIsi(PT_modul, CG_nama_modul[PT_modul_n], 1)
        PT_modul_n += 1
    }
    kembali cg_ya(petaAda(PT_modul, nama))
}

fungsi cg_strict(nama) {
    kembali petaAmbil(PT_strict, nama, 0)
}

fungsi cg_emit_runtime_baru() {
    cg_emit_data("    align 8
    __msg_bagi_nol: db \"Pembagian dengan nol\", 0
    align 8
    __msg_prefix: db \"[LOOP ERROR] \", 0
    __msg_nl: db 10, 0
    align 8
    __s_kosong: db 'kosong', 0
    align 8
    __s_fungsi: db 'fungsi', 0
    align 8
    __s_benar: db 'benar', 0
    align 8
    __s_salah: db 'salah', 0
    align 8
    __s_kbuka: db '[', 0
    align 8
    __s_ktutup: db ']', 0
    align 8
    __s_ksep: db ', ', 0
    align 8
    __tp_bool: db 'bool', 0
    align 8
    __tp_kosong: db 'kosong', 0
    __msg_oom: db \"[LOOP ERROR] memori habis\", 10
    __msg_dalam: db \"[LOOP ERROR] fungsi memanggil dirinya terlalu dalam, tumpukan habis\", 10
    __msg_liar: db \"[LOOP ERROR] akses memori tidak sah di kode mentah\", 10")
    cg_emit_bss("    __g_msg: resq 1
    __argv_arr: resq 1")
    cg_emit("__galat_bagi_nol:
    lea  rax, [rel __msg_bagi_nol]
    mov  qword [rel __g_msg], rax
    mov  byte [rel __g_error], 1
    ret

__lempar:
    test rdi, rdi
    jz   .lp_ok
    call __ke_teks
    mov  rdi, rax
.lp_ok:
    mov  qword [rel __g_msg], rdi
    mov  byte [rel __g_error], 1
    mov  rax, 1
    ret

__fatal:
    mov  rax, 1
    mov  rdi, 2
    lea  rsi, [rel __msg_prefix]
    mov  rdx, 13
    syscall
    mov  rdi, qword [rel __g_msg]
    test rdi, rdi
    jz   .ft_nl
    call __strlen
    mov  rdx, rax
    mov  rsi, qword [rel __g_msg]
    mov  rdi, 2
    mov  rax, 1
    syscall
.ft_nl:
    mov  rax, 1
    mov  rdi, 2
    lea  rsi, [rel __msg_nl]
    mov  rdx, 1
    syscall
    mov  rdi, 1
    AKHIR_C
    mov  rax, 60
    syscall

bitAND:
    mov  rax, rdi
    and  rax, rsi
    test al, 1
    jz   .bw_s
    ret
.bw_s:
    call __dua_int
    and  rax, rcx
    jmp  __dari_int

bitOR:
    mov  rax, rdi
    and  rax, rsi
    test al, 1
    jz   .bw_s
    mov  rax, rdi
    or   rax, rsi
    ret
.bw_s:
    call __dua_int
    or   rax, rcx
    jmp  __dari_int

bitXOR:
    mov  rax, rdi
    and  rax, rsi
    test al, 1
    jz   .bw_s
    mov  rax, rdi
    xor  rax, rsi
    or   rax, 1
    ret
.bw_s:
    call __dua_int
    xor  rax, rcx
    jmp  __dari_int

bitNOT:
    call __ke_int
    not  rax
    jmp  __dari_int

bitKiri:
    call __dua_int
    shl  rax, cl
    jmp  __dari_int

bitKanan:
    call __dua_int
    sar  rax, cl
    jmp  __dari_int

dariKode:
    call __ke_int
    movzx eax, al
    lea  rcx, [rel __tabel_kar]
    lea  rax, [rcx + rax*8]
    ret

cariTeks:
    push rbx
    push r12
    push r13
    mov  r12, rdi
    mov  r13, rdi
.ct_luar:
    mov  rax, r13
    mov  rbx, rsi
.ct_dalam:
    mov  cl, byte [rbx]
    test cl, cl
    jz   .ct_ada
    cmp  cl, byte [rax]
    jne  .ct_maju
    inc  rax
    inc  rbx
    jmp  .ct_dalam
.ct_maju:
    cmp  byte [r13], 0
    je   .ct_tidak
    inc  r13
    jmp  .ct_luar
.ct_ada:
    mov  rax, r13
    sub  rax, r12
    lea  rax, [rax*2 + 1]
    jmp  .ct_selesai
.ct_tidak:
    mov  rax, -1
.ct_selesai:
    pop  r13
    pop  r12
    pop  rbx
    ret

_syscall:
    mov  rax, rdi
    sar  rax, 1
    mov  rdi, rsi
    test rdi, 1
    jz   .sc1
    sar  rdi, 1
.sc1:
    mov  rsi, rdx
    test rsi, 1
    jz   .sc2
    sar  rsi, 1
.sc2:
    mov  rdx, rcx
    test rdx, 1
    jz   .sc3
    sar  rdx, 1
.sc3:
    mov  r10, r8
    test r10, 1
    jz   .sc4
    sar  r10, 1
.sc4:
    mov  r8, r9
    test r8, 1
    jz   .sc5
    sar  r8, 1
.sc5:
    xor  r9, r9
    syscall
    call __pj_hapus
    lea  rax, [rax*2 + 1]
    ret

_alokasi:
    sar  rdi, 1
    call __alloc
    ret

_baca64:
    test rdi, 1
    jz   .b64
    sar  rdi, 1
.b64:
    sar  rsi, 1
    mov  rax, qword [rdi + rsi]
    lea  rax, [rax*2 + 1]
    ret

_salinTeks:
    test rdi, 1
    jz   __salin_os
    sar  rdi, 1
    jmp  __salin_os

__arr_salin_tambah:
    push rbx
    push r12
    push r13
    mov  r12, rdi
    mov  r13, rsi
    mov  rbx, qword [r12 + 8]
    lea  rdi, [rbx*8 + 32]
    call __alloc
    mov  qword [rax], TANDA_LARIK
    lea  rcx, [rbx + 1]
    mov  qword [rax + 8], rcx
    mov  qword [rax + 16], rcx
    mov  rdx, rax
    lea  rsi, [r12 + 24]
    lea  rdi, [rax + 24]
    mov  rcx, rbx
    rep movsq
    mov  qword [rdx + rbx*8 + 24], r13
    mov  rax, rdx
    pop  r13
    pop  r12
    pop  rbx
    ret

_dorong:
    test dil, 3
    jnz  __tambah
    cmp  rdi, 4096
    jb   __tambah
    cmp  qword [rdi], TANDA_LARIK
    jne  __tambah
    jmp  __arr_append

_irisTeks:
    push rbx
    push r12
    push r13
    mov  r12, rdi
    sar  rsi, 1
    sar  rdx, 1
    mov  rbx, rsi
    mov  r13, rdx
    sub  r13, rsi
    jg   .it_ada
    lea  rax, [rel __tabel_kar]
    jmp  .it_keluar
.it_ada:
    lea  rdi, [r13 + 8]
    call __alloc_teks
    lea  rsi, [r12 + rbx]
    mov  rdi, rax
    mov  rcx, r13
    call __salin
    mov  byte [rax + r13], 0
.it_keluar:
    pop  r13
    pop  r12
    pop  rbx
    ret

_baca8:
    test dil, 1
    jz   .b8
    sar  rdi, 1
.b8:
    sar  rsi, 1
    movzx eax, byte [rdi + rsi]
    lea  rax, [rax*2 + 1]
    ret

_tulis8:
    test dil, 1
    jz   .t8
    sar  rdi, 1
.t8:
    call __pj_lupa
    sar  rsi, 1
    sar  rdx, 1
    mov  byte [rdi + rsi], dl
    mov  eax, 1
    ret

_envp:
    mov  rax, qword [rel __envp]
    lea  rax, [rax*2 + 1]
    ret

_argvMentah:
    mov  rax, qword [rel __argv_arr]
    ret

_tulis64:
    test rdi, 1
    jz   .tw1
    sar  rdi, 1
.tw1:
    call __pj_lupa
    sar  rsi, 1
    test rdx, 1
    jz   .tw2
    sar  rdx, 1
.tw2:
    mov  qword [rdi + rsi], rdx
    mov  rax, 1
    ret

_setEnvp:
    test rdi, 1
    jz   .se1
    sar  rdi, 1
.se1:
    mov  qword [rel __envp], rdi
    mov  rax, 1
    ret
")
}

fungsi cg_shell_android() {
    // Android lama tidak punya /bin/sh
    jika CG_arm64 == 0 maka kembali "" akhir
    kembali "    lea  rdi, [rel __sh_android]
    mov  rsi, r13
    mov  rdx, qword [rel __envp]
    mov  rax, 59
    syscall
"
}

fungsi cg_emit_runtime() {
    cg_emit("__print_int:
    push rbp
    mov  rbp, rsp
    push rbx
    push r12
    push r13
    sar  rdi, 1
    mov  rax, rdi
    lea  rbx, [rel __intbuf + 31]
    mov  byte [rbx], 0x0A
    dec  rbx
    xor  r12, r12
    test rax, rax
    jge  .pi_pos
    mov  r12, 1
    neg  rax
.pi_pos:
    mov  r13, 10
.pi_lp:
    xor  rdx, rdx
    div  r13
    add  dl, 0x30
    mov  [rbx], dl
    dec  rbx
    test rax, rax
    jnz  .pi_lp
    test r12, r12
    jz   .pi_done
    mov  byte [rbx], 0x2D
    dec  rbx
.pi_done:
    inc  rbx
    mov  rsi, rbx
    lea  rdx, [rel __intbuf + 32]
    sub  rdx, rbx
    mov  rax, 1
    mov  rdi, 1
    syscall
    pop  r13
    pop  r12
    pop  rbx
    leave
    ret

__strlen:
    push rcx
    mov  rcx, rdi
    and  rcx, -16
    pxor xmm14, xmm14
    movdqa xmm15, [rcx]
    pcmpeqb xmm15, xmm14
    pmovmskb eax, xmm15
    mov  ecx, edi
    and  ecx, 15
    shr  eax, cl
    test eax, eax
    jz   .sl_jauh
    bsf  eax, eax
    pop  rcx
    ret
.sl_jauh:
    push rdx
    mov  edx, edi
    and  edx, 0xF0
    lea  rcx, [rel __pj_tab]
    add  rdx, rcx
    cmp  qword [rdx], rdi
    jne  .sl_cari
    mov  rax, qword [rdx + 8]
    pop  rdx
    pop  rcx
    ret
.sl_cari:
    mov  rcx, rdi
    and  rcx, -16
.sl_lp:
    add  rcx, 16
    movdqa xmm15, [rcx]
    pcmpeqb xmm15, xmm14
    pmovmskb eax, xmm15
    test eax, eax
    jz   .sl_lp
    bsf  eax, eax
    add  rax, rcx
    sub  rax, rdi
    cmp  rax, 64
    jb   .sl_ret
    mov  qword [rdx], rdi
    mov  qword [rdx + 8], rax
.sl_ret:
    pop  rdx
    pop  rcx
    ret

__print_str_nl:
    sub  rsp, 40
    call __strlen
    mov  qword [rsp], rdi
    mov  qword [rsp + 8], rax
    lea  rcx, [rel __nl]
    mov  qword [rsp + 16], rcx
    mov  qword [rsp + 24], 1
    mov  rax, 20
    mov  rdi, 1
    mov  rsi, rsp
    mov  rdx, 2
    syscall
    add  rsp, 40
    ret

__print_auto:
    push rbp
    mov  rbp, rsp
    call __ke_teks   ; fix: dulu selalu panggil __print_int, cetak string jadi salah
    mov  rdi, rax
    call __print_str_nl
    leave
    ret

__ke_teks:
    test dil, 1
    jnz  angkaTeks
    cmp  rdi, 4096
    jae  .kt_ptr
    test rdi, rdi
    jz   .kt_kosong
    cmp  rdi, 4
    je   .kt_benar
    lea  rax, [rel __s_salah]
    ret
.kt_benar:
    lea  rax, [rel __s_benar]
    ret
.kt_kosong:
    lea  rax, [rel __s_kosong]
    ret
.kt_ptr:
    test dil, 2
    jnz  f__fmtDouble
    mov  rax, qword [rdi]
    cmp  rax, TANDA_LARIK
    je   __ke_teks_larik
    cmp  rax, TANDA_PECAHAN
    je   f__fmtDouble
    mov  rax, rdi
    test dil, 15
    jnz  .kt_teks
    call __ck_F
    jne  .kt_teks
    lea  rax, [rel __s_fungsi]
.kt_teks:
    ret

__ke_teks_larik:
    cmp  qword [rdi + 8], 3
    jl   .kl_biasa
    lea  rax, [rel __s_tanda]
    cmp  qword [rdi + 24], rax
    jne  .kl_biasa
    mov  rax, qword [rdi + 40]
    ret
.kl_biasa:
    push r12
    push r13
    push r14
    mov  r12, rdi
    lea  r13, [rel __s_kbuka]
    xor  r14, r14
.kl_lp:
    cmp  r14, qword [r12 + 8]
    jge  .kl_akhir
    test r14, r14
    jz   .kl_elem
    mov  rdi, r13
    lea  rsi, [rel __s_ksep]
    call __plus_milik
    mov  r13, rax
.kl_elem:
    mov  rdi, r13
    mov  rsi, qword [r12 + r14*8 + 24]
    call __plus_milik
    mov  r13, rax
    inc  r14
    jmp  .kl_lp
.kl_akhir:
    mov  rdi, r13
    lea  rsi, [rel __s_ktutup]
    call __plus_milik
    mov  rdi, rax
    call __lepas
    pop  r14
    pop  r13
    pop  r12
    ret

__setara:
    cmp  rdi, rsi
    je   .st_id
    mov  eax, edi
    or   eax, esi
    test al, 7
    jnz  .st_false
    test rdi, rdi
    jz   .st_false
    test rsi, rsi
    jz   .st_false
    mov  rax, qword [rdi]
    mov  rcx, qword [rsi]
    cmp  al, cl
    jne  .st_false
    cmp  rax, TANDA_PECAHAN
    je   .st_d
    cmp  rcx, TANDA_PECAHAN
    je   .st_false
    cmp  rax, TANDA_LARIK
    je   .st_arr
    cmp  rcx, TANDA_LARIK
    je   .st_false
    ; 8 byte sekaligus; awal teks selalu kelipatan 8, jadi tidak pernah membaca melewati halaman
    push rdx
    push r10
    mov  r10, 0x0101010101010101
.st_lp:
    ; rdx = penanda byte nol pertama di rax
    mov  rdx, rax
    sub  rdx, r10
    not  rax
    and  rdx, rax
    not  rax
    push rax
    mov  rax, 0x8080808080808080
    and  rdx, rax
    pop  rax
    xor  rax, rcx
    jnz  .st_beda
    test rdx, rdx
    jnz  .st_sama
    add  rdi, 8
    add  rsi, 8
    mov  rax, qword [rdi]
    mov  rcx, qword [rsi]
    jmp  .st_lp
.st_beda:
    ; masih sama bila bedanya hanya sesudah byte nol
    mov  rcx, rdx
    dec  rdx
    xor  rdx, rcx
    test rcx, rcx
    jz   .st_tidak
    test rax, rdx
    jnz  .st_tidak
.st_sama:
    pop  r10
    pop  rdx
    mov  eax, 4
    ret
.st_tidak:
    pop  r10
    pop  rdx
    mov  eax, 2
    ret
.st_arr:
    cmp  rcx, TANDA_LARIK
    jne  .st_false
    push rbx
    push r12
    push r13
    mov  r12, rdi
    mov  r13, rsi
    mov  rax, qword [r12 + 8]
    cmp  rax, qword [r13 + 8]
    jne  .st_arr_beda
    xor  rbx, rbx
.st_arr_lp:
    cmp  rbx, qword [r12 + 8]
    jge  .st_arr_sama
    mov  rdi, qword [r12 + rbx*8 + 24]
    mov  rsi, qword [r13 + rbx*8 + 24]
    call __setara
    cmp  rax, 4
    jne  .st_arr_beda
    inc  rbx
    jmp  .st_arr_lp
.st_arr_sama:
    pop  r13
    pop  r12
    pop  rbx
    mov  eax, 4
    ret
.st_arr_beda:
    pop  r13
    pop  r12
    pop  rbx
    mov  eax, 2
    ret
.st_d:
    cmp  rcx, TANDA_PECAHAN
    jne  .st_false
    movsd xmm0, qword [rdi + 8]
    ucomisd xmm0, qword [rsi + 8]
    jne  .st_false
    jp   .st_false
    jmp  .st_true
.st_id:
    cmp  rdi, 4096
    jb   .st_true
    test dil, 7
    jnz  .st_true
    cmp  qword [rdi], TANDA_PECAHAN
    jne  .st_true
    movsd xmm0, qword [rdi + 8]
    ucomisd xmm0, xmm0
    jp   .st_false
.st_true:
    mov  eax, 4
    ret
.st_false:
    mov  eax, 2
    ret

__alloc:
    ALOKASI 0, 1

__gc:
    cmp  qword [rel __stack_top], 0
    je   .gc_ret0
    push rbx
    push r12
    push r13
    push r14
    push r15
    call __pj_hapus
    mov  r12, qword [rel __heap_awal]
    mov  r13, qword [rel __heap_ptr]
    sub  r13, r12
    mov  r14, qword [rel __bm_alok]
    mov  r15, qword [rel __bm_tanda]
    lea  rbx, [rel __markstk]
    mov  qword [rel __gc_ovf], 0
    mov  rsi, rsp
    mov  rdx, qword [rel __stack_top]
.gc_stk:
    cmp  rsi, rdx
    jae  .gc_glob0
    mov  rdi, qword [rsi]
    TANDAI
    add  rsi, 8
    jmp  .gc_stk
.gc_glob0:
    lea  rsi, [rel __roots_awal]
    lea  rdx, [rel __roots_akhir]
.gc_glob:
    cmp  rsi, rdx
    jae  .gc_kuras
    mov  rdi, qword [rsi]
    TANDAI
    add  rsi, 8
    jmp  .gc_glob
.gc_kuras:
    lea  rax, [rel __markstk]
    cmp  rbx, rax
    je   .gc_ovfcek
    sub  rbx, 8
    mov  rsi, qword [rbx]
    mov  rdx, qword [rsi - 8]
    and  rdx, -8
    add  rdx, rsi
.gc_isi:
    mov  rdi, qword [rsi]
    TANDAI
    add  rsi, 8
    cmp  rsi, rdx
    jb   .gc_isi
    jmp  .gc_kuras
.gc_ovfcek:
    cmp  qword [rel __gc_ovf], 0
    je   .gc_sapu
    mov  qword [rel __gc_ovf], 0
    xor  r9d, r9d
    lea  r11, [r13 + 511]
    shr  r11, 9
.gc_ov_kata:
    cmp  r9, r11
    jae  .gc_kuras
    mov  r10, qword [r15 + r9*8]
    inc  r9
.gc_ov_bit:
    test r10, r10
    jz   .gc_ov_kata
    bsf  rcx, r10
    lea  rax, [r10 - 1]
    and  r10, rax
    lea  rax, [r9 - 1]
    shl  rax, 6
    add  rax, rcx
    lea  rsi, [r12 + rax*8]
    mov  rdx, qword [rsi - 8]
    test dl, 1
    jnz  .gc_ov_bit
    and  rdx, -8
    add  rdx, rsi
.gc_ov_isi:
    mov  rdi, qword [rsi]
    TANDAI
    add  rsi, 8
    cmp  rsi, rdx
    jb   .gc_ov_isi
    jmp  .gc_ov_bit
.gc_sapu:
    mov  rsi, r12
    xor  r9d, r9d
    xor  r8d, r8d
    lea  r11, [r13 + 511]
    shr  r11, 9
    lea  rdi, [rel __gc_fl_head]
    lea  rbx, [rel __gc_fl_besar]
    lea  rdx, [rel __gc_fl_raya]
.sw_kata:
    cmp  r9, r11
    jae  .sw_akhir
    mov  r10, qword [r15 + r9*8]
    inc  r9
    test r10, r10
    jz   .sw_kata
.sw_bit:
    bsf  rcx, r10
    lea  rax, [r10 - 1]
    and  r10, rax
    lea  rax, [r9 - 1]
    shl  rax, 6
    add  rax, rcx
    lea  rax, [r12 + rax*8]
    lea  rcx, [rax - 8]
    sub  rcx, rsi
    cmp  rcx, GC_REMAH
    jb   .sw_rapat
    sub  rcx, 8
    mov  qword [rsi], rcx
    add  rsi, 8
    cmp  rcx, GC_BESAR
    jae  .sw_besar
    mov  qword [rdi], rsi
    mov  rdi, rsi
    jmp  .sw_rapat
.sw_besar:
    cmp  rcx, GC_RAYA
    jae  .sw_raya
    mov  qword [rbx], rsi
    mov  rbx, rsi
    jmp  .sw_rapat
.sw_raya:
    mov  qword [rdx], rsi
    mov  rdx, rsi
.sw_rapat:
    mov  rcx, qword [rax - 8]
    and  rcx, -8
    lea  rsi, [rax + rcx]
    lea  r8, [r8 + rcx + 8]
    test r10, r10
    jnz  .sw_bit
    jmp  .sw_kata
.sw_akhir:
    mov  qword [rdi], 0
    mov  qword [rbx], 0
    mov  qword [rdx], 0
    mov  qword [rel __heap_ptr], rsi
    mov  qword [rel __gc_cur_p], 0
    mov  qword [rel __gc_cur_e], 0
    mov  qword [rel __gc_count], 0
    mov  rax, qword [rel __gc_lantai]
    cmp  r8, rax
    cmovb r8, rax
    mov  qword [rel __gc_ambang], r8
    mov  qword [rel __bm_alok], r15
    mov  qword [rel __bm_tanda], r14
    mov  rax, r12
    shr  rax, 6
    mov  rcx, r15
    sub  rcx, rax
    mov  qword [rel __bm_geser], rcx
    mov  rdi, r14
    mov  rcx, r11
    xor  eax, eax
    rep  stosq
    pop  r15
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
.gc_ret0:
    ret

__panjang:
    cmp  qword [rdi], TANDA_LARIK
    je   .pj_arr
    call __strlen
    lea  rax, [rax*2 + 1]
    ret
.pj_arr:
    mov  rax, qword [rdi + 8]
    lea  rax, [rax*2 + 1]
    ret

__strcpy_adv:
    push rcx
    push rbx
    push rdi
    mov  rbx, rdi
    mov  rdi, rsi
    call __strlen
    pop  rdi
    add  rbx, rax
    mov  rcx, rax
    call __salin
    mov  rax, rbx
    pop  rbx
    pop  rcx
    ret

__arr_append:
    mov  rax, qword [rdi + 8]
    cmp  rax, qword [rdi + 16]
    jge  .aa_tumbuh
    mov  qword [rdi + rax*8 + 24], rsi
    inc  rax
    mov  qword [rdi + 8], rax
    mov  rax, rdi
    ret
.aa_tumbuh:
    push rbx
    push r12
    push r13
    mov  r12, rdi
    mov  r13, rsi
    mov  rbx, rax
    add  rbx, rax
    cmp  rbx, 4
    jge  .aa_capok
    mov  ebx, 4
.aa_capok:
    lea  rsi, [rbx*8 + 24]
    call __melar
    test eax, eax
    jnz  .aa_tetap
    mov  rdi, rsi
    call __alloc_mentah
    mov  rcx, qword [r12 - 8]
    and  ecx, 4
    or   qword [rax - 8], rcx
    mov  qword [rax], TANDA_LARIK
    mov  rcx, qword [r12 + 8]
    lea  rsi, [r12 + 24]
    lea  rdi, [rax + 24]
    rep  movsq
    mov  rcx, qword [r12 + 8]
    mov  r12, rax
.aa_isi:
    mov  qword [r12 + 16], rbx
    mov  qword [r12 + rcx*8 + 24], r13
    inc  rcx
    mov  qword [r12 + 8], rcx
    mov  rax, r12
    pop  r13
    pop  r12
    pop  rbx
    ret
.aa_tetap:
    mov  rcx, qword [r12 + 8]
    jmp  .aa_isi
; objek besar yang duduk di ujung heap boleh melar tanpa disalin
; rdi = objek, rsi = ukuran baru -> eax = 1 bila berhasil (rdi, rsi, rbx, r12-r15 tetap)

__str_concat:
    push rbx
    push r12
    push r13
    push r14
    mov  r12, rdi
    mov  r13, rsi
    call __strlen
    mov  r14, rax
    mov  rdi, r13
    call __strlen
    mov  rbx, rax
    lea  rdi, [r14 + rbx + 8]
    call __alloc_teks
    mov  rdi, rax
    mov  rsi, r12
    mov  rcx, r14
    call __salin
    lea  rdi, [rax + r14]
    mov  rsi, r13
    lea  rcx, [rbx + 1]
    call __salin
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    ret

__tambah:
    test dil, 3
    jnz  __plus
    cmp  rdi, 4096
    jb   __plus
    mov  rax, qword [rdi]
    cmp  rax, TANDA_LARIK
    je   __arr_salin_tambah
    cmp  rax, TANDA_PECAHAN
    je   __plus
    push rdi
    mov  rdi, rsi
    call __ke_teks
    mov  rsi, rax
    pop  rdi
    jmp  __str_concat

__plus:
    mov  rax, rdi
    and  rax, rsi
    test al, 1
    jz   .pl_lambat
    lea  rax, [rdi - 1]
    add  rax, rsi
    jo   .pl_lambat
    ret
.pl_lambat:")
    // dua-duanya bilangan (bukan alamat objek): langsung ke penjumlahan pecahan
    cg_emit("    test dil, 3
    jz   .pl_objek
    test sil, 3
    jnz  __op_add
.pl_objek:
    push rbx
    push r12
    push r13
    mov  r12, rdi
    mov  r13, rsi
    call __adalah_str
    mov  ebx, eax
    mov  rdi, r13
    call __adalah_str
    or   ebx, eax
    jz   .pl_num
    mov  rdi, r12
    call __ke_teks
    mov  r12, rax
    mov  rdi, r13
    call __ke_teks
    mov  rsi, rax
    mov  rdi, r12
    pop  r13
    pop  r12
    pop  rbx
    jmp  __str_concat
.pl_num:
    mov  rdi, r12
    mov  rsi, r13
    pop  r13
    pop  r12
    pop  rbx
    jmp  __op_add

__adalah_str:
    xor  eax, eax
    test dil, 3
    jnz  .as_ret
    cmp  rdi, 4096
    jb   .as_ret
    cmp  qword [rdi], TANDA_LARIK
    je   .as_ret
    cmp  qword [rdi], TANDA_PECAHAN
    je   .as_ret
    mov  eax, 1
.as_ret:
    ret

_keTeks:
    jmp  __ke_teks

irisLarik:
    push rbx
    push r12
    push r13
    push r14
    mov  r12, rdi
    mov  r13, rdx
    mov  rdi, rsi
    call __ke_int
    mov  r14, rax
    mov  rdi, r13
    mov  r13, r14
    call __ke_int
    mov  r14, rax
    cmp  r13, 0
    jge  .il_a_ok
    xor  r13, r13
.il_a_ok:
    mov  rax, qword [r12 + 8]
    dec  rax
    cmp  r14, rax
    jle  .il_b_ok
    mov  r14, rax
.il_b_ok:
    ; awal > akhir berarti kosong; tanpa ini pengurangannya bisa meluap
    xor  ebx, ebx
    cmp  r13, r14
    jg   .il_sz_ok
    mov  rbx, r14
    sub  rbx, r13
    inc  rbx
    cmp  rbx, 0
    jg   .il_sz_ok
    xor  rbx, rbx
.il_sz_ok:
    push rbx
    mov  rdi, rbx
    imul rdi, 8
    add  rdi, 24
    call __alloc
    pop  rbx
    mov  qword [rax], TANDA_LARIK
    mov  qword [rax + 8], rbx
    mov  qword [rax + 16], rbx
    xor  rcx, rcx
.il_copy:
    cmp  rcx, rbx
    jge  .il_done
    mov  rdx, r13
    add  rdx, rcx
    mov  rsi, qword [r12 + 24 + rdx*8]
    mov  qword [rax + 24 + rcx*8], rsi
    inc  rcx
    jmp  .il_copy
.il_done:
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    ret

gabungTeks:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov  r12, rdi
    mov  r13, rsi
    mov  r14, qword [r12 + 8]
    mov  rdi, r13
    call __strlen
    mov  r15, rax
    xor  rbx, rbx
    xor  rcx, rcx
.gt_len_lp:
    cmp  rcx, r14
    jge  .gt_len_done
    mov  rdi, qword [r12 + 24 + rcx*8]
    push rcx
    call __ke_teks   ; fix: auto-konversi elemen non-teks (angka), dulu crash
    mov  rdi, rax
    call __strlen
    pop  rcx
    add  rbx, rax
    inc  rcx
    cmp  rcx, r14
    jl   .gt_len_addsep
    jmp  .gt_len_lp
.gt_len_addsep:
    add  rbx, r15
    jmp  .gt_len_lp
.gt_len_done:
    lea  rdi, [rbx + 8]
    call __alloc_teks
    mov  rbx, rax
    push rax
    xor  rcx, rcx
.gt_copy_lp:
    cmp  rcx, r14
    jge  .gt_copy_done
    mov  rdi, qword [r12 + 24 + rcx*8]
    push rcx
    call __ke_teks   ; fix: auto-konversi elemen non-teks (angka), dulu crash
    mov  rsi, rax
    mov  rdi, rbx
    call __strcpy_adv
    mov  rbx, rax
    pop  rcx
    inc  rcx
    cmp  rcx, r14
    jge  .gt_after_sep
    mov  rdi, rbx
    mov  rsi, r13
    push rcx
    call __strcpy_adv
    mov  rbx, rax
    pop  rcx
.gt_after_sep:
    jmp  .gt_copy_lp
.gt_copy_done:
    mov  byte [rbx], 0
    pop  rax
    pop  r15
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    ret

kodeKarakter:
    xor  rax, rax
    mov  al, byte [rdi]
    lea  rax, [rax*2 + 1]
    ret

karakter:
    mov  rcx, rsi
    test sil, 1
    jz   .kr_dbl
    sar  rcx, 1
.kr_ada:
    call __strlen
    cmp  rcx, rax
    jae  .kr_kosong
    movzx eax, byte [rdi + rcx]
    lea  rcx, [rel __tabel_kar]
    lea  rax, [rcx + rax*8]
    ret
.kr_dbl:
    push rdi
    mov  rdi, rsi
    call __ke_int
    mov  rcx, rax
    pop  rdi
    jmp  .kr_ada
.kr_kosong:
    lea  rax, [rel __tabel_kar]
    ret

angkaTeks:
    test dil, 1
    jz   __ke_teks
    sub  rsp, 40
    mov  rax, rdi
    sar  rax, 1
    mov  r8, rax
    jns  .at_pos
    neg  rax
.at_pos:
    lea  r9, [rsp + 32]
    mov  qword [r9], 0
    mov  r10, 0xCCCCCCCCCCCCCCCD
.at_lp:
    mov  rcx, rax
    mul  r10
    shr  rdx, 3
    lea  rsi, [rdx + rdx*4]
    add  rsi, rsi
    sub  ecx, esi
    add  ecx, 48
    dec  r9
    mov  byte [r9], cl
    mov  rax, rdx
    test rax, rax
    jnz  .at_lp
    test r8, r8
    jns  .at_salin
    dec  r9
    mov  byte [r9], 45
.at_salin:
    lea  rdi, [rsp + 33]
    sub  rdi, r9
    call __alloc_teks
    lea  rcx, [rsp + 33]
    sub  rcx, r9
    mov  rsi, r9
    mov  rdi, rax
    call __salin
    add  rsp, 40
    ret

bacaFileTeks:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov  r12, rdi
    mov  rax, 2
    mov  rdi, r12
    xor  rsi, rsi
    xor  rdx, rdx
    syscall
    cmp  rax, 0
    jl   .bf_fail
    mov  r13, rax
    mov  rax, 8
    mov  rdi, r13
    xor  rsi, rsi
    mov  rdx, 2
    syscall
    mov  rbx, rax
    xor  r15d, r15d
    test rax, rax
    jg   .bf_tahu
    ; /proc, pipa: ukurannya tidak diketahui, jadi wadahnya dibesarkan sambil membaca
    mov  ebx, 65536
    mov  r15d, 1
.bf_tahu:
    mov  rax, 8
    mov  rdi, r13
    xor  rsi, rsi
    xor  rdx, rdx
    syscall
    lea  rdi, [rbx + 1]
    call __alloc_teks
    mov  r12, rax
    xor  r14, r14
.bf_lp:
    mov  rdx, rbx
    sub  rdx, r14
    jz   .bf_penuh
    mov  rax, 0
    mov  rdi, r13
    lea  rsi, [r12 + r14]
    syscall
    test rax, rax
    jle  .bf_selesai
    add  r14, rax
    jmp  .bf_lp
.bf_penuh:
    test r15d, r15d
    jz   .bf_selesai
    mov  byte [r12 + r14], 0
    push r12
    lea  rdi, [rbx + rbx + 1]
    call __alloc_teks
    pop  rsi
    mov  r12, rax
    mov  rdi, rax
    mov  rcx, r14
    rep  movsb
    add  rbx, rbx
    jmp  .bf_lp
.bf_selesai:
    mov  byte [r12 + r14], 0
    mov  rax, 3
    mov  rdi, r13
    syscall
    mov  rax, r12
    pop  r15
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    ret
.bf_fail:
    mov  rdi, 1
    call __alloc
    mov  byte [rax], 0
    pop  r15
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    ret

tulisFileTeks:
    push rbx
    push r12
    push r13
    mov  r12, rdi
    mov  r13, rsi
    mov  rax, 2
    mov  rdi, r12
    mov  rsi, 577
    mov  rdx, 420
    syscall
    cmp  rax, 0
    jl   .tf_fail
    mov  rbx, rax
    mov  rdi, r13
    call __strlen
    mov  rdx, rax
    mov  rax, 1
    mov  rdi, rbx
    mov  rsi, r13
    syscall
    mov  rax, 3
    mov  rdi, rbx
    syscall
    mov  rax, 4
    pop  r13
    pop  r12
    pop  rbx
    ret
.tf_fail:
    mov  rax, 2
    pop  r13
    pop  r12
    pop  rbx
    ret

_sistemKeluar:
    sar  rdi, 1
    AKHIR_C
    mov  rax, 60  ; sys_exit
    syscall

tidur:
    push rbx
    call __ke_int
    xor  rdx, rdx
    mov  rbx, 1000
    div  rbx           ; rax = detik, rdx = sisa milidetik
    imul rdx, 1000000  ; rdx = nanodetik
    sub  rsp, 16       ; struct timespec { long tv_sec; long tv_nsec; }
    mov  qword [rsp], rax
    mov  qword [rsp + 8], rdx
    mov  rdi, rsp
    xor  rsi, rsi
    mov  rax, 35       ; sys_nanosleep
    syscall
    add  rsp, 16
    pop  rbx
    mov  rax, 1
    ret

masukan:
    push rbx
    push r12
    push r13
    sub  rsp, 4096     ; barisnya ditampung di sini dulu, maks 4095 karakter
    xor  r13, r13      ; panjang terisi
.ms_lp:
    cmp  r13, 4095
    jge  .ms_done
    xor  rax, rax      ; sys_read
    xor  rdi, rdi      ; fd 0 (stdin)
    lea  rsi, [rsp + r13]
    mov  rdx, 1
    syscall
    cmp  rax, 1
    jne  .ms_done      ; EOF atau error
    cmp  byte [rsp + r13], 10  ; '\\n'
    je   .ms_done
    inc  r13
    jmp  .ms_lp
.ms_done:
    lea  rdi, [r13 + 1]
    call __alloc
    mov  r12, rax
    mov  rdi, rax
    mov  rsi, rsp
    mov  rcx, r13
    rep  movsb
    mov  byte [r12 + r13], 0
    mov  rax, r12
    add  rsp, 4096
    pop  r13
    pop  r12
    pop  rbx
    ret
")
    cg_emit_data("    align 8
    __s_tanda: db 1, 'objek', 0")
    cg_emit("_dblSkala:
    call __to_dbl
    sub  rsp, 8
    movsd qword [rsp], xmm0
    fld  qword [rsp]
    mov  rax, rsi
    sar  rax, 1
    call __x87_skala10
    fistp qword [rsp]
    pop  rax
    lea  rax, [rax*2 + 1]
    ret

_sidik:
    mov  rax, rdi
    test dil, 7
    jnz  .si_aduk
    cmp  rdi, 4096
    jb   .si_aduk
    mov  eax, 0x811C9DC5
.si_lp:
    movzx ecx, byte [rdi]
    test ecx, ecx
    jz   .si_aduk
    xor  eax, ecx
    imul eax, eax, 0x01000193
    inc  rdi
    jmp  .si_lp
.si_aduk:
    mov  rcx, 0x9E3779B97F4A7C15
    imul rax, rcx
    shr  rax, 33
    lea  rax, [rax*2 + 1]
    ret

; rdi = tabel, rsi = kunci, rdx = penanda hidup, rcx = kunci yang dicari -> posisi di tabel
_petaCari:
    push rbx
    push rbp
    push r12
    push r13
    push r14
    push r15
    mov  r12, rdi
    mov  r13, rsi
    mov  r14, rdx
    mov  r15, rcx
    xor  ebx, ebx
    ; ketiga tabel harus larik sungguhan; peta palsu dari kode biasa tidak boleh membuat baca liar
    test r12b, 7
    jnz  .pc_ret
    cmp  r12, 4096
    jb   .pc_ret
    cmp  qword [r12], TANDA_LARIK
    jne  .pc_ret
    test r13b, 7
    jnz  .pc_ret
    cmp  r13, 4096
    jb   .pc_ret
    cmp  qword [r13], TANDA_LARIK
    jne  .pc_ret
    test r14b, 7
    jnz  .pc_ret
    cmp  r14, 4096
    jb   .pc_ret
    cmp  qword [r14], TANDA_LARIK
    jne  .pc_ret
    cmp  qword [r12 + 8], 0
    je   .pc_ret
    mov  rdi, rcx
    call _sidik
    shr  rax, 1
    mov  rbx, qword [r12 + 8]
    dec  rbx
    and  rbx, rax
.pc_lp:
    mov  rbp, qword [r12 + rbx*8 + 24]
    sar  rbp, 1
    jz   .pc_ret
    dec  rbp
    cmp  rbp, qword [r13 + 8]
    jae  .pc_lanjut
    cmp  rbp, qword [r14 + 8]
    jae  .pc_lanjut
    mov  rdi, qword [r13 + rbp*8 + 24]
    cmp  rdi, r15
    jne  .pc_beda
.pc_sama:
    cmp  qword [r14 + rbp*8 + 24], 3
    je   .pc_ret
.pc_lanjut:
    inc  rbx
    mov  rcx, qword [r12 + 8]
    dec  rcx
    and  rbx, rcx
    jmp  .pc_lp
.pc_beda:
    test r15b, 7
    jnz  .pc_lanjut
    cmp  r15, 4096
    jb   .pc_lanjut
    mov  rsi, r15
    call __setara
    cmp  eax, 4
    je   .pc_sama
    jmp  .pc_lanjut
.pc_ret:
    lea  rax, [rbx*2 + 1]
    pop  r15
    pop  r14
    pop  r13
    pop  r12
    pop  rbp
    pop  rbx
    ret
_banding:
    xor  ecx, ecx
.bd_lp:
    movzx eax, byte [rdi + rcx]
    movzx edx, byte [rsi + rcx]
    inc  rcx
    cmp  eax, edx
    jne  .bd_beda
    test eax, eax
    jnz  .bd_lp
    mov  eax, 1
    ret
.bd_beda:   ; bendera 1
    mov  eax, 3
    mov  rcx, -1
    cmovb rax, rcx
    ret

_tandaObjek:
    lea  rax, [rel __s_tanda]
    ret

tipe:
    test rdi, 1
    jnz  .tp_angka
    test rdi, rdi
    jz   .tp_kosong
    cmp  rdi, 4096
    jb   .tp_bool
    test dil, 2
    jnz  .tp_angka
    mov  rax, qword [rdi]
    cmp  rax, TANDA_LARIK
    je   .tp_larik
    cmp  rax, TANDA_PECAHAN
    je   .tp_angka
    mov  rax, rdi
    call __ck_F
    lea  rax, [rel __tp_teks]
    jne  .tp_teks
    lea  rax, [rel __s_fungsi]
.tp_teks:
    ret
.tp_angka:
    lea  rax, [rel __tp_angka]
    ret
.tp_larik:
    cmp  qword [rdi + 8], 3
    jl   .tp_larik_biasa
    lea  rax, [rel __s_tanda]
    cmp  qword [rdi + 24], rax
    jne  .tp_larik_biasa
    mov  rax, qword [rdi + 32]
    ret
.tp_larik_biasa:
    lea  rax, [rel __tp_larik]
    ret
.tp_bool:
    lea  rax, [rel __tp_bool]
    ret
.tp_kosong:
    lea  rax, [rel __tp_kosong]
    ret

acakAngka:
    push rbx
    push r12
    test rsi, rsi
    jnz  .ak_dua
    xor  r12, r12        ; satu argumen: rentang [0, rdi)
    call __ke_int
    mov  rbx, rax
    jmp  .ak_acak
.ak_dua:
    call __ke_int        ; dua argumen: rentang [lo, hi)
    mov  r12, rax
    mov  rdi, rsi
    call __ke_int
    mov  rbx, rax
    sub  rbx, r12
.ak_acak:
    sub  rsp, 8
    mov  rdi, rsp
    mov  rsi, 8
    xor  rdx, rdx
    mov  rax, 318        ; sys_getrandom
    syscall
    mov  rax, qword [rsp]
    add  rsp, 8
    and  rax, 0x7FFFFFFF   ; 31-bit cukup untuk modulo
    test rbx, rbx
    jle  .ak_nol
    xor  rdx, rdx
    div  rbx             ; rdx = sisa bagi = acak [0, lebar)
    mov  rax, rdx
    add  rax, r12
    jmp  .ak_done
.ak_nol:
    mov  rax, r12
.ak_done:
    lea  rax, [rax*2 + 1]
    pop  r12
    pop  rbx
    ret
")
    cg_emit_data("    align 8
    __tp_angka: db 'angka', 0
    align 8
    __tp_teks:  db 'teks', 0
    align 8
    __tp_larik: db 'larik', 0")
    cg_emit("cetakTanpaBaris:
    call __ke_teks
    mov  rsi, rax
    mov  rdi, rax
    call __strlen
    mov  rdx, rax
    mov  rdi, 1
    mov  rax, 1
    syscall
    mov  rax, 1
    ret
")
    // __eksekusi: rdi=ptr teks perintah shell -> rax=kode keluar
    // Jalanin lewat /bin/sh -c "<perintah>" (fork + execve + wait4),
    // stdin/stdout/stderr ikut proses anak apa adanya (warisan fork).
    cg_emit("__eksekusi:
    push rbx
    push r12
    push r13
    mov  rbx, rdi              ; ptr teks perintah
    sub  rsp, 64
    lea  rax, [rel __sh_path]
    mov  qword [rsp], rax
    lea  rax, [rel __sh_dashc]
    mov  qword [rsp + 8], rax
    mov  qword [rsp + 16], rbx
    mov  qword [rsp + 24], 0
    lea  r13, [rsp]            ; argv utk execve
    mov  rax, 57                 ; sys_fork
    syscall
    cmp  rax, 0
    jne  .ek_parent
    ; proses anak
    lea  rdi, [rel __sh_path]
    mov  rsi, r13
    mov  rdx, qword [rel __envp]
    mov  rax, 59                 ; sys_execve
    syscall
" + cg_shell_android() + "    mov  rdi, 127                ; execve gagal
    AKHIR_C
    mov  rax, 60
    syscall
.ek_parent:
    mov  r12, rax               ; pid anak
    lea  rsi, [rsp + 32]          ; slot status
    mov  qword [rsi], 0
    mov  rdi, r12
    xor  rdx, rdx
    xor  r10, r10
    mov  rax, 61                 ; sys_wait4
    syscall
    mov  rax, qword [rsp + 32]
    add  rsp, 64
    and  rax, 0xFF00
    shr  rax, 8                  ; WEXITSTATUS
    lea  rax, [rax*2 + 1]
    pop  r13
    pop  r12
    pop  rbx
    ret
")
    cg_emit_bss("    __intbuf: resb 32
    __heap_ptr: resq 1
    __envp: resq 1
    __g_error: resq 1   ; flag error buat coba/tangkap
    __gc_cur_p: resq 1
    __gc_fl_head: resq 1
    __gc_fl_besar: resq 1
    __gc_fl_raya: resq 1
    __gc_count: resq 1
    __gc_ambang: resq 1
    __gc_lantai: resq 1
    __gc_ovf: resq 1
    __stack_top: resq 1")
    cg_emit_data("    __nl: db 0xA
    __sh_path: db '/bin/sh', 0
    __sh_dashc: db '-c', 0")
    jika CG_arm64 == 1 maka cg_emit_data("    __sh_android: db '/system/bin/sh', 0") akhir
    cg_emit("__ke_int:
    mov  rax, rdi
    test dil, 1
    jz   .ki_p
    sar  rax, 1
    ret
.ki_p:
    call __to_dbl
    cvttsd2si rax, xmm0
    ret

__dari_int:
    mov  rcx, rax
    add  rax, rax
    jo   .di_dbl
    or   rax, 1
    ret
.di_dbl:
    pxor xmm0, xmm0
    cvtsi2sd xmm0, rcx
    jmp  __norm_dbl

__dua_int:
    push rsi
    call __ke_int
    pop  rdi
    push rax
    call __ke_int
    mov  rcx, rax
    pop  rax
    ret

__salin_os:
    push rbx
    push r12
    mov  r12, rdi
    call __strlen
    mov  rbx, rax
    lea  rdi, [rax + 1]
    call __alloc_teks
    mov  rdx, rax
    mov  rsi, r12
    mov  rdi, rax
    lea  rcx, [rbx + 1]
    rep movsb
    mov  rax, rdx
    pop  r12
    pop  rbx
    ret

__pj_lupa:
    mov  ecx, edi
    and  ecx, 0xF0
    lea  rax, [rel __pj_tab]
    add  rcx, rax
    cmp  qword [rcx], rdi
    jne  .pl_ret
    mov  qword [rcx], 0
.pl_ret:
    ret

__pj_hapus:
    push rax
    push rcx
    push rdi
    lea  rdi, [rel __pj_tab]
    mov  ecx, 32
    xor  eax, eax
    rep  stosq
    pop  rdi
    pop  rcx
    pop  rax
    ret

__alloc_mentah:
    ALOKASI 0, 0

__alloc_teks:
    ALOKASI 1, 0

__al_lambat:
    push rcx
    push rbp
    push rbx
    push rdx
    push rsi
    push rdi
    push r8
    push r9
    push r10
    push r11
    push r12
    push r13
    push r14
    push r15
    mov  rbx, rcx
    mov  rax, qword [rel __gc_count]
    add  rax, rbx
    cmp  rax, qword [rel __gc_ambang]
    jbe  .al_coba
    call __gc
.al_coba:
    call __al_run
    test rax, rax
    jnz  .al_dapat
    call __gc
    call __al_run
    test rax, rax
    jnz  .al_dapat
    jmp  __memori_habis
.al_dapat:
    cmp  rax, 1
    jne  .al_ret
    xor  eax, eax
.al_ret:
    pop  r15
    pop  r14
    pop  r13
    pop  r12
    pop  r11
    pop  r10
    pop  r9
    pop  r8
    pop  rdi
    pop  rsi
    pop  rdx
    pop  rbx
    pop  rbp
    pop  rcx
    ret

; rax = nilai Loop; ZF = 1 bila benar-benar alamat fungsi di dalam program ini
__ck_F:
    test al, 7
    jnz  .cf_akhir
    lea  r11, [rel _start]
    cmp  rax, r11
    jb   .cf_akhir
    lea  r11, [rel __teks_akhir]
    cmp  rax, r11
    jae  .cf_bukan
    cmp  eax, eax
.cf_akhir:
    ret
.cf_bukan:
    or   r11, 1
    ret

; SIGSEGV di dekat ujung tumpukan berarti fungsi memanggil dirinya terlalu dalam
__siapkan_jaga:
    sub  rsp, 40
    lea  rax, [rel __tumpukan_jaga]
    mov  qword [rsp], rax
    mov  qword [rsp + 8], 0
    mov  qword [rsp + 16], 32768
    mov  rdi, rsp
    xor  esi, esi
    mov  eax, 131
    syscall
    lea  rax, [rel __jaga]
    mov  qword [rsp], rax
    mov  qword [rsp + 8], 0x0C000004
    mov  qword [rsp + 16], rax
    mov  qword [rsp + 24], 0
    mov  edi, 11
    mov  rsi, rsp
    xor  edx, edx
    mov  r10d, 8
    mov  eax, 13
    syscall
    add  rsp, 40
    ret
__jaga:
    mov  rax, qword [rsi + 16]
    sub  rax, qword [rdx + 160]
    add  rax, 1048576
    lea  rsi, [rel __msg_dalam]
    mov  edx, 68
    cmp  rax, 2097152
    jb   .jg_tulis
    lea  rsi, [rel __msg_liar]
    mov  edx, 51
.jg_tulis:
    mov  eax, 1
    mov  edi, 2
    syscall
    mov  edi, 1
    mov  eax, 231
    syscall

__memori_habis:
    mov  rax, 1
    mov  rdi, 2
    lea  rsi, [rel __msg_oom]
    mov  rdx, 26
    syscall
    mov  rdi, 1
    AKHIR_C
    mov  rax, 60
    syscall

; celah bebas dipisah menurut ukuran: head di bawah GC_BESAR, besar di bawah GC_RAYA, raya sisanya
__al_run:
    cmp  rbx, GC_BESAR
    jae  .ar_besar
.ar_lp:
    mov  rax, qword [rel __gc_fl_head]
    test rax, rax
    jz   .ar_celah
    mov  rdx, qword [rax]
    mov  qword [rel __gc_fl_head], rdx
    mov  rcx, qword [rax - 8]
    cmp  rcx, rbx
    jb   .ar_lp
.ar_pakai:
    mov  qword [rel __gc_cur_p], rax
    lea  rdx, [rax + rcx + 8]
    mov  qword [rel __gc_cur_e], rdx
    add  rcx, 8
    add  qword [rel __gc_count], rcx
    mov  eax, 1
    ret
.ar_celah:
    lea  r10, [rel __gc_fl_besar]
    mov  rax, qword [r10]
    test rax, rax
    jnz  .ar_ambil
    lea  r10, [rel __gc_fl_raya]
    mov  rax, qword [r10]
    test rax, rax
    jz   .ar_baru
.ar_ambil:
    mov  rdx, qword [rax]
    mov  qword [r10], rdx
    mov  rcx, qword [rax - 8]
    mov  r8, GC_POTONG
    cmp  r8, rbx
    cmovb r8, rbx
    call __al_belah
    jmp  .ar_pakai
.ar_baru:
    mov  rax, qword [rel __heap_ptr]
    mov  r8, GC_POTONG
    cmp  r8, rbx
    cmovb r8, rbx
    lea  rcx, [rax + r8 + 8]
    cmp  rcx, qword [rel __heap_akhir]
    jbe  .ar_muat
    lea  rcx, [rax + rbx + 8]
    cmp  rcx, qword [rel __heap_akhir]
    ja   .ar_gagal
.ar_muat:
    mov  qword [rel __heap_ptr], rcx
    lea  rdx, [rax + 8]
    mov  qword [rel __gc_cur_p], rdx
    lea  rdx, [rcx + 8]
    mov  qword [rel __gc_cur_e], rdx
    sub  rcx, rax
    add  qword [rel __gc_count], rcx
    mov  eax, 1
    ret
.ar_gagal:
    xor  eax, eax
    ret
.ar_besar:
    ; r11 = 1: heap sudah penuh, jadi semua celah dicoba
    xor  r11d, r11d
    mov  r10d, 256
.ab_ulang:
    lea  r8, [rel __gc_fl_besar]
    cmp  rbx, GC_RAYA
    jae  .ab_raya
.ab_lp:
    mov  rax, qword [r8]
    test rax, rax
    jz   .ab_raya
    mov  rcx, qword [rax - 8]
    cmp  rcx, rbx
    jae  .ab_dapat
    mov  r8, rax
    dec  r10
    jnz  .ab_lp
.ab_raya:
    lea  r8, [rel __gc_fl_raya]
    mov  r10d, 256
    test r11d, r11d
    jz   .ab_rl
    mov  r10, -1
.ab_rl:
    mov  rax, qword [r8]
    test rax, rax
    jz   .ab_baru
    mov  rcx, qword [rax - 8]
    cmp  rcx, rbx
    jae  .ab_dapat
    mov  r8, rax
    dec  r10
    jnz  .ab_rl
.ab_baru:
    mov  rax, qword [rel __heap_ptr]
    lea  rcx, [rax + rbx + 8]
    cmp  rcx, rax
    jb   .ar_gagal
    cmp  rcx, qword [rel __heap_akhir]
    ja   .ab_penuh
    mov  qword [rel __heap_ptr], rcx
    add  rax, 8
    jmp  .ab_jadi
.ab_penuh:
    test r11d, r11d
    jnz  .ar_gagal
    mov  r11d, 1
    mov  r10, -1
    jmp  .ab_ulang
.ab_dapat:
    mov  rdx, qword [rax]
    mov  qword [r8], rdx
    mov  r8, rbx
    call __al_belah
.ab_jadi:
    lea  rcx, [rbx + 8]
    add  qword [rel __gc_count], rcx
    ret

; blok bebas rax berukuran rcx dipakai r8 byte; sisanya kembali ke daftar sesuai ukurannya -> rcx = yang dipakai
__al_belah:
    lea  r9, [r8 + 64]
    cmp  rcx, r9
    jb   .be_ret
    lea  r9, [rax + r8 + 8]
    sub  rcx, r8
    sub  rcx, 8
    mov  qword [r9 - 8], rcx
    lea  rdx, [rel __gc_fl_head]
    cmp  rcx, GC_BESAR
    jb   .be_taruh
    lea  rdx, [rel __gc_fl_besar]
    cmp  rcx, GC_RAYA
    jb   .be_taruh
    lea  rdx, [rel __gc_fl_raya]
.be_taruh:
    mov  rcx, qword [rdx]
    mov  qword [r9], rcx
    mov  qword [rdx], r9
    mov  rcx, r8
.be_ret:
    ret

__siapkan_heap:
    sub  rsp, 136
    mov  qword [rsp + 32], 0
    mov  dword [rsp + 104], 1
    mov  rax, 99
    mov  rdi, rsp
    syscall
    mov  ecx, dword [rsp + 104]
    mov  rbx, qword [rsp + 32]
    imul rbx, rcx
    shr  rbx, 1
    mov  rcx, 268435456
    cmp  rbx, rcx
    cmovb rbx, rcx
    mov  rcx, 68719476736
    cmp  rbx, rcx
    cmova rbx, rcx
.sh_lp:
    and  rbx, -1048576
    jz   __memori_habis
    mov  rsi, rbx
    shr  rsi, 5
    add  rsi, rbx
    xor  edi, edi
    mov  edx, 3
    mov  r10d, 0x4022
    mov  r8, -1
    xor  r9d, r9d
    mov  rax, 9
    syscall
    cmp  rax, -4096
    jb   .sh_ok
    shr  rbx, 1
    jmp  .sh_lp
.sh_ok:
    mov  qword [rel __heap_awal], rax
    mov  qword [rel __heap_ptr], rax
    lea  rcx, [rax + rbx]
    mov  qword [rel __heap_akhir], rcx
    mov  qword [rel __bm_alok], rcx
    mov  rdx, rax
    shr  rdx, 6
    mov  rdi, rcx
    sub  rdi, rdx
    mov  qword [rel __bm_geser], rdi
    shr  rbx, 6
    add  rcx, rbx
    mov  qword [rel __bm_tanda], rcx
    mov  qword [rel __gc_ambang], GC_AMBANG
    mov  qword [rel __gc_lantai], GC_AMBANG
    add  rsp, 136
    ret

__salin:
    cmp  rcx, 256
    ja   .sa_besar
.sa_lp:
    mov  r8, qword [rsi]
    mov  qword [rdi], r8
    add  rsi, 8
    add  rdi, 8
    sub  rcx, 8
    ja   .sa_lp
    ret
.sa_besar:
    rep  movsb
    ret

__melar:
    mov  rcx, rdi
    sub  rcx, qword [rel __heap_awal]
    mov  rdx, qword [rel __heap_ptr]
    sub  rdx, qword [rel __heap_awal]
    cmp  rcx, rdx
    jae  .ml_tidak
    mov  rcx, qword [rdi - 8]
    mov  rdx, rcx
    and  rdx, -8
    cmp  rdx, GC_BESAR
    jb   .ml_tidak
    add  rdx, rdi
    cmp  rdx, qword [rel __heap_ptr]
    jne  .ml_tidak
    lea  rax, [rsi + 7]
    and  rax, -8
    lea  r8, [rdi + rax]
    cmp  r8, qword [rel __heap_akhir]
    ja   .ml_tidak
    mov  qword [rel __heap_ptr], r8
    sub  r8, rdx
    add  qword [rel __gc_count], r8
    and  ecx, 7
    or   rax, rcx
    mov  qword [rdi - 8], rax
    mov  eax, 1
    ret
.ml_tidak:
    xor  eax, eax
    ret

__gabung_n:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov  r12, rsi
    mov  r13d, edi
    xor  ebx, ebx
    mov  r14, r13
.gn_ukur:
    mov  rdi, qword [r12 + r14*8 - 8]
    call __strlen
    add  rbx, rax
    dec  r14
    jnz  .gn_ukur
    lea  rdi, [rbx + 8]
    call __alloc_teks
    mov  r15, rax
    mov  rbx, rax
    mov  r14, r13
.gn_salin:
    mov  rdi, qword [r12 + r14*8 - 8]
    call __strlen
    mov  rsi, rdi
    mov  rdi, rbx
    add  rbx, rax
    mov  rcx, rax
    call __salin
    dec  r14
    jnz  .gn_salin
    mov  byte [rbx], 0
    mov  rax, r15
    pop  r15
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    ret

__plus_milik:
    mov  eax, edi
    and  eax, esi
    test al, 1
    jz   .pm_l
    lea  rax, [rdi - 1]
    add  rax, rsi
    jo   __plus
    ret
.pm_l:
    test dil, 3
    jnz  __plus
    cmp  rdi, 4096
    jb   __plus
    cmp  qword [rdi], TANDA_LARIK
    je   __plus
    cmp  qword [rdi], TANDA_PECAHAN
    je   __plus
    jmp  __teks_sambung

__teks_sambung:
    push rbx
    push r12
    push r13
    push r14
    mov  r12, rdi
    mov  rdi, rsi
    call __ke_teks
    mov  r13, rax
    mov  rdi, rax
    call __strlen
    mov  rbx, rax
    mov  rax, r12
    sub  rax, qword [rel __heap_awal]
    mov  rcx, qword [rel __heap_ptr]
    sub  rcx, qword [rel __heap_awal]
    cmp  rax, rcx
    jae  .ts_asing
    mov  rcx, qword [r12 - 8]
    test cl, 4
    jz   .ts_asing
    and  rcx, -8
    mov  r14, qword [r12 + rcx - 8]
    lea  rax, [r14 + rbx + 16]
    cmp  rax, rcx
    ja   .ts_melar
.ts_muat:
    lea  rax, [r14 + rbx]
    mov  qword [r12 + rcx - 8], rax
    lea  rdi, [r12 + r14]
    mov  rsi, r13
    lea  rcx, [rbx + 1]
    call __salin
    add  rbx, r14
    jmp  .ts_selesai
.ts_melar:
    lea  rsi, [r14 + rbx]
    lea  rsi, [rsi*2 + 40]
    mov  rdi, r12
    call __melar
    test eax, eax
    jz   .ts_pindah
    mov  rcx, qword [r12 - 8]
    and  rcx, -8
    jmp  .ts_muat
.ts_asing:
    mov  rdi, r12
    call __strlen
    mov  r14, rax
.ts_pindah:
    lea  rdi, [r14 + rbx]
    lea  rdi, [rdi*2 + 40]
    call __alloc_teks
    or   qword [rax - 8], 4
    mov  rdi, rax
    mov  rsi, r12
    mov  r12, rax
    mov  rcx, r14
    call __salin
    lea  rdi, [r12 + r14]
    mov  rsi, r13
    lea  rcx, [rbx + 1]
    call __salin
    add  rbx, r14
    mov  rcx, qword [r12 - 8]
    and  rcx, -8
    mov  qword [r12 + rcx - 8], rbx
.ts_selesai:
    mov  rax, r12
    cmp  rbx, 64
    jb   .ts_ret
    mov  ecx, r12d
    and  ecx, 0xF0
    lea  rax, [rel __pj_tab]
    mov  qword [rax + rcx], r12
    mov  qword [rax + rcx + 8], rbx
    mov  rax, r12
.ts_ret:
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    ret

__dorong_milik:
    test dil, 3
    jnz  __plus
    cmp  rdi, 4096
    jb   __plus
    cmp  qword [rdi], TANDA_LARIK
    je   __arr_append
    jmp  __plus_milik

__tambah_milik:
    test dil, 3
    jnz  __plus
    cmp  rdi, 4096
    jb   __plus
    cmp  qword [rdi], TANDA_LARIK
    jne  __plus_milik
    mov  rax, rdi
    sub  rax, qword [rel __heap_awal]
    mov  rcx, qword [rel __heap_ptr]
    sub  rcx, qword [rel __heap_awal]
    cmp  rax, rcx
    jae  .tm_salin
    test byte [rdi - 8], 4
    jnz  __arr_append
.tm_salin:
    push rbx
    push r12
    push r13
    mov  r12, rdi
    mov  r13, rsi
    mov  rbx, qword [rdi + 8]
    mov  rax, rbx
    shr  rax, 2
    lea  rbx, [rbx + rax + 4]
    lea  rdi, [rbx*8 + 24]
    call __alloc_mentah
    or   qword [rax - 8], 4
    mov  qword [rax], TANDA_LARIK
    mov  qword [rax + 16], rbx
    mov  rcx, qword [r12 + 8]
    lea  rdx, [rcx + 1]
    mov  qword [rax + 8], rdx
    mov  qword [rax + rcx*8 + 24], r13
    lea  rsi, [r12 + 24]
    lea  rdi, [rax + 24]
    rep  movsq
    pop  r13
    pop  r12
    pop  rbx
    ret

__lepas:
    mov  rax, rdi
    test dil, 7
    jnz  .lm_ret
    mov  rcx, rdi
    sub  rcx, qword [rel __heap_awal]
    mov  rdx, qword [rel __heap_ptr]
    sub  rdx, qword [rel __heap_awal]
    cmp  rcx, rdx
    jae  .lm_ret
    mov  rcx, qword [rdi - 8]
    test cl, 4
    jz   .lm_ret
    test cl, 1
    jz   .lm_larik
    and  rcx, -8
    mov  rdx, qword [rdi + rcx - 8]
    add  rdx, 8
    and  rdx, -8
    or   rdx, 1
    mov  qword [rdi - 8], rdx
.lm_ret:
    ret
.lm_larik:
    and  rcx, -5
    mov  qword [rdi - 8], rcx
    ret

__karakter:
    test dil, 7
    jnz  __kar_salah
    ; kosong dan nilai fungsi: alamatnya sebelum ujung kode
    lea  r11, [rel __teks_akhir]
    cmp  rdi, r11
    jb   __kar_salah
    mov  rax, qword [rdi]
    cmp  rax, TANDA_LARIK
    je   __kar_salah
    cmp  rax, TANDA_PECAHAN
    je   __kar_salah
    test sil, 1
    jz   __kar_lain
    jmp  karakter

__kar_lain:
    mov  rax, rsi
    call __ck_N
    test eax, eax
    jz   karakter

__kar_salah:
    xor  eax, eax
    ret

__bangun_argv:
    lea  rdi, [r15*8 + 24]
    call __alloc
    mov  qword [rax], TANDA_LARIK
    mov  qword [rax + 8], r15
    mov  qword [rax + 16], r15
    mov  qword [rel __argv_arr], rax
    mov  r13, rax
    xor  r12d, r12d
.ba_lp:
    cmp  r12, r15
    jge  .ba_selesai
    mov  rdi, qword [r14 + r12*8]
    call __salin_os
    mov  qword [r13 + r12*8 + 24], rax
    inc  r12
    jmp  .ba_lp
.ba_selesai:
    lea  rax, [r14 + r15*8 + 8]
    mov  qword [rel __envp], rax
    ret
")
    cg_emit_data("    align 8
    __tabel_kar:   ; teks satu karakter siap pakai, indeks = kode byte")
    angka tk = 0
    selama tk < 256 {
        cg_emit_data("    dq " + angkaTeks(tk))
        tk += 1
    }
    cg_emit_data("    align 16
    __k_tanda: dq 0x8000000000000000, 0
    align 16
    __k_mutlak: dq 0x7FFFFFFFFFFFFFFF, 0x7FFFFFFFFFFFFFFF
    align 8
    __k_fl: dq 0x1000000000000000
    align 8
    __k_2p53: dq 0x4340000000000000")
    cg_emit_bss_besar("    alignb 16")
    cg_emit_bss_besar("    __markstk: resb 4194304")
    cg_emit_bss_besar("    __markstk_akhir: resb 8")
    cg_emit_bss_besar("    alignb 16")
    cg_emit_bss_besar("    __pj_tab: resq 32   ; ingatan panjang teks: [alamat, panjang] x 16")
    cg_emit_bss_besar("    __heap_awal: resq 1")
    cg_emit_bss_besar("    __heap_akhir: resq 1")
    cg_emit_bss_besar("    alignb 16
    __tumpukan_jaga: resb 32768")
    cg_emit_bss_besar("    __bm_alok: resq 1")
    cg_emit_bss_besar("    __bm_tanda: resq 1")
    cg_emit_bss_besar("    __bm_geser: resq 1")
    cg_emit_bss_besar("    __gc_cur_e: resq 1")
}

// analisis larik tunggal
// tambah() mengembalikan larik BARU. Pola x = tambah(x, v) boleh menambah di tempat
// (_dorong) hanya bila x terbukti tidak punya alias di mana pun.
larik CG_ud_buruk = []
larik CG_ud_titik = []
larik CG_ud_nama = []
milik CG_ud_peta = petaBaru()
larik CG_ud_lokal = []
angka CG_ud_global = 0

fungsi cg_ud_ada(daftar, nama) {
    angka i = 0
    angka n = panjang(daftar)
    selama i < n {
        jika daftar[i] == nama maka
            kembali 1
        akhir
        i += 1
    }
    kembali 0
}

fungsi cg_ud_var(node) {
    jika tipe(node) != "larik" maka
        kembali 0
    akhir
    jika panjang(node) < 2 maka
        kembali 0
    akhir
    jika node[0] == "VAR" maka
        kembali 1
    akhir
    kembali 0
}

fungsi cg_ud_catat(nama, deklarasi) {
    jika tidak petaAda(CG_ud_peta, nama) maka
        petaIsi(CG_ud_peta, nama, 1)
        CG_ud_nama = _dorong(CG_ud_nama, nama)
        jika deklarasi == 1 maka
            CG_ud_lokal = _dorong(CG_ud_lokal, nama)
        akhir
    akhir
    kembali 0
}

// kumpulkan semua nama variabel; CG_ud_lokal = yang pertama kali muncul sebagai deklarasi bertipe
fungsi cg_ud_kumpul(node) {
    jika tipe(node) != "larik" maka
        kembali 0
    akhir
    angka n = panjang(node)
    jika n == 0 maka
        kembali 0
    akhir
    jika tipe(node[0]) == "teks" maka
        teks t = node[0]
        jika t == "VAR" maka
            kembali cg_ud_catat(node[1], 0)
        akhir
        jika t == "ASSIGN" maka
            cg_ud_kumpul(node[2])
            angka d = 0
            jika n > 4 maka
                d = 1
            akhir
            kembali cg_ud_catat(node[1], d)
        akhir
        jika t == "COMPOUND" atau t == "UNTUK" maka
            cg_ud_catat(node[1], 0)
        akhir
    akhir
    angka i = 0
    selama i < n {
        cg_ud_kumpul(node[i])
        i += 1
    }
    kembali 0
}

fungsi cg_ud_jalan(node) {
    jika tipe(node) != "larik" maka
        kembali 0
    akhir
    angka n = panjang(node)
    jika n == 0 maka
        kembali 0
    akhir
    jika tipe(node[0]) == "teks" maka
        teks t = node[0]
        jika t == "VAR" maka
            CG_ud_buruk = _dorong(CG_ud_buruk, node[1])
            kembali 0
        akhir
        jika t == "ASSIGN" maka
            teks nama = node[1]
            larik e = node[2]
            jika e[0] == "ARRAY" maka
                kembali cg_ud_jalan(e)
            akhir
            jika e[0] == "PANGGIL" maka
                jika e[1] == "tambah" dan panjang(e[2]) == 2 maka
                    larik a0 = e[2][0]
                    jika cg_ud_var(a0) == 1 maka
                        jika a0[1] == nama maka
                            CG_ud_titik = _dorong(CG_ud_titik, node)
                            kembali cg_ud_jalan(e[2][1])
                        akhir
                    akhir
                akhir
            akhir
            CG_ud_buruk = _dorong(CG_ud_buruk, nama)
            kembali cg_ud_jalan(e)
        akhir
        jika t == "INDEX" maka
            jika cg_ud_var(node[1]) == 1 maka
                kembali cg_ud_jalan(node[2])
            akhir
        akhir
        jika t == "IDXASSIGN" maka
            jika cg_ud_var(node[1]) == 1 maka
                cg_ud_jalan(node[2])
                kembali cg_ud_jalan(node[3])
            akhir
        akhir
        jika t == "PANGGIL" maka
            jika node[1] == "panjang" atau node[1] == "tipe" maka
                jika panjang(node[2]) == 1 maka
                    jika cg_ud_var(node[2][0]) == 1 maka
                        kembali 0
                    akhir
                akhir
            akhir
        akhir
        jika t == "CETAK" maka
            jika cg_ud_var(node[1]) == 1 maka
                kembali 0
            akhir
        akhir
        // kembali x: untuk lokal = serah terima; untuk global = alias
        jika t == "KEMBALI" dan CG_ud_global == 0 maka
            jika cg_ud_var(node[1]) == 1 maka
                kembali 0
            akhir
        akhir
        jika t == "COMPOUND" atau t == "UNTUK" maka
            CG_ud_buruk = _dorong(CG_ud_buruk, node[1])
        akhir
    akhir
    angka i = 0
    selama i < n {
        cg_ud_jalan(node[i])
        i += 1
    }
    kembali 0
}

fungsi cg_ud_pakai_dorong(node) {
    larik e = node[2]
    e[1] = "_dorong"
    kembali 0
}

fungsi cg_optimasi_dorong(fungsi_nodes, top_stmts) {
    CG_ud_nama = []
    CG_ud_peta = petaBaru()
    CG_ud_lokal = []
    cg_ud_kumpul(top_stmts)
    larik glob = CG_ud_nama

    CG_ud_global = 1
    CG_ud_buruk = []
    CG_ud_titik = []
    cg_ud_jalan(top_stmts)
    larik g_buruk = CG_ud_buruk
    larik g_titik = CG_ud_titik

    angka k = 0
    selama k < panjang(fungsi_nodes) {
        larik params = fungsi_nodes[k][2]
        larik body = fungsi_nodes[k][3]

        CG_ud_nama = []
        CG_ud_peta = petaBaru()
        CG_ud_lokal = []
        angka p = 0
        selama p < panjang(params) {
            CG_ud_nama = _dorong(CG_ud_nama, params[p])
            petaIsi(CG_ud_peta, params[p], 1)
            CG_ud_lokal = _dorong(CG_ud_lokal, params[p])
            p += 1
        }
        cg_ud_kumpul(body)
        larik lokal = CG_ud_lokal

        CG_ud_global = 1
        CG_ud_buruk = []
        CG_ud_titik = []
        cg_ud_jalan(body)
        angka i = 0
        selama i < panjang(CG_ud_buruk) {
            jika cg_ud_ada(lokal, CG_ud_buruk[i]) == 0 maka
                g_buruk = _dorong(g_buruk, CG_ud_buruk[i])
            akhir
            i += 1
        }
        i = 0
        selama i < panjang(CG_ud_titik) {
            jika cg_ud_ada(lokal, CG_ud_titik[i][1]) == 0 maka
                g_titik = _dorong(g_titik, CG_ud_titik[i])
            akhir
            i += 1
        }

        CG_ud_global = 0
        CG_ud_buruk = []
        CG_ud_titik = []
        p = 0
        selama p < panjang(params) {
            CG_ud_buruk = _dorong(CG_ud_buruk, params[p])
            p += 1
        }
        cg_ud_jalan(body)
        i = 0
        selama i < panjang(CG_ud_titik) {
            larik nd = CG_ud_titik[i]
            jika cg_ud_ada(CG_ud_buruk, nd[1]) == 0 maka
                jika cg_ud_ada(lokal, nd[1]) == 1 atau cg_ud_ada(glob, nd[1]) == 0 maka
                    cg_ud_pakai_dorong(nd)
                akhir
            akhir
            i += 1
        }
        k += 1
    }

    angka j = 0
    selama j < panjang(g_titik) {
        larik nd = g_titik[j]
        jika cg_ud_ada(glob, nd[1]) == 1 dan cg_ud_ada(g_buruk, nd[1]) == 0 maka
            cg_ud_pakai_dorong(nd)
        akhir
        j += 1
    }
    kembali 0
}

fungsi cg_makro(out) {
    out = _dorong(out, "; sebelum proses berakhir: tulis isi penyangga stdio milik C, bila ada")
    out = _dorong(out, "%macro AKHIR_C 0")
    out = _dorong(out, "%ifdef ADA_C")
    out = _dorong(out, "    push rdi")
    out = _dorong(out, "    push rbp")
    out = _dorong(out, "    mov  rbp, rsp")
    out = _dorong(out, "    and  rsp, -16")
    out = _dorong(out, "    mov  rax, qword [rel fflush wrt ..got]")
    out = _dorong(out, "    xor  edi, edi")
    out = _dorong(out, "    test rax, rax")
    out = _dorong(out, "    jz   %%k")
    out = _dorong(out, "    call rax")
    out = _dorong(out, "%%k:")
    out = _dorong(out, "    mov  rsp, rbp")
    out = _dorong(out, "    pop  rbp")
    out = _dorong(out, "    pop  rdi")
    out = _dorong(out, "%endif")
    out = _dorong(out, "%endmacro")
    out = _dorong(out, "")
    out = _dorong(out, "; rdi, rsi (nilai Loop) -> xmm0, xmm1 (double mentah)")
    out = _dorong(out, "%macro DBL2 0")
    out = _dorong(out, "    mov  eax, edi")
    out = _dorong(out, "    and  eax, 3")
    out = _dorong(out, "    cmp  eax, 2")
    out = _dorong(out, "    jne  %%a")
    out = _dorong(out, "    cmp  rdi, 4096")
    out = _dorong(out, "    jb   %%a")
    out = _dorong(out, "    mov  rax, rdi")
    out = _dorong(out, "    ror  rax, 3")
    out = _dorong(out, "    sub  rax, qword [rel __k_fl]")
    out = _dorong(out, "    movq xmm0, rax")
    out = _dorong(out, "    jmp  %%b")
    out = _dorong(out, "%%a:")
    out = _dorong(out, "    call __to_dbl")
    out = _dorong(out, "%%b:")
    out = _dorong(out, "    mov  eax, esi")
    out = _dorong(out, "    and  eax, 3")
    out = _dorong(out, "    cmp  eax, 2")
    out = _dorong(out, "    jne  %%c")
    out = _dorong(out, "    cmp  rsi, 4096")
    out = _dorong(out, "    jb   %%c")
    out = _dorong(out, "    mov  rax, rsi")
    out = _dorong(out, "    ror  rax, 3")
    out = _dorong(out, "    sub  rax, qword [rel __k_fl]")
    out = _dorong(out, "    movq xmm1, rax")
    out = _dorong(out, "    jmp  %%d")
    out = _dorong(out, "%%c:")
    out = _dorong(out, "    movapd xmm3, xmm0")
    out = _dorong(out, "    mov  rdi, rsi")
    out = _dorong(out, "    call __to_dbl")
    out = _dorong(out, "    movapd xmm1, xmm0")
    out = _dorong(out, "    movapd xmm0, xmm3")
    out = _dorong(out, "%%d:")
    out = _dorong(out, "%endmacro")
    out = _dorong(out, "")
    out = _dorong(out, "; sama seperti DBL2, tapi langsung bila dua-duanya pecahan bertag. rax = rdi and rsi")
    out = _dorong(out, "%macro DBL2F 0")
    out = _dorong(out, "    mov  ecx, edi")
    out = _dorong(out, "    or   ecx, esi")
    out = _dorong(out, "    and  ecx, 1")
    out = _dorong(out, "    xor  ecx, 1")
    out = _dorong(out, "    add  ecx, ecx")
    out = _dorong(out, "    test eax, ecx")
    out = _dorong(out, "    jz   %%campur")
    out = _dorong(out, "    cmp  rdi, 4096")
    out = _dorong(out, "    jb   %%campur")
    out = _dorong(out, "    cmp  rsi, 4096")
    out = _dorong(out, "    jb   %%campur")
    out = _dorong(out, "    mov  rax, qword [rel __k_fl]")
    out = _dorong(out, "    ror  rdi, 3")
    out = _dorong(out, "    ror  rsi, 3")
    out = _dorong(out, "    sub  rdi, rax")
    out = _dorong(out, "    sub  rsi, rax")
    out = _dorong(out, "    movq xmm0, rdi")
    out = _dorong(out, "    movq xmm1, rsi")
    out = _dorong(out, "    jmp  %%siap")
    out = _dorong(out, "%%campur:")
    out = _dorong(out, "    DBL2")
    out = _dorong(out, "%%siap:")
    out = _dorong(out, "%endmacro")
    out = _dorong(out, "")
    out = _dorong(out, "; rdi = ukuran byte -> rax; semua register lain kecuali rcx dijaga")
    out = _dorong(out, "; %1 = 1 bila isinya tidak memuat pointer, %2 = 1 bila isinya harus nol")
    out = _dorong(out, "%macro ALOKASI 2")
    out = _dorong(out, "    lea  rcx, [rdi + 7]")
    out = _dorong(out, "    and  rcx, -8")
    out = _dorong(out, "    jz   %%nol")
    out = _dorong(out, "%%lagi:")
    out = _dorong(out, "    mov  rax, qword [rel __gc_cur_p]")
    out = _dorong(out, "    push rdx")
    out = _dorong(out, "    push rbx")
    out = _dorong(out, "    lea  rdx, [rax + rcx + 8]")
    out = _dorong(out, "    cmp  rdx, qword [rel __gc_cur_e]")
    out = _dorong(out, "    ja   %%lambat")
    out = _dorong(out, "    mov  qword [rel __gc_cur_p], rdx")
    out = _dorong(out, "%%siap:")
    out = _dorong(out, "%if %1")
    out = _dorong(out, "    lea  rdx, [rcx + 1]")
    out = _dorong(out, "    mov  qword [rax - 8], rdx")
    out = _dorong(out, "%else")
    out = _dorong(out, "    mov  qword [rax - 8], rcx")
    out = _dorong(out, "%endif")
    out = _dorong(out, "    mov  rdx, rax")
    out = _dorong(out, "    shr  rdx, 6")
    out = _dorong(out, "    add  rdx, qword [rel __bm_geser]")
    out = _dorong(out, "%if %2")
    out = _dorong(out, "    push rcx")
    out = _dorong(out, "%endif")
    out = _dorong(out, "    mov  ecx, eax")
    out = _dorong(out, "    shr  ecx, 3")
    out = _dorong(out, "    and  ecx, 7")
    out = _dorong(out, "    mov  ebx, 1")
    out = _dorong(out, "    shl  ebx, cl")
    out = _dorong(out, "    or   byte [rdx], bl")
    out = _dorong(out, "%if %2")
    out = _dorong(out, "    pop  rcx")
    out = _dorong(out, "    cmp  rcx, 128")
    out = _dorong(out, "    ja   %%nolbesar")
    out = _dorong(out, "%%nollp:")
    out = _dorong(out, "    mov  qword [rax + rcx - 8], 0")
    out = _dorong(out, "    sub  rcx, 8")
    out = _dorong(out, "    jnz  %%nollp")
    out = _dorong(out, "%endif")
    out = _dorong(out, "    pop  rbx")
    out = _dorong(out, "    pop  rdx")
    out = _dorong(out, "    ret")
    out = _dorong(out, "%if %2")
    out = _dorong(out, "%%nolbesar:")
    out = _dorong(out, "    push rdi")
    out = _dorong(out, "    mov  rdi, rax")
    out = _dorong(out, "    mov  rdx, rax")
    out = _dorong(out, "    shr  rcx, 3")
    out = _dorong(out, "    xor  eax, eax")
    out = _dorong(out, "    rep  stosq")
    out = _dorong(out, "    mov  rax, rdx")
    out = _dorong(out, "    pop  rdi")
    out = _dorong(out, "    pop  rbx")
    out = _dorong(out, "    pop  rdx")
    out = _dorong(out, "    ret")
    out = _dorong(out, "%endif")
    out = _dorong(out, "%%lambat:")
    out = _dorong(out, "    pop  rbx")
    out = _dorong(out, "    pop  rdx")
    out = _dorong(out, "    call __al_lambat")
    out = _dorong(out, "    test rax, rax")
    out = _dorong(out, "    jz   %%lagi")
    out = _dorong(out, "    push rdx")
    out = _dorong(out, "    push rbx")
    out = _dorong(out, "    jmp  %%siap")
    out = _dorong(out, "%%nol:")
    out = _dorong(out, "    mov  ecx, 8")
    out = _dorong(out, "    jmp  %%lagi")
    out = _dorong(out, "%endmacro")
    out = _dorong(out, "")
    out = _dorong(out, "; tandai objek yang ditunjuk rdi (r12=awal heap, r13=rentang, r14=bit alokasi, r15=bit tanda, rbx=tumpukan)")
    out = _dorong(out, "%macro TANDAI 0")
    out = _dorong(out, "    test dil, 7")
    out = _dorong(out, "    jnz  %%k")
    out = _dorong(out, "    mov  rcx, rdi")
    out = _dorong(out, "    sub  rcx, r12")
    out = _dorong(out, "    cmp  rcx, r13")
    out = _dorong(out, "    jae  %%k")
    out = _dorong(out, "    shr  rcx, 3")
    out = _dorong(out, "    mov  r8, rcx")
    out = _dorong(out, "    shr  r8, 6")
    out = _dorong(out, "    mov  rax, qword [r14 + r8*8]")
    out = _dorong(out, "    bt   rax, rcx")
    out = _dorong(out, "    jnc  %%k")
    out = _dorong(out, "    mov  rax, qword [r15 + r8*8]")
    out = _dorong(out, "    bts  rax, rcx")
    out = _dorong(out, "    jc   %%k")
    out = _dorong(out, "    mov  qword [r15 + r8*8], rax")
    out = _dorong(out, "    test byte [rdi - 8], 1")
    out = _dorong(out, "    jnz  %%k")
    out = _dorong(out, "    lea  rax, [rel __markstk_akhir]")
    out = _dorong(out, "    cmp  rbx, rax")
    out = _dorong(out, "    jae  %%o")
    out = _dorong(out, "    mov  qword [rbx], rdi")
    out = _dorong(out, "    add  rbx, 8")
    out = _dorong(out, "    jmp  %%k")
    out = _dorong(out, "%%o:")
    out = _dorong(out, "    mov  qword [rel __gc_ovf], 1")
    out = _dorong(out, "%%k:")
    out = _dorong(out, "%endmacro")
    kembali out
}

// tingkat rendah: tipe berukuran tetap, penunjuk, mentah { }, tak_aman, asm, eksternal
//
// Variabel bertipe eksak disimpan mentah (tanpa tag) di register atau stack:
//   angka8/16/32  bilangan tak bertanda, bagian atas register selalu nol
//   angka64       bertanda, melingkar bila meluap
//   penunjuk<T>   alamat
//   mengambang32/64  double mentah (jenis 2); mengambang32 dibulatkan setiap disimpan
// Nilai yang masuk dari dunia Loop diperiksa, nilai yang keluar diberi tag lagi oleh rd_kotak.
// Jenis hasil rd_jenis: nama tipe eksak, "konst"/"konstf" (angka tetap), atau "" (nilai Loop biasa).
angka RD_ada = 0
angka RD_mode = 0
angka RD_imm = 0
teks  CG_ret = ""
larik RT_nama = []
larik RT_tipe = []
larik RG_nama = []
larik RG_tipe = []
larik RS_nama = []
larik RS_param = []
larik RS_tparam = []
larik RS_ret = []
larik RS_simbol = []
larik RS_pustaka = []
larik RD_luar = []
larik RD_taut = []

fungsi rd_bulat(t) {
    jika t == "angka8" atau t == "angka16" atau t == "angka32" atau t == "angka64" maka kembali 1 akhir
    kembali 0
}

fungsi rd_pecahan(t) {
    jika t == "mengambang32" atau t == "mengambang64" maka kembali 1 akhir
    kembali 0
}

fungsi rd_penunjuk(t) {
    jika mulaiDengan(t, "penunjuk<") maka kembali 1 akhir
    kembali 0
}

// 1 untuk tipe eksak apa pun (bukan nilai Loop dan bukan angka tetap)
fungsi rd_eksak(t) {
    jika rd_bulat(t) == 1 atau rd_pecahan(t) == 1 maka kembali 1 akhir
    kembali rd_penunjuk(t)
}

fungsi rd_isi(t) {
    kembali potong(t, 9, panjang(t) - 10)
}

fungsi rd_ukuran(t) {
    jika t == "angka8" maka kembali 1 akhir
    jika t == "angka16" maka kembali 2 akhir
    jika t == "angka32" atau t == "mengambang32" maka kembali 4 akhir
    kembali 8
}

// ukuran elemen yang ditunjuk; penunjuk dari alokasi() baru punya isi setelah diberi tipe
fungsi rd_ukuran_isi(t, baris) {
    jika rd_isi(t) == "" maka
        p_gagal("tampung hasil alokasi() di variabel penunjuk<...> dulu supaya ukuran isinya jelas", baris)
    akhir
    kembali rd_ukuran(rd_isi(t))
}

// parser

fungsi rd_mulai_tipe() {
    jika p_tipe() != "IDENTIFIKASI" maka kembali 0 akhir
    teks v = p_val()
    jika rd_bulat(v) == 1 atau rd_pecahan(v) == 1 maka kembali 1 akhir
    jika v == "penunjuk" dan p_peek_tipe() == "LT" maka kembali 1 akhir
    kembali 0
}

fungsi rd_baca_tipe() {
    teks v = p_val()
    jika v == "penunjuk" maka
        p_makan("IDENTIFIKASI")
        p_makan("LT")
        teks dalam_ = rd_baca_tipe()
        p_makan("GT")
        kembali "penunjuk<#{dalam_}>"
    akhir
    jika rd_bulat(v) == 0 dan rd_pecahan(v) == 0 maka
        p_gagal("tipe eksak tidak dikenal: '#{v}'", p_baris())
    akhir
    p_makan("IDENTIFIKASI")
    kembali v
}

// tipe parameter: tipe eksak, atau tipe Loop biasa ("teks" dipertahankan karena berarti bagi eksternal)
fungsi rd_baca_tipe_param() {
    jika rd_mulai_tipe() == 1 maka kembali rd_baca_tipe() akhir
    teks t = p_tipe()
    jika t == "KW_TEKS" atau t == "KW_ANGKA" atau t == "KW_LARIK" atau t == "KW_BOOL" atau t == "MILIK" maka
        teks v = p_val()
        p_maju()
        kembali v
    akhir
    p_gagal("tipe parameter tidak dikenal: '#{p_val()}'", p_baris())
}

// kepala fungsi bertipe: `tipe nama` atau `nama: tipe`, lalu `-> tipe`. Hasil [nama, params, tipe, kembalian]
fungsi rd_baca_kepala() {
    p_makan("FUNGSI")
    teks nama = p_val()
    p_makan("IDENTIFIKASI")
    p_makan("LPAREN")
    larik params = []
    larik tipe_p = []
    selama p_tipe() != "RPAREN" dan p_tipe() != "EOF" {
        teks tp = ""
        jika p_tipe() != "IDENTIFIKASI" atau rd_mulai_tipe() == 1 maka tp = rd_baca_tipe_param() akhir
        params = _dorong(params, p_val())
        p_makan("IDENTIFIKASI")
        jika p_val() == ":" dan tp == "" maka
            p_maju()
            tp = rd_baca_tipe_param()
        akhir
        tipe_p = _dorong(tipe_p, tp)
        jika p_tipe() == "COMMA" maka p_makan("COMMA") akhir
    }
    p_makan("RPAREN")
    teks ret = ""
    jika p_tipe() == "PANAH" maka
        p_makan("PANAH")
        ret = rd_baca_tipe_param()
    akhir
    kembali [nama, params, tipe_p, ret]
}

// pernyataan tingkat rendah, atau [] bila bukan
fungsi rd_parse_stmt(bl) {
    teks v = p_val()
    teks nxt = p_peek_tipe()
    jika v == "mentah" dan nxt == "LBRACE" maka
        RD_ada = 1
        p_maju()
        kembali ["MENTAH", parse_blok_brace(), bl]
    akhir
    jika v == "asm" dan nxt == "LBRACE" maka
        RD_ada = 1
        p_maju()
        p_makan("LBRACE")
        larik baris_asm = []
        selama p_tipe() != "RBRACE" dan p_tipe() != "EOF" {
            baris_asm = _dorong(baris_asm, pecah_interpolasi(p_val(), p_baris()))
            p_makan("STR")
        }
        p_makan("RBRACE")
        kembali ["ASM", baris_asm, bl]
    akhir
    jika v == "tak_aman" dan nxt == "FUNGSI" maka
        RD_ada = 1
        p_maju()
        larik kp = rd_baca_kepala()
        larik body = parse_blok_brace()
        kembali ["FUNGSI", kp[0], kp[1], body, bl, kp[2], kp[3]]
    akhir
    jika v == "eksternal" dan nxt == "FUNGSI" maka
        RD_ada = 1
        p_maju()
        larik ke = rd_baca_kepala()
        teks pustaka = "c"
        jika p_tipe() == "IDENTIFIKASI" dan p_val() == "dari" maka
            p_maju()
            pustaka = p_val()
            p_makan("STR")
        akhir
        kembali ["EKSTERNAL", ke[0], ke[1], ke[2], ke[3], pustaka, bl]
    akhir
    jika rd_mulai_tipe() == 1 maka
        jika nxt == "IDENTIFIKASI" atau nxt == "LT" maka
            RD_ada = 1
            teks tp = rd_baca_tipe()
            teks nama = p_val()
            p_makan("IDENTIFIKASI")
            p_makan("ASSIGN")
            kembali ["ASSIGN", nama, parse_expr(), bl, 1, tp]
        akhir
    akhir
    kembali []
}

// tipe variabel

fungsi rt_posisi(daftar, nama) {
    angka i = 0
    selama i < panjang(daftar) {
        jika daftar[i] == nama maka kembali i akhir
        i += 1
    }
    kembali 0 - 1
}

// tipe eksak variabel, atau "" bila variabel Loop biasa
fungsi rt_tipe(nama) {
    jika RD_ada == 0 maka kembali "" akhir
    angka i = rt_posisi(RT_nama, nama)
    jika i >= 0 maka kembali RT_tipe[i] akhir
    jika CG_in_fungsi == 0 maka kembali "" akhir
    jika cg_cari(nama) >= 0 maka kembali "" akhir
    angka k = an_idx(nama)
    jika k >= 0 maka
        jika AN_murni[k] == 1 maka kembali "" akhir
    akhir
    i = rt_posisi(RG_nama, nama)
    jika i >= 0 maka kembali RG_tipe[i] akhir
    kembali ""
}

fungsi rt_kumpul(node, tahap) {
    jika tipe(node) != "larik" maka kembali 0 akhir
    angka n = panjang(node)
    jika n == 0 maka kembali 0 akhir
    jika tipe(node[0]) == "teks" maka
        jika node[0] == "FUNGSI" atau node[0] == "STR" atau node[0] == "LIT" atau node[0] == "VAR" maka kembali 0 akhir
        jika node[0] == "ASSIGN" dan n > 5 maka
            angka i = rt_posisi(RT_nama, node[1])
            jika tahap == 0 dan rd_eksak(node[5]) == 1 dan i < 0 maka
                RT_nama = _dorong(RT_nama, node[1])
                RT_tipe = _dorong(RT_tipe, node[5])
            akhir
            jika tahap == 1 dan i >= 0 maka
                jika RT_tipe[i] != node[5] maka
                    p_gagal("'#{node[1]}' sudah bertipe #{RT_tipe[i]}, tidak bisa dideklarasikan lagi sebagai #{node[5]}", node[3])
                akhir
            akhir
        akhir
    akhir
    angka j = 0
    selama j < n {
        rt_kumpul(node[j], tahap)
        j += 1
    }
    kembali 0
}

fungsi rt_siapkan(params, tipe_p, body) {
    RT_nama = []
    RT_tipe = []
    jika RD_ada == 0 maka kembali 0 akhir
    angka i = 0
    selama i < panjang(tipe_p) {
        jika rd_eksak(tipe_p[i]) == 1 maka
            RT_nama = _dorong(RT_nama, params[i])
            RT_tipe = _dorong(RT_tipe, tipe_p[i])
        akhir
        i += 1
    }
    rt_kumpul(body, 0)
    kembali rt_kumpul(body, 1)
}

// tanda tangan fungsi tak_aman (simbol "") dan eksternal
fungsi rs_daftar(nama, params, tipe_p, ret, simbol, pustaka) {
    RS_nama = _dorong(RS_nama, nama)
    RS_param = _dorong(RS_param, params)
    RS_tparam = _dorong(RS_tparam, tipe_p)
    RS_ret = _dorong(RS_ret, ret)
    RS_simbol = _dorong(RS_simbol, simbol)
    RS_pustaka = _dorong(RS_pustaka, pustaka)
    kembali 0
}

fungsi rs_eksternal(node, nama) {
    angka bl = node[6]
    angka i = 0
    angka bulat = 0
    angka pecah = 0
    selama i < panjang(node[3]) {
        teks t = node[3][i]
        jika rd_eksak(t) == 0 dan t != "teks" maka
            p_gagal("parameter '#{node[2][i]}' pada eksternal harus bertipe eksak, penunjuk, atau teks", bl)
        akhir
        jika rd_pecahan(t) == 1 maka pecah += 1 selain bulat += 1 akhir
        i += 1
    }
    jika bulat > 6 atau pecah > 8 maka p_gagal("eksternal paling banyak 6 parameter bilangan/penunjuk dan 8 pecahan", bl) akhir
    jika rd_eksak(node[4]) == 0 dan node[4] != "teks" dan node[4] != "" maka
        p_gagal("kembalian eksternal harus bertipe eksak, penunjuk, atau teks", bl)
    akhir
    jika tidak regexCocok(node[5], "^[A-Za-z0-9_./+-]+$") atau mulaiDengan(node[5], "-") maka
        p_gagal("nama pustaka tidak sah: '#{node[5]}'", bl)
    akhir
    CG_known_funcs = _dorong(CG_known_funcs, nama)
    CG_nama_modul = _dorong(CG_nama_modul, nama)
    kembali rs_daftar(nama, node[2], node[3], node[4], node[1], node[5])
}

fungsi rs_cari(nama) {
    jika RD_ada == 0 maka kembali 0 - 1 akhir
    kembali rt_posisi(RS_nama, nama)
}

// fungsi bawaan yang hanya ada di dalam mentah { }
fungsi rd_nama_bawaan(nama) {
    jika nama == "alokasi" atau nama == "bebas" atau nama == "bacaMemori" atau nama == "tulisMemori" maka kembali 1 akhir
    jika nama == "alamat" atau nama == "bertanda" atau nama == "bungkusTeks" atau nama == "bungkusLarik" maka kembali 1 akhir
    jika rd_bulat(nama) == 1 maka kembali 1 akhir
    kembali rd_pecahan(nama)
}

// 1 bila `nama` memang merujuk ke bawaan tingkat rendah, bukan fungsi atau variabel buatan program
fungsi rd_bawaan(nama) {
    jika rd_nama_bawaan(nama) == 0 maka kembali 0 akhir
    jika cg_fungsi_dikenal(nama) == 1 atau cg_cari(nama) >= 0 maka kembali 0 akhir
    jika cg_is_global(nama) == 1 maka kembali 0 akhir
    kembali 1
}

// jenis ekspresi

fungsi rd_cari_baris(node) {
    jika tipe(node) != "larik" maka kembali 0 akhir
    angka n = panjang(node)
    jika n > 2 maka
        jika node[0] == "VAR" maka kembali node[2] akhir
        jika node[0] == "PANGGIL" dan n > 3 maka kembali node[3] akhir
    akhir
    angka i = 0
    selama i < n {
        angka b = rd_cari_baris(node[i])
        jika b > 0 maka kembali b akhir
        i += 1
    }
    kembali 0
}

fungsi rd_campur(node, a, b) {
    teks lain = a
    jika rd_eksak(a) == 1 maka lain = b akhir
    jika lain == "" maka
        p_gagal("di dalam mentah, tipe eksak tidak bisa dicampur dengan nilai Loop biasa. Tampung dulu, mis. angka64 n = panjang(s)", rd_cari_baris(node))
    akhir
    p_gagal("tipe #{a} dan #{b} tidak bisa dicampur. Ubah dulu dengan nama tipenya, mis. angka64(x) atau mengambang64(x)", rd_cari_baris(node))
}

// deretan angka tanpa titik (literal yang terlalu besar untuk bilangan Loop)
fungsi rd_semua_digit(s) {
    angka i = 0
    selama i < panjang(s) {
        jika adalah_angka(karakter(s, i)) == salah maka kembali 0 akhir
        i += 1
    }
    kembali 1
}

fungsi rd_hitungan(op) {
    jika op == "+" atau op == "-" atau op == "*" atau op == "/" atau op == "%" maka kembali 1 akhir
    kembali 0
}

fungsi rd_jenis(node) {
    teks t = node[0]
    jika t == "VAR" maka kembali rt_tipe(node[1]) akhir
    jika t == "NUM" maka kembali "konst" akhir
    jika t == "DNUM" maka
        jika panjang(node) > 2 maka kembali "konst" akhir
        jika rd_semua_digit(node[1]) == 1 maka kembali "konst" akhir
        kembali "konstf"
    akhir
    jika t == "UNIOP" maka
        jika node[1] != "-" atau RD_mode == 0 maka
            jika node[1] == "-" maka
                jika cg_konst(node) == 1 maka kembali "konst" akhir
            akhir
            kembali ""
        akhir
        teks u = rd_jenis(node[2])
        jika rd_bulat(u) == 1 maka kembali "angka64" akhir
        jika rd_pecahan(u) == 1 maka kembali "mengambang64" akhir
        jika rd_penunjuk(u) == 1 maka p_gagal("penunjuk tidak bisa dinegatifkan", rd_cari_baris(node)) akhir
        kembali u
    akhir
    jika t == "BINOP" maka
        jika rd_hitungan(node[1]) == 0 maka kembali "" akhir
        jika RD_mode == 0 maka
            jika cg_konst(node) == 1 maka kembali "konst" akhir
            kembali ""
        akhir
        kembali rd_jenis_hitung(node, node[1], rd_jenis(node[2]), rd_jenis(node[3]))
    akhir
    jika RD_mode == 0 maka kembali "" akhir
    jika t == "INDEX" maka
        teks b = rd_jenis(node[1])
        jika rd_penunjuk(b) == 1 maka
            rd_ukuran_isi(b, node[3])
            kembali rd_isi(b)
        akhir
        kembali ""
    akhir
    jika t == "PANGGIL" maka kembali rd_jenis_panggil(node) akhir
    kembali ""
}

fungsi rd_jenis_hitung(node, op, a, b) {
    angka ea = rd_eksak(a)
    angka eb = rd_eksak(b)
    jika ea == 0 dan eb == 0 maka
        jika a == "" atau b == "" maka kembali "" akhir
        jika a == "konst" dan b == "konst" maka kembali "konst" akhir
        kembali "konstf"
    akhir
    jika a == "" atau b == "" maka rd_campur(node, a, b) akhir
    jika rd_penunjuk(a) == 1 atau rd_penunjuk(b) == 1 maka
        jika rd_penunjuk(a) == 1 dan (op == "+" atau op == "-") maka
            jika rd_bulat(b) == 1 atau b == "konst" maka kembali a akhir
        akhir
        jika rd_penunjuk(b) == 1 dan op == "+" maka
            jika rd_bulat(a) == 1 atau a == "konst" maka kembali b akhir
        akhir
        p_gagal("penunjuk hanya bisa ditambah atau dikurangi bilangan bulat. Untuk hitungan lain pakai alamat(p)", rd_cari_baris(node))
    akhir
    jika rd_pecahan(a) == 1 atau rd_pecahan(b) == 1 atau a == "konstf" atau b == "konstf" maka
        jika rd_bulat(a) == 1 atau rd_bulat(b) == 1 maka rd_campur(node, a, b) akhir
        jika op == "%" maka p_gagal("% tidak berlaku untuk pecahan", rd_cari_baris(node)) akhir
        kembali "mengambang64"
    akhir
    kembali "angka64"
}

fungsi rd_jenis_panggil(node) {
    teks nama = node[1]
    angka s = rs_cari(nama)
    jika s >= 0 maka
        jika rd_eksak(RS_ret[s]) == 1 maka kembali RS_ret[s] akhir
        kembali ""
    akhir
    jika nama == "syscall" dan cg_fungsi_dikenal(nama) == 0 maka kembali "angka64" akhir
    jika (cg_bit_nama(nama) == 1 atau nama == "bitNOT") dan cg_arity(nama) < 0 maka
        teks a = rd_jenis(node[2][0])
        teks b = "konst"
        jika panjang(node[2]) > 1 maka b = rd_jenis(node[2][1]) akhir
        jika a == "konst" dan b == "konst" maka kembali "konst" akhir
        jika rd_eksak(a) == 0 dan rd_eksak(b) == 0 maka kembali "" akhir
        jika a == "" atau b == "" maka rd_campur(node, a, b) akhir
        jika (rd_bulat(a) == 0 dan a != "konst") atau (rd_bulat(b) == 0 dan b != "konst") maka
            p_gagal("#{nama}() hanya untuk bilangan bulat", node[3])
        akhir
        kembali "angka64"
    akhir
    jika rd_bawaan(nama) == 0 maka kembali "" akhir
    jika nama == "alokasi" maka kembali "penunjuk<>" akhir
    jika nama == "alamat" atau nama == "bertanda" maka kembali "angka64" akhir
    jika nama == "bacaMemori" maka
        rd_cek_jumlah(node, 2)
        teks p = rd_jenis(node[2][0])
        jika rd_penunjuk(p) == 0 maka p_gagal("argumen pertama bacaMemori() harus penunjuk", node[3]) akhir
        rd_ukuran_isi(p, node[3])
        kembali rd_isi(p)
    akhir
    jika rd_bulat(nama) == 1 atau rd_pecahan(nama) == 1 maka kembali nama akhir
    kembali ""
}

fungsi rd_cek_jumlah(node, n) {
    jika panjang(node[2]) != n maka
        p_gagal("#{node[1]}() butuh #{n} argumen, dapat #{panjang(node[2])}", node[3])
    akhir
    kembali 0
}

// membuat kode: bilangan bulat dan penunjuk, hasil mentah di rax

fungsi rd_reg(r, ukuran) {
    jika ukuran == 8 maka kembali r akhir
    jika ukuran == 4 maka kembali cg_r32(r) akhir
    jika ukuran == 1 maka
        jika r == "rdx" maka kembali "dl" akhir
        kembali cg_r8(r)
    akhir
    jika r == "rax" maka kembali "ax" akhir
    jika r == "rcx" maka kembali "cx" akhir
    jika r == "rbx" maka kembali "bx" akhir
    kembali "#{r}w"
}

// operan NASM langsung untuk angka tetap 32 bit atau variabel bilangan, atau ""
fungsi rd_operan(node) {
    RD_imm = 0
    jika cg_konst(node) == 1 maka
        RD_imm = 1
        kembali angkaTeks(CG_kn)
    akhir
    jika node[0] != "VAR" maka kembali "" akhir
    angka i = cg_cari(node[1])
    jika i >= 0 maka kembali CG_vars[i][1] akhir
    kembali "qword [rel gv_#{node[1]}]"
}

fungsi rd_potong_rax(t) {
    jika t == "angka8" maka cg_emit("    movzx eax, al") akhir
    jika t == "angka16" maka cg_emit("    movzx eax, ax") akhir
    jika t == "angka32" maka cg_emit("    mov  eax, eax") akhir
    kembali 0
}

fungsi rd_int(node) {
    teks o = rd_operan(node)
    jika o != "" maka
        jika RD_imm == 1 dan CG_kn == 0 maka
            cg_emit("    xor  eax, eax")
        selain
            cg_emit("    mov  rax, #{o}")
        akhir
        kembali 0
    akhir
    teks t = node[0]
    jika t == "NUM" maka
        cg_emit("    mov  rax, #{angkaTeks(node[1])}")
        kembali 0
    akhir
    jika t == "DNUM" maka
        teks lit = node[1]
        jika panjang(node) > 2 maka
            lit = node[2]
            jika panjang(lit) > 18 maka p_gagal("bilangan #{lit} tidak muat di 64 bit", 0) akhir
        selain
            jika panjang(lit) > 20 atau (panjang(lit) == 20 dan cg_lebih_besar(lit, "18446744073709551615") == 1) maka
                p_gagal("bilangan #{lit} tidak muat di 64 bit", 0)
            akhir
        akhir
        cg_emit("    mov  rax, #{lit}")
        kembali 0
    akhir
    jika t == "UNIOP" maka
        rd_int(node[2])
        cg_emit("    neg  rax")
        kembali 0
    akhir
    jika t == "BINOP" maka kembali rd_hitung(node[1], node[2], node[3]) akhir
    jika t == "INDEX" maka kembali rd_baca(node[1], node[2], node[3]) akhir
    jika t == "PANGGIL" maka kembali rd_int_panggil(node) akhir
    p_gagal("ekspresi ini tidak bisa dipakai sebagai bilangan mentah", rd_cari_baris(node))
}

// dua operan bilangan: kiri di rax, kembaliannya operan kanan (RD_imm menandai angka tetap)
fungsi rd_dua(l, r) {
    teks o = rd_operan(r)
    jika o != "" maka
        angka im = RD_imm
        angka kn = CG_kn
        rd_int(l)
        RD_imm = im
        CG_kn = kn
        kembali o
    akhir
    rd_int(l)
    cg_emit("    push rax")
    rd_int(r)
    cg_emit("    mov  rcx, rax
    pop  rax")
    RD_imm = 0
    kembali "rcx"
}

fungsi rd_geser_ukuran(ukuran) {
    jika ukuran == 2 maka kembali 1 akhir
    jika ukuran == 4 maka kembali 2 akhir
    jika ukuran == 8 maka kembali 3 akhir
    kembali 0
}

fungsi rd_hitung(op, l, r) {
    teks a = rd_jenis(l)
    teks b = rd_jenis(r)
    jika rd_penunjuk(b) == 1 maka kembali rd_hitung(op, r, l) akhir
    teks o = rd_dua(l, r)
    jika rd_penunjuk(a) == 1 maka
        angka uk = rd_ukuran_isi(a, rd_cari_baris(l))
        jika RD_imm == 1 maka
            cg_emit("    mov  rcx, #{angkaTeks(CG_kn * uk)}")
        selain
            jika o != "rcx" maka cg_emit("    mov  rcx, #{o}") akhir
            jika uk > 1 maka cg_emit("    shl  rcx, #{rd_geser_ukuran(uk)}") akhir
        akhir
        o = "rcx"
    akhir
    jika op == "+" maka cg_emit("    add  rax, #{o}") akhir
    jika op == "-" maka cg_emit("    sub  rax, #{o}") akhir
    jika op == "*" maka cg_emit("    imul rax, #{o}") akhir
    jika op == "/" atau op == "%" maka
        teks id = cg_label_baru()
        angka aman = 0
        jika RD_imm == 1 dan CG_kn != 0 dan CG_kn != 0 - 1 maka aman = 1 akhir
        jika o != "rcx" maka cg_emit("    mov  rcx, #{o}") akhir
        jika aman == 0 maka
            // 0 = galat, -1 = negasi biasa (idiv akan menggugurkan program untuk bilangan paling kecil)
            cg_emit("    lea  rdx, [rcx + 1]
    cmp  rdx, 1
    jbe  __rz_#{id}")
        akhir
        cg_emit("    cqo
    idiv rcx")
        jika op == "%" maka cg_emit("    mov  rax, rdx") akhir
        jika aman == 0 maka
            cg_emit("__rs_#{id}:")
            cg_dingin("__rz_#{id}:
    test rcx, rcx
    jz   __rg_#{id}")
            jika op == "%" maka cg_dingin("    xor  eax, eax") selain cg_dingin("    neg  rax") akhir
            cg_dingin("    jmp  __rs_#{id}
__rg_#{id}:
    call __galat_bagi_nol
    jmp  #{CG_err_target}")
        akhir
    akhir
    kembali 0
}

// alamat elemen ke-i sebagai operan "[...]". Bila p dan i sederhana, rax tidak tersentuh
fungsi rd_alamat(p, i, ukuran) {
    teks op = rd_operan(p)
    teks oi = rd_operan(i)
    angka im = RD_imm
    angka kn = CG_kn
    jika op != "" maka
        teks rp = op
        jika karakter(op, 0) != "r" maka rp = "rdx" akhir
        jika im == 1 maka
            jika rp == "rdx" maka cg_emit("    mov  rdx, #{op}") akhir
            kembali "[#{rp} + #{angkaTeks(kn * ukuran)}]"
        akhir
        teks ri = oi
        jika oi == "" maka
            rd_int(i)
            cg_emit("    mov  rcx, rax")
            ri = "rcx"
        selain
            jika karakter(oi, 0) != "r" maka
                cg_emit("    mov  rcx, #{oi}")
                ri = "rcx"
            akhir
        akhir
        jika rp == "rdx" maka cg_emit("    mov  rdx, #{op}") akhir
        kembali "[#{rp} + #{ri}*#{ukuran}]"
    akhir
    rd_int(p)
    jika im == 1 maka
        cg_emit("    mov  rdx, rax")
        kembali "[rdx + #{angkaTeks(kn * ukuran)}]"
    akhir
    cg_emit("    push rax")
    rd_int(i)
    cg_emit("    mov  rcx, rax
    pop  rdx")
    kembali "[rdx + rcx*#{ukuran}]"
}

fungsi rd_cek_indeks(i, baris) {
    teks j = rd_jenis(i)
    jika rd_bulat(j) == 0 dan j != "konst" maka
        p_gagal("posisi memori harus bilangan bertipe eksak. Tampung dulu, mis. angka64 i = ...", baris)
    akhir
    kembali 0
}

// baca elemen: bilangan ke rax, pecahan ke xmm0
fungsi rd_baca(p, i, baris) {
    rd_cek_indeks(i, baris)
    teks isi = rd_isi(rd_jenis(p))
    teks al = rd_alamat(p, i, rd_ukuran(isi))
    jika isi == "angka8" maka kembali cg_emit("    movzx eax, byte #{al}") akhir
    jika isi == "angka16" maka kembali cg_emit("    movzx eax, word #{al}") akhir
    jika isi == "angka32" maka kembali cg_emit("    mov  eax, dword #{al}") akhir
    jika isi == "mengambang32" maka kembali cg_emit("    cvtss2sd xmm0, dword #{al}") akhir
    jika isi == "mengambang64" maka kembali cg_emit("    movsd xmm0, qword #{al}") akhir
    cg_emit("    mov  rax, qword #{al}")
    kembali 0
}

fungsi rd_tulis(p, i, v, baris) {
    teks tp = rd_jenis(p)
    jika rd_penunjuk(tp) == 0 maka p_gagal("argumen pertama tulisMemori() harus penunjuk", baris) akhir
    rd_cek_indeks(i, baris)
    angka uk = rd_ukuran_isi(tp, baris)
    teks isi = rd_isi(tp)
    angka mudah = 1
    jika rd_operan(p) == "" maka mudah = 0 akhir
    jika rd_operan(i) == "" maka mudah = 0 akhir
    jika rd_pecahan(isi) == 1 maka
        rd_dbl_dari(v, isi, baris, "isi memori")
        jika mudah == 0 maka
            cg_emit("    sub  rsp, 8
    movsd qword [rsp], xmm0")
        akhir
        teks af = rd_alamat(p, i, uk)
        jika mudah == 0 maka
            cg_emit("    movsd xmm0, qword [rsp]
    add  rsp, 8")
        akhir
        jika isi == "mengambang32" maka
            cg_emit("    cvtsd2ss xmm0, xmm0
    movss dword #{af}, xmm0")
        selain
            cg_emit("    movsd qword #{af}, xmm0")
        akhir
        kembali 0
    akhir
    teks lebar = "qword"
    jika uk == 1 maka lebar = "byte" akhir
    jika uk == 2 maka lebar = "word" akhir
    jika uk == 4 maka lebar = "dword" akhir
    jika cg_konst(v) == 1 maka
        angka kv = CG_kn
        rd_cek_konst(kv, isi, baris, "isi memori")
        teks ak = rd_alamat(p, i, uk)
        cg_emit("    mov  #{lebar} #{ak}, #{angkaTeks(kv)}")
        kembali 0
    akhir
    teks ov = ""
    jika rd_bulat(isi) == 1 dan rd_bulat(rd_jenis(v)) == 1 maka
        ov = rd_operan(v)
        jika ov != "" maka
            jika karakter(ov, 0) != "r" maka ov = "" akhir
        akhir
    akhir
    jika ov == "" maka
        rd_int_dari(v, isi, baris, "isi memori")
        jika mudah == 0 maka cg_emit("    push rax") akhir
    akhir
    teks al = rd_alamat(p, i, uk)
    jika ov == "" maka
        ov = "rax"
        jika mudah == 0 maka cg_emit("    pop  rax") akhir
    akhir
    cg_emit("    mov  #{lebar} #{al}, #{rd_reg(ov, uk)}")
    kembali 0
}

fungsi rd_batas(t) {
    jika t == "angka8" maka kembali 255 akhir
    jika t == "angka16" maka kembali 65535 akhir
    jika t == "angka32" maka kembali 4294967295 akhir
    kembali 0
}

fungsi rd_cek_konst(n, t, baris, apa) {
    angka maks_ = rd_batas(t)
    jika maks_ > 0 maka
        jika n < 0 atau n > maks_ maka
            p_gagal("#{apa}: #{n} tidak muat di #{t} (0 sampai #{maks_})", baris)
        akhir
    akhir
    kembali 0
}

fungsi rd_pesan_rentang(t, baris, apa) {
    teks syarat = "bilangan bulat"
    jika rd_batas(t) > 0 maka syarat = "bilangan bulat 0 sampai #{rd_batas(t)}" akhir
    kembali "Baris #{baris}: #{apa} (#{t}) harus #{syarat}"
}

// galat bila isi rax di luar rentang t
fungsi rd_uji_rentang(t, lb) {
    jika t == "angka8" atau t == "angka16" maka
        cg_emit("    cmp  rax, #{rd_batas(t)}")
        cg_emit("    ja   #{lb}")
    akhir
    jika t == "angka32" maka
        cg_emit("    mov  ecx, eax
    cmp  rcx, rax
    jne  #{lb}")
    akhir
    kembali 0
}

// nilai untuk tempat bertipe t, hasil di rax. Dari dunia Loop diperiksa; sesama tipe eksak dipotong
fungsi rd_int_dari(node, t, baris, apa) {
    teks j = rd_jenis(node)
    jika rd_penunjuk(t) == 1 maka
        jika j != t dan j != "penunjuk<>" dan j != "angka64" dan j != "konst" maka
            jika rd_penunjuk(j) == 1 maka
                p_gagal("#{apa}: #{j} tidak sama dengan #{t}. Kalau memang disengaja: alamat(...)", baris)
            akhir
            p_gagal("#{apa} (#{t}) harus diisi penunjuk atau alamat angka64", baris)
        akhir
        kembali rd_int(node)
    akhir
    jika rd_penunjuk(j) == 1 maka p_gagal("#{apa} (#{t}) tidak bisa diisi penunjuk. Untuk angka alamatnya: alamat(...)", baris) akhir
    jika rd_pecahan(j) == 1 atau j == "konstf" maka
        p_gagal("#{apa} (#{t}) tidak bisa diisi pecahan. Potong dulu: #{t}(...)", baris)
    akhir
    jika cg_konst(node) == 1 maka
        rd_cek_konst(CG_kn, t, baris, apa)
        kembali rd_int(node)
    akhir
    teks lb = "__rk_#{cg_label_baru()}"
    jika j == "" maka
        cg_expr(node)
        cg_emit("    test al, 1
    jz   #{lb}
    sar  rax, 1")
        rd_uji_rentang(t, lb)
        cg_galat_dingin(lb, rd_pesan_rentang(t, baris, apa))
        kembali 0
    akhir
    rd_int(node)
    jika t == "angka64" atau j == t maka kembali 0 akhir
    jika RD_mode == 0 atau j == "konst" maka
        rd_uji_rentang(t, lb)
        cg_galat_dingin(lb, rd_pesan_rentang(t, baris, apa))
        kembali 0
    akhir
    kembali rd_potong_rax(t)
}

// nilai pecahan untuk tempat bertipe t, hasil double di xmm0
fungsi rd_dbl_dari(node, t, baris, apa) {
    teks j = rd_jenis(node)
    jika rd_penunjuk(j) == 1 maka p_gagal("#{apa} (#{t}) tidak bisa diisi penunjuk", baris) akhir
    jika rd_bulat(j) == 1 dan RD_mode == 1 maka p_gagal("#{apa} (#{t}) tidak bisa diisi #{j}. Ubah dulu: #{t}(...)", baris) akhir
    jika j == "" dan cg_tipe(node) > 3 maka
        rd_dbl_loop(node, "Baris #{baris}: #{apa} (#{t}) harus angka")
    selain
        cg_dbl(node)
    akhir
    jika t == "mengambang32" maka
        cg_emit("    cvtsd2ss xmm0, xmm0
    cvtss2sd xmm0, xmm0")
    akhir
    kembali 0
}

fungsi rd_dbl_loop(node, pesan) {
    teks lb = "__rk_#{cg_label_baru()}"
    cg_expr(node)
    cg_emit("    mov  rdi, rax
    call __ck_N
    test eax, eax
    jnz  #{lb}
    call __to_dbl")
    cg_galat_dingin(lb, pesan)
    kembali 0
}

fungsi rd_int_panggil(node) {
    teks nama = node[1]
    larik args = node[2]
    angka baris = node[3]
    angka s = rs_cari(nama)
    jika s >= 0 maka kembali rd_panggil(node, s) akhir
    jika nama == "syscall" maka kembali rd_syscall(args, baris) akhir
    jika nama == "bitNOT" maka
        rd_cek_jumlah(node, 1)
        rd_int(args[0])
        cg_emit("    not  rax")
        kembali 0
    akhir
    jika cg_bit_nama(nama) == 1 maka
        rd_cek_jumlah(node, 2)
        teks o = rd_dua(args[0], args[1])
        jika nama == "bitAND" maka kembali cg_emit("    and  rax, #{o}") akhir
        jika nama == "bitOR" maka kembali cg_emit("    or   rax, #{o}") akhir
        jika nama == "bitXOR" maka kembali cg_emit("    xor  rax, #{o}") akhir
        jika RD_imm == 1 maka
            jika CG_kn < 0 atau CG_kn > 63 maka p_gagal("#{nama}(): geseran harus 0 sampai 63", baris) akhir
        selain
            jika o != "rcx" maka cg_emit("    mov  rcx, #{o}") akhir
            o = "cl"
        akhir
        jika nama == "bitKiri" maka kembali cg_emit("    shl  rax, #{o}") akhir
        cg_emit("    sar  rax, #{o}")
        kembali 0
    akhir
    jika nama == "bacaMemori" maka kembali rd_baca(args[0], args[1], baris) akhir
    rd_cek_jumlah(node, 1)
    teks j = rd_jenis(args[0])
    jika nama == "alokasi" maka
        rd_int_dari(args[0], "angka64", baris, "ukuran alokasi()")
        teks lb = "__ra_#{cg_label_baru()}"
        cg_emit("    mov  rdi, rax
    call __rd_alokasi
    test rax, rax
    jz   #{lb}")
        cg_galat_dingin(lb, "Baris #{baris}: alokasi() gagal: ukurannya tidak sah atau memori habis")
        kembali 0
    akhir
    jika nama == "alamat" maka
        jika rd_penunjuk(j) == 1 maka kembali rd_int(args[0]) akhir
        jika j != "" maka p_gagal("alamat() menerima penunjuk atau teks", baris) akhir
        teks lt = "__rk_#{cg_label_baru()}"
        cg_expr(args[0])
        cg_emit("    mov  rdi, rax
    call __ck_S
    test eax, eax
    mov  rax, rdi
    jnz  #{lt}")
        cg_galat_dingin(lt, "Baris #{baris}: alamat() menerima penunjuk atau teks")
        kembali 0
    akhir
    jika nama == "bertanda" maka
        jika rd_bulat(j) == 0 maka p_gagal("bertanda() menerima angka8, angka16, atau angka32", baris) akhir
        rd_int(args[0])
        jika j == "angka8" maka cg_emit("    movsx rax, al") akhir
        jika j == "angka16" maka cg_emit("    movsx rax, ax") akhir
        jika j == "angka32" maka cg_emit("    movsxd rax, eax") akhir
        kembali 0
    akhir
    // ubah tipe: angka8(x) dan seterusnya, dipotong seperti di C
    jika rd_penunjuk(j) == 1 maka p_gagal("penunjuk diubah jadi angka lewat alamat(...)", baris) akhir
    jika rd_pecahan(j) == 1 atau j == "konstf" maka
        cg_dbl(args[0])
        cg_emit("    cvttsd2si rax, xmm0")
    selain
        jika j == "" maka
            teks lk = "__rk_#{cg_label_baru()}"
            cg_expr(args[0])
            cg_emit("    test al, 1
    jz   #{lk}
    sar  rax, 1")
            cg_galat_dingin(lk, "Baris #{baris}: #{nama}() butuh bilangan bulat")
        selain
            rd_int(args[0])
        akhir
    akhir
    kembali rd_potong_rax(nama)
}

fungsi rd_syscall(args, baris) {
    angka n = panjang(args)
    jika n < 1 atau n > 7 maka p_gagal("syscall() butuh (nomor, a1..a6)", baris) akhir
    larik sreg = ["rax", "rdi", "rsi", "rdx", "r10", "r8", "r9"]
    angka i = 0
    selama i < n {
        teks j = rd_jenis(args[i])
        jika j == "" maka
            // teks dikirim sebagai alamat isinya, bilangan Loop dilepas tagnya
            teks ls = "__sy_#{cg_label_baru()}"
            cg_expr(args[i])
            cg_emit("    test al, 1
    jz   #{ls}
    sar  rax, 1
#{ls}:")
        selain
            jika rd_pecahan(j) == 1 atau j == "konstf" maka p_gagal("syscall() tidak menerima pecahan", baris) akhir
            rd_int(args[i])
        akhir
        cg_emit("    push rax")
        i += 1
    }
    i = 6
    selama i >= 0 {
        jika i < n maka
            cg_emit("    pop  #{sreg[i]}")
        selain
            cg_emit("    xor  #{cg_r32_abi(sreg[i])}, #{cg_r32_abi(sreg[i])}")
        akhir
        i -= 1
    }
    cg_emit("    syscall
    call __pj_hapus")
    kembali 0
}

fungsi cg_r32_abi(r) {
    jika r == "rdi" maka kembali "edi" akhir
    jika r == "rsi" maka kembali "esi" akhir
    jika r == "rdx" maka kembali "edx" akhir
    kembali cg_r32(r)
}

// panggil fungsi tak_aman atau eksternal. Hasil: bilangan/penunjuk mentah di rax, pecahan di xmm0,
// atau nilai Loop di rax bila kembaliannya tidak bertipe eksak
fungsi rd_panggil(node, s) {
    teks nama = node[1]
    larik args = node[2]
    angka baris = node[3]
    larik tp = RS_tparam[s]
    angka n = panjang(args)
    teks simbol = RS_simbol[s]
    jika RD_mode == 0 maka
        p_gagal("'#{nama}' hanya bisa dipanggil di dalam mentah { } atau fungsi tak_aman", baris)
    akhir
    jika n != panjang(tp) maka p_gagal("#{nama}() butuh #{panjang(tp)} argumen, dapat #{n}", baris) akhir
    angka i = 0
    selama i < n {
        teks apa = "'#{RS_param[s][i]}' pada #{nama}()"
        jika rd_pecahan(tp[i]) == 1 maka
            rd_dbl_dari(args[i], tp[i], baris, apa)
            jika simbol != "" dan tp[i] == "mengambang32" maka cg_emit("    cvtsd2ss xmm0, xmm0") akhir
            cg_emit("    movq rax, xmm0")
        selain
            jika rd_eksak(tp[i]) == 1 maka
                rd_int_dari(args[i], tp[i], baris, apa)
            selain
                cg_expr(args[i])
                jika simbol != "" maka
                    teks lt = "__rk_#{cg_label_baru()}"
                    cg_emit("    mov  rdi, rax
    call __ck_S
    test eax, eax
    mov  rax, rdi
    jnz  #{lt}")
                    cg_galat_dingin(lt, "Baris #{baris}: #{apa} harus teks")
                akhir
            akhir
        akhir
        cg_emit("    push rax")
        i += 1
    }
    // urutan register: bilangan dan pecahan punya antrean sendiri di ABI C
    larik tujuan = []
    angka nb = 0
    angka nf = 0
    i = 0
    selama i < n {
        jika simbol != "" dan rd_pecahan(tp[i]) == 1 maka
            tujuan = _dorong(tujuan, "xmm#{nf}")
            nf += 1
        selain
            tujuan = _dorong(tujuan, ABI_REGS[nb])
            nb += 1
        akhir
        i += 1
    }
    i = n - 1
    selama i >= 0 {
        jika karakter(tujuan[i], 0) == "x" maka
            cg_emit("    pop  rax")
            cg_emit("    movq #{tujuan[i]}, rax")
        selain
            cg_emit("    pop  #{tujuan[i]}")
        akhir
        i -= 1
    }
    teks ret = RS_ret[s]
    jika simbol == "" maka
        cg_emit("    call #{cg_label_fn(nama)}")
        cg_emit("    jne  #{CG_err_target}")
        jika rd_pecahan(ret) == 1 maka cg_emit("    movq xmm0, rax") akhir
        kembali 0
    akhir
    jika cg_ud_ada(RD_luar, simbol) == 0 maka RD_luar = _dorong(RD_luar, simbol) akhir
    jika cg_ud_ada(RD_taut, RS_pustaka[s]) == 0 maka RD_taut = _dorong(RD_taut, RS_pustaka[s]) akhir
    // C boleh merusak xmm8..xmm13 dan menuntut stack kelipatan 16
    teks slot = cg_slot()
    cg_emit("    mov  #{slot}, rsp
    sub  rsp, 48
    and  rsp, -16")
    i = 0
    selama i < 6 {
        cg_emit("    movsd qword [rsp + #{angkaTeks(i * 8)}], xmm#{angkaTeks(i + 8)}")
        i += 1
    }
    cg_emit("    mov  eax, #{angkaTeks(nf)}")
    cg_emit("    call #{simbol}")
    i = 0
    selama i < 6 {
        cg_emit("    movsd xmm#{angkaTeks(i + 8)}, qword [rsp + #{angkaTeks(i * 8)}]")
        i += 1
    }
    cg_emit("    mov  rsp, #{slot}
    call __pj_hapus")
    jika ret == "" maka cg_emit("    xor  eax, eax") akhir
    jika ret == "mengambang32" maka cg_emit("    cvtss2sd xmm0, xmm0") akhir
    jika ret == "teks" maka cg_emit("    mov  rdi, rax\n    call __rd_teks_c") akhir
    kembali rd_potong_rax(ret)
}

// pecahan dari panggilan atau memori, hasil di xmm0
fungsi rd_dbl(node) {
    jika node[0] == "INDEX" maka kembali rd_baca(node[1], node[2], node[3]) akhir
    teks nama = node[1]
    angka s = rs_cari(nama)
    jika s >= 0 maka kembali rd_panggil(node, s) akhir
    jika nama == "bacaMemori" maka kembali rd_baca(node[2][0], node[2][1], node[3]) akhir
    rd_cek_jumlah(node, 1)
    larik a = node[2][0]
    teks j = rd_jenis(a)
    jika rd_penunjuk(j) == 1 maka p_gagal("#{nama}() tidak menerima penunjuk", node[3]) akhir
    jika j == "" dan cg_tipe(a) > 3 maka
        rd_dbl_loop(a, "Baris #{node[3]}: #{nama}() butuh angka")
    selain
        cg_dbl(a)
    akhir
    jika nama == "mengambang32" maka
        cg_emit("    cvtsd2ss xmm0, xmm0
    cvtss2sd xmm0, xmm0")
    akhir
    kembali 0
}

// bilangan mentah di rax -> nilai Loop
fungsi rd_beri_tag(t) {
    jika rd_ukuran(t) < 8 maka
        cg_emit("    lea  rax, [rax*2 + 1]")
        kembali 0
    akhir
    teks id = cg_label_baru()
    cg_emit("    mov  rcx, rax
    add  rax, rax
    jo   __rl_#{id}
    inc  rax
__ro_#{id}:")
    // di luar jangkauan bilangan bulat Loop: jadi pecahan, sama seperti hitungan Loop lainnya
    cg_dingin("__rl_#{id}:
    pxor xmm0, xmm0
    cvtsi2sd xmm0, rcx
    call __norm_dbl
    jmp  __ro_#{id}")
    kembali 0
}

fungsi rd_kotak(node, j) {
    jika rd_penunjuk(j) == 1 maka
        p_gagal("penunjuk tidak bisa dipakai sebagai nilai Loop. Bungkus isinya dengan bungkusTeks() atau bungkusLarik(), atau ambil angkanya dengan alamat()", rd_cari_baris(node))
    akhir
    jika rd_pecahan(j) == 1 maka
        cg_dbl(node)
        cg_emit("    call __norm_dbl")
        kembali 0
    akhir
    rd_int(node)
    kembali rd_beri_tag(j)
}

// 1 bila perbandingan ini ditangani sebagai bilangan mentah
fungsi rd_banding(node, lb, arah) {
    teks a = rd_jenis(node[2])
    teks b = rd_jenis(node[3])
    angka ea = rd_eksak(a)
    angka eb = rd_eksak(b)
    jika ea == 0 dan eb == 0 maka kembali 0 akhir
    jika a == "" atau b == "" maka rd_campur(node, a, b) akhir
    jika rd_pecahan(a) == 1 atau rd_pecahan(b) == 1 atau a == "konstf" atau b == "konstf" maka
        jika rd_bulat(a) == 1 atau rd_bulat(b) == 1 atau rd_penunjuk(a) == 1 atau rd_penunjuk(b) == 1 maka rd_campur(node, a, b) akhir
        kembali 0
    akhir
    jika rd_penunjuk(a) != rd_penunjuk(b) dan a != "konst" dan b != "konst" maka rd_campur(node, a, b) akhir
    teks op = node[1]
    teks ya = "je  "
    teks bukan = "jne "
    jika op == "!=" maka
        ya = "jne "
        bukan = "je  "
    akhir
    jika op == "<" maka
        ya = "jl  "
        bukan = "jge "
    akhir
    jika op == ">" maka
        ya = "jg  "
        bukan = "jle "
    akhir
    jika op == "<=" maka
        ya = "jle "
        bukan = "jg  "
    akhir
    jika op == ">=" maka
        ya = "jge "
        bukan = "jl  "
    akhir
    teks ol = rd_operan(node[2])
    angka imm_kiri = RD_imm
    teks orr = rd_operan(node[3])
    teks kiri = "rax"
    jika ol != "" dan orr != "" dan imm_kiri == 0 dan karakter(ol, 0) == "r" maka
        kiri = ol
    selain
        orr = rd_dua(node[2], node[3])
    akhir
    cg_emit("    cmp  #{kiri}, #{orr}")
    jika arah == 1 maka cg_emit("    #{ya} #{lb}") selain cg_emit("    #{bukan} #{lb}") akhir
    kembali 1
}

// pernyataan

fungsi rd_isi_variabel(nama, t, e, baris) {
    angka lokal = 0
    jika CG_in_fungsi == 1 dan rt_posisi(RT_nama, nama) >= 0 maka lokal = 1 akhir
    jika rd_penunjuk(t) == 1 dan RD_mode == 0 maka
        p_gagal("penunjuk hanya boleh dipakai di dalam mentah { } atau fungsi tak_aman", baris)
    akhir
    angka i = 0
    jika rd_pecahan(t) == 1 maka
        rd_dbl_dari(e, t, baris, "'#{nama}'")
        jika lokal == 1 maka i = cg_var_baru(nama) selain i = cg_tujuan(nama) akhir
        jika i >= 0 maka
            jika CG_vars[i][2] == 2 maka kembali cg_simpan_dbl(CG_vars[i][1]) akhir
        akhir
        cg_emit("    call __norm_dbl")
        kembali cg_simpan_ke(i, nama)
    akhir
    // i = i + 1 pada variabel di register: satu instruksi
    jika RD_mode == 1 dan e[0] == "BINOP" dan rd_ukuran(t) >= 4 maka
        jika (e[1] == "+" atau e[1] == "-") dan e[2][0] == "VAR" maka
            i = cg_cari(nama)
            jika e[2][1] == nama dan i >= 0 dan rd_jenis(e[3]) != "" maka
                teks o = rd_operan(e[3])
                teks lok = CG_vars[i][1]
                jika o != "" dan karakter(lok, 0) == "r" dan rd_bulat(t) == 1 maka
                    teks ins = "add "
                    jika e[1] == "-" maka ins = "sub " akhir
                    jika t == "angka64" maka
                        cg_emit("    #{ins} #{lok}, #{o}")
                        kembali 0
                    akhir
                    jika RD_imm == 1 maka
                        cg_emit("    #{ins} #{cg_r32(lok)}, #{o}")
                        kembali 0
                    akhir
                akhir
            akhir
        akhir
    akhir
    rd_int_dari(e, t, baris, "'#{nama}'")
    jika lokal == 1 maka i = cg_var_baru(nama) selain i = cg_tujuan(nama) akhir
    kembali cg_simpan_ke(i, nama)
}

fungsi rd_mentah(node) {
    angka lama = RD_mode
    RD_mode = 1
    cg_blok(node[1])
    RD_mode = lama
    kembali 0
}

fungsi rd_asm(node) {
    jika RD_mode == 0 maka p_gagal("asm hanya boleh di dalam mentah { } atau fungsi tak_aman", node[2]) akhir
    // asm { } mengandalkan urutan memori x86, yang lebih ketat daripada ARM64
    jika CG_arm64 == 1 maka cg_emit("    urut 1") akhir
    larik dipakai = []
    angka i = 0
    selama i < panjang(node[1]) {
        teks baris_asm = "    "
        angka k = 0
        selama k < panjang(node[1][i]) {
            larik bg = node[1][i][k]
            jika bg[0] == "LIT" maka
                baris_asm = baris_asm + bg[1]
            selain
                larik v = bg[1]
                teks t = ""
                jika v[0] == "VAR" maka t = rt_tipe(v[1]) akhir
                jika rd_eksak(t) == 0 maka p_gagal("asm hanya bisa menyebut variabel bertipe eksak", node[2]) akhir
                angka iv = cg_cari(v[1])
                jika rd_pecahan(t) == 1 maka
                    jika iv < 0 maka p_gagal("variabel pecahan '#{v[1]}' di asm harus lokal dan sudah diisi", node[2]) akhir
                    jika CG_vars[iv][2] != 2 maka p_gagal("variabel pecahan '#{v[1]}' di asm harus lokal dan sudah diisi", node[2]) akhir
                akhir
                baris_asm = baris_asm + rd_operan(v)
                jika cg_ud_ada(dipakai, v[1]) == 0 maka dipakai = _dorong(dipakai, v[1]) akhir
            akhir
            k += 1
        }
        cg_emit(baris_asm)
        i += 1
    }
    jika CG_arm64 == 1 maka cg_emit("    urut 0") akhir
    // asm bisa menulis lebih lebar dari tipenya: bagian atas dinolkan lagi
    i = 0
    selama i < panjang(dipakai) {
        teks td = rt_tipe(dipakai[i])
        jika rd_batas(td) > 0 maka
            larik vd = ["VAR", dipakai[i], node[2]]
            cg_emit("    mov  rax, #{rd_operan(vd)}")
            rd_potong_rax(td)
            cg_simpan_ke(cg_cari(dipakai[i]), dipakai[i])
        akhir
        i += 1
    }
    cg_emit("    call __pj_hapus")
    kembali 0
}

fungsi rd_bungkus(node) {
    larik args = node[2]
    teks nama = node[1]
    angka baris = node[3]
    rd_cek_jumlah(node, 2)
    teks tp = rd_jenis(args[0])
    jika rd_penunjuk(tp) == 0 maka p_gagal("argumen pertama #{nama}() harus penunjuk", baris) akhir
    rd_int(args[0])
    cg_emit("    push rax")
    rd_int_dari(args[1], "angka64", baris, "jumlah pada #{nama}()")
    cg_emit("    mov  rsi, rax
    pop  rdi")
    jika nama == "bungkusTeks" maka
        cg_emit("    call __rd_teks")
    selain
        rd_ukuran_isi(tp, baris)
        teks isi = rd_isi(tp)
        angka kode = rd_ukuran(isi)
        jika isi == "mengambang32" maka kode = 5 akhir
        jika isi == "mengambang64" maka kode = 6 akhir
        jika rd_penunjuk(isi) == 1 maka p_gagal("bungkusLarik() tidak menerima penunjuk ke penunjuk", baris) akhir
        cg_emit("    mov  edx, #{angkaTeks(kode)}")
        cg_emit("    call __rd_larik")
    akhir
    teks lb = "__rk_#{cg_label_baru()}"
    cg_emit("    test rax, rax
    jz   #{lb}")
    cg_galat_dingin(lb, "Baris #{baris}: #{nama}() menerima jumlah yang tidak sah (negatif biasanya berarti syscall gagal)")
    kembali 0
}

// 1 bila panggilan ini milik tingkat rendah dan sudah dibuatkan kodenya
fungsi rd_coba_panggil(node) {
    teks nama = node[1]
    angka s = rs_cari(nama)
    jika s >= 0 maka
        rd_panggil(node, s)
        kembali 1
    akhir
    jika rd_bawaan(nama) == 0 maka kembali 0 akhir
    jika RD_mode == 0 maka
        p_gagal("'#{nama}' hanya bisa dipakai di dalam mentah { } atau fungsi tak_aman", node[3])
    akhir
    larik args = node[2]
    jika nama == "tulisMemori" maka
        rd_cek_jumlah(node, 3)
        rd_tulis(args[0], args[1], args[2], node[3])
        cg_emit("    xor  eax, eax")
        kembali 1
    akhir
    jika nama == "bebas" maka
        rd_cek_jumlah(node, 1)
        jika rd_penunjuk(rd_jenis(args[0])) == 0 maka p_gagal("bebas() butuh penunjuk", node[3]) akhir
        rd_int(args[0])
        teks lb = "__ra_#{cg_label_baru()}"
        cg_emit("    mov  rdi, rax
    call __rd_bebas
    test eax, eax
    jnz  #{lb}")
        cg_galat_dingin(lb, "Baris #{node[3]}: bebas() menerima penunjuk yang bukan dari alokasi() atau sudah dibebaskan")
        kembali 1
    akhir
    rd_bungkus(node)
    kembali 1
}

// nilai untuk `kembali`: mentah bila fungsinya menyebut `-> tipe eksak`
fungsi cg_nilai_kembali(e) {
    jika rd_eksak(CG_ret) == 0 maka kembali cg_expr(e) akhir
    angka baris = rd_cari_baris(e)
    jika rd_pecahan(CG_ret) == 1 maka
        rd_dbl_dari(e, CG_ret, baris, "nilai kembali")
        cg_emit("    movq rax, xmm0")
        kembali 0
    akhir
    kembali rd_int_dari(e, CG_ret, baris, "nilai kembali")
}

fungsi cg_emit_runtime_rendah() {
    jika RD_ada == 0 maka kembali 0 akhir
    cg_emit_bss_besar("    __rd_daftar: resq 20            ; blok bebas per ukuran 2^k")
    cg_emit_bss_besar("    __rd_p: resq 1")
    cg_emit_bss_besar("    __rd_e: resq 1")
    cg_emit("
; alokasi manual, terpisah dari heap GC. rdi = byte -> rax (nol semua), 0 bila gagal
; kepala blok 16 byte: tanda hidup, lalu nomor ukuran (atau panjang mmap untuk blok besar)
__rd_alokasi:
    lea  rax, [rdi - 1]
    mov  rcx, 0x3FFFFFFFFFFF
    cmp  rax, rcx
    ja   .gagal
    lea  r8, [rdi + 16]
    cmp  r8, 65536
    ja   .besar
    lea  rcx, [r8 - 1]
    bsr  rcx, rcx
    inc  ecx
    mov  eax, 5
    cmp  ecx, eax
    cmovb ecx, eax
    lea  r9, [rel __rd_daftar]
    mov  rdx, qword [r9 + rcx*8]
    test rdx, rdx
    jz   .potong
    mov  rax, qword [rdx + 16]
    mov  qword [r9 + rcx*8], rax
    mov  r8, rcx
    mov  eax, 1
    shl  rax, cl
    lea  rcx, [rax - 16]
    shr  rcx, 3
    lea  rdi, [rdx + 16]
    xor  eax, eax
    rep  stosq
    mov  rcx, r8
    jmp  .kepala
.potong:
    mov  eax, 1
    shl  rax, cl
    mov  rdx, qword [rel __rd_p]
    lea  r8, [rdx + rax]
    cmp  r8, qword [rel __rd_e]
    ja   .isi
    mov  qword [rel __rd_p], r8
.kepala:
    mov  rax, RD_HIDUP
    mov  qword [rdx], rax
    mov  qword [rdx + 8], rcx
    lea  rax, [rdx + 16]
    ret
.isi:
    push rcx
    mov  esi, 1048576
    call __rd_mmap
    pop  rcx
    test rax, rax
    js   .gagal
    mov  qword [rel __rd_p], rax
    add  rax, 1048576
    mov  qword [rel __rd_e], rax
    jmp  .potong
.besar:
    lea  rsi, [r8 + 4095]
    and  rsi, -4096
    push rsi
    call __rd_mmap
    pop  rcx
    mov  rdx, rax
    test rax, rax
    jns  .kepala
.gagal:
    xor  eax, eax
    ret
__rd_mmap:
    xor  edi, edi
    mov  edx, 3
    mov  r10d, 34
    mov  r8, -1
    xor  r9d, r9d
    mov  eax, 9
    syscall
    ret
; rdi = penunjuk -> eax 0 bila beres, 1 bila tidak sah
__rd_bebas:
    xor  eax, eax
    test rdi, rdi
    jz   .sudah
    test dil, 15
    jnz  .salah
    mov  rcx, RD_HIDUP
    cmp  qword [rdi - 16], rcx
    jne  .salah
    mov  qword [rdi - 16], rax
    mov  rcx, qword [rdi - 8]
    sub  rdi, 16
    cmp  rcx, 64
    ja   .lepas
    lea  r9, [rel __rd_daftar]
    mov  rdx, qword [r9 + rcx*8]
    mov  qword [rdi + 16], rdx
    mov  qword [r9 + rcx*8], rdi
.sudah:
    ret
.lepas:
    mov  rsi, rcx
    mov  eax, 11
    syscall
    xor  eax, eax
    ret
.salah:
    mov  eax, 1
    ret
; char* dari C -> teks Loop (kosong bila NULL)
__rd_teks_c:
    xor  eax, eax
    test rdi, rdi
    jz   .tk
    xor  esi, esi
.tc:
    cmp  byte [rdi + rsi], 0
    je   __rd_teks
    inc  rsi
    jmp  .tc
.tk:
    ret
; rdi = alamat, rsi = jumlah byte -> teks Loop, 0 bila jumlahnya tidak sah
__rd_teks:
    xor  eax, eax
    mov  rcx, rsi
    shr  rcx, 46
    jnz  .kt
    lea  rax, [rel __tabel_kar]
    test rsi, rsi
    jz   .kt
    push r12
    push r13
    mov  r12, rdi
    mov  r13, rsi
    lea  rdi, [r13 + 8]
    call __alloc_teks
    mov  rsi, r12
    mov  rdi, rax
    mov  rcx, r13
    call __salin
    mov  byte [rax + r13], 0
    pop  r13
    pop  r12
.kt:
    ret
; rdi = alamat, rsi = jumlah elemen, edx = jenis (1,2,4,8 bilangan; 5,6 pecahan) -> larik Loop
__rd_larik:
    xor  eax, eax
    mov  rcx, rsi
    shr  rcx, 43
    jnz  .lk
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov  r12, rdi
    mov  r13, rsi
    mov  r14d, edx
    lea  rdi, [r13*8 + 24]
    call __alloc
    mov  r15, rax
    mov  qword [rax], TANDA_LARIK
    mov  qword [rax + 8], r13
    mov  qword [rax + 16], r13
    lea  rdi, [rax + 24]
    mov  rcx, r13
    xor  eax, eax
    rep  stosq
    xor  ebx, ebx
.ll:
    cmp  rbx, r13
    jae  .ls
    cmp  r14d, 5
    je   .f32
    cmp  r14d, 6
    je   .f64
    cmp  r14d, 1
    je   .b1
    cmp  r14d, 2
    je   .b2
    cmp  r14d, 4
    je   .b4
    mov  rax, qword [r12 + rbx*8]
    mov  rcx, rax
    add  rax, rax
    jo   .luap
    inc  rax
.simpan:
    mov  qword [r15 + rbx*8 + 24], rax
    inc  rbx
    jmp  .ll
.luap:
    pxor xmm0, xmm0
    cvtsi2sd xmm0, rcx
    jmp  .pecah
.b1:
    movzx eax, byte [r12 + rbx]
    lea  rax, [rax*2 + 1]
    jmp  .simpan
.b2:
    movzx eax, word [r12 + rbx*2]
    lea  rax, [rax*2 + 1]
    jmp  .simpan
.b4:
    mov  eax, dword [r12 + rbx*4]
    lea  rax, [rax*2 + 1]
    jmp  .simpan
.f32:
    cvtss2sd xmm0, dword [r12 + rbx*4]
    jmp  .pecah
.f64:
    movsd xmm0, qword [r12 + rbx*8]
.pecah:
    call __norm_dbl
    jmp  .simpan
.ls:
    mov  rax, r15
    pop  r15
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
.lk:
    ret")
    kembali 0
}

fungsi cg_emit_konstanta() {
    angka n = panjang(CG_kd)
    cg_emit("
__siapkan_konst:")
    jika n > 0 maka
        larik lbl = []
        angka i = 0
        selama i < n {
            lbl = _dorong(lbl, cg_data_string(CG_kd[i]))
            i += 1
        }
        cg_emit_data("    align 8
    __kd_s:")
        i = 0
        selama i < n {
            cg_emit_data("    dq #{lbl[i]}")
            i += 1
        }
        cg_emit("    xor  ebx, ebx
.sk_lp:
    lea  rax, [rel __kd_s]
    mov  rdi, qword [rax + rbx*8]
    call __parse_dbl
    lea  rcx, [rel __kd_b]
    mov  qword [rcx + rbx*8], rax
    mov  rdi, rax
    call __to_dbl
    lea  rcx, [rel __kd_r]
    movsd qword [rcx + rbx*8], xmm0
    inc  ebx")
        cg_emit("    cmp  ebx, #{angkaTeks(n)}")
        cg_emit("    jb   .sk_lp")
    akhir
    cg_emit("    ret")
    cg_emit_bss("    __kd_b: resq #{angkaTeks(n + 1)}")
    cg_emit_bss("    __kd_r: resq #{angkaTeks(n + 1)}")
    kembali 0
}

fungsi generate_nasm(prog) {
    // Reset state
    CG_label        = 0
    CG_data         = []
    CG_bss          = []
    CG_bss_besar    = []
    CG_text         = []
    CG_stack        = 0
    CG_vars         = []
    CG_str_cnt      = 0
    CG_dingin       = []
    CG_tumpuk       = 0
    CG_kd           = []
    CG_ki           = []
    CG_func_end     = ""
    cg_daftar_arity("acakAngka", 2)
    CG_err_target   = "__fatal"
    CG_break_stk    = []
    CG_continue_stk = []

    larik body         = prog[1]
    larik fungsi_nodes = []
    larik top_stmts    = []
    CG_pakai_loaded    = []

    larik simpan_tokens_pre = P_tokens
    angka simpan_pos_pre    = P_pos
    teks  simpan_src_pre    = G_src
    CG_dir_pustaka = cg_cari_pustaka()
    teks  kode_bawaan = bacaFileTeks("#{CG_dir_pustaka}_bawaan.lp")
    G_src = kode_bawaan
    larik bawaan_prog = parse_program(tokenisasi(kode_bawaan))
    larik bawaan_body = bawaan_prog[1]
    G_src    = simpan_src_pre
    P_tokens = simpan_tokens_pre
    P_pos    = simpan_pos_pre

    angka bn0 = 0
    selama bn0 < panjang(CG_known_funcs) {
        petaIsi(PT_bawaan, CG_known_funcs[bn0], 1)
        bn0 += 1
    }
    bn0 = 0
    selama bn0 < panjang(bawaan_body) {
        jika bawaan_body[bn0][0] == "FUNGSI" maka
            petaIsi(PT_bawaan, bawaan_body[bn0][1], 1)
        akhir
        bn0 += 1
    }
    cg_catat_dalam(bawaan_body)

    CG_nama_pengguna = []
    CG_nama_modul = []
    angka up = 0
    selama up < panjang(body) {
        jika body[up][0] == "FUNGSI" maka
            CG_nama_pengguna = _dorong(CG_nama_pengguna, body[up][1])
        akhir
        up += 1
    }

    cg_tolak_rendah(body)
    jika cg_butuh_net(body) == 1 maka
        larik po0 = cg_muat_modul("_net", "", 0, fungsi_nodes, top_stmts, 2)
        fungsi_nodes = po0[0]
        top_stmts    = po0[1]
    akhir
    larik pasangan_awal = cg_proses_body(body, fungsi_nodes, top_stmts, "", 0)
    fungsi_nodes = pasangan_awal[0]
    top_stmts    = pasangan_awal[1]
    // semua modul sudah dimuat, jadi daftar bagian dalam pustaka sudah lengkap
    jika CG_dir_program != CG_dir_pustaka maka
        cg_tolak_dalam(body)
        teks src_utama = G_src
        untuk mp dalam CG_modul_pengguna {
            G_src = mp[1]
            cg_tolak_dalam(mp[0])
        }
        G_src = src_utama
    akhir

    angka pi = 0
    selama pi < panjang(bawaan_body) {
        jika bawaan_body[pi][0] == "FUNGSI" dan cg_fungsi_dikenal(bawaan_body[pi][1]) == 0 maka
            jika bawaan_body[pi][1] == "gabung" maka CG_gabung_bawaan = 1 akhir
            jika bawaan_body[pi][1] == "prima" maka CG_prima_bawaan = 1 akhir
            jika bawaan_body[pi][1] == "akarKuadrat" maka CG_akar_bawaan = 1 akhir
            fungsi_nodes = _dorong(fungsi_nodes, bawaan_body[pi])
            CG_known_funcs = _dorong(CG_known_funcs, bawaan_body[pi][1])
            cg_daftar_arity(bawaan_body[pi][1], panjang(bawaan_body[pi][2]))
            jika panjang(bawaan_body[pi]) > 5 maka rs_daftar(bawaan_body[pi][1], bawaan_body[pi][2], bawaan_body[pi][5], bawaan_body[pi][6], "", "") akhir
        akhir
        pi += 1
    }

    cg_izin_periksa(fungsi_nodes)
    angka _galat = kt_periksa(fungsi_nodes, top_stmts, CG_tampil_kontrak)
    jika _galat > 0 maka cg_gagal() akhir
    tg_cek(fungsi_nodes, top_stmts)
    fungsi_nodes = cg_saring_fungsi(fungsi_nodes, top_stmts)
    jika cg_ada_nama(fungsi_nodes, "_saluranUntuk") maka
        top_stmts = ps_untuk_saluran(top_stmts)
        angka fu = 0
        selama fu < panjang(fungsi_nodes) {
            larik fnd = fungsi_nodes[fu]
            jika cg_strict(fnd[1]) == 1 maka
                fnd[3] = ps_untuk_saluran(fnd[3])
                fungsi_nodes[fu] = fnd
            akhir
            fu += 1
        }
    akhir
    cg_optimasi_dorong(fungsi_nodes, top_stmts)
    cg_siapkan_global(fungsi_nodes, top_stmts)
    nm_siapkan(fungsi_nodes, top_stmts)

    cg_emit("global _start

_start:")
    // sp sungguhan disalin ke register yang menjadi rsp
    jika CG_arm64 == 1 maka cg_emit("    a64 0x910003F4") akhir
    // "; bila X" = baris ini hanya ikut kalau X ikut (lihat rk_pangkas)
    cg_emit("    mov  qword [rel __stack_top], rsp   ; bila __gc
    mov  r15, qword [rsp]      ; argc mentah dari OS
    lea  r14, [rsp + 8]        ; alamat argv[0] mentah dari OS
    push rbp
    mov  rbp, rsp")
    angka pos_bingkai = panjang(CG_text)
    cg_emit("")
    cg_emit("    call __siapkan_heap   ; bila __gc_cur_p __heap_ptr __heap_awal
    call __siapkan_konst   ; bila __kd_b __kd_r
    call __bangun_argv   ; bila __argv_arr __envp")
    jika CG_kotak != "" maka cg_kotak_pasang() akhir
    // tumpukan hanya bisa habis lewat fungsi, atau larik bersarang yang dicetak
    jika panjang(CG_nama_modul) > 0 maka cg_emit("    call __siapkan_jaga") selain cg_emit("    call __siapkan_jaga   ; bila __ke_teks_larik") akhir
    angka pos_nol = panjang(CG_text)
    cg_emit("")
    angka arg_v = cg_var_baru("argumen")
    jika petaAda(PT_sebut, "argumen") maka
        cg_emit("    mov  rax, qword [rel __argv_arr]")
        cg_simpan_ke(arg_v, "argumen")
    akhir

    angka j = 0
    selama j < panjang(top_stmts) {
        cg_stmt(top_stmts[j])
        j += 1
    }

    cg_emit("
    xor  rdi, rdi
    AKHIR_C
    mov  rax, 60
    syscall
    ud2")
    cg_tuang_dingin()
    CG_text[pos_bingkai] = "    sub  rsp, " + angkaTeks(CG_stack)
    CG_text[pos_nol] = cg_kode_nol()

    angka k = 0
    selama k < panjang(fungsi_nodes) {
        cg_fungsi(fungsi_nodes[k])
        k += 1
    }

    nm_tulis_semua()
    nm_runtime()
    cg_emit_runtime()
    cg_emit_runtime_baru()
    cg_emit_runtime_angka()
    cg_emit_runtime_tipe()
    cg_emit_runtime_rendah()
    cg_emit_konstanta()
    cg_emit("__teks_akhir:
    ud2")

    larik out = []
    out = _dorong(out, "; Loop Compiler - NASM x86-64 Linux")
    out = _dorong(out, "; Dihasilkan oleh compiler.lp")
    out = _dorong(out, "%use smartalign")
    out = _dorong(out, "alignmode p6, 64")
    out = _dorong(out, "%define GC_AMBANG 4194304          ; byte baru sebelum GC berikutnya (minimal)")
    out = _dorong(out, "%define GC_REMAH 200               ; celah yang lebih kecil dari ini tidak dipakai lagi")
    out = _dorong(out, "%define GC_POTONG (GC_AMBANG / 64)  ; besar potongan heap untuk alokasi cepat")
    out = _dorong(out, "%define GC_RAYA 32768               ; batas celah yang sangat besar")
    out = _dorong(out, "%define GC_BESAR 1024              ; mulai ukuran ini dialokasikan sendiri")
    out = _dorong(out, "%define TANDA_LARIK   -0x7E01FE02   ; byte 0xFE/0xFF: tidak pernah muncul di teks UTF-8")
    out = _dorong(out, "%define TANDA_PECAHAN -0x7D01FE02")
    out = _dorong(out, "%define RD_HIDUP 0x4C4F4F505244     ; tanda blok alokasi() yang masih dipakai")
    out = cg_makro(out)
    jika panjang(RD_luar) > 0 maka
        out = _dorong(out, "%define ADA_C                       ; ditautkan dengan: " + gabungTeks(RD_taut, " "))
        angka lu = 0
        selama lu < panjang(RD_luar) {
            out = _dorong(out, "extern #{RD_luar[lu]}")
            lu += 1
        }
        jika cg_ud_ada(RD_luar, "fflush") == 0 maka out = _dorong(out, "extern fflush:weak") akhir
    akhir
    out = _dorong(out, "")
    out = _dorong(out, "section .data")
    angka di = 0
    selama di < panjang(CG_data) {
        out = _dorong(out, CG_data[di])
        di += 1
    }
    out = _dorong(out, "")
    out = _dorong(out, "section .bss")
    out = _dorong(out, "    alignb 8")
    out = _dorong(out, "__roots_awal:")
    angka bi = 0
    selama bi < panjang(CG_bss) {
        out = _dorong(out, CG_bss[bi])
        bi += 1
    }
    out = _dorong(out, "__roots_akhir:")
    angka bj = 0
    selama bj < panjang(CG_bss_besar) {
        out = _dorong(out, CG_bss_besar[bj])
        bj += 1
    }
    out = _dorong(out, "")
    out = _dorong(out, "section .text")
    angka ti = 0
    selama ti < panjang(CG_text) {
        out = _dorong(out, CG_text[ti])
        ti += 1
    }

    out = _dorong(out, "section .note.GNU-stack noalloc noexec nowrite progbits")

    kembali rk_pangkas(gabungTeks(out, "\n"))
}

fungsi kutip_shell(t) {
    kembali "'" + ganti(t, "'", "'\\''") + "'"
}

fungsi utama_galat(pesan) {
    tulisError(pesan)
    _sistemKeluar(1)
}

// kontrak: syarat dan janji setiap fungsi, diperiksa saat kompilasi
//
// Ditulis di awal fungsi:
//   syarat nomor < panjang(data)         harus benar saat fungsi dipanggil
//   janji hasil == data[nomor]           harus benar saat fungsi kembali
// Fungsi tanpa kontrak tertulis tetap punya kontrak dari isinya: data[nomor] berarti nomor harus ada di data.
//
// Pemeriksa menjalankan program secara kira-kira: setiap variabel diwakili jangkauan nilainya, dan setiap
// fungsi diikuti dengan argumen dari pemanggilnya. Program hanya ditolak bila suatu baris pasti gagal setiap
// kali dijalankan. Yang belum bisa dibuktikan tetap diperiksa saat program jalan.
//
// Nilai kira-kira: [jenis, paling kecil, paling besar, isi]
//   0 apa saja   1 bilangan bulat   2 bilangan   3 bool (0 atau 1)   4 kosong   5 teks
//   6 larik; jangkauannya adalah panjangnya, dan isi = nilai kira-kira gabungan semua elemennya
angka KT_INF    = 1000000000000000000
larik KT_nama   = []            // variabel yang nilainya diketahui, sejajar dengan KT_nilai
larik KT_nilai  = []            // "i<a" = [1, k, k] berarti i < panjang(a) - k, "n=a" berarti n = panjang(a)
angka KT_mati   = 0             // 1 bila baris ini tidak mungkin tercapai
angka KT_diam   = 0             // lebih dari 0: jangan melapor
angka KT_lapor_n = 0            // berapa kali kt_lapor dipanggil
angka KT_putar  = 1000          // tingkat terluar yang didatangi lagi oleh rekursi
angka KT_kena   = 0             // 1 bila fungsi yang baru diikuti berhenti karena kesalahan yang sudah dicatat
angka KT_tahan  = 0             // 1 selama memeriksa fungsi yang dipanggil dari dalam coba
milik KT_dicoba = petaBaru()    // fungsi yang dipanggil dari dalam coba, langsung atau tidak
angka KT_sisa   = 0             // sisa jatah kerja, supaya kompilasi tetap cepat
milik KT_fn     = petaBaru()    // nama fungsi -> node
milik KT_tetap  = petaBaru()    // variabel global yang hanya diisi sekali -> nilainya
milik KT_isian  = petaBaru()    // nama -> berapa kali diisi di seluruh program
milik KT_luar   = petaBaru()    // nama yang diisi dari dalam fungsi tanpa deklarasi
milik KT_global = petaBaru()    // nama yang diisi di luar fungsi
milik KT_aktif  = petaBaru()    // fungsi yang sedang diikuti
milik KT_memo   = petaBaru()    // "nama|argumen" -> [hasil, bisa berhenti di tengah]
larik KT_bingkai = []           // [nama, parameter, syarat yang belum pasti, asal variabel, argumen, baris, bisa berhenti]
milik KT_balik  = kosong        // gabungan nilai kembalian
milik KT_henti  = kosong        // keadaan saat hentikan
milik KT_lanjut = kosong        // keadaan saat lewati
larik KT_tepi   = []            // [tingkat bingkai, banyaknya syarat] selama putaran pertama atau terakhir diperiksa
larik KT_salah  = []            // [baris, pesan, jejak]
larik KT_ingat  = []            // sama, untuk yang hanya diperingatkan
larik KT_kini   = [0, 0]        // [baris, pernyataan] yang sedang diikuti
angka KT_catat  = 0             // 1 selama menghitung akses yang terbukti
larik KT_akses  = [0, []]       // [terbukti, baris yang masih diperiksa saat jalan]
angka KT_atas   = 0             // 1 selama mengikuti baris di luar fungsi, tanpa perulangan dan syarat

// bagian parser

fungsi kt_kepala() {
    // 1 bila token sekarang memulai baris kontrak
    jika p_tipe() != "IDENTIFIKASI" maka kembali 0 akhir
    jika p_val() != "syarat" dan p_val() != "janji" maka kembali 0 akhir
    teks n = p_peek_tipe()
    jika n == "ASSIGN" atau n == "PLUSEQ" atau n == "MINUSEQ" atau n == "STAREQ" atau n == "SLASHEQ" maka kembali 0 akhir
    jika n == "DOT" atau n == "LBRACKET" atau n == "RBRACE" atau n == "PIPA" maka kembali 0 akhir
    kembali 1
}

fungsi kt_pecah(e, h) {
    // a dan b dan c -> [a, b, c]
    jika e[0] == "BINOP" maka
        jika e[1] == "dan" maka kembali kt_pecah(e[3], kt_pecah(e[2], h)) akhir
    akhir
    kembali _dorong(h, e)
}

fungsi kt_badan(nama, params) {
    // isi fungsi { ... } dengan kontraknya sudah menjadi pemeriksaan biasa
    p_makan("LBRACE")
    larik syarat_ = []
    larik janji_ = []
    selama kt_kepala() == 1 {
        teks kata = p_val()
        angka bl = p_baris()
        p_maju()
        larik e = parse_expr()
        teks pesan = ""
        jika p_tipe() == "COMMA" maka
            p_maju()
            pesan = p_val()
            p_makan("STR")
        akhir
        untuk bagian dalam kt_pecah(e, []) {
            jika kata == "syarat" maka syarat_ = _dorong(syarat_, [bagian, pesan, bl]) selain janji_ = _dorong(janji_, [bagian, pesan, bl]) akhir
        }
    }
    larik isi = []
    selama p_tipe() != "RBRACE" dan p_tipe() != "EOF" { isi = _dorong(isi, parse_stmt()) }
    p_makan("RBRACE")
    jika panjang(syarat_) == 0 dan panjang(janji_) == 0 maka kembali isi akhir

    larik h = []
    untuk s dalam syarat_ { h = _dorong(h, kt_uji(nama, "syarat", s[0], s[0], s[1], s[2])) }
    jika panjang(janji_) > 0 maka
        jika cg_ud_ada(params, "hasil") == 1 maka p_gagal("parameter #{nama}() tidak boleh bernama hasil, karena janji memakai nama itu", janji_[0][2]) akhir
        // janji membandingkan dengan argumen semula, walau parameternya diubah di tengah fungsi
        larik ganti_ = [["hasil", "__hasil"]]
        larik uji = []
        untuk p dalam params {
            jika kt_sebut_janji(janji_, p) == 1 dan kt_mengisi(isi, p) == 1 maka
                h = _dorong(h, ["ASSIGN", "__awal_#{p}", ["VAR", p, janji_[0][2], 0], janji_[0][2]])
                ganti_ = _dorong(ganti_, [p, "__awal_#{p}"])
            akhir
        }
        untuk j dalam janji_ { uji = _dorong(uji, kt_uji(nama, "janji", kt_ganti(j[0], ganti_), j[0], j[1], j[2])) }
        isi = kt_pasang_janji(isi, uji)
        jika an_putus(isi) == 0 maka isi = kt_pasang_janji(_dorong(isi, ["KEMBALI", ["NULL"], janji_[0][2]]), uji) akhir
    akhir
    untuk st dalam isi { h = _dorong(h, st) }
    kembali h
}

fungsi kt_uji(nama, kata, kond, asli, pesan, bl) {
    // jika tidak <kond> maka lempar pesan akhir; dua isi terakhir menandai ini kontrak
    larik t = []
    teks awal = "Baris #{bl}: #{kata} #{nama}() dilanggar: "
    jika pesan != "" maka awal = awal + pesan selain awal = awal + kt_teks(asli) akhir
    t = _dorong(t, ["LIT", awal])
    // sertakan nilai yang dibandingkan
    jika kond[0] == "BINOP" maka
        jika kond[1] == "<" atau kond[1] == "<=" atau kond[1] == ">" atau kond[1] == ">=" maka
            teks sela = " ("
            angka k = 2
            selama k < 4 {
                jika kond[k][0] != "NUM" dan kond[k][0] != "DNUM" dan kond[k][0] != "UNIOP" maka
                    t = _dorong(t, ["LIT", sela + kt_teks(asli[k]) + " = "])
                    t = _dorong(t, ["EXPR", kond[k]])
                    sela = ", "
                akhir
                k += 1
            }
            jika sela == ", " maka t = _dorong(t, ["LIT", ")"]) akhir
        akhir
    akhir
    kembali ["JIKA", ["UNIOP", "tidak", kond], [["PANGGIL", "lempar", [["STRINTERP", t]], bl]], [], bl, kata, asli, pesan]
}

fungsi kt_sebut_janji(janji_, p) {
    untuk j dalam janji_ {
        jika cg_ud_ada(kt_variabel(j[0], []), p) == 1 maka kembali 1 akhir
    }
    kembali 0
}

fungsi kt_ganti(node, daftar) {
    // salinan node dengan nama variabel diganti
    jika tipe(node) != "larik" maka kembali node akhir
    larik h = []
    untuk x dalam node { h = _dorong(h, kt_ganti(x, daftar)) }
    jika panjang(h) > 1 maka
        jika tipe(h[0]) == "teks" maka
            jika h[0] == "VAR" maka
                untuk d dalam daftar {
                    jika h[1] == d[0] maka
                        h[1] = d[1]
                        kembali h
                    akhir
                }
            akhir
        akhir
    akhir
    kembali h
}

fungsi kt_mengisi(node, nama) {
    jika tipe(node) != "larik" maka kembali 0 akhir
    jika panjang(node) == 0 maka kembali 0 akhir
    jika tipe(node[0]) == "teks" maka
        jika node[0] == "ASSIGN" atau node[0] == "COMPOUND" atau node[0] == "UNTUK" maka
            jika node[1] == nama maka kembali 1 akhir
        akhir
    akhir
    untuk x dalam node {
        jika kt_mengisi(x, nama) == 1 maka kembali 1 akhir
    }
    kembali 0
}

fungsi kt_pasang_janji(daftar, uji) {
    // setiap kembali x menjadi: __hasil = x, uji janjinya, kembali __hasil
    larik h = []
    untuk st dalam daftar {
        jika st[0] == "KEMBALI" dan panjang(st) == 3 maka
            h = _dorong(h, ["ASSIGN", "__hasil", st[1], st[2]])
            untuk u dalam uji { h = _dorong(h, u) }
            h = _dorong(h, ["KEMBALI", ["VAR", "__hasil", st[2], 0], st[2], 1])
        selain
            h = _dorong(h, kt_janji_dalam(st, uji))
        akhir
    }
    kembali h
}

fungsi kt_janji_dalam(st, uji) {
    teks t = st[0]
    jika t == "JIKA" maka
        jika panjang(st) > 5 maka kembali st akhir
        kembali ["JIKA", st[1], kt_pasang_janji(st[2], uji), kt_pasang_janji(st[3], uji), st[4]]
    akhir
    jika t == "SELAMA" atau t == "ULANG" maka kembali [t, st[1], kt_pasang_janji(st[2], uji), st[3]] akhir
    jika t == "UNTUK" maka kembali [t, st[1], st[2], kt_pasang_janji(st[3], uji), st[4]] akhir
    jika t == "COBA" maka kembali [t, kt_pasang_janji(st[1], uji), kt_pasang_janji(st[2], uji), st[3]] akhir
    jika t == "PILIH" maka
        larik ks = []
        untuk k dalam st[2] { ks = _dorong(ks, [k[0], kt_satu(k[1], uji)]) }
        milik bawaan = st[3]
        jika tipe(bawaan) == "larik" maka bawaan = kt_satu(bawaan, uji) akhir
        kembali ["PILIH", st[1], ks, bawaan, st[4]]
    akhir
    kembali st
}

fungsi kt_satu(st, uji) {
    larik d = kt_pasang_janji([st], uji)
    jika panjang(d) == 1 maka kembali d[0] akhir
    kembali ["JIKA", ["BOOL", 1], d, [], 0]
}

// ekspresi sebagai teks, untuk pesan dan --kontrak

fungsi kt_teks(e) {
    teks t = e[0]
    jika t == "NUM" maka kembali "" + e[1] akhir
    jika t == "DNUM" maka kembali e[1] akhir
    jika t == "STR" maka kembali "\"" + e[1] + "\"" akhir
    jika t == "VAR" maka
        jika mulaiDengan(e[1], "__awal_") maka kembali iris(e[1], 7, panjang(e[1])) akhir
        jika e[1] == "__hasil" maka kembali "hasil" akhir
        kembali e[1]
    akhir
    jika t == "NULL" maka kembali "kosong" akhir
    jika t == "BOOL" maka
        jika e[1] == 1 maka kembali "benar" akhir
        kembali "salah"
    akhir
    jika t == "UNIOP" maka
        jika e[1] == "tidak" maka kembali "tidak " + kt_teks_dalam(e[2]) akhir
        kembali e[1] + kt_teks_dalam(e[2])
    akhir
    jika t == "BINOP" maka kembali kt_teks_sisi(e[2], e[1]) + " " + e[1] + " " + kt_teks_sisi(e[3], e[1]) akhir
    jika t == "INDEX" maka kembali kt_teks_dalam(e[1]) + "[" + kt_teks(e[2]) + "]" akhir
    jika t == "ARRAY" maka kembali "[" + kt_teks_daftar(e[1]) + "]" akhir
    jika t == "PANGGIL" maka kembali e[1] + "(" + kt_teks_daftar(e[2]) + ")" akhir
    kembali "..."
}

fungsi kt_teks_daftar(d) {
    teks h = ""
    untuk x dalam d {
        jika h != "" maka h = h + ", " akhir
        h = h + kt_teks(x)
    }
    kembali h
}

fungsi kt_teks_dalam(e) {
    jika e[0] == "BINOP" maka kembali "(" + kt_teks(e) + ")" akhir
    kembali kt_teks(e)
}

fungsi kt_derajat(op) {
    jika op == "dan" atau op == "atau" maka kembali 1 akhir
    jika op == "+" atau op == "-" maka kembali 3 akhir
    jika op == "*" atau op == "/" atau op == "%" maka kembali 4 akhir
    kembali 2
}

fungsi kt_teks_sisi(e, op) {
    jika e[0] == "BINOP" maka
        jika kt_derajat(e[1]) <= kt_derajat(op) maka kembali "(" + kt_teks(e) + ")" akhir
    akhir
    kembali kt_teks(e)
}

// keadaan: variabel yang nilainya diketahui

fungsi kt_jepit(x) {
    jika x > KT_INF maka kembali KT_INF akhir
    jika x < 0 - KT_INF maka kembali 0 - KT_INF akhir
    kembali x
}

fungsi kt_apa() { kembali [0, 0 - KT_INF, KT_INF, 0] }

fungsi kt_angka(j, a, b) { kembali [j, kt_jepit(a), kt_jepit(b), 0] }

fungsi kt_pos(nama) {
    angka i = panjang(KT_nama) - 1
    selama i >= 0 {
        jika KT_nama[i] == nama maka kembali i akhir
        i -= 1
    }
    kembali -1
}

fungsi kt_goyah(nama) {
    // variabel global yang bisa diubah pemanggilan fungsi mana pun: nilainya tidak pernah diikuti
    kembali cg_ya(petaAda(KT_luar, nama) dan petaAda(KT_global, nama))
}

fungsi kt_taruh(nama, v) {
    angka i = kt_pos(nama)
    jika i >= 0 maka
        KT_nilai[i] = v
        kembali 0
    akhir
    KT_nama = tambah(KT_nama, nama)
    KT_nilai = tambah(KT_nilai, v)
    kembali 0
}

fungsi kt_potret() {
    angka n = panjang(KT_nama) - 1
    kembali [irisLarik(KT_nama, 0, n), irisLarik(KT_nilai, 0, n), KT_mati]
}

fungsi kt_pulih(s) {
    larik b = []
    untuk x dalam s[1] { b = _dorong(b, x) }
    KT_nama = s[0]
    KT_nilai = b
    KT_mati = s[2]
    kembali 0
}

fungsi kt_gabung(a, b) {
    // nilai kira-kira yang mencakup keduanya
    angka j = a[0]
    jika j != b[0] maka
        jika j > 2 atau b[0] > 2 atau j == 0 atau b[0] == 0 maka kembali kt_apa() akhir
        j = 2
    akhir
    angka lo = a[1]
    angka hi = a[2]
    jika b[1] < lo maka lo = b[1] akhir
    jika b[2] > hi maka hi = b[2] akhir
    milik isi = 0
    jika j == 6 maka
        jika tipe(a[3]) == "larik" dan tipe(b[3]) == "larik" maka isi = kt_gabung(a[3], b[3]) akhir
        jika a[2] == 0 maka isi = b[3] akhir
        jika b[2] == 0 maka isi = a[3] akhir
    akhir
    kembali [j, lo, hi, isi]
}

fungsi kt_temu(a, b) {
    // keadaan sesudah dua jalan bertemu
    jika a == kosong maka kembali b akhir
    jika b == kosong maka kembali a akhir
    jika a[2] == 1 maka kembali b akhir
    jika b[2] == 1 maka kembali a akhir
    larik n = []
    larik v = []
    angka i = 0
    selama i < panjang(a[0]) {
        angka k = rt_posisi(b[0], a[0][i])
        jika k >= 0 maka
            larik x = kt_gabung(a[1][i], b[1][k])
            jika x[0] != 0 maka
                n = _dorong(n, a[0][i])
                v = _dorong(v, x)
            akhir
        akhir
        i += 1
    }
    kembali [n, v, 0]
}

fungsi kt_lepas(nama, tumbuh, turun) {
    // nama diisi: hubungan yang menyebutnya tidak berlaku lagi. Larik yang hanya tumbuh dan angka yang hanya
    // turun tidak merusak i < panjang(a)
    larik n = []
    larik v = []
    angka i = 0
    selama i < panjang(KT_nama) {
        teks s = KT_nama[i]
        angka buang = 0
        angka p = cariTeks(s, "<")
        angka sama = 0
        jika p < 0 maka
            p = cariTeks(s, "=")
            sama = 1
        akhir
        jika p > 0 maka
            jika potong(s, 0, p) == nama dan (turun == 0 atau sama == 1) maka buang = 1 akhir
            jika iris(s, p + 1, panjang(s)) == nama dan (tumbuh == 0 atau sama == 1) maka buang = 1 akhir
        akhir
        jika buang == 0 maka
            n = _dorong(n, s)
            v = _dorong(v, KT_nilai[i])
        akhir
        i += 1
    }
    KT_nama = n
    KT_nilai = v
    kembali 0
}

fungsi kt_lupa_isi() {
    // elemen larik mungkin diganti lewat nama lain: isinya tidak diketahui lagi, panjangnya tetap
    angka i = 0
    selama i < panjang(KT_nilai) {
        larik v = KT_nilai[i]
        jika v[0] == 6 maka KT_nilai[i] = [6, v[1], v[2], 0] akhir
        i += 1
    }
    kembali 0
}

// melaporkan

fungsi kt_variabel(e, h) {
    // nama variabel yang disebut ekspresi
    jika tipe(e) != "larik" maka kembali h akhir
    jika panjang(e) > 1 maka
        jika tipe(e[0]) == "teks" maka
            jika e[0] == "VAR" maka
                jika cg_ud_ada(h, e[1]) == 0 maka h = _dorong(h, e[1]) akhir
                kembali h
            akhir
        akhir
    akhir
    untuk x dalam e { h = kt_variabel(x, h) }
    kembali h
}

fungsi kt_asal(node, h) {
    // nama -> variabel yang ikut menentukan isinya
    jika tipe(node) != "larik" maka kembali h akhir
    jika panjang(node) > 2 maka
        jika tipe(node[0]) == "teks" maka
            milik e = kosong
            jika node[0] == "ASSIGN" atau node[0] == "UNTUK" maka e = node[2] akhir
            jika node[0] == "COMPOUND" maka e = node[3] akhir
            jika e != kosong maka petaIsi(h, node[1], kt_variabel(e, petaAmbil(h, node[1], []))) akhir
        akhir
    akhir
    untuk x dalam node { kt_asal(x, h) }
    kembali h
}

fungsi kt_akar(daftar, asal) {
    // daftar ditambah semua variabel yang ikut menentukannya
    larik h = []
    untuk x dalam daftar { h = _dorong(h, x) }
    angka i = 0
    selama i < panjang(h) {
        untuk y dalam petaAmbil(asal, h[i], []) {
            jika cg_ud_ada(h, y) == 0 maka h = _dorong(h, y) akhir
        }
        i += 1
    }
    kembali h
}

fungsi kt_lapor(pesan, terkait, bl) {
    // baris bl pasti gagal bila tercapai. Baris sesudahnya berarti tidak pernah tercapai
    KT_lapor_n += 1
    angka n = panjang(KT_bingkai)
    angka gantung = 0
    larik v = kt_variabel(terkait, [])
    angka i = n - 1
    selama i >= 0 {
        larik b = KT_bingkai[i]
        v = kt_akar(v, b[3])
        angka batas = 0
        jika panjang(KT_tepi) > 0 maka
            // di putaran tepi, yang bergantung syarat apa pun tidak dilaporkan
            jika i == KT_tepi[0] maka batas = KT_tepi[1] akhir
            jika i >= KT_tepi[0] dan panjang(b[2]) > batas maka
                KT_mati = 1
                kembali 0
            akhir
        akhir
        untuk s dalam b[2] {
            untuk x dalam kt_akar(kt_variabel(s, []), b[3]) {
                jika cg_ud_ada(v, x) == 1 maka gantung = 1 akhir
            }
        }
        jika i > 0 maka
            larik atas = []
            angka p = 0
            selama p < panjang(b[1]) {
                jika cg_ud_ada(v, b[1][p]) == 1 maka atas = kt_variabel(b[4][p], atas) akhir
                p += 1
            }
            v = atas
        akhir
        i -= 1
    }
    // di tingkat teratas pemeriksaan diteruskan, supaya semua kesalahan terlihat sekaligus
    jika n > 1 atau panjang(KT_tepi) > 0 maka KT_mati = 1 akhir
    KT_kena = 1
    jika KT_diam > 0 atau KT_tahan == 1 maka kembali 0 akhir
    jika gantung == 1 dan n > 1 maka kembali 0 akhir
    // tempat kejadian: baris di program utama, lalu jejak ke dalam
    larik jejak = []
    angka utama_ = bl
    jika n > 1 maka utama_ = KT_bingkai[1][5] akhir
    i = 1
    selama i < n {
        angka di_ = bl
        jika i + 1 < n maka di_ = KT_bingkai[i + 1][5] akhir
        jejak = _dorong(jejak, [KT_bingkai[i][0], di_])
        i += 1
    }
    larik baru = [utama_, pesan, jejak]
    larik tujuan = KT_salah
    jika gantung == 1 maka tujuan = KT_ingat akhir
    untuk s2 dalam tujuan {
        jika s2[0] == utama_ dan s2[1] == pesan maka kembali 0 akhir
    }
    jika gantung == 1 maka KT_ingat = tambah(KT_ingat, baru) selain KT_salah = tambah(KT_salah, baru) akhir
    kembali 0
}

fungsi kt_ragu(kond) {
    // mulai dari sini, tercapainya sebuah baris bergantung pada kond
    angka i = panjang(KT_bingkai) - 1
    larik b = KT_bingkai[i]
    KT_bingkai[i] = [b[0], b[1], tambah(b[2], kond), b[3], b[4], b[5], b[6]]
    kembali 0
}

fungsi kt_ragu_batal(n) {
    // kembali ke n syarat pertama
    angka i = panjang(KT_bingkai) - 1
    larik b = KT_bingkai[i]
    larik s = []
    untuk x dalam b[2] {
        jika panjang(s) < n maka s = _dorong(s, x) akhir
    }
    KT_bingkai[i] = [b[0], b[1], s, b[3], b[4], b[5], b[6]]
    kembali 0
}

fungsi kt_banyak_ragu() { kembali panjang(KT_bingkai[panjang(KT_bingkai) - 1][2]) }

fungsi kt_bisa_berhenti() {
    angka i = panjang(KT_bingkai) - 1
    larik b = KT_bingkai[i]
    KT_bingkai[i] = [b[0], b[1], b[2], b[3], b[4], b[5], 1]
    kembali 0
}

fungsi kt_sebut_angka(v) {
    jika v[1] == v[2] maka kembali "" + v[1] akhir
    jika v[1] > 0 - KT_INF dan v[2] < KT_INF maka kembali "" + v[1] + " sampai " + v[2] akhir
    jika v[1] > 0 - KT_INF maka kembali "" + v[1] + " atau lebih" akhir
    kembali "" + v[2] + " atau kurang"
}

// ekspresi

fungsi kt_benar(v) {
    // 1 pasti benar, 0 pasti salah, 2 belum tentu
    jika v[0] == 3 dan v[1] == v[2] maka kembali v[1] akhir
    kembali 2
}

fungsi kt_bool(a, b) { kembali [3, a, b, 0] }

fungsi kt_nilai(e) {
    KT_sisa -= 1
    jika KT_mati == 1 atau KT_sisa < 0 maka kembali kt_apa() akhir
    teks t = e[0]
    jika t == "NUM" maka kembali kt_angka(1, e[1], e[1]) akhir
    jika t == "DNUM" maka
        angka d = keAngka(e[1])
        jika lantai(d) == d maka kembali kt_angka(1, d, d) akhir
        kembali kt_angka(2, d, d)
    akhir
    jika t == "STR" maka kembali [5, 0, 0, 0] akhir
    jika t == "BOOL" maka kembali kt_bool(e[1], e[1]) akhir
    jika t == "NULL" maka kembali [4, 0, 0, 0] akhir
    jika t == "VAR" maka
        angka i = kt_pos(e[1])
        jika i >= 0 maka kembali KT_nilai[i] akhir
        kembali petaAmbil(KT_tetap, e[1], [0, 0 - KT_INF, KT_INF, 0])
    akhir
    jika t == "INDEX" maka kembali kt_indeks(e[1], e[2], e[3]) akhir
    jika t == "BINOP" maka kembali kt_binop(e) akhir
    jika t == "UNIOP" maka
        larik u = kt_nilai(e[2])
        jika e[1] == "-" maka
            jika u[0] == 1 atau u[0] == 2 maka kembali kt_angka(u[0], 0 - u[2], 0 - u[1]) akhir
            kembali kt_apa()
        akhir
        angka k = kt_benar(u)
        jika k == 2 maka kembali kt_bool(0, 1) akhir
        kembali kt_bool(1 - k, 1 - k)
    akhir
    jika t == "ARRAY" maka
        angka n = panjang(e[1])
        milik isi = 0
        angka pertama = 1
        untuk x dalam e[1] {
            larik vx = kt_nilai(x)
            jika pertama == 1 maka isi = vx selain isi = kt_gabung(isi, vx) akhir
            pertama = 0
        }
        kembali [6, n, n, isi]
    akhir
    jika t == "STRINTERP" maka
        untuk b dalam e[1] {
            jika b[0] == "EXPR" maka kt_nilai(b[1]) akhir
        }
        kembali [5, 0, 0, 0]
    akhir
    jika t == "PANGGIL" maka kembali kt_panggil(e[1], e[2], e[3]) akhir
    kembali kt_apa()
}

fungsi kt_indeks(basis, idx, bl) {
    larik b = kt_nilai(basis)
    larik i = kt_nilai(idx)
    jika KT_mati == 1 maka kembali kt_apa() akhir
    teks nb = kt_teks(basis)
    jika b[0] != 0 dan b[0] != 6 maka
        kt_lapor("#{nb} isinya " + kt_nama_jenis(b[0]) + ", bukan larik, jadi tidak bisa diambil per nomor", [basis], bl)
        kembali kt_apa()
    akhir
    jika i[0] != 1 dan i[0] != 2 maka
        angka dalam_ = 0
        jika i[0] == 0 dan i[1] > -1 dan basis[0] == "VAR" maka dalam_ = kt_di_bawah(idx, basis[1]) akhir
        kt_hitung_akses(dalam_, bl)
        kembali kt_elemen(b)
    akhir
    teks apa = kt_teks(idx)
    teks ket = ""
    jika idx[0] != "NUM" dan idx[0] != "UNIOP" maka ket = " (#{apa})" akhir
    jika i[2] <= -1 maka
        kt_lapor("nomor untuk #{nb} harus 0 atau lebih, tapi diminta nomor " + kt_sebut_angka(i) + ket, [basis, idx], bl)
        kembali kt_apa()
    akhir
    jika b[0] == 6 dan i[1] >= b[2] maka
        teks isi_ = "#{nb} cuma berisi #{b[2]} (nomor 0 sampai #{b[2] - 1})"
        jika b[1] != b[2] maka isi_ = "#{nb} paling banyak berisi #{b[2]} (nomor 0 sampai #{b[2] - 1})" akhir
        jika b[2] == 0 maka isi_ = "#{nb} tidak ada isinya" akhir
        kt_lapor(isi_ + ", tapi diminta nomor " + kt_sebut_angka(i) + ket, [basis, idx], bl)
        kembali kt_apa()
    akhir
    angka aman = 0
    jika i[1] > -1 dan b[0] == 6 dan i[2] < b[1] maka aman = 1 akhir
    jika aman == 0 dan i[1] > -1 dan basis[0] == "VAR" maka aman = kt_di_bawah(idx, basis[1]) akhir
    kt_hitung_akses(aman, bl)
    // lolos dari sini berarti nomornya sah
    jika idx[0] == "VAR" dan i[0] == 1 maka
        angka hi = i[2]
        jika b[0] == 6 dan b[2] - 1 < hi maka hi = b[2] - 1 akhir
        angka lo = i[1]
        jika lo < 0 maka lo = 0 akhir
        kt_sempitkan(idx[1], lo, hi)
    akhir
    kembali kt_elemen(b)
}

fungsi kt_elemen(b) {
    jika b[0] == 6 dan tipe(b[3]) == "larik" maka kembali b[3] akhir
    kembali kt_apa()
}

fungsi kt_hitung_akses(aman, bl) {
    jika KT_catat == 0 atau KT_diam > 0 atau panjang(KT_bingkai) != 1 atau panjang(KT_tepi) > 0 maka kembali 0 akhir
    jika aman == 1 maka
        KT_akses[0] = KT_akses[0] + 1
    selain
        KT_akses[1] = tambah(KT_akses[1], bl)
    akhir
    kembali 0
}

fungsi kt_di_bawah(idx, a) {
    // 1 bila hubungan yang tercatat menjamin idx < panjang(a)
    angka geser = 0
    larik v = idx
    jika idx[0] == "BINOP" maka
        jika idx[3][0] != "NUM" atau (idx[1] != "+" dan idx[1] != "-") maka kembali 0 akhir
        geser = idx[3][1]
        jika idx[1] == "-" maka geser = 0 - geser akhir
        v = idx[2]
    akhir
    jika v[0] != "VAR" maka kembali 0 akhir
    angka p = kt_pos(v[1] + "<" + a)
    jika p < 0 maka kembali 0 akhir
    kembali cg_ya(geser <= KT_nilai[p][1])
}

fungsi kt_nama_jenis(j) {
    jika j == 1 atau j == 2 maka kembali "angka" akhir
    jika j == 3 maka kembali "bool" akhir
    jika j == 4 maka kembali "kosong" akhir
    jika j == 5 maka kembali "teks" akhir
    kembali "larik"
}

fungsi kt_binop(e) {
    teks op = e[1]
    larik a = kt_nilai(e[2])
    jika op == "dan" atau op == "atau" maka
        angka ka = kt_benar(a)
        angka henti = 0
        jika op == "atau" maka henti = 1 akhir
        jika ka == henti maka kembali kt_bool(henti, henti) akhir
        larik s = kt_potret()
        angka nr = kt_banyak_ragu()
        kt_anggap(e[2], 1 - henti)
        jika ka == 2 maka kt_ragu(e[2]) akhir
        angka kb = kt_benar(kt_nilai(e[3]))
        kt_ragu_batal(nr)
        kt_pulih(s)
        jika kb == henti dan ka != 2 maka kembali kt_bool(henti, henti) akhir
        jika kb == henti maka kembali kt_bool(0, 1) akhir
        jika ka != 2 dan kb != 2 maka kembali kt_bool(kb, kb) akhir
        kembali kt_bool(0, 1)
    akhir
    larik b = kt_nilai(e[3])
    jika KT_mati == 1 maka kembali kt_apa() akhir
    angka angka_ = 0
    jika (a[0] == 1 atau a[0] == 2) dan (b[0] == 1 atau b[0] == 2) maka angka_ = 1 akhir
    jika op == "/" dan (b[0] == 1 atau b[0] == 2) dan b[1] == 0 dan b[2] == 0 dan a[0] != 5 maka
        teks np = kt_teks(e[3])
        jika e[3][0] == "NUM" atau e[3][0] == "DNUM" maka np = "pembaginya" akhir
        kt_lapor("pembagian dengan nol: #{np} pasti 0", [e[3]], KT_kini[0])
        kembali kt_apa()
    akhir
    jika op == "+" dan (a[0] == 5 atau b[0] == 5) maka kembali [5, 0, 0, 0] akhir
    jika op == "==" atau op == "!=" atau op == "<" atau op == ">" atau op == "<=" atau op == ">=" maka
        kembali kt_banding(op, a, b, angka_)
    akhir
    jika angka_ == 0 maka kembali kt_apa() akhir
    angka j = 1
    jika a[0] == 2 atau b[0] == 2 maka j = 2 akhir
    jika op == "+" maka kembali kt_angka(j, a[1] + b[1], a[2] + b[2]) akhir
    jika op == "-" maka kembali kt_angka(j, a[1] - b[2], a[2] - b[1]) akhir
    jika op == "*" maka kembali kt_empat(j, a[1] * b[1], a[1] * b[2], a[2] * b[1], a[2] * b[2]) akhir
    jika op == "/" maka
        jika b[1] <= 0 dan b[2] >= 0 maka kembali kt_angka(2, 0 - KT_INF, KT_INF) akhir
        larik h = kt_empat(2, a[1] / b[1], a[1] / b[2], a[2] / b[1], a[2] / b[2])
        // tak berhingga dibagi tetap tak berhingga
        jika a[1] <= 0 - KT_INF atau a[2] >= KT_INF maka h = kt_angka(2, 0 - KT_INF, KT_INF) akhir
        jika a[1] >= 0 dan b[1] > 0 dan h[1] < 0 maka h = kt_angka(2, 0, KT_INF) akhir
        jika h[1] == h[2] dan lantai(h[1]) == h[1] maka h = kt_angka(1, h[1], h[1]) akhir
        kembali h
    akhir
    jika op == "%" maka
        jika j == 2 atau b[1] != b[2] atau b[1] <= 0 maka kembali kt_apa() akhir
        jika a[1] == a[2] maka kembali kt_angka(1, a[1] % b[1], a[1] % b[1]) akhir
        angka atas = b[1] - 1
        jika a[1] >= 0 dan a[2] < atas maka atas = a[2] akhir
        jika a[1] >= 0 maka kembali kt_angka(1, 0, atas) akhir
        kembali kt_angka(1, 1 - b[1], b[1] - 1)
    akhir
    kembali kt_apa()
}

fungsi kt_empat(j, a, b, c, d) {
    angka lo = a
    angka hi = a
    untuk x dalam [b, c, d] {
        jika x < lo maka lo = x akhir
        jika x > hi maka hi = x akhir
    }
    kembali kt_angka(j, lo, hi)
}

fungsi kt_banding(op, a, b, angka_) {
    jika angka_ == 0 maka
        jika (a[0] == 6 dan b[0] == 4) atau (a[0] == 4 dan b[0] == 6) maka
            jika op == "==" maka kembali kt_bool(0, 0) akhir
            jika op == "!=" maka kembali kt_bool(1, 1) akhir
        akhir
        kembali kt_bool(0, 1)
    akhir
    jika op == "!=" atau op == ">=" atau op == ">" maka
        teks lawan = "=="
        jika op == ">=" maka lawan = "<" akhir
        jika op == ">" maka lawan = "<=" akhir
        angka k = kt_benar(kt_banding(lawan, a, b, 1))
        jika k == 2 maka kembali kt_bool(0, 1) akhir
        kembali kt_bool(1 - k, 1 - k)
    akhir
    jika op == "==" maka
        jika a[2] < b[1] atau b[2] < a[1] maka kembali kt_bool(0, 0) akhir
        jika a[1] == a[2] dan b[1] == b[2] dan absolut(a[1]) < KT_INF maka kembali kt_bool(1, 1) akhir
        kembali kt_bool(0, 1)
    akhir
    jika op == "<" maka
        jika a[2] < b[1] maka kembali kt_bool(1, 1) akhir
        jika a[1] >= b[2] dan a[1] < KT_INF dan b[2] > 0 - KT_INF maka kembali kt_bool(0, 0) akhir
        kembali kt_bool(0, 1)
    akhir
    jika a[2] <= b[1] dan a[2] > 0 - KT_INF dan b[1] < KT_INF maka kembali kt_bool(1, 1) akhir
    jika a[1] > b[2] maka kembali kt_bool(0, 0) akhir
    kembali kt_bool(0, 1)
}

fungsi kt_sempitkan(nama, lo, hi) {
    // variabel bilangan yang sudah dikenal dipersempit jangkauannya
    angka i = kt_pos(nama)
    jika i < 0 maka kembali 0 akhir
    larik v = KT_nilai[i]
    jika v[0] > 2 dan v[0] != 6 maka kembali 0 akhir
    jika lo < v[1] maka lo = v[1] akhir
    jika hi > v[2] maka hi = v[2] akhir
    jika lo > hi maka
        // jenis yang tidak diketahui bisa saja bukan bilangan
        jika v[0] != 0 maka KT_mati = 1 akhir
        kembali 0
    akhir
    KT_nilai[i] = [v[0], lo, hi, v[3]]
    kembali 0
}

fungsi kt_anggap(e, nyata) {
    // lanjutkan dengan anggapan kebenaran e == nyata
    jika KT_mati == 1 maka kembali 0 akhir
    jika e[0] == "UNIOP" maka
        jika e[1] == "tidak" maka kembali kt_anggap(e[2], 1 - nyata) akhir
        kembali 0
    akhir
    jika e[0] != "BINOP" maka kembali 0 akhir
    teks op = e[1]
    jika op == "dan" atau op == "atau" maka
        jika (op == "dan" dan nyata == 1) atau (op == "atau" dan nyata == 0) maka
            kt_anggap(e[2], nyata)
            kembali kt_anggap(e[3], nyata)
        akhir
        kembali 0
    akhir
    jika op != "<" dan op != "<=" dan op != ">" dan op != ">=" dan op != "==" dan op != "!=" maka kembali 0 akhir
    jika nyata == 0 maka op = kt_lawan(op) akhir
    KT_diam += 1
    larik a = kt_nilai(e[2])
    larik b = kt_nilai(e[3])
    KT_diam -= 1
    jika a[0] <= 2 dan (b[0] == 1 atau b[0] == 2) maka kt_batasi(e[2], op, b, a[0], b[0]) akhir
    jika b[0] <= 2 dan (a[0] == 1 atau a[0] == 2) maka kt_batasi(e[3], kt_cermin(op), a, b[0], a[0]) akhir
    kembali kt_hubungan(op, e[2], e[3])
}

fungsi kt_lawan(op) {
    jika op == "<" maka kembali ">=" akhir
    jika op == ">=" maka kembali "<" akhir
    jika op == ">" maka kembali "<=" akhir
    jika op == "<=" maka kembali ">" akhir
    jika op == "==" maka kembali "!=" akhir
    kembali "=="
}

fungsi kt_cermin(op) {
    jika op == "<" maka kembali ">" akhir
    jika op == ">" maka kembali "<" akhir
    jika op == "<=" maka kembali ">=" akhir
    jika op == ">=" maka kembali "<=" akhir
    kembali op
}

fungsi kt_batasi(e, op, b, ja, jb) {
    // e <op> b berlaku: persempit variabel e, atau panjang larik di panjang(e)
    teks nama = ""
    jika e[0] == "VAR" maka nama = e[1] akhir
    jika e[0] == "PANGGIL" maka
        jika e[1] == "panjang" dan panjang(e[2]) == 1 maka
            jika e[2][0][0] == "VAR" maka nama = e[2][0][1] akhir
        akhir
    akhir
    jika nama == "" maka kembali 0 akhir
    angka i = kt_pos(nama)
    jika i < 0 maka kembali 0 akhir
    jika (e[0] == "VAR") != (KT_nilai[i][0] != 6) maka kembali 0 akhir
    // dua bilangan bulat: < berarti paling banyak satu di bawahnya
    angka satu = 0
    jika ja == 1 dan jb == 1 maka satu = 1 akhir
    jika op == "<" dan b[2] < KT_INF maka kembali kt_sempitkan(nama, 0 - KT_INF, b[2] - satu) akhir
    jika op == "<=" maka kembali kt_sempitkan(nama, 0 - KT_INF, b[2]) akhir
    jika op == ">" dan b[1] > 0 - KT_INF maka kembali kt_sempitkan(nama, b[1] + satu, KT_INF) akhir
    jika op == ">=" maka kembali kt_sempitkan(nama, b[1], KT_INF) akhir
    jika op == "==" maka kembali kt_sempitkan(nama, b[1], b[2]) akhir
    jika op == "!=" dan b[1] == b[2] dan satu == 1 maka
        larik v = KT_nilai[i]
        jika v[1] == b[1] dan v[2] == b[1] maka KT_mati = 1 akhir
        jika v[1] == b[1] dan v[2] > b[1] maka kembali kt_sempitkan(nama, b[1] + 1, KT_INF) akhir
        jika v[2] == b[1] dan v[1] < b[1] maka kembali kt_sempitkan(nama, 0 - KT_INF, b[1] - 1) akhir
    akhir
    kembali 0
}

fungsi kt_larik_panjang(e) {
    // [nama larik, k] bila e = panjang(larik) - k, atau variabel yang isinya itu
    angka k = 0
    jika e[0] == "BINOP" maka
        jika e[1] == "-" dan e[3][0] == "NUM" maka
            k = e[3][1]
            e = e[2]
        akhir
    akhir
    jika e[0] == "PANGGIL" maka
        jika e[1] == "panjang" dan panjang(e[2]) == 1 maka
            jika e[2][0][0] == "VAR" maka kembali [e[2][0][1], k] akhir
        akhir
    akhir
    jika e[0] == "VAR" maka
        untuk s dalam KT_nama {
            jika mulaiDengan(s, e[1] + "=") maka kembali [iris(s, panjang(e[1]) + 1, panjang(s)), k] akhir
        }
    akhir
    kembali []
}

fungsi kt_hubungan(op, a, b) {
    // catat i < panjang(a) - k
    jika op == ">" atau op == ">=" maka
        larik t = a
        a = b
        b = t
        op = kt_cermin(op)
    akhir
    jika a[0] != "VAR" atau (op != "<" dan op != "<=") maka kembali 0 akhir
    larik p = kt_larik_panjang(b)
    jika panjang(p) == 0 maka kembali 0 akhir
    jika kt_goyah(p[0]) == 1 atau kt_goyah(a[1]) == 1 maka kembali 0 akhir
    angka k = p[1]
    jika op == "<=" maka k -= 1 akhir
    kembali kt_taruh(a[1] + "<" + p[0], [1, k, k, 0])
}

// pemanggilan

fungsi kt_panggil(nama, args, bl) {
    larik v = []
    untuk a dalam args { v = _dorong(v, kt_nilai(a)) }
    jika KT_mati == 1 maka kembali kt_apa() akhir
    angka n = panjang(args)
    jika cg_pengguna(nama) == 0 dan cg_nama_bawaan(nama) == 1 maka
        jika nama == "lempar" atau nama == "_sistemKeluar" maka
            kt_bisa_berhenti()
            KT_mati = 1
            kembali kt_apa()
        akhir
        kembali kt_bawaan(nama, args, v, n, bl)
    akhir
    milik node = kc_simpul(nama)
    jika node != kosong dan cg_strict(nama) == 1 maka
        jika panjang(node[2]) != n maka
            kt_lapor("#{nama}() butuh #{panjang(node[2])} argumen, tapi diberi #{n}", ["NUM", 0], bl)
            kembali kt_apa()
        akhir
    akhir
    larik h = [kt_apa(), 1]
    jika node != kosong maka
        jika panjang(node) <= 5 dan panjang(node[2]) == n maka h = kt_ikuti(node, args, v, bl) akhir
    akhir
    kt_lupa_isi()
    // yang bisa berhenti di tengah berperan sebagai penjaga untuk baris sesudahnya
    jika h[1] == 1 maka
        kt_bisa_berhenti()
        kt_ragu(["PANGGIL", nama, args, bl])
    akhir
    kembali h[0]
}

fungsi kt_kunci(v) {
    teks s = "" + v[0] + ":" + v[1] + ":" + v[2]
    jika tipe(v[3]) == "larik" maka s = s + "(" + kt_kunci(v[3]) + ")" akhir
    kembali s
}

fungsi kt_ikuti(node, args, v, bl) {
    // jalankan isi fungsi dengan argumen ini -> [hasil, bisa berhenti di tengah]
    teks nama = node[1]
    angka tingkat = panjang(KT_bingkai)
    jika petaAda(KT_aktif, nama) maka
        // berputar kembali ke fungsi yang sedang ditelusuri: hasilnya bergantung pada siapa pemanggilnya
        angka it = 0
        selama it < tingkat {
            jika KT_bingkai[it][0] == nama maka
                jika it < KT_putar maka KT_putar = it akhir
                hentikan
            akhir
            it += 1
        }
        kembali [kt_apa(), 1]
    akhir
    jika tingkat > 7 maka kembali [kt_apa(), 1] akhir
    teks kunci = "#{tingkat}" + nama
    angka berarti = 0
    untuk x dalam v {
        kunci = kunci + "|" + kt_kunci(x)
        jika x[0] != 0 maka berarti = 1 akhir
    }
    // tanpa argumen yang diketahui, isinya sudah atau akan diperiksa tersendiri
    jika berarti == 0 dan panjang(v) > 0 maka kembali [kt_apa(), 1] akhir
    petaIsi(KT_ikut, nama, 1)
    milik ada = petaAmbil(KT_memo, kunci)
    jika ada != kosong maka
        // jatahnya tetap dihitung, supaya hasilnya sama dengan menelusuri sungguhan
        jika KT_sisa >= ada[1] maka
            KT_sisa -= ada[1]
            untuk ik dalam ada[2] { petaIsi(KT_ikut, ik, 1) }
            kembali ada[0]
        akhir
    akhir
    milik ikut_lama = KT_ikut
    KT_ikut = petaBaru()
    angka sisa_awal = KT_sisa
    angka lapor_awal = KT_lapor_n
    angka putar_lama = KT_putar
    KT_putar = 1000

    larik luar = [KT_nama, KT_nilai, KT_balik, KT_henti, KT_lanjut, KT_kini, KT_atas]
    KT_nama = []
    KT_nilai = []
    KT_balik = kosong
    KT_henti = kosong
    KT_lanjut = kosong
    KT_atas = 0
    angka i = 0
    selama i < panjang(v) {
        larik x2 = v[i]
        // isi larik argumen bisa diganti lewat nama lain
        jika x2[0] == 6 maka x2 = [6, x2[1], x2[2], 0] akhir
        kt_taruh(node[2][i], x2)
        i += 1
    }
    KT_kena = 0
    petaIsi(KT_aktif, nama, 1)
    KT_bingkai = tambah(KT_bingkai, [nama, node[2], [], kt_asal(node[3], petaBaru()), args, bl, 0])
    kt_daftar(node[3])
    angka berhenti = KT_bingkai[panjang(KT_bingkai) - 1][6]
    angka mati = KT_mati
    milik h = KT_balik
    KT_bingkai = irisLarik(KT_bingkai, 0, panjang(KT_bingkai) - 2)
    petaHapus(KT_aktif, nama)
    KT_nama = luar[0]
    KT_nilai = luar[1]
    KT_balik = luar[2]
    KT_henti = luar[3]
    KT_lanjut = luar[4]
    KT_kini = luar[5]
    KT_atas = luar[6]
    KT_mati = 0
    jika h == kosong maka
        // tidak pernah sampai ke kembali
        h = kt_apa()
        jika mati == 1 dan KT_kena == 0 maka KT_mati = 1 akhir
    selain
        jika mati == 0 maka h = kt_apa() akhir
    akhir
    larik jadi = [h, berhenti]
    jika KT_sisa < 0 maka jadi = [kt_apa(), 1] akhir
    // disimpan hanya bila hasilnya tidak bergantung pada pemanggilnya, jadi boleh dipakai fungsi mana pun
    larik ikut_ = petaKunci(KT_ikut)
    jika KT_mati == 0 dan KT_kena == 0 dan KT_sisa >= 0 dan KT_lapor_n == lapor_awal dan KT_putar >= tingkat maka
        jika petaUkuran(KT_memo) > 20000 maka KT_memo = petaBaru() akhir
        petaIsi(KT_memo, kunci, [jadi, sisa_awal - KT_sisa, ikut_])
    akhir
    KT_ikut = ikut_lama
    untuk ik2 dalam ikut_ { petaIsi(KT_ikut, ik2, 1) }
    jika putar_lama < KT_putar maka KT_putar = putar_lama akhir
    kembali jadi
}

fungsi kt_bawaan(nama, args, v, n, bl) {
    // hasil fungsi bawaan yang jangkauannya bisa diketahui
    jika n == 1 maka
        larik a = v[0]
        angka bil = cg_ya(a[0] == 1 atau a[0] == 2)
        jika nama == "panjang" maka
            jika a[0] == 6 maka kembali kt_angka(1, a[1], a[2]) akhir
            kembali kt_angka(1, 0, KT_INF)
        akhir
        jika nama == "lantai" maka
            jika bil == 1 maka kembali kt_angka(1, lantai(a[1]), lantai(a[2])) akhir
            kembali kt_angka(1, 0 - KT_INF, KT_INF)
        akhir
        jika nama == "absolut" dan bil == 1 maka
            jika a[1] >= 0 maka kembali a akhir
            jika a[2] <= 0 maka kembali kt_angka(a[0], 0 - a[2], 0 - a[1]) akhir
            angka m = a[2]
            jika 0 - a[1] > m maka m = 0 - a[1] akhir
            kembali kt_angka(a[0], 0, m)
        akhir
        jika nama == "akarKuadrat" dan bil == 1 maka
            jika a[2] < 0 maka
                kt_lapor("akarKuadrat() butuh angka 0 atau lebih, tapi diberi " + kt_sebut_angka(a), args, bl)
                kembali kt_apa()
            akhir
            kembali kt_angka(2, 0, KT_INF)
        akhir
        jika nama == "urut" atau nama == "balik" atau nama == "salin" maka
            jika a[0] == 6 maka kembali [6, a[1], a[2], a[3]] akhir
        akhir
        jika nama == "hapusAkhir" dan a[0] == 6 dan a[1] > 0 maka kembali [6, a[1] - 1, kt_kurang_satu(a[2]), a[3]] akhir
        jika nama == "keTeks" atau nama == "angkaTeks" atau nama == "tipe" atau nama == "hurufBesar" atau nama == "hurufKecil" maka kembali [5, 0, 0, 0] akhir
    akhir
    jika n == 2 maka
        jika (nama == "tambah" atau nama == "_dorong") dan v[0][0] == 6 maka
            milik isi = 0
            jika v[0][2] == 0 maka isi = v[1] akhir
            jika tipe(v[0][3]) == "larik" dan v[0][2] > 0 maka isi = kt_gabung(v[0][3], v[1]) akhir
            angka hi = v[0][2]
            jika hi < KT_INF maka hi += 1 akhir
            kembali [6, v[0][1] + 1, hi, isi]
        akhir
        jika nama == "bitAND" dan v[1][0] == 1 dan v[1][1] >= 0 dan v[0][0] == 1 maka kembali kt_angka(1, 0, v[1][2]) akhir
        jika nama == "acakAngka" dan v[0][0] == 1 dan v[1][0] == 1 maka
            jika v[0][1] <= v[1][2] maka kembali kt_angka(1, v[0][1], v[1][2]) akhir
        akhir
    akhir
    kembali kt_apa()
}

fungsi kt_kurang_satu(x) {
    jika x >= KT_INF maka kembali x akhir
    kembali x - 1
}

// pernyataan

fungsi kt_daftar(daftar) {
    untuk st dalam daftar {
        jika KT_mati == 1 atau KT_sisa < 0 maka kembali 0 akhir
        kt_stmt(st)
    }
    kembali 0
}

fungsi kt_isi_var(nama, v, e) {
    // nama = v; e = ekspresi asalnya
    angka tumbuh = 0
    jika e[0] == "PANGGIL" maka
        jika (e[1] == "tambah" atau e[1] == "_dorong") dan panjang(e[2]) == 2 maka
            jika e[2][0][0] == "VAR" maka tumbuh = cg_ya(e[2][0][1] == nama) akhir
        akhir
    akhir
    kt_lepas(nama, tumbuh, 0)
    jika kt_goyah(nama) == 1 maka kembali kt_taruh(nama, kt_apa()) akhir
    jika panjang(KT_bingkai) == 1 dan KT_bingkai[0][0] == "" maka
        jika KT_atas == 1 dan petaAmbil(KT_isian, nama, 0) == 1 dan v[0] != 0 maka
            milik isi = v[3]
            jika v[0] == 6 maka isi = 0 akhir
            petaIsi(KT_tetap, nama, [v[0], v[1], v[2], isi])
        akhir
    akhir
    kt_taruh(nama, v)
    // n = panjang(a)
    larik p = kt_larik_panjang(e)
    jika panjang(p) == 2 dan e[0] == "PANGGIL" maka
        jika p[0] != nama dan kt_goyah(p[0]) == 0 maka kt_taruh(nama + "=" + p[0], [1, 0, 0, 0]) akhir
    akhir
    kembali 0
}

fungsi kt_cocok_tipe(td, v, nama, e, bl) {
    angka j = v[0]
    jika j == 0 atau j == 4 maka kembali 0 akhir
    angka cocok = 1
    jika td == "angka" maka cocok = cg_ya(j == 1 atau j == 2) akhir
    jika td == "teks" maka cocok = cg_ya(j == 5) akhir
    jika td == "larik" maka cocok = cg_ya(j == 6) akhir
    jika td == "bool" maka cocok = cg_ya(j == 3) akhir
    jika cocok == 1 maka kembali 0 akhir
    kembali kt_lapor("#{nama} harus #{td}, tapi diisi " + kt_nama_jenis(j), [e], bl)
}

fungsi kt_stmt(st) {
    KT_sisa -= 1
    teks t = st[0]
    jika t == "ASSIGN" maka
        KT_kini = [st[3], 0]
        larik v = kt_nilai(st[2])
        jika KT_mati == 1 maka kembali 0 akhir
        jika panjang(st) > 5 maka
            kt_cocok_tipe(st[5], v, st[1], st[2], st[3])
            // tipe berukuran tetap mengubah nilainya
            jika st[5] != "angka" dan st[5] != "teks" dan st[5] != "larik" dan st[5] != "bool" dan st[5] != "milik" maka v = kt_apa() akhir
        akhir
        kembali kt_isi_var(st[1], v, st[2])
    akhir
    jika t == "COMPOUND" maka
        KT_kini = [st[4], 0]
        larik e = ["BINOP", karakter(st[2], 0), ["VAR", st[1], st[4], 0], st[3]]
        jika st[2] == "/=" maka
            // x /= 0 menghasilkan 0, bukan galat
            kt_nilai(st[3])
            kembali kt_isi_var(st[1], kt_apa(), e)
        akhir
        kembali kt_isi_var(st[1], kt_nilai(e), e)
    akhir
    jika t == "IDXASSIGN" maka
        KT_kini = [st[4], 0]
        kt_nilai(st[3])
        kt_indeks(st[1], st[2], st[4])
        kembali kt_lupa_isi()
    akhir
    jika t == "CETAK" maka
        KT_kini = [st[2], 0]
        kembali kt_nilai(st[1])
    akhir
    jika t == "KEMBALI" maka
        KT_kini = [st[2], 0]
        larik h = kt_nilai(st[1])
        jika KT_mati == 0 maka
            jika KT_balik == kosong maka KT_balik = h selain KT_balik = kt_gabung(KT_balik, h) akhir
        akhir
        KT_mati = 1
        kembali 0
    akhir
    jika t == "HENTIKAN" maka
        KT_henti = kt_temu(KT_henti, kt_potret())
        KT_mati = 1
        kembali 0
    akhir
    jika t == "LEWATI" maka
        KT_lanjut = kt_temu(KT_lanjut, kt_potret())
        KT_mati = 1
        kembali 0
    akhir
    jika t == "JIKA" maka kembali kt_jika(st) akhir
    jika t == "SELAMA" maka kembali kt_selama(st) akhir
    jika t == "ULANG" maka
        KT_kini = [st[3], 0]
        larik n = kt_nilai(st[1])
        angka pasti = 2
        jika n[0] == 1 atau n[0] == 2 maka
            jika n[1] >= 1 maka pasti = 1 akhir
            jika n[2] <= 0 maka pasti = 0 akhir
        akhir
        kembali kt_putar(st[2], st[1], pasti, "", 0)
    akhir
    jika t == "UNTUK" maka
        KT_kini = [st[4], 0]
        larik d = kt_nilai(st[2])
        angka pasti2 = 2
        jika d[0] == 6 maka
            jika d[1] >= 1 maka pasti2 = 1 akhir
            jika d[2] == 0 maka pasti2 = 0 akhir
        akhir
        kembali kt_putar(st[3], st[2], pasti2, st[1], kt_elemen(d))
    akhir
    jika t == "COBA" maka
        // galat di dalam coba memang ditunggu, jadi isinya tidak diperiksa
        kt_goyang(st[1])
        kt_goyang(st[2])
        kt_lepas("e", 0, 0)
        kt_taruh("e", kt_apa())
        kt_ragu(["COBA", kt_variabel(st[1], [])])
        kembali kt_ragu(["VAR", "e", 0, 0])
    akhir
    jika t == "PILIH" maka kembali kt_pilih(st) akhir
    jika t == "FUNGSI" atau t == "PAKAI" atau t == "EKSTERNAL" maka kembali 0 akhir
    jika t == "PANGGIL" atau t == "INDEX" atau t == "VAR" atau t == "BINOP" atau t == "UNIOP" atau t == "ARRAY" atau t == "NUM" atau t == "DNUM" atau t == "STR" atau t == "STRINTERP" atau t == "BOOL" atau t == "NULL" maka
        jika t == "PANGGIL" maka KT_kini = [st[3], 0] akhir
        kembali kt_nilai(st)
    akhir
    // mentah { }, asm, dan bentuk lain: tidak diikuti, dan semua yang diketahui dilupakan
    KT_nama = []
    KT_nilai = []
    kt_bisa_berhenti()
    kembali kt_ragu(["VAR", "e", 0, 0])
}

fungsi kt_jika(st) {
    jika st[4] > 0 maka KT_kini = [st[4], 0] akhir
    jika panjang(st) > 5 maka kembali kt_uji_kontrak(st) akhir
    angka k = kt_benar(kt_nilai(st[1]))
    jika KT_mati == 1 maka kembali 0 akhir
    angka atas = KT_atas
    KT_atas = 0
    angka nr = kt_banyak_ragu()
    jika k != 2 maka
        kt_anggap(st[1], k)
        jika k == 1 maka kt_daftar(st[2]) selain kt_daftar(st[3]) akhir
        KT_atas = atas
        kembali 0
    akhir
    larik awal = kt_potret()
    kt_ragu(st[1])
    kt_anggap(st[1], 1)
    angka bisa1 = 1 - KT_mati
    kt_daftar(st[2])
    larik satu = kt_potret()
    kt_ragu_batal(nr)
    kt_pulih(awal)
    kt_ragu(st[1])
    kt_anggap(st[1], 0)
    angka bisa2 = 1 - KT_mati
    kt_daftar(st[3])
    larik dua = kt_potret()
    kt_ragu_batal(nr)
    kt_pulih(kt_temu(satu, dua))
    KT_atas = atas
    // satu cabang keluar dari sini: baris sesudahnya hanya tercapai lewat cabang yang lain
    jika (satu[2] == 1 dan bisa1 == 1) atau (dua[2] == 1 dan bisa2 == 1) maka kt_ragu(st[1]) akhir
    kembali 0
}

fungsi kt_uji_kontrak(st) {
    // syarat atau janji: ["JIKA", tidak e, lempar, [], baris, "syarat" atau "janji", e asli, pesan]
    larik e = st[1][2]
    angka k = kt_benar(kt_nilai(e))
    jika KT_mati == 1 maka kembali 0 akhir
    jika k == 0 maka
        angka n = panjang(KT_bingkai)
        teks isi = kt_teks(st[6])
        jika st[7] != "" maka isi = isi + " (" + st[7] + ")" akhir
        teks nama = KT_bingkai[n - 1][0]
        teks rinci = kt_rinci(e)
        jika st[5] == "syarat" maka
            kembali kt_lapor("#{nama}() punya syarat #{isi}#{rinci}", [e], st[4])
        akhir
        kembali kt_lapor("#{nama}() berjanji #{isi}#{rinci}", [e], st[4])
    akhir
    kt_anggap(e, 1)
    kembali 0
}

fungsi kt_rinci(e) {
    // ", tapi nomor = 10 dan panjang(data) = 10"
    jika e[0] != "BINOP" maka kembali ", tapi di sini tidak terpenuhi" akhir
    teks h = ""
    KT_diam += 1
    angka k = 2
    selama k < 4 {
        jika e[k][0] != "NUM" dan e[k][0] != "DNUM" maka
            larik v = kt_nilai(e[k])
            jika v[0] == 1 atau v[0] == 2 maka
                jika h != "" maka h = h + " dan " akhir
                h = h + kt_teks(e[k]) + " = " + kt_sebut_angka(v)
            akhir
        akhir
        k += 1
    }
    KT_diam -= 1
    jika h == "" maka kembali ", tapi di sini tidak terpenuhi" akhir
    kembali ", tapi di sini " + h
}

fungsi kt_pilih(st) {
    KT_kini = [st[4], 0]
    kt_nilai(st[1])
    jika KT_mati == 1 maka kembali 0 akhir
    angka atas = KT_atas
    KT_atas = 0
    larik awal = kt_potret()
    angka nr = kt_banyak_ragu()
    milik h = kosong
    larik cabang = []
    untuk k dalam st[2] { cabang = _dorong(cabang, k[1]) }
    jika tipe(st[3]) == "larik" maka cabang = _dorong(cabang, st[3]) selain h = awal akhir
    angka keluar_ = 0
    untuk c dalam cabang {
        kt_pulih(awal)
        kt_ragu(st[1])
        kt_stmt(c)
        larik s = kt_potret()
        jika s[2] == 1 maka keluar_ = 1 akhir
        h = kt_temu(h, s)
        kt_ragu_batal(nr)
    }
    kt_pulih(h)
    KT_atas = atas
    jika keluar_ == 1 maka kt_ragu(st[1]) akhir
    kembali 0
}

// perulangan

fungsi kt_ubahan(node, h) {
    // h: nama -> [bertambah, berkurang, lain, gabungan nilai tetap yang diisikan]
    jika tipe(node) != "larik" maka kembali h akhir
    angka n = panjang(node)
    jika n == 0 maka kembali h akhir
    jika tipe(node[0]) == "teks" maka
        teks t = node[0]
        jika t == "VAR" atau t == "BINOP" atau t == "PANGGIL" atau t == "INDEX" atau t == "IDXASSIGN" atau t == "CETAK" atau t == "KEMBALI" maka kembali h akhir
        jika t == "MENTAH" atau t == "ASM" maka petaIsi(h, "*", [0, 0, 1, 0]) akhir
        jika t == "COBA" maka petaIsi(h, "e", [0, 0, 1, 0]) akhir
        jika t == "UNTUK" maka petaIsi(h, node[1], [0, 0, 1, 0]) akhir
        jika t == "COMPOUND" maka kt_ubahan_satu(h, node[1], karakter(node[2], 0), node[3]) akhir
        jika t == "ASSIGN" maka
            larik e = node[2]
            teks op = "="
            jika e[0] == "BINOP" maka
                jika e[2][0] == "VAR" maka
                    jika e[2][1] == node[1] dan (e[1] == "+" atau e[1] == "-") maka
                        op = e[1]
                        e = e[3]
                    akhir
                akhir
            akhir
            jika e[0] == "PANGGIL" maka
                jika (e[1] == "tambah" atau e[1] == "_dorong") dan panjang(e[2]) == 2 maka
                    jika e[2][0][0] == "VAR" maka
                        jika e[2][0][1] == node[1] maka
                            op = "+"
                            e = ["NUM", 1]
                        akhir
                    akhir
                akhir
            akhir
            kt_ubahan_satu(h, node[1], op, e)
        akhir
    akhir
    untuk x dalam node { kt_ubahan(x, h) }
    kembali h
}

fungsi kt_ubahan_satu(h, nama, op, e) {
    larik u = petaAmbil(h, nama, [0, 0, 0, 0])
    angka naik = u[0]
    angka turun = u[1]
    angka lain = u[2]
    milik tetap = u[3]
    angka kena = 0
    jika (op == "+" atau op == "-") dan e[0] == "NUM" maka
        jika op == "+" maka naik = 1 selain turun = 1 akhir
        kena = 1
    akhir
    jika op == "=" maka
        milik v = kosong
        jika e[0] == "NUM" atau e[0] == "DNUM" atau e[0] == "STR" atau e[0] == "BOOL" maka v = kt_nilai(e) akhir
        jika e[0] == "ARRAY" maka v = [6, panjang(e[1]), panjang(e[1]), 0] akhir
        jika v != kosong maka
            jika tipe(tetap) == "larik" maka tetap = kt_gabung(tetap, v) selain tetap = v akhir
            kena = 1
        akhir
    akhir
    jika kena == 0 maka lain = 1 akhir
    petaIsi(h, nama, [naik, turun, lain, tetap])
    kembali 0
}

fungsi kt_goyang(badan) {
    // keadaan yang mencakup sebelum badan dan sesudah badan dijalankan berapa kali pun
    milik u = kt_ubahan(badan, petaBaru())
    jika petaAda(u, "*") maka
        KT_nama = []
        KT_nilai = []
        kembali 0
    akhir
    untuk p dalam petaPasangan(u) {
        teks nama = p[0]
        larik c = p[1]
        kt_lepas(nama, cg_ya(c[1] == 0 dan c[2] == 0 dan c[3] == 0), cg_ya(c[0] == 0 dan c[2] == 0 dan c[3] == 0))
        angka i = kt_pos(nama)
        jika i >= 0 maka
            larik v = KT_nilai[i]
            jika tipe(c[3]) == "larik" maka v = kt_gabung(v, c[3]) akhir
            angka lo = v[1]
            angka hi = v[2]
            jika c[0] == 1 maka hi = KT_INF akhir
            jika c[1] == 1 maka lo = 0 - KT_INF akhir
            jika c[2] == 1 atau v[0] == 0 atau (v[0] > 2 dan v[0] != 6 dan c[0] + c[1] > 0) maka v = kt_apa() selain v = [v[0], lo, hi, 0] akhir
            KT_nilai[i] = v
        akhir
    }
    kt_lupa_isi()
    kembali 0
}

fungsi kt_putar(badan, kond, pasti, nama, isi) {
    // ulang dan untuk: pasti = 1 bila isinya dijalankan paling sedikit sekali
    jika KT_mati == 1 atau pasti == 0 maka kembali 0 akhir
    angka atas = KT_atas
    KT_atas = 0
    larik luar = [KT_henti, KT_lanjut]
    KT_henti = kosong
    KT_lanjut = kosong
    angka nr = kt_banyak_ragu()
    kt_goyang(badan)
    jika nama != "" maka kt_lepas(nama, 0, 0) akhir
    larik kepala = kt_potret()
    jika pasti == 2 maka kt_ragu(kond) akhir
    jika nama != "" maka kt_taruh(nama, isi) akhir
    kt_daftar(badan)
    kt_ragu_batal(nr)
    kepala[2] = 0
    kt_pulih(kt_temu(kepala, KT_henti))
    jika nama != "" maka
        kt_lepas(nama, 0, 0)
        kt_taruh(nama, kt_apa())
    akhir
    KT_henti = luar[0]
    KT_lanjut = luar[1]
    KT_atas = atas
    jika kt_ada_keluar(badan) == 1 maka kt_ragu(kond) akhir
    kembali 0
}

fungsi kt_ada_keluar(node) {
    // 1 bila isi perulangan bisa keluar dari fungsinya
    jika tipe(node) != "larik" maka kembali 0 akhir
    jika panjang(node) == 0 maka kembali 0 akhir
    jika tipe(node[0]) == "teks" maka
        jika node[0] == "KEMBALI" maka kembali 1 akhir
        jika node[0] == "PANGGIL" maka
            jika node[1] == "lempar" atau node[1] == "_sistemKeluar" maka kembali 1 akhir
            jika petaAda(KT_fn, node[1]) dan cg_nama_bawaan(node[1]) == 0 maka kembali 1 akhir
        akhir
    akhir
    untuk x dalam node {
        jika kt_ada_keluar(x) == 1 maka kembali 1 akhir
    }
    kembali 0
}

fungsi kt_ada_lompat(node) {
    jika tipe(node) != "larik" maka kembali 0 akhir
    jika panjang(node) == 0 maka kembali 0 akhir
    jika tipe(node[0]) == "teks" maka
        jika node[0] == "HENTIKAN" atau node[0] == "LEWATI" atau node[0] == "KEMBALI" atau node[0] == "COBA" atau node[0] == "MENTAH" maka kembali 1 akhir
        jika node[0] == "PANGGIL" maka
            jika node[1] == "lempar" atau node[1] == "_sistemKeluar" maka kembali 1 akhir
        akhir
    akhir
    untuk x dalam node {
        jika kt_ada_lompat(x) == 1 maka kembali 1 akhir
    }
    kembali 0
}

fungsi kt_selama(st) {
    KT_kini = [st[3], 0]
    angka k = kt_benar(kt_nilai(st[1]))
    jika KT_mati == 1 atau k == 0 maka kembali 0 akhir
    angka atas = KT_atas
    KT_atas = 0
    larik luar = [KT_henti, KT_lanjut]
    KT_henti = kosong
    KT_lanjut = kosong
    angka nr = kt_banyak_ragu()
    larik awal = kt_potret()
    kt_goyang(st[2])
    larik kepala = kt_potret()

    // sembarang putaran
    jika k == 2 maka kt_ragu(st[1]) akhir
    angka ns = panjang(KT_salah) + panjang(KT_ingat)
    kt_anggap(st[1], 1)
    kt_daftar(st[2])
    kt_ragu_batal(nr)
    larik henti = [KT_henti]
    KT_henti = kosong
    KT_lanjut = kosong

    // putaran pertama dan terakhir, bila nomor putarannya bisa dihitung
    larik akhir_i = []
    jika k == 1 dan KT_diam == 0 dan panjang(KT_tepi) == 0 dan ns == panjang(KT_salah) + panjang(KT_ingat) maka
        larik tepi = kt_ujung(st, awal, kepala)
        jika panjang(tepi) > 0 maka
            untuk x dalam tepi[1] {
                kt_pulih(kepala)
                kt_lepas(tepi[0], 0, 0)
                kt_taruh(tepi[0], kt_angka(1, x, x))
                KT_tepi = [panjang(KT_bingkai) - 1, nr]
                kt_daftar(st[2])
                kt_ragu_batal(nr)
            }
            KT_tepi = []
            akhir_i = tepi[2]
        akhir
    akhir
    KT_henti = kosong
    kt_pulih(kepala)
    kt_anggap(st[1], 0)
    jika panjang(akhir_i) > 0 maka kt_taruh(akhir_i[0], kt_angka(1, akhir_i[1], akhir_i[1])) akhir
    kt_pulih(kt_temu(henti[0], kt_potret()))
    // kondisi yang tidak pernah salah dan tanpa hentikan: tidak pernah sampai ke bawah
    KT_henti = luar[0]
    KT_lanjut = luar[1]
    KT_atas = atas
    jika kt_ada_keluar(st[2]) == 1 maka kt_ragu(st[1]) akhir
    kembali 0
}

fungsi kt_ujung(st, awal, kepala) {
    // [variabel, [nilai di putaran pertama dan terakhir], [variabel, nilai sesudah perulangan]],
    // atau [] bila tidak bisa dipastikan
    larik c = st[1]
    jika c[0] != "BINOP" maka kembali [] akhir
    teks op = c[1]
    jika c[2][0] != "VAR" atau (op != "<" dan op != "<=" dan op != ">" dan op != ">=") maka kembali [] akhir
    jika kt_ada_lompat(st[2]) == 1 maka kembali [] akhir
    teks nama = c[2][1]
    // tepat satu perubahan, langsung di isi perulangan
    angka langkah = 0
    angka kali = 0
    untuk s dalam st[2] {
        jika kt_mengisi(s, nama) == 1 maka
            kali += 1
            jika s[0] == "COMPOUND" maka
                jika s[3][0] == "NUM" dan s[2] == "+=" maka langkah = s[3][1] akhir
                jika s[3][0] == "NUM" dan s[2] == "-=" maka langkah = 0 - s[3][1] akhir
            akhir
        akhir
    }
    jika kali != 1 atau langkah == 0 maka kembali [] akhir
    kt_pulih(awal)
    larik i = kt_nilai(c[2])
    kt_pulih(kepala)
    larik n = kt_nilai(c[3])
    jika i[0] != 1 atau n[0] != 1 atau n[1] != n[2] maka kembali [] akhir
    angka a = i[1]
    angka b = n[1]
    jika op == "<" maka b -= 1 akhir
    jika op == ">" maka b += 1 akhir
    jika (op == "<" atau op == "<=") != (langkah > 0) maka kembali [] akhir
    jika i[1] != i[2] maka
        // awalnya tidak diketahui, tapi dengan langkah satu ujungnya pasti batasnya
        jika absolut(langkah) != 1 maka kembali [] akhir
        kembali [nama, [b], [nama, b + langkah]]
    akhir
    angka ujung = a + lantai((b - a) / langkah) * langkah
    kembali [nama, [a, ujung], [nama, ujung + langkah]]
}

// kontrak otomatis, untuk ditampilkan

fungsi kt_kumpul_syarat(e, params, h, dalam_) {
    // syarat dari ekspresi yang pasti dihitung; hanya yang bisa ditulis dengan parameter
    jika tipe(e) != "larik" maka kembali h akhir
    jika panjang(e) == 0 maka kembali h akhir
    jika tipe(e[0]) != "teks" maka
        untuk x dalam e { h = kt_kumpul_syarat(x, params, h, dalam_) }
        kembali h
    akhir
    teks t = e[0]
    jika t == "BINOP" maka
        h = kt_kumpul_syarat(e[2], params, h, dalam_)
        jika e[1] == "dan" atau e[1] == "atau" maka kembali h akhir
        h = kt_kumpul_syarat(e[3], params, h, dalam_)
        jika e[1] == "/" dan kt_dari_param(e[3], params) == 1 maka h = kt_tambah_syarat(h, ["BINOP", "!=", e[3], ["NUM", 0]]) akhir
        kembali h
    akhir
    jika t == "INDEX" maka
        h = kt_kumpul_syarat(e[1], params, h, dalam_)
        h = kt_kumpul_syarat(e[2], params, h, dalam_)
        jika kt_dari_param(e[1], params) == 1 dan kt_dari_param(e[2], params) + cg_ya(e[2][0] == "NUM") > 0 maka
            jika e[2][0] != "NUM" maka h = kt_tambah_syarat(h, ["BINOP", ">=", e[2], ["NUM", 0]]) akhir
            h = kt_tambah_syarat(h, ["BINOP", "<", e[2], ["PANGGIL", "panjang", [e[1]], 0]])
        akhir
        kembali h
    akhir
    jika t == "UNIOP" maka kembali kt_kumpul_syarat(e[2], params, h, dalam_) akhir
    jika t == "ARRAY" maka kembali kt_kumpul_syarat(e[1], params, h, dalam_) akhir
    jika t == "STRINTERP" maka
        untuk b dalam e[1] {
            jika b[0] == "EXPR" maka h = kt_kumpul_syarat(b[1], params, h, dalam_) akhir
        }
        kembali h
    akhir
    jika t == "PANGGIL" maka
        h = kt_kumpul_syarat(e[2], params, h, dalam_)
        milik node = kc_simpul(e[1])
        jika node == kosong atau dalam_ > 3 maka kembali h akhir
        jika panjang(node) > 5 atau panjang(node[2]) != panjang(e[2]) maka kembali h akhir
        // syarat fungsi yang dipanggil menjadi syarat pemanggilnya
        larik ganti_ = []
        angka i = 0
        selama i < panjang(node[2]) {
            ganti_ = _dorong(ganti_, [node[2][i], e[2][i]])
            i += 1
        }
        untuk s dalam kt_syarat_fungsi(node, dalam_ + 1) {
            larik baru = kt_tukar(s[0], ganti_)
            jika kt_dari_param(baru, params) == 1 maka h = kt_tambah_syarat(h, baru) akhir
        }
    akhir
    kembali h
}

fungsi kt_tukar(node, daftar) {
    // ganti variabel dengan ekspresi
    jika tipe(node) != "larik" maka kembali node akhir
    jika panjang(node) > 1 maka
        jika tipe(node[0]) == "teks" maka
            jika node[0] == "VAR" maka
                untuk d dalam daftar {
                    jika node[1] == d[0] maka kembali d[1] akhir
                }
            akhir
        akhir
    akhir
    larik h = []
    untuk x dalam node { h = _dorong(h, kt_tukar(x, daftar)) }
    kembali h
}

fungsi kt_dari_param(e, params) {
    // 1 bila e menyebut paling sedikit satu parameter, dan tidak menyebut variabel lain
    larik v = kt_variabel(e, [])
    jika panjang(v) == 0 maka kembali 0 akhir
    untuk x dalam v {
        jika cg_ud_ada(params, x) == 0 maka kembali 0 akhir
    }
    kembali 1
}

fungsi kt_tambah_syarat(h, e) {
    teks t = kt_teks(e)
    untuk x dalam h {
        jika kt_teks(x) == t maka kembali h akhir
    }
    kembali _dorong(h, e)
}

fungsi kt_syarat_fungsi(node, dalam_) {
    // [[kondisi, "tertulis" atau "otomatis"], ...]
    larik h = []
    larik tetap = []
    untuk p dalam node[2] {
        jika kt_mengisi(node[3], p) == 0 maka tetap = _dorong(tetap, p) akhir
    }
    larik auto = []
    angka terus = 1
    untuk st dalam node[3] {
        jika terus == 1 maka
            jika st[0] == "JIKA" dan panjang(st) > 5 maka
                jika st[5] == "syarat" maka h = _dorong(h, [st[6], "tertulis"]) akhir
            selain
                milik e = kosong
                jika st[0] == "ASSIGN" maka e = st[2] akhir
                jika st[0] == "COMPOUND" maka e = st[3] akhir
                jika st[0] == "CETAK" atau st[0] == "KEMBALI" atau st[0] == "JIKA" atau st[0] == "ULANG" maka e = st[1] akhir
                jika st[0] == "UNTUK" maka e = st[2] akhir
                jika st[0] == "PANGGIL" atau st[0] == "INDEX" maka e = st akhir
                jika st[0] == "IDXASSIGN" maka e = [["INDEX", st[1], st[2], 0], st[3]] akhir
                jika e != kosong maka auto = kt_kumpul_syarat(e, tetap, auto, dalam_) akhir
                // sesudah cabang atau perulangan, baris berikutnya belum tentu tercapai
                jika st[0] != "ASSIGN" dan st[0] != "COMPOUND" dan st[0] != "CETAK" dan st[0] != "IDXASSIGN" dan st[0] != "PANGGIL" maka
                    jika kt_ada_keluar(st) == 1 atau st[0] == "COBA" atau st[0] == "KEMBALI" maka terus = 0 akhir
                akhir
            akhir
        akhir
    }
    untuk a dalam auto {
        angka ada = 0
        untuk t dalam h {
            jika kt_teks(t[0]) == kt_teks(a) maka ada = 1 akhir
        }
        jika ada == 0 maka h = _dorong(h, [a, "otomatis"]) akhir
    }
    kembali h
}

fungsi kt_janji_fungsi(node) {
    larik h = []
    larik isi = node[3]
    angka n = panjang(isi)
    kt_kumpul_janji(isi, h)
    larik j = kt_kumpul_janji(isi, h)
    jika panjang(j) > 0 atau n == 0 maka kembali j akhir
    // satu-satunya kembali ada di ujung, dan nilainya ditulis dengan parameter
    larik st = isi[n - 1]
    jika st[0] != "KEMBALI" maka kembali h akhir
    angka i = 0
    selama i < n - 1 {
        jika isi[i][0] != "JIKA" atau panjang(isi[i]) < 6 maka kembali h akhir
        i += 1
    }
    jika kt_dari_param(st[1], node[2]) == 0 maka kembali h akhir
    kembali [["BINOP", "==", ["VAR", "hasil", 0, 0], st[1]], "otomatis"]
}

fungsi kt_kumpul_janji(node, h) {
    jika tipe(node) != "larik" maka kembali h akhir
    jika panjang(node) > 5 maka
        jika tipe(node[0]) == "teks" maka
            jika node[0] == "JIKA" maka
                jika node[5] == "janji" maka kembali kt_tambah_janji(h, node[6]) akhir
            akhir
        akhir
    akhir
    untuk x dalam node { h = kt_kumpul_janji(x, h) }
    kembali h
}

fungsi kt_tambah_janji(h, e) {
    untuk x dalam h {
        jika kt_teks(x[0]) == kt_teks(e) maka kembali h akhir
    }
    kembali _dorong(h, [e, "tertulis"])
}

// jalan utamanya

fungsi kt_mulai(nama, params, badan, jatah) {
    KT_nama = []
    KT_nilai = []
    KT_mati = 0
    KT_diam = 0
    KT_tepi = []
    KT_balik = kosong
    KT_henti = kosong
    KT_lanjut = kosong
    KT_sisa = jatah
    KT_bingkai = [[nama, params, [], kt_asal(badan, petaBaru()), [], 0, 0]]
    KT_atas = cg_ya(nama == "")
    untuk p dalam params { kt_taruh(p, kt_apa()) }
    jika nama != "" maka petaIsi(KT_aktif, nama, 1) akhir
    kt_daftar(badan)
    jika nama != "" maka petaHapus(KT_aktif, nama) akhir
    kembali 0
}

// ringkasan setiap fungsi yang dibutuhkan pemeriksa fungsi lain
milik KT_ringkas = petaBaru()   // nama ("" = di luar fungsi) -> [diisi, diisi tanpa deklarasi, dipanggil, dipanggil dari coba]
milik KT_ikut    = petaBaru()   // fungsi yang ditelusuri selama pemeriksaan ini
angka KT_jatah   = 30000        // paling banyak langkah untuk satu fungsi

fungsi kt_telusur(node, m, dalam_) {
    // m = [diisi, lokal, tanpa deklarasi, dipanggil, dipanggil dari coba]
    jika tipe(node) != "larik" maka kembali 0 akhir
    jika panjang(node) == 0 maka kembali 0 akhir
    jika tipe(node[0]) == "teks" maka
        teks t = node[0]
        jika t == "ASSIGN" atau t == "COMPOUND" atau t == "UNTUK" maka
            petaTambahAngka(m[0], node[1], 1)
            jika t == "UNTUK" atau (t == "ASSIGN" dan panjang(node) > 4) maka petaIsi(m[1], node[1], 1) selain m[2] = _dorong(m[2], node[1]) akhir
        akhir
        jika t == "COBA" maka
            kt_telusur(node[1], m, 1)
            kembali kt_telusur(node[2], m, dalam_)
        akhir
        jika t == "PANGGIL" maka
            m[3] = _dorong(m[3], node[1])
            jika dalam_ == 1 maka m[4] = _dorong(m[4], node[1]) akhir
        akhir
    akhir
    untuk x dalam node { kt_telusur(x, m, dalam_) }
    kembali 0
}

fungsi kt_meringkas(f) {
    larik m = [petaBaru(), petaBaru(), [], [], []]
    untuk p dalam f[2] { petaIsi(m[1], p, 1) }
    kt_telusur(f[3], m, 0)
    larik luar = []
    untuk n dalam m[2] {
        jika petaAda(m[1], n) == salah maka luar = _dorong(luar, n) akhir
    }
    kembali [petaPasangan(m[0]), luar, m[3], m[4]]
}

fungsi kt_teks_ringkas(r) {
    larik d = []
    untuk p dalam r[0] { d = _dorong(d, p[0] + "=" + p[1]) }
    kembali gabung(urut(d), ",") + ";" + gabung(urut(r[1]), ",") + ";" + gabung(urut(r[2]), ",") + ";" + gabung(urut(r[3]), ",")
}

fungsi kt_konteks(fungsi_nodes, top_stmts) {
    // semua yang dibutuhkan sebelum fungsi mana pun bisa diperiksa
    KT_fn = petaBaru()
    KT_ringkas = petaBaru()
    KT_tetap = petaBaru()
    KT_aktif = petaBaru()
    untuk f dalam fungsi_nodes {
        petaIsi(KT_fn, f[1], f)
        petaIsi(KT_ringkas, f[1], kt_meringkas(f))
    }
    petaIsi(KT_ringkas, "", kt_meringkas(["", "", [], top_stmts, 0]))
    kembali kt_susun_konteks(fungsi_nodes)
}

fungsi kt_susun_konteks(fungsi_nodes) {
    // variabel global, siapa yang mengisinya, dan fungsi yang dipanggil dari dalam coba
    KT_isian = petaBaru()
    KT_luar = petaBaru()
    KT_global = petaBaru()
    KT_dicoba = petaBaru()
    larik luar = petaAmbil(KT_ringkas, "")
    untuk p dalam luar[0] {
        petaIsi(KT_global, p[0], 1)
        petaIsi(KT_isian, p[0], p[1])
    }
    larik antre = []
    untuk n dalam luar[3] { antre = _dorong(antre, n) }
    untuk f dalam fungsi_nodes {
        larik r = petaAmbil(KT_ringkas, f[1])
        untuk p2 dalam r[0] {
            jika petaAda(KT_global, p2[0]) maka petaTambahAngka(KT_isian, p2[0], p2[1]) akhir
        }
        untuk n2 dalam r[1] {
            jika petaAda(KT_global, n2) maka petaIsi(KT_luar, n2, 1) akhir
        }
        jika cg_strict(f[1]) == 1 maka
            untuk n3 dalam r[3] { antre = _dorong(antre, n3) }
        akhir
    }
    angka i = 0
    selama i < panjang(antre) {
        teks nama = antre[i]
        jika petaAda(KT_fn, nama) dan petaAda(KT_dicoba, nama) == salah maka
            petaIsi(KT_dicoba, nama, 1)
            untuk n4 dalam petaAmbil(KT_ringkas, nama)[2] { antre = _dorong(antre, n4) }
        akhir
        i += 1
    }
    kembali 0
}

fungsi kt_sidik_tetap() {
    // nama variabel global yang tidak pernah berubah -> nilainya
    milik m = petaBaru()
    untuk p dalam petaPasangan(KT_tetap) { petaIsi(m, p[0], kt_kunci(p[1])) }
    kembali m
}

fungsi kt_perlu(f) {
    jika panjang(f) > 5 maka kembali 0 akhir
    kembali cg_ya(cg_strict(f[1]) == 1 atau petaAda(PT_asal, f[1]))
}

fungsi kt_satu_fungsi(f, jatah) {
    // periksa satu fungsi dari awal -> [galat, peringatan, fungsi lain yang ditelusuri]. Hasilnya hanya
    // bergantung pada f, fungsi yang ditelusuri itu, dan konteksnya
    KT_salah = []
    KT_ingat = []
    KT_ikut = petaBaru()
    KT_putar = 1000
    KT_tahan = cg_ya(petaAda(KT_dicoba, f[1]))
    kt_mulai(f[1], f[2], f[3], jatah)
    kembali [KT_salah, KT_ingat, petaKunci(KT_ikut)]
}

fungsi kt_satukan(h, tambahan, nama) {
    // galat yang sama bisa terlihat dari dua fungsi; cukup sekali
    untuk s dalam tambahan {
        angka ada = 0
        untuk x dalam h {
            jika x[0] == s[0] dan x[1] == s[1] dan x[3] == nama maka ada = 1 akhir
        }
        jika ada == 0 maka h = _dorong(h, [s[0], s[1], s[2], nama]) akhir
    }
    kembali h
}

fungsi kt_bagi(perlu, tampil) {
    // periksa bagian-bagian daftar ini di beberapa proses -> [1 bila bagian itu bersih]
    angka n = panjang(perlu)
    angka bagian = min([kc_inti(), lantai(n / 2000)])
    jika bagian < 2 atau tampil == 1 maka kembali [0] akhir
    larik anak = []
    larik h = []
    angka k = 0
    selama k < bagian {
        angka pid = 0 - 1
        jika k < bagian - 1 maka
            mentah {
                angka64 r = syscall(57)
                pid = r
            }
        akhir
        anak = _dorong(anak, pid)
        jika pid <= 0 maka
            // pembantu, atau induk untuk bagian terakhir
            angka ada = 0
            angka i = lantai(n * k / bagian)
            angka ujung = lantai(n * (k + 1) / bagian)
            selama i < ujung dan ada == 0 {
                larik x = kt_satu_fungsi(perlu[i], KT_jatah)
                ada = panjang(x[0]) + panjang(x[1])
                i += 1
            }
            jika pid == 0 maka _sistemKeluar(cg_ya(ada > 0)) akhir
            h = _dorong(h, cg_ya(ada == 0))
        selain
            h = _dorong(h, 0)
        akhir
        k += 1
    }
    k = 0
    selama k < bagian {
        angka p = anak[k]
        jika p > 0 maka
            angka status = 1
            mentah {
                penunjuk<angka64> b = alokasi(16)
                angka64 q = p
                syscall(61, q, alamat(b), 0, 0)
                status = b[0]
                bebas(b)
            }
            // keluar dengan kode 0, bukan karena sinyal
            jika status % 65536 == 0 maka h[k] = 1 akhir
        akhir
        k += 1
    }
    kembali h
}

fungsi kt_periksa(fungsi_nodes, top_stmts, tampil) {
    // periksa seluruh program saat kompilasi biasa -> banyak galat
    jika _sistemEnvGet("LOOP_KONTRAK") == "mati" maka kembali 0 akhir
    KT_catat = tampil
    KT_memo = petaBaru()
    kt_konteks(fungsi_nodes, top_stmts)
    larik h = kt_satu_fungsi(["", "", [], top_stmts, 0], 100000)
    KT_memo = petaBaru()
    larik galat = kt_satukan([], h[0], "")
    larik ingat = kt_satukan([], h[1], "")
    larik perlu = []
    untuk f dalam fungsi_nodes {
        jika kt_perlu(f) == 1 maka perlu = _dorong(perlu, f) akhir
    }
    // program besar: bagian yang ternyata bersih menurut proses pembantu tidak perlu diulang di sini
    larik bersih_ = kt_bagi(perlu, tampil)
    angka bagian = panjang(bersih_)
    angka k = 0
    selama k < bagian {
        angka i = lantai(panjang(perlu) * k / bagian)
        angka ujung = lantai(panjang(perlu) * (k + 1) / bagian)
        selama i < ujung dan bersih_[k] == 0 {
            h = kt_satu_fungsi(perlu[i], KT_jatah)
            galat = kt_satukan(galat, h[0], perlu[i][1])
            ingat = kt_satukan(ingat, h[1], perlu[i][1])
            i += 1
        }
        k += 1
    }
    jika tampil == 1 maka kt_tampilkan(fungsi_nodes) akhir
    untuk p dalam ingat { tulisError(kt_laporan("PERINGATAN", p)) }
    untuk s dalam galat { cetak kt_laporan("KONTRAK", s) }
    kembali panjang(galat)
}

fungsi kt_baris_asal(nama, b) {
    // "modul.lp baris 5" atau "baris 5", dan isi barisnya
    teks path = petaAmbil(PT_asal, nama, "")
    jika path == "" maka kembali ["baris #{b}", trim(ambil_baris(G_src, b))] akhir
    kembali [potong(path, panjang(CG_dir_program), panjang(path)) + " baris #{b}", trim(ambil_baris(bacaFileTeks(path), b))]
}

fungsi kt_laporan(judul, s) {
    // s = [baris, pesan, jejak, fungsi tempatnya]
    larik t = kt_baris_asal(s[3], s[0])
    teks h = "#{judul} #{t[0]}: #{s[1]}\n  " + t[1]
    untuk j dalam s[2] {
        h = h + "\n  di dalam #{j[0]}()"
        jika cg_strict(j[0]) == 1 atau petaAda(PT_asal, j[0]) maka
            t = kt_baris_asal(j[0], j[1])
            h = h + " #{t[0]}: #{t[1]}"
        akhir
    }
    kembali h
}

// Pemeriksaan bertahap untuk satu program beserta semua modul buatannya sendiri, sebesar apa pun.
//
// Satuan kerjanya definisi, bukan berkas. Setiap berkas dipecah menjadi potongan, satu untuk setiap fungsi
// tingkat atas. Yang menetap di memori hanya teks sumber dan ringkasan setiap fungsi; pohon sintaks dibuat
// lagi dari teksnya saat dibutuhkan. Hasil pemeriksaan disimpan bersama indeks balik: untuk setiap fungsi,
// siapa saja yang hasilnya bergantung padanya. Jadi satu suntingan hanya menyentuh potongan itu, fungsi yang
// bergantung padanya, dan yang menyebut nama yang muncul atau hilang.
//
// Nomor baris di simpul ditulis sebagai nomor potongan * KC_SKALA + baris di dalam potongan, sehingga
// menyisipkan baris tidak mengubah simpul atau laporan mana pun.
angka KC_SKALA   = 1048576
larik KC_mod     = []           // [path, alias, sumber, [nomor potongan], kosong jadi nama variabel, nama fungsinya, [potongan berisi pernyataan luar], urutan selesai dibaca]
larik KC_ptg     = [0]          // nomor potongan -> [nomor modul, offset, panjang, baris, [[nama, nama asli, parameter]], isi luar, tanda khusus]
milik KC_letak   = petaBaru()   // nama fungsi -> nomor potongan
milik KC_kunci   = petaBaru()   // "modul::alias" -> nomor modul, atau pernyataan luar milik pustaka
milik KC_simpul  = petaBaru()   // nama fungsi -> simpulnya, simpanan sementara
angka KC_muat    = 3000        // paling banyak simpul yang disimpan
milik KC_lapor   = petaBaru()   // nama fungsi ("" = di luar fungsi) -> [galat, peringatan, nama yang salah]
milik KC_pemakai = petaBaru()   // nama fungsi -> [fungsi yang hasilnya bergantung padanya]
milik KC_dinamis = petaBaru()   // fungsi yang memanggil lewat variabel
milik KC_tunda   = petaBaru()   // nomor modul -> galat parse dari sumber yang belum bisa dipakai
larik KC_pust    = []           // fungsi dari pustaka dan bawaan
larik KC_ts      = []           // pernyataan di luar fungsi, menurut urutan jalannya
milik KC_modul   = petaBaru()   // berkas pustaka -> [waktu ubah, isi terparse]
milik KT_seluar  = petaBaru()   // nama -> banyak fungsi yang mengisinya tanpa deklarasi
teks  KC_utama   = ""           // berkas programnya
teks  KC_uji_dir = ""           // folder pengganti saat diuji
teks  KC_uji_utama = ""
angka KC_aman    = 0            // 1: galat parse dilempar, bukan menghentikan loopc
teks  KC_pesan   = ""           // galat parse terakhir
angka KC_baris_awal = 1         // nomor baris pertama untuk tok_mentah
angka KC_kosong_paksa = 0       // 1: kosong diperlakukan sebagai nama variabel
angka KC_dicek   = 0            // banyak fungsi yang diperiksa di putaran terakhir
angka KC_baris_total = 0
angka KC_selesai = 0            // banyak modul yang selesai dibaca

fungsi kc_prefix(a, b) {
    // banyaknya byte yang sama di awal
    angka hasil = 0
    mentah {
        penunjuk<angka64> pa = alamat(a)
        penunjuk<angka64> pb = alamat(b)
        angka64 n = panjang(a)
        angka64 nb = panjang(b)
        jika nb < n maka n = nb akhir
        angka64 k = 0
        selama k * 8 + 8 <= n dan pa[k] == pb[k] { k += 1 }
        penunjuk<angka8> ha = alamat(a)
        penunjuk<angka8> hb = alamat(b)
        angka64 i = k * 8
        selama i < n dan ha[i] == hb[i] { i += 1 }
        hasil = i
    }
    kembali hasil
}

fungsi kc_sufiks(a, b, paling) {
    // banyaknya byte yang sama di akhir, tidak lebih dari paling
    angka hasil = 0
    mentah {
        angka64 na = panjang(a)
        angka64 nb = panjang(b)
        angka64 n = paling
        angka64 i = 0
        angka64 aa = alamat(a)
        angka64 ab = alamat(b)
        angka64 sama = 1
        selama sama == 1 dan i + 8 <= n {
            penunjuk<angka64> pa = aa + na - i - 8
            penunjuk<angka64> pb = ab + nb - i - 8
            jika pa[0] == pb[0] maka i += 8 selain sama = 0 akhir
        }
        penunjuk<angka8> ha = aa
        penunjuk<angka8> hb = ab
        selama i < n dan ha[na - 1 - i] == hb[nb - 1 - i] { i += 1 }
        hasil = i
    }
    kembali hasil
}

fungsi kc_maju_baris(s, mulai, banyak) {
    // offset sesudah melewati sekian baris baru dari mulai
    angka hasil = 0
    mentah {
        penunjuk<angka8> p = alamat(s)
        angka64 n = panjang(s)
        angka64 i = mulai
        angka64 k = banyak
        selama k > 0 dan i < n {
            jika p[i] == 10 maka k -= 1 akhir
            i += 1
        }
        hasil = i
    }
    kembali hasil
}

fungsi kc_banyak_baris(s, a, b) {
    angka hasil = 0
    mentah {
        penunjuk<angka8> p = alamat(s)
        angka64 i = a
        angka64 ujung = b
        angka64 k = 0
        selama i < ujung {
            jika p[i] == 10 maka k += 1 akhir
            i += 1
        }
        hasil = k
    }
    kembali hasil
}

fungsi kc_awal_fungsi(s, o) {
    // 1 bila baris yang dimulai di offset o dibuka dengan kata fungsi, tak_aman, atau eksternal
    teks t = trim(potong(s, o, 60))
    kembali cg_ya(mulaiDengan(t, "fungsi ") atau mulaiDengan(t, "tak_aman ") atau mulaiDengan(t, "eksternal "))
}

fungsi kc_mtime(path) {
    // waktu ubah berkas dalam nanodetik, -1 bila tidak ada
    angka hasil = 0 - 1
    mentah {
        penunjuk<angka64> st = alokasi(160)
        angka64 r = syscall(4, path, alamat(st))
        jika r == 0 maka hasil = st[11] * 1000000000 + st[12] akhir
        bebas(st)
    }
    kembali hasil
}

fungsi kc_tidur(ms) {
    mentah {
        penunjuk<angka64> ts = alokasi(16)
        angka64 m = ms
        ts[0] = m / 1000
        ts[1] = (m % 1000) * 1000000
        syscall(35, alamat(ts), 0)
        bebas(ts)
    }
    kembali 0
}

fungsi kc_muat_pustaka(path) {
    angka mt = kc_mtime(path)
    milik ada = petaAmbil(KC_modul, path)
    jika ada != kosong maka
        jika ada[0] == mt maka kembali ada[1] akhir
    akhir
    teks simpan_src = G_src
    G_src = bacaFileTeks(path)
    larik body = parse_program(tokenisasi(G_src))[1]
    G_src = simpan_src
    petaIsi(KC_modul, path, [mt, body])
    kembali body
}

fungsi kc_cari(s, nama, mulai) {
    // letak nama di s mulai dari offset itu, atau -1
    angka hasil = 0 - 1
    mentah {
        penunjuk<angka8> p = alamat(s)
        penunjuk<angka8> q = alamat(nama)
        angka64 m = panjang(nama)
        angka64 n = panjang(s)
        angka64 i = mulai
        angka8 awal = q[0]
        n = n - m
        selama i <= n dan hasil < 0 {
            selama i <= n dan p[i] != awal { i += 1 }
            angka64 k = 0
            jika i <= n maka
                selama k < m dan p[i + k] == q[k] { k += 1 }
            akhir
            jika k == m maka hasil = i akhir
            i += 1
        }
    }
    kembali hasil
}

fungsi kc_nama_kumpul(node, ada, sebut) {
    // ada: nama yang diisi di fungsi ini; sebut: [jenis, nama, baris] yang dipakai
    jika tipe(node) != "larik" maka kembali sebut akhir
    jika panjang(node) == 0 maka kembali sebut akhir
    jika tipe(node[0]) == "teks" maka
        teks t = node[0]
        jika t == "ASSIGN" atau t == "COMPOUND" atau t == "UNTUK" maka petaIsi(ada, node[1], 1) akhir
        jika t == "COBA" maka petaIsi(ada, "e", 1) akhir
        jika t == "ASM" maka kembali sebut akhir
        jika t == "MENTAH" maka
            // operasi tingkat rendah punya nama sendiri; cukup catat variabel yang diisi di dalamnya
            kc_nama_kumpul(node[1], ada, [])
            kembali sebut
        akhir
        jika (t == "VAR" atau t == "PANGGIL") dan panjang(node) > 2 maka
            jika tipe(node[1]) == "teks" maka sebut = _dorong(sebut, [t, node[1], rd_cari_baris(node)]) akhir
        akhir
    akhir
    untuk x dalam node { sebut = kc_nama_kumpul(x, ada, sebut) }
    kembali sebut
}

fungsi kc_nama(f) {
    // nama yang tidak ada di mana pun -> [baris, pesan, jejak]
    milik ada = petaBaru()
    untuk p dalam f[2] { petaIsi(ada, p, 1) }
    petaIsi(ada, "argumen", 1)
    petaIsi(ada, "hasil", 1)
    larik sebut = kc_nama_kumpul(f[3], ada, [])
    larik h = []
    untuk s dalam sebut {
        jika petaAda(CG_rendah, s[1]) dan cg_pengguna(s[1]) == 0 maka
            h = _dorong(h, [s[2], cg_pesan_rendah(s[1]), []])
            lewati
        akhir
        jika petaAda(ada, s[1]) == salah dan petaAda(KT_global, s[1]) == salah dan cg_fungsi_dikenal(s[1]) == 0 maka
            jika s[0] == "VAR" maka
                h = _dorong(h, [s[2], "variabel '#{s[1]}' belum pernah diisi", []])
            selain
                h = _dorong(h, [s[2], "fungsi '#{s[1]}' tidak dikenal", []])
            akhir
        akhir
    }
    kembali h
}

fungsi kc_di_terminal() {
    // 1 bila masukan dan keluaran dua-duanya terminal
    angka hasil = 0
    mentah {
        penunjuk<angka8> b = alokasi(64)
        angka64 r = syscall(16, 0, 0x5401, alamat(b))
        angka64 q = syscall(16, 1, 0x5401, alamat(b))
        jika r == 0 dan q == 0 maka hasil = 1 akhir
        bebas(b)
    }
    kembali hasil
}

fungsi kc_ganti_diri(argv, sisa, mulai) {
    // ganti proses ini dengan loopc yang baru; argumennya argv lalu sisa mulai dari nomor itu
    untuk x dalam irisLarik(sisa, mulai, panjang(sisa) - 1) { argv = tambah(argv, x) }
    mentah {
        angka64 n = panjang(argv)
        penunjuk<angka64> a = alokasi((n + 1) * 8)
        angka64 i = 0
        selama i < n {
            teks s = argv[i]
            a[i] = alamat(s)
            i += 1
        }
        angka64 env = 0
        asm {
            "mov rax, qword [rel __envp]"
            "mov #{env}, rax"
        }
        syscall(59, "/proc/self/exe", a, env)
        bebas(a)
    }
    kembali 0
}

fungsi kc_isi(path) {
    // isi berkas; saat diuji dibaca dari versi yang sedang diuji
    jika KC_uji_dir != "" maka
        jika path == KC_utama dan KC_uji_utama != "" maka kembali bacaFileTeks(KC_uji_utama) akhir
        jika mulaiDengan(path, CG_dir_program) maka kembali bacaFileTeks(KC_uji_dir + potong(path, panjang(CG_dir_program), panjang(path))) akhir
    akhir
    kembali bacaFileTeks(path)
}

fungsi kc_tempat(b) {
    // nomor baris bersandi -> [nomor modul, baris di berkasnya]
    angka id = lantai(b / KC_SKALA)
    jika id == 0 atau id >= panjang(KC_ptg) maka kembali [0 - 1, b] akhir
    larik p = KC_ptg[id]
    kembali [p[0], p[3] + b % KC_SKALA - 1]
}

fungsi kc_nama_berkas(m) {
    // "" untuk berkas programnya, selain itu nama modulnya diikuti spasi
    jika m <= 0 maka kembali "" akhir
    teks path = KC_mod[m][0]
    kembali potong(path, panjang(CG_dir_program), panjang(path)) + " "
}

fungsi kc_teks_baris(m, b) {
    kembali trim(ambil_baris(KC_mod[m][2], b))
}

// memecah dan membaca berkas

fungsi kc_pecah(s) {
    // potongan kasar: [[offset, baris]] di setiap baris yang dimulai dengan fungsi, tak_aman, atau eksternal
    larik h = [[0, 1]]
    angka o = 0
    angka b = 1
    angka n = panjang(s)
    selama o >= 0 {
        angka lewat = 0
        mentah {
            penunjuk<angka8> p = alamat(s)
            angka64 i = o
            angka64 ujung = n
            angka64 k = 0
            angka64 dapat = 0
            selama i < ujung dan dapat == 0 {
                jika p[i] == 10 maka
                    k += 1
                    // f, t, e di awal baris
                    jika p[i + 1] == 102 atau p[i + 1] == 116 atau p[i + 1] == 101 maka dapat = 1 akhir
                akhir
                i += 1
            }
            lewat = k
            jika dapat == 1 maka o = i selain o = 0 - 1 akhir
        }
        b += lewat
        jika o >= 0 maka
            jika kc_awal_fungsi(s, o) == 1 maka h = _dorong(h, [o, b]) akhir
        akhir
    }
    kembali h
}

fungsi kc_urai_satu(s, id, kosong_) {
    // parse satu potongan -> simpul-simpulnya. Baris pertamanya menjadi baris 1 potongan id
    G_src = ""
    KC_kosong_paksa = kosong_
    KC_baris_awal = id * KC_SKALA + 1
    larik raw = tok_mentah(s)
    KC_baris_awal = 1
    P_tokens = lunakkan_token(raw)
    angka ada = KC_kosong_ada
    KC_kosong_paksa = 0
    P_pos = 0
    larik isi = []
    selama p_tipe() != "EOF" { isi = _dorong(isi, parse_stmt()) }
    KC_kosong_ada = ada
    kembali isi
}

fungsi kc_ujung_gantung() {
    // 1 bila token terakhir potongan yang baru diparse bisa menyatu dengan definisi sesudahnya
    angka n = panjang(P_tokens)
    jika n < 2 maka kembali 0 akhir
    teks v = P_tokens[n - 2][1]
    kembali cg_ya(v == "tak_aman" atau v == "eksternal" atau P_tokens[n - 2][0] == "KEMBALI")
}

fungsi kc_ada_blok(s) {
    kembali cg_ya(kc_cari(s, "/*", 0) >= 0 atau kc_cari(s, "*/", 0) >= 0)
}

fungsi kc_urai_bagian(s, offset, baris, terakhir) {
    // parse bagian berkas per potongan -> [[nomor potongan, offset, panjang, baris, isi]], atau kosong bila
    // batas potongannya tidak bisa dipastikan tanpa membaca seluruh berkas
    jika kc_ada_blok(s) == 1 maka kembali kosong akhir
    larik batas = kc_pecah(s)
    larik h = []
    angka gagal = 0
    angka i = 0
    angka n = panjang(batas)
    selama i < n dan gagal == 0 {
        angka o = batas[i][0]
        angka u = panjang(s)
        jika i + 1 < n maka u = batas[i + 1][0] akhir
        angka id = panjang(KC_ptg)
        KC_ptg = _dorong(KC_ptg, 0)
        larik isi = []
        coba { isi = kc_urai_satu(potong(s, o, u - o), id, 0) } tangkap { gagal = 1 }
        jika gagal == 0 maka
            jika KC_kosong_ada == 1 maka gagal = 1 akhir
            jika i + 1 < n atau terakhir == 0 maka
                jika kc_ujung_gantung() == 1 maka gagal = 1 akhir
            akhir
            h = _dorong(h, [id, offset + o, u - o, baris + batas[i][1] - 1, isi])
        akhir
        i += 1
    }
    KC_baris_awal = 1
    KC_kosong_paksa = 0
    jika gagal == 1 maka kembali kosong akhir
    kembali h
}

fungsi kc_urai_berkas(s) {
    // parse seluruh berkas -> [potongan, kosong jadi nama variabel]. Galat parse dilempar dengan baris aslinya
    milik cepat = kc_urai_bagian(s, 0, 1, 1)
    jika cepat != kosong maka kembali [cepat, 0] akhir
    // batasnya dari hasil parse sebenarnya
    G_src = s
    P_tokens = lunakkan_token(tok_mentah(s))
    angka kosong_ = KC_kosong_ada
    P_pos = 0
    larik batas = [[0, 1]]
    angka o = 0
    angka b = 1
    selama p_tipe() != "EOF" {
        angka bs = p_baris()
        jika bs > b dan (p_tipe() == "FUNGSI" atau p_val() == "tak_aman" atau p_val() == "eksternal") maka
            o = kc_maju_baris(s, o, bs - b)
            b = bs
            jika kc_awal_fungsi(s, o) == 1 maka batas = _dorong(batas, [o, b]) akhir
        akhir
        parse_stmt()
    }
    larik h = []
    angka i = 0
    selama i < panjang(batas) {
        angka u = panjang(s)
        jika i + 1 < panjang(batas) maka u = batas[i + 1][0] akhir
        angka id = panjang(KC_ptg)
        KC_ptg = _dorong(KC_ptg, 0)
        h = _dorong(h, [id, batas[i][0], u - batas[i][0], batas[i][1], kc_urai_satu(potong(s, batas[i][0], u - batas[i][0]), id, kosong_)])
        i += 1
    }
    kembali [h, kosong_]
}

fungsi kc_awali(nd, awalan, milik_) {
    // tambahkan awalan alias ke satu pernyataan modul; milik_ = nama fungsi modul itu
    jika nd[0] == "FUNGSI" maka
        larik lokal = cg_nama_lokal(nd[3], [])
        untuk p dalam nd[2] { lokal = _dorong(lokal, p) }
        cg_beri_awalan(nd[3], awalan, milik_, lokal)
        nd[1] = "#{awalan}_#{nd[1]}"
    selain
        cg_beri_awalan(nd, awalan, milik_, [])
    akhir
    kembali nd
}

fungsi kc_simpul(nama) {
    // simpul fungsi: dari pustaka, simpanan, atau diparse lagi dari teksnya
    milik nd = petaAmbil(KT_fn, nama)
    jika nd == kosong maka kembali kosong akhir
    jika tipe(nd) == "larik" maka kembali nd akhir
    nd = petaAmbil(KC_simpul, nama)
    jika nd != kosong maka kembali nd akhir
    kc_isi_potongan(petaAmbil(KC_letak, nama))
    kembali petaAmbil(KC_simpul, nama)
}

fungsi kc_simpan_simpul(nama, nd) {
    jika petaUkuran(KC_simpul) >= KC_muat maka KC_simpul = petaBaru() akhir
    petaIsi(KC_simpul, nama, nd)
    kembali 0
}

fungsi kc_isi_potongan(id) {
    // parse ulang satu potongan yang sudah terdaftar; fungsinya masuk simpanan
    larik p = KC_ptg[id]
    larik m = KC_mod[p[0]]
    larik simpan = [P_tokens, P_pos, G_src]
    larik isi = kc_urai_satu(potong(m[2], p[1], p[2]), id, m[4])
    P_tokens = simpan[0]
    P_pos = simpan[1]
    G_src = simpan[2]
    untuk nd dalam isi {
        jika m[1] != "" maka nd = kc_awali(nd, m[1], m[5]) akhir
        jika nd[0] == "FUNGSI" maka
            jika petaAmbil(KC_letak, nd[1], 0) == id maka kc_simpan_simpul(nd[1], nd) akhir
        akhir
    }
    kembali isi
}

// pendaftaran

fungsi kc_isi_luar(isi) {
    // pernyataan luar, dipisah di setiap pakai: ["S", simpul...] atau ["M", modul, alias, baris]
    larik h = []
    larik kini = ["S"]
    untuk nd dalam isi {
        jika nd[0] == "PAKAI" maka
            jika panjang(kini) > 1 maka h = _dorong(h, kini) akhir
            kini = ["S"]
            h = _dorong(h, ["M", nd[1], nd[3], nd[2]])
        selain
            jika nd[0] != "FUNGSI" dan nd[0] != "EKSTERNAL" maka kini = _dorong(kini, nd) akhir
        akhir
    }
    jika panjang(kini) > 1 maka h = _dorong(h, kini) akhir
    kembali h
}

fungsi kc_tanda(isi) {
    // bagian yang kalau berubah menuntut pembacaan ulang seluruh program
    teks t = ""
    untuk nd dalam isi {
        jika nd[0] == "PAKAI" maka t = t + "p " + nd[1] + ":" + nd[3] + "," akhir
        jika nd[0] == "EKSTERNAL" maka t = t + "e #{nd[1]} #{nd[2]} #{nd[3]} #{nd[4]} #{nd[5]}," akhir
        jika nd[0] == "FUNGSI" dan panjang(nd) > 5 maka t = t + "t #{nd[1]} #{nd[2]} #{nd[5]} #{nd[6]}," akhir
    }
    kembali t
}

fungsi kc_boleh_daftar(m, nama) {
    // 0 bila fungsi modul ini tertutup oleh bawaan atau oleh fungsi program
    jika m == 0 maka kembali 1 akhir
    jika KC_mod[m][1] == "" dan cg_nama_bawaan(nama) == 1 maka kembali 0 akhir
    kembali 1 - cg_pengguna(nama)
}

fungsi kc_daftar(m, id, nd, asli) {
    // catat satu fungsi milik program
    teks nama = nd[1]
    petaIsi(KC_letak, nama, id)
    petaIsi(KT_fn, nama, 1)
    petaIsi(PT_arity, nama, panjang(nd[2]))
    petaIsi(PT_dikenal, nama, 1)
    jika m == 0 maka petaIsi(PT_strict, nama, 1) akhir
    jika panjang(nd) > 5 maka rs_daftar(nama, nd[2], nd[5], nd[6], "", "") akhir
    kc_simpan_simpul(nama, nd)
    KC_ptg[id][4] = _dorong(KC_ptg[id][4], [nama, asli, panjang(nd[2])])
    // saat pertama dibaca, ringkasannya langsung dicatat selagi simpulnya masih ada
    jika KC_awal == 1 maka kc_catat_benih(kc_isi_ringkas(nama, nd), 1) akhir
    kembali 0
}

fungsi kc_dua_kali(nama, baris) {
    p_gagal("fungsi '#{nama}' didefinisikan dua kali. Kalau asalnya dari dua modul, pakai salah satunya dengan 'sebagai'", baris)
}

fungsi kc_modul_baru(path, alias) {
    // baca satu berkas milik program, dan modul yang dipakainya
    angka m = panjang(KC_mod)
    teks src = kc_isi(path)
    KC_mod = _dorong(KC_mod, [path, alias, src, [], 0, petaBaru(), [], 0])
    larik urai = []
    angka gagal = 0
    KC_berkas_galat = m
    coba { urai = kc_urai_berkas(src) } tangkap { gagal = 1 }
    KC_baris_awal = 1
    KC_kosong_paksa = 0
    jika gagal == 1 maka
        petaIsi(KC_tunda, m, KC_pesan)
        KC_mod[m][2] = ""
        kembali m
    akhir
    KC_mod[m][4] = urai[1]
    KC_baris_total += kc_banyak_baris(src, 0, panjang(src))
    untuk u dalam urai[0] {
        untuk nd dalam u[4] {
            jika nd[0] == "FUNGSI" atau nd[0] == "EKSTERNAL" maka petaIsi(KC_mod[m][5], nd[1], 1) akhir
            jika m == 0 dan nd[0] == "FUNGSI" maka
                CG_nama_pengguna = _dorong(CG_nama_pengguna, nd[1])
                petaIsi(PT_pengguna, nd[1], 1)
            akhir
        }
    }
    larik ids = []
    larik luar = []
    untuk u2 dalam urai[0] {
        angka id = u2[0]
        ids = _dorong(ids, id)
        KC_ptg[id] = [m, u2[1], u2[2], u2[3], [], [], kc_tanda(u2[4])]
        kc_pasang(m, id, u2[4], 1)
        jika panjang(KC_ptg[id][5]) > 0 maka luar = _dorong(luar, id) akhir
    }
    KC_mod[m][3] = ids
    KC_mod[m][6] = luar
    KC_selesai += 1
    KC_mod[m][7] = KC_selesai
    kembali m
}

fungsi kc_pasang(m, id, isi, muat) {
    // daftarkan isi satu potongan; muat = 1: modul yang disebut pakai ikut dibaca
    teks alias = KC_mod[m][1]
    untuk nd dalam isi {
        teks asli = ""
        jika nd[0] == "FUNGSI" maka asli = nd[1] akhir
        jika alias != "" maka nd = kc_awali(nd, alias, KC_mod[m][5]) akhir
        jika nd[0] == "FUNGSI" maka
            jika kc_boleh_daftar(m, nd[1]) == 1 maka
                jika petaAda(KC_letak, nd[1]) atau cg_nama_dari_modul(nd[1]) == 1 maka kc_dua_kali(nd[1], nd[4]) akhir
                kc_daftar(m, id, nd, asli)
            akhir
        akhir
        jika nd[0] == "EKSTERNAL" maka rs_eksternal(nd, nd[1]) akhir
        jika nd[0] == "PAKAI" dan muat == 1 maka kc_pakai(nd[1], nd[3], nd[2]) akhir
    }
    KC_ptg[id][5] = kc_isi_luar(isi)
    kembali 0
}

fungsi kc_pakai(modnama, alias, baris) {
    teks kunci = "#{modnama}::#{alias}"
    jika petaAda(KC_kunci, kunci) maka kembali 0 akhir
    jika kc_mtime("#{CG_dir_pustaka}#{modnama}.lp") >= 0 atau kc_mtime("#{CG_dir_program}paket/#{modnama}/#{modnama}.lp") >= 0 maka
        petaIsi(KC_kunci, kunci, [])
        larik h = [KC_pust, []]
        jika modnama == "net" maka h = cg_muat_modul("_net", "", baris, h[0], h[1], 2) akhir
        h = cg_muat_modul(modnama, alias, baris, h[0], h[1], 1)
        KC_pust = h[0]
        petaIsi(KC_kunci, kunci, h[1])
        kembali 0
    akhir
    teks path = "#{CG_dir_program}#{modnama}.lp"
    jika kc_isi(path) == "" maka p_gagal("pakai: modul '#{modnama}' tidak ditemukan (dicari di #{path})", baris) akhir
    petaIsi(KC_kunci, kunci, panjang(KC_mod))
    kc_modul_baru(path, alias)
    kembali 0
}

fungsi kc_urut_luar(m, sudah, h) {
    // rangkai pernyataan di luar fungsi menurut urutan jalannya
    untuk id dalam KC_mod[m][6] {
        untuk x dalam KC_ptg[id][5] {
            jika x[0] == "S" maka
                angka i = 1
                selama i < panjang(x) {
                    h = _dorong(h, x[i])
                    i += 1
                }
            selain
                teks kunci = "#{x[1]}::#{x[2]}"
                jika petaAda(sudah, kunci) == salah maka
                    petaIsi(sudah, kunci, 1)
                    milik isi = petaAmbil(KC_kunci, kunci)
                    jika tipe(isi) == "angka" maka
                        h = kc_urut_luar(isi, sudah, h)
                    selain
                        jika isi != kosong maka
                            untuk nd dalam isi { h = _dorong(h, nd) }
                        akhir
                    akhir
                akhir
            akhir
        }
    }
    kembali h
}

// konteks: siapa mengisi variabel apa

fungsi kc_catat_ringkas(nama, r, tambah_) {
    // masukkan (1) atau keluarkan (-1) ringkasan satu fungsi dari hitungan bersama
    untuk p dalam r[0] { petaTambahAngka(KT_isian, p[0], p[1] * tambah_) }
    untuk n dalam r[1] {
        petaTambahAngka(KT_seluar, n, tambah_)
        jika petaAmbil(KT_seluar, n, 0) > 0 maka petaIsi(KT_luar, n, 1) selain petaHapus(KT_luar, n) akhir
    }
    jika nama == "" maka
        untuk p2 dalam r[0] {
            jika tambah_ == 1 maka petaIsi(KT_global, p2[0], 1) selain petaHapus(KT_global, p2[0]) akhir
        }
    akhir
    kembali 0
}

fungsi kc_ringkas(nama) {
    // ringkasan tersimpan sebagai teks supaya hemat memori
    teks s = petaAmbil(KT_ringkas, nama, "")
    jika s == "" maka kembali [[], [], [], []] akhir
    larik b = pisah(s, ";")
    larik h = []
    untuk p dalam kc_pisah(b[0]) {
        larik x = pisah(p, "=")
        h = _dorong(h, [x[0], teksAngka(x[1])])
    }
    kembali [h, kc_pisah(b[1]), kc_pisah(b[2]), kc_pisah(b[3])]
}

fungsi kc_pisah(s) {
    jika s == "" maka kembali [] akhir
    kembali pisah(s, ",")
}

fungsi kc_isi_ringkas(nama, node) {
    larik r = kt_meringkas(node)
    petaIsi(KT_ringkas, nama, kt_teks_ringkas(r))
    kc_catat_ringkas(nama, r, 1)
    // memanggil lewat variabel lokal: artinya bisa berubah bila muncul fungsi bernama sama
    jika nama != "" maka
        milik m = petaBaru()
        untuk p dalam r[0] { petaIsi(m, p[0], 1) }
        untuk q dalam node[2] { petaIsi(m, q, 1) }
        angka ada = 0
        untuk c dalam r[2] {
            jika petaAda(m, c) maka ada = 1 akhir
        }
        jika ada == 1 maka petaIsi(KC_dinamis, nama, 1) selain petaHapus(KC_dinamis, nama) akhir
    akhir
    kembali r
}

fungsi kc_susun_dicoba() {
    // fungsi yang bisa dipanggil dari dalam coba, langsung atau tidak
    milik lama = KT_dicoba
    KT_dicoba = petaBaru()
    larik antre = petaKunci(KC_benih)
    angka i = 0
    selama i < panjang(antre) {
        teks nama = antre[i]
        jika petaAda(KT_fn, nama) dan petaAda(KT_dicoba, nama) == salah maka
            petaIsi(KT_dicoba, nama, 1)
            untuk n dalam kc_ringkas(nama)[2] { antre = _dorong(antre, n) }
        akhir
        i += 1
    }
    kembali kc_beda_peta(lama, KT_dicoba)
}
milik KC_benih = petaBaru()     // nama yang disebut di dalam coba -> berapa kali

fungsi kc_catat_benih(r, tambah_) {
    untuk n dalam r[3] {
        petaTambahAngka(KC_benih, n, tambah_)
        jika petaAmbil(KC_benih, n, 0) <= 0 maka petaHapus(KC_benih, n) akhir
    }
    kembali 0
}

// memeriksa

fungsi kc_catat_pemakai(x, nama) {
    // hasil pemeriksaan nama bergantung pada isi x
    milik daftar = petaAmbil(KC_pemakai, x)
    jika daftar == kosong maka
        petaIsi(KC_pemakai, x, [nama])
        kembali 0
    akhir
    angka n = panjang(daftar)
    angka ada = 0
    jika n < 40 maka ada = cg_ud_ada(daftar, nama) selain ada = cg_ya(daftar[n - 1] == nama) akhir
    jika ada == 0 maka petaIsi(KC_pemakai, x, tambah(daftar, nama)) akhir
    kembali 0
}

fungsi kc_jalankan(nama) {
    KC_dicek += 1
    larik f = ["", "", [], KC_ts, 0]
    angka jatah = 100000
    jika nama != "" maka
        f = kc_simpul(nama)
        jatah = KT_jatah
        // fungsi tak_aman hanya ditelusuri, tidak diperiksa sendiri
        jika panjang(f) > 5 maka kembali 0 akhir
    akhir
    larik h = kt_satu_fungsi(f, jatah)
    // selama bagian luar diperiksa, nilai variabel global belum lengkap
    jika nama == "" maka KT_memo = petaBaru() akhir
    larik salah_nama = kc_nama(f)
    jika KC_anak == 1 maka
        jika panjang(h[0]) + panjang(h[1]) + panjang(salah_nama) > 0 maka
            KC_hasil = KC_hasil + "!" + nama + "\t\n"
        selain
            // dirangkai dulu di variabel lokal, supaya KC_hasil bisa ditambah di tempat
            teks satu = nama + "\t" + gabung(h[2], ",") + "\n"
            jika panjang(h[2]) > 0 maka KC_hasil = KC_hasil + satu akhir
        akhir
        kembali 0
    akhir
    untuk x dalam h[2] { kc_catat_pemakai(x, nama) }
    jika panjang(h[0]) + panjang(h[1]) + panjang(salah_nama) > 0 maka
        petaIsi(KC_lapor, nama, [h[0], h[1], salah_nama])
    selain
        petaHapus(KC_lapor, nama)
    akhir
    kembali 0
}

angka KC_anak = 0               // 1 di proses pembantu: hasilnya ditulis, bukan disimpan
teks  KC_hasil = ""             // "nama<tab>yang ditelusuri", diawali ! bila ada laporannya

fungsi kc_inti() {
    // banyak inti yang boleh dipakai, paling banyak 16
    angka hasil = 0
    mentah {
        penunjuk<angka64> b = alokasi(1024)
        syscall(204, 0, 1024, alamat(b))
        angka64 i = 0
        angka64 k = 0
        selama i < 128 {
            angka64 x = b[i]
            selama x != 0 {
                k += 1
                x = bitAND(x, x - 1)
            }
            i += 1
        }
        hasil = k
        bebas(b)
    }
    kembali min([hasil, 16])
}

fungsi folder_sementara() {
    // $TMPDIR bila ada, karena Android tidak punya /tmp. Namanya masuk ke perintah shell, jadi hanya
    // huruf, angka, dan / . _ - yang diterima
    teks d = _sistemEnvGet("TMPDIR")
    jika d == "" atau karakter(d, 0) != "/" maka kembali "/tmp" akhir
    angka i = 0
    selama i < panjang(d) {
        teks c = karakter(d, i)
        jika tidak adalah_angka(c) dan cariTeks("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ/._-", c) < 0 maka kembali "/tmp" akhir
        i += 1
    }
    kembali d
}

fungsi kc_jalankan_semua(nama) {
    // periksa semua fungsi. Program besar dibagi ke beberapa proses, satu untuk setiap inti
    angka n = panjang(nama)
    angka bagian = min([kc_inti(), lantai(n / 2000)])
    jika bagian < 2 maka
        untuk x dalam nama { kc_jalankan(x) }
        kembali 0
    akhir
    teks dasar = "#{folder_sementara()}/loop-cek-#{_sistemPID()}-"
    larik anak = []
    angka k = 1
    selama k < bagian {
        angka pid = 0 - 1
        mentah {
            angka64 r = syscall(57)
            pid = r
        }
        jika pid == 0 maka
            KC_anak = 1
            kc_jalankan_bagian(nama, k, bagian)
            tulisFileTeks(dasar + k, KC_hasil + "selesai")
            _sistemKeluar(0)
        akhir
        anak = _dorong(anak, [k, pid])
        k += 1
    }
    kc_jalankan_bagian(nama, 0, bagian)
    untuk a dalam anak {
        angka p = a[1]
        jika p > 0 maka
            mentah {
                angka64 q = p
                syscall(61, q, 0, 0, 0)
            }
        akhir
        teks s = bacaFileTeks(dasar + a[0])
        mentah {
            teks path = dasar + a[0]
            syscall(87, path)
        }
        jika akhiriDengan(s, "selesai") == salah maka
            // pembantunya tidak selesai, misalnya kehabisan memori
            kc_jalankan_bagian(nama, a[0], bagian)
        selain
            untuk b dalam kc_baris(s) { kc_terima(b) }
        akhir
    }
    KC_dicek = n + 1
    kembali 0
}

fungsi kc_jalankan_bagian(nama, k, bagian) {
    // potongan berurutan, supaya fungsi yang saling memanggil dikerjakan proses yang sama
    angka i = lantai(panjang(nama) * k / bagian)
    angka ujung = lantai(panjang(nama) * (k + 1) / bagian)
    selama i < ujung {
        kc_jalankan(nama[i])
        i += 1
    }
    kembali 0
}

fungsi kc_baris(s) {
    // pecah teks yang sangat panjang menjadi baris, sekali jalan
    larik h = []
    mentah {
        penunjuk<angka8> p = alamat(s)
        angka64 n = panjang(s)
        angka64 awal = 0
        angka64 i = 0
        selama i < n {
            jika p[i] == 10 maka
                penunjuk<angka8> q = alamat(p) + awal
                angka64 pj = i - awal
                teks satu = bungkusTeks(q, pj)
                h = tambah(h, satu)
                awal = i + 1
            akhir
            i += 1
        }
    }
    kembali h
}

fungsi kc_terima(b) {
    // satu baris hasil proses pembantu
    angka t = cariTeks(b, "\t")
    jika t < 0 maka kembali 0 akhir
    jika karakter(b, 0) == "!" maka kembali kc_jalankan(potong(b, 1, t - 1)) akhir
    teks nama = potong(b, 0, t)
    untuk x dalam pisah(potong(b, t + 1, panjang(b)), ",") { kc_catat_pemakai(x, nama) }
    kembali 0
}

fungsi kc_dari_awal() {
    // baca dan periksa seluruh program
    KC_mod = []
    KC_ptg = [0]
    KC_letak = petaBaru()
    KC_kunci = petaBaru()
    KC_simpul = petaBaru()
    KC_lapor = petaBaru()
    KC_pemakai = petaBaru()
    KC_dinamis = petaBaru()
    KC_tunda = petaBaru()
    KC_benih = petaBaru()
    KT_memo = petaBaru()
    KC_pust = []
    KC_dicek = 0
    KC_baris_total = 0
    KT_fn = petaBaru()
    KT_ringkas = petaBaru()
    KT_tetap = petaBaru()
    KT_aktif = petaBaru()
    KT_isian = petaBaru()
    KT_luar = petaBaru()
    KT_seluar = petaBaru()
    KT_global = petaBaru()
    KT_dicoba = petaBaru()
    CG_dir_pustaka = cg_cari_pustaka()
    CG_pakai_loaded = []
    RD_taut = []
    PT_bawaan = petaBaru()
    PT_strict = petaBaru()
    PT_dikenal = petaBaru()
    PT_dikenal_n = 0
    PT_arity = petaBaru()
    PT_pengguna = petaBaru()
    PT_modul = petaBaru()
    PT_modul_n = 0
    PT_pengguna_n = 0
    CG_known_funcs = cg_fungsi_dasar()
    CG_nama_pengguna = []
    CG_nama_modul = []
    cg_daftar_arity("acakAngka", 2)
    larik bawaan_body = kc_muat_pustaka("#{CG_dir_pustaka}_bawaan.lp")
    untuk b dalam bawaan_body {
        jika b[0] == "FUNGSI" maka petaIsi(PT_bawaan, b[1], 1) akhir
    }
    untuk nm dalam CG_known_funcs { petaIsi(PT_bawaan, nm, 1) }
    KC_awal = 1
    kc_ruang(67108864)
    kc_modul_baru(KC_utama, "")
    larik semua = []
    untuk x dalam KC_mod[0][3] {
        larik isi = kc_isi_potongan(x)
        jika panjang(isi) > 0 maka semua = _dorong(semua, isi) akhir
    }
    jika cg_butuh_net(semua) == 1 dan petaAda(KC_kunci, "net::") == salah maka
        larik hn = cg_muat_modul("_net", "", 0, KC_pust, [], 2)
        KC_pust = hn[0]
    akhir
    KC_net = cg_butuh_net(semua)
    untuk b2 dalam bawaan_body {
        jika b2[0] == "FUNGSI" dan cg_fungsi_dikenal(b2[1]) == 0 maka
            KC_pust = _dorong(KC_pust, b2)
            petaIsi(PT_dikenal, b2[1], 1)
            cg_daftar_arity(b2[1], panjang(b2[2]))
            jika panjang(b2) > 5 maka rs_daftar(b2[1], b2[2], b2[5], b2[6], "", "") akhir
        akhir
    }
    KC_ts = kc_urut_luar(0, petaBaru(), [])
    untuk f dalam KC_pust {
        petaIsi(KT_fn, f[1], f)
        kc_isi_ringkas(f[1], f)
    }
    kc_catat_benih(kc_isi_ringkas("", ["", "", [], KC_ts, 0]), 1)
    larik nama_ = petaKunci(KC_letak)
    KC_awal = 0
    kc_susun_dicoba()
    kc_jalankan("")
    kc_jalankan_semua(nama_)
    kembali 0
}
angka KC_awal = 0              // 1 selama program pertama kali dibaca
angka KC_net = 0                // 1 bila programnya memakai fungsi jaringan tanpa pakai net

// menyunting

fungsi kc_potongan_di(ids, o) {
    // letak potongan terakhir yang mulainya tidak lebih dari o
    angka lo = 0
    angka hi = panjang(ids) - 1
    selama lo < hi {
        angka t = lantai((lo + hi + 1) / 2)
        jika KC_ptg[ids[t]][1] <= o maka lo = t selain hi = t - 1 akhir
    }
    kembali lo
}

fungsi kc_tandai(nama, kotor, hanya) {
    // semua definisi di potongan yang menyebut nama ini ikut diperiksa ulang; hanya >= 0: cukup di modul itu
    angka m = 0
    jika hanya >= 0 maka m = hanya akhir
    selama m < panjang(KC_mod) {
        larik md = KC_mod[m]
        angka o = kc_cari(md[2], nama, 0)
        selama o >= 0 {
            larik p = KC_ptg[md[3][kc_potongan_di(md[3], o)]]
            untuk x dalam p[4] { petaIsi(kotor, x[0], 1) }
            jika panjang(p[5]) > 0 maka petaIsi(kotor, "", 1) akhir
            o = kc_cari(md[2], nama, p[1] + p[2])
        }
        jika hanya >= 0 maka kembali 0 akhir
        m += 1
    }
    kembali 0
}

fungsi kc_status(n) {
    // yang memengaruhi pemeriksaan tentang sebuah nama variabel
    jika petaAda(KT_global, n) == salah maka kembali "" akhir
    kembali "" + cg_ya(petaAmbil(KT_isian, n, 0) == 1) + cg_ya(petaAda(KT_luar, n))
}

fungsi kc_beda_peta(a, b) {
    // kunci yang nilainya berbeda
    larik h = []
    untuk p dalam petaPasangan(a) {
        jika petaAmbil(b, p[0], "") != p[1] maka h = _dorong(h, p[0]) akhir
    }
    untuk k dalam petaKunci(b) {
        jika petaAda(a, k) == salah maka h = _dorong(h, k) akhir
    }
    kembali h
}

fungsi kc_sunting(m, src) {
    // berkas modul m sekarang berisi src. 1 bila berhasil, 0 bila seluruh program harus dibaca ulang.
    // Galat parse dilempar sebelum ada yang diubah
    larik md = KC_mod[m]
    teks lama = md[2]
    angka na = panjang(lama)
    angka nb = panjang(src)
    larik ids = md[3]
    angka p = kc_prefix(lama, src)
    jika p == na dan p == nb maka kembali 1 akhir
    angka paling = na - p
    jika nb - p < paling maka paling = nb - p akhir
    angka q = kc_sufiks(lama, src, paling)
    // yang tepat bersentuhan dengan suntingan ikut dikerjakan
    angka a = 0
    angka z = panjang(ids) - 1
    milik ganti = kosong
    angka mulai = 0
    jika z >= 0 dan md[4] == 0 maka
        jika p > 0 maka a = kc_potongan_di(ids, p - 1) akhir
        z = kc_potongan_di(ids, na - q)
        mulai = KC_ptg[ids[a]][1]
        angka ujung = KC_ptg[ids[z]][1] + KC_ptg[ids[z]][2]
        jika kc_ada_blok(potong(lama, mulai, ujung - mulai)) == 0 maka
            ganti = kc_urai_bagian(potong(src, mulai, ujung + nb - na - mulai), mulai, KC_ptg[ids[a]][3], cg_ya(z == panjang(ids) - 1))
        akhir
    akhir
    angka kosong_ = 0
    jika ganti == kosong maka
        a = 0
        z = panjang(ids) - 1
        KC_berkas_galat = m
        larik urai = kc_urai_berkas(src)
        ganti = urai[0]
        kosong_ = urai[1]
    akhir

    KC_lama_ujung = 0
    jika z >= 0 maka KC_lama_ujung = KC_ptg[ids[z]][1] + KC_ptg[ids[z]][2] akhir

    // bandingkan yang lama dengan yang baru sebelum mengubah apa pun
    teks tanda_lama = ""
    teks tanda_baru = ""
    milik nama_lama = petaBaru()
    angka luar_ = 0
    angka i = a
    selama i <= z {
        larik pl = KC_ptg[ids[i]]
        tanda_lama = tanda_lama + pl[6]
        untuk x dalam pl[4] { petaIsi(nama_lama, x[0], x) }
        jika panjang(pl[5]) > 0 maka luar_ = 1 akhir
        i += 1
    }
    untuk g0 dalam ganti { tanda_baru = tanda_baru + kc_tanda(g0[4]) }
    jika tanda_lama != tanda_baru maka kembali 0 akhir
    milik nama_baru = petaBaru()
    milik ganda = petaBaru()
    untuk g dalam ganti {
        jika panjang(kc_isi_luar(g[4])) > 0 maka luar_ = 1 akhir
        untuk nd dalam g[4] {
            jika nd[0] == "FUNGSI" maka
                teks nama = nd[1]
                jika md[1] != "" maka nama = "#{md[1]}_#{nama}" akhir
                angka tertutup = 0
                jika m > 0 dan md[1] == "" dan cg_nama_bawaan(nama) == 1 maka tertutup = 1 akhir
                jika m > 0 dan cg_pengguna(nama) == 1 maka tertutup = 1 akhir
                jika tertutup == 0 maka
                    // fungsi program yang menutupi nama lain mengubah arti nama itu di mana-mana
                    jika petaAda(nama_lama, nama) == salah dan petaAda(KC_letak, nama) == salah dan cg_fungsi_dikenal(nama) == 1 maka kembali 0 akhir
                    angka dua = cg_ya(petaAda(nama_baru, nama) atau cg_nama_dari_modul(nama) == 1)
                    jika petaAda(KC_letak, nama) dan petaAda(nama_lama, nama) == salah maka
                        // di program utama, nama yang sama dengan milik modul menutupinya
                        jika m == 0 dan KC_ptg[petaAmbil(KC_letak, nama)][0] != 0 maka kembali 0 akhir
                        dua = 1
                    akhir
                    jika dua == 1 maka petaIsi(ganda, nama, 1) akhir
                    petaIsi(nama_baru, nama, [nama, nd[1], panjang(nd[2])])
                akhir
            akhir
        }
    }
    jika petaUkuran(ganda) > 0 maka
        angka bg = kc_baris_ganda(m, ganda, ganti, src, kc_banyak_baris(src, 0, nb) - kc_banyak_baris(lama, 0, na))
        G_src = src
        KC_berkas_galat = m
        // yang dilaporkan definisi yang belakangan dibaca, walaupun itu di berkas lain
        angka idg = petaAmbil(KC_letak, KC_nama_ganda, 0)
        jika idg > 0 maka
            angka mg = KC_ptg[idg][0]
            jika mg != m dan KC_mod[mg][7] > md[7] maka
                bg = kc_tempat(kc_simpul(KC_nama_ganda)[4])[1]
                KC_berkas_galat = mg
                G_src = KC_mod[mg][2]
            akhir
        akhir
        kc_dua_kali(KC_nama_ganda, bg)
    akhir
    // menghapus fungsi yang tadinya menutupi bawaan atau fungsi modul
    larik hilang = []
    larik muncul = []
    untuk x2 dalam petaPasangan(nama_lama) {
        milik xb = petaAmbil(nama_baru, x2[0])
        jika xb == kosong maka
            jika petaAda(PT_bawaan, x2[0]) maka kembali 0 akhir
            jika m == 0 dan panjang(KC_mod) > 1 maka
                angka mm = 1
                selama mm < panjang(KC_mod) {
                    jika petaAda(KC_mod[mm][5], x2[0]) dan KC_mod[mm][1] == "" maka kembali 0 akhir
                    mm += 1
                }
            akhir
            hilang = _dorong(hilang, x2[1])
        selain
            jika xb[2] != x2[1][2] maka hilang = _dorong(hilang, x2[1]) akhir
        akhir
    }
    untuk x3 dalam petaPasangan(nama_baru) {
        jika petaAda(nama_lama, x3[0]) == salah maka muncul = _dorong(muncul, x3[1]) akhir
    }
    jika panjang(hilang) > 40 maka kembali 0 akhir

    // mulai mengubah
    angka geser = kc_banyak_baris(src, 0, nb) - kc_banyak_baris(lama, 0, na)
    KC_baris_total += geser
    milik kotor = petaBaru()
    // yang menyebut nama yang hilang dicari di teks lama
    untuk h1 dalam hilang { kc_tandai(h1[1], kotor, 0 - 1) }
    milik calon = petaBaru()        // nama variabel -> keadaannya sebelum diubah
    angka panggilan_beda = 0
    milik ring_lama = petaBaru()
    larik nama_semua = petaKunci(nama_lama)
    jika luar_ == 1 maka nama_semua = _dorong(nama_semua, "") akhir
    untuk n1 dalam nama_semua { petaIsi(ring_lama, n1, kc_ringkas(n1)) }

    larik baru_ids = []
    i = 0
    selama i < a {
        baru_ids = _dorong(baru_ids, ids[i])
        i += 1
    }
    untuk x4 dalam petaKunci(nama_lama) {
        petaHapus(KC_letak, x4)
        petaHapus(KT_fn, x4)
        petaHapus(PT_arity, x4)
        petaHapus(PT_dikenal, x4)
        petaHapus(PT_strict, x4)
        petaHapus(KC_simpul, x4)
    }
    selama i <= z {
        untuk x5 dalam KC_ptg[ids[i]][4] { petaHapus(md[5], x5[1]) }
        KC_ptg[ids[i]] = 0
        i += 1
    }
    md[2] = src
    md[4] = kosong_
    untuk g2 dalam ganti {
        untuk nd2 dalam g2[4] {
            jika nd2[0] == "FUNGSI" atau nd2[0] == "EKSTERNAL" maka petaIsi(md[5], nd2[1], 1) akhir
        }
    }
    jika m == 0 maka
        untuk x6 dalam hilang { petaHapus(PT_pengguna, x6[0]) }
        untuk x7 dalam petaKunci(nama_baru) { petaIsi(PT_pengguna, x7, 1) }
    akhir
    untuk g3 dalam ganti {
        baru_ids = _dorong(baru_ids, g3[0])
        KC_ptg[g3[0]] = [m, g3[1], g3[2], g3[3], [], [], kc_tanda(g3[4])]
        kc_pasang(m, g3[0], g3[4], 0)
    }
    selama i < panjang(ids) {
        larik pg = KC_ptg[ids[i]]
        pg[1] = pg[1] + nb - na
        pg[3] = pg[3] + geser
        baru_ids = _dorong(baru_ids, ids[i])
        i += 1
    }
    md[3] = baru_ids

    // nama yang muncul: yang tadinya salah nama, yang memanggil lewat variabel, dan isi modul beralias
    jika panjang(muncul) > 0 maka
        untuk l1 dalam petaPasangan(KC_lapor) {
            jika panjang(l1[1][2]) > 0 maka petaIsi(kotor, l1[0], 1) akhir
        }
        untuk l2 dalam petaKunci(KC_dinamis) { petaIsi(kotor, l2, 1) }
    akhir
    jika md[1] != "" maka
        untuk h2 dalam hilang { kc_segarkan_alias(m, h2[1], kotor) }
        untuk h3 dalam muncul { kc_segarkan_alias(m, h3[1], kotor) }
    akhir
    jika luar_ == 1 atau petaAda(kotor, "") maka
        jika petaAda(ring_lama, "") == salah maka petaIsi(ring_lama, "", kc_ringkas("")) akhir
        larik lr = []
        untuk id2 dalam md[3] {
            jika panjang(KC_ptg[id2][5]) > 0 maka lr = _dorong(lr, id2) akhir
        }
        md[6] = lr
        KC_ts = kc_urut_luar(0, petaBaru(), [])
        petaIsi(kotor, "", 1)
    akhir
    untuk x8 dalam petaKunci(nama_baru) { petaIsi(kotor, x8, 1) }
    jika m == 0 maka
        // fungsi jaringan tersedia hanya bila program menyebutnya
        larik isi_baru = []
        untuk g4 dalam ganti { isi_baru = _dorong(isi_baru, g4[4]) }
        jika KC_net == 0 maka
            jika cg_butuh_net(isi_baru) == 1 maka KC_ulang = 1 akhir
        selain
            KC_ulang = 1
        akhir
    akhir
    kc_terapkan(kotor, ring_lama)
    kembali 1 - KC_ulang
}
angka KC_ulang = 0              // 1: hasil suntingan ini tidak bisa dipakai, baca ulang seluruhnya
angka KC_berkas_galat = 0       // modul tempat galat parse yang sedang dicari

teks KC_nama_ganda = ""         // fungsi yang dilaporkan didefinisikan dua kali

fungsi kc_baris_ganda(m, ganda, ganti, src, geser) {
    // baris definisi kedua yang paling awal di antara nama-nama ini, sama seperti kalau berkasnya dibaca dari awal
    angka pilih_ = 0
    untuk n dalam petaKunci(ganda) {
        larik b = []
        untuk g dalam ganti {
            untuk nd dalam g[4] {
                jika nd[0] == "FUNGSI" maka
                    teks nama = nd[1]
                    jika KC_mod[m][1] != "" maka nama = "#{KC_mod[m][1]}_#{nama}" akhir
                    jika nama == n maka b = _dorong(b, g[3] + nd[4] % KC_SKALA - 1) akhir
                akhir
            }
        }
        angka id = petaAmbil(KC_letak, n, 0)
        jika id > 0 maka
            larik p = KC_ptg[id]
            angka dalam_ = 0
            untuk g2 dalam ganti {
                jika p[0] == m dan panjang(ganti) > 0 dan p[1] >= ganti[0][1] dan KC_lama_ujung > p[1] maka dalam_ = 1 akhir
            }
            jika p[0] == m dan dalam_ == 0 maka
                angka bl = kc_tempat(kc_simpul(n)[4])[1]
                jika p[1] >= KC_lama_ujung maka bl += geser akhir
                b = _dorong(b, bl)
            akhir
        akhir
        b = urut(b)
        angka kedua = b[0]
        jika panjang(b) > 1 maka kedua = b[1] akhir
        jika pilih_ == 0 atau kedua < pilih_ maka
            pilih_ = kedua
            KC_nama_ganda = n
        akhir
    }
    kembali pilih_
}
angka KC_lama_ujung = 0         // ujung bagian yang disunting, di sumber lama

fungsi kc_segarkan_alias(m, asli, kotor) {
    // di modul beralias, nama fungsi modul itu sendiri ditulis tanpa awalan; artinya baru saja berubah
    larik md = KC_mod[m]
    angka o = kc_cari(md[2], asli, 0)
    selama o >= 0 {
        angka id = md[3][kc_potongan_di(md[3], o)]
        larik p = KC_ptg[id]
        untuk x dalam p[4] {
            petaIsi(kotor, x[0], 1)
            petaHapus(KC_simpul, x[0])
        }
        jika panjang(p[5]) > 0 maka
            p[5] = kc_isi_luar(kc_isi_potongan(id))
            petaIsi(kotor, "", 1)
        akhir
        o = kc_cari(md[2], asli, p[1] + p[2])
    }
    kembali 0
}

fungsi kc_terapkan(kotor, ring_lama) {
    // perbarui konteks untuk definisi yang disunting, lalu periksa semua yang terdampak
    KT_memo = petaBaru()
    // ringkasan definisi yang menyebut nama berubah bisa ikut berubah
    untuk k dalam petaKunci(kotor) {
        jika petaAda(ring_lama, k) == salah maka petaIsi(ring_lama, k, kc_ringkas(k)) akhir
    }
    milik status = petaBaru()
    angka panggilan_beda = 0
    larik baru = []
    untuk k2 dalam petaKunci(ring_lama) {
        larik r = petaAmbil(ring_lama, k2)
        milik f = kosong
        jika k2 == "" maka f = ["", "", [], KC_ts, 0] selain f = kc_simpul(k2) akhir
        larik rb = [[], [], [], []]
        jika f != kosong maka rb = kt_meringkas(f) akhir
        untuk x dalam r[0] { petaIsi(status, x[0], 1) }
        untuk x2 dalam rb[0] { petaIsi(status, x2[0], 1) }
        jika gabung(urut(r[2]), ",") != gabung(urut(rb[2]), ",") atau gabung(urut(r[3]), ",") != gabung(urut(rb[3]), ",") maka panggilan_beda = 1 akhir
        // fungsi yang muncul atau hilang mengubah siapa yang terjangkau dari coba
        jika petaAda(KT_ringkas, k2) != (f != kosong) maka panggilan_beda = 1 akhir
        baru = _dorong(baru, [k2, r, f])
    }
    untuk s dalam petaKunci(status) { petaIsi(status, s, kc_status(s)) }
    untuk b dalam baru {
        kc_catat_ringkas(b[0], b[1], 0 - 1)
        kc_catat_benih(b[1], 0 - 1)
        petaHapus(KT_ringkas, b[0])
    }
    untuk b2 dalam baru {
        jika b2[2] != kosong maka
            kc_catat_benih(kc_isi_ringkas(b2[0], b2[2]), 1)
        selain
            petaHapus(KC_lapor, b2[0])
            petaHapus(KC_dinamis, b2[0])
        akhir
    }
    larik beda = []
    untuk s2 dalam petaPasangan(status) {
        jika kc_status(s2[0]) != s2[1] maka beda = _dorong(beda, s2[0]) akhir
    }
    kc_tandai_variabel(beda, kotor)
    jika panggilan_beda == 1 maka
        untuk c dalam kc_susun_dicoba() { petaIsi(kotor, c, 1) }
    akhir
    // indeks balik: yang hasilnya bergantung pada definisi kotor ikut kotor. Satu langkah cukup, karena
    // yang dicatat adalah semua fungsi yang ditelusuri, langsung maupun tidak
    kc_sebar(kotor)
    // yang di luar fungsi lebih dulu, karena ia yang menentukan nilai variabel global
    jika petaAda(kotor, "") maka
        milik tetap_lama = kt_sidik_tetap()
        KT_tetap = petaBaru()
        kc_jalankan("")
        larik bt = kc_beda_peta(tetap_lama, kt_sidik_tetap())
        jika panjang(bt) > 0 maka
            kc_tandai_variabel(bt, kotor)
            kc_sebar(kotor)
        akhir
    akhir
    untuk k3 dalam petaKunci(kotor) {
        jika k3 != "" dan petaAda(KC_letak, k3) maka kc_jalankan(k3) akhir
    }
    kembali 0
}

fungsi kc_tandai_variabel(nama, kotor) {
    jika panjang(nama) == 0 maka kembali 0 akhir
    jika panjang(nama) > 40 maka
        KC_ulang = 1
        kembali 0
    akhir
    milik m = petaBaru()
    untuk n dalam nama {
        kc_tandai(n, kotor, 0 - 1)
        petaIsi(m, n, 1)
    }
    // fungsi pustaka yang memakai nama yang sama
    untuk f dalam KC_pust {
        untuk p dalam kc_ringkas(f[1])[0] {
            jika petaAda(m, p[0]) maka petaIsi(kotor, f[1], 1) akhir
        }
    }
    kembali 0
}

fungsi kc_sebar(kotor) {
    untuk k dalam petaKunci(kotor) {
        milik d = petaAmbil(KC_pemakai, k)
        jika d != kosong maka
            untuk x dalam d { petaIsi(kotor, x, 1) }
        akhir
    }
    kembali 0
}

// laporan

fungsi kc_sesudah(a, b) {
    // urutan laporan [modul, baris, teks]
    jika a[0] != b[0] maka kembali cg_ya(a[0] > b[0]) akhir
    jika a[1] != b[1] maka kembali cg_ya(a[1] > b[1]) akhir
    angka k = kc_prefix(a[2], b[2])
    jika k >= panjang(a[2]) atau k >= panjang(b[2]) maka kembali cg_ya(panjang(a[2]) > panjang(b[2])) akhir
    kembali cg_ya(kodeKarakter(karakter(a[2], k)) > kodeKarakter(karakter(b[2], k)))
}

fungsi kc_sisipkan(h, judul, s) {
    // taruh laporan s = [baris, pesan, jejak] di tempatnya di daftar h yang sudah urut
    larik t = kc_tempat(s[0])
    teks isi = "#{judul} " + kc_nama_berkas(t[0]) + "baris #{t[1]}: #{s[1]}\n  " + kc_teks_baris(t[0], t[1])
    untuk j dalam s[2] {
        isi = isi + "\n  di dalam #{j[0]}()"
        larik tj = kc_tempat(j[1])
        jika tj[0] >= 0 maka isi = isi + " " + kc_nama_berkas(tj[0]) + "baris #{tj[1]}: " + kc_teks_baris(tj[0], tj[1]) akhir
    }
    larik baru = [t[0], t[1], isi]
    h = _dorong(h, baru)
    angka i = panjang(h) - 1
    selama i > 0 {
        jika kc_sesudah(h[i - 1], baru) == 0 maka hentikan akhir
        h[i] = h[i - 1]
        i -= 1
    }
    h[i] = baru
    kembali h
}

fungsi kc_susun_tunda(m, sudah, h) {
    // galat parse menurut urutan pakai; yang dipakai berkas yang belum terbaca tidak ikut dilaporkan
    jika petaAda(KC_tunda, m) maka kembali _dorong(h, petaAmbil(KC_tunda, m)) akhir
    untuk id dalam KC_mod[m][6] {
        untuk x dalam KC_ptg[id][5] {
            jika x[0] == "M" maka
                teks kunci = "#{x[1]}::#{x[2]}"
                milik isi = petaAmbil(KC_kunci, kunci)
                jika petaAda(sudah, kunci) == salah dan tipe(isi) == "angka" maka
                    petaIsi(sudah, kunci, 1)
                    h = kc_susun_tunda(isi, sudah, h)
                akhir
            akhir
        }
    }
    kembali h
}

fungsi kc_susun() {
    // semua laporan, urut menurut berkas dan baris -> [laporan, banyak galat]
    larik h = []
    jika petaUkuran(KC_tunda) > 0 maka
        // selama ada berkas yang belum bisa dibaca, laporan lain belum tentu benar
        h = kc_susun_tunda(0, petaBaru(), h)
        kembali [h, panjang(h)]
    akhir
    larik u = []
    angka n = 0
    untuk p dalam petaPasangan(KC_lapor) {
        larik galat = kt_satukan([], p[1][0], "")
        larik ingat = kt_satukan([], p[1][1], "")
        larik nama = kt_satukan([], p[1][2], "")
        n += panjang(galat) + panjang(nama)
        untuk s dalam galat { u = kc_sisipkan(u, "KONTRAK", s) }
        untuk s2 dalam ingat { u = kc_sisipkan(u, "PERINGATAN", s2) }
        untuk s3 dalam nama { u = kc_sisipkan(u, "NAMA", s3) }
    }
    untuk x dalam u { h = _dorong(h, x[2]) }
    kembali [h, n]
}

fungsi kc_pesan_galat(pesan, baris) {
    // teks galat parse; barisnya bisa baris berkas biasa atau baris bersandi
    larik t = [KC_berkas_galat, baris]
    teks isi = ""
    jika baris >= KC_SKALA maka
        t = kc_tempat(baris)
        jika t[0] >= 0 maka isi = ambil_baris(KC_mod[t[0]][2], t[1]) akhir
    selain
        jika baris >= 1 maka isi = ambil_baris(G_src, baris) akhir
    akhir
    kembali "PARSE ERROR " + kc_nama_berkas(t[0]) + "baris #{t[1]}: #{pesan}\n  " + isi
}

fungsi kc_mulai() {
    // pemeriksaan pertama -> [laporan, banyak galat]
    KC_aman = 1
    KC_ulang = 0
    milik h = kosong
    coba {
        kc_dari_awal()
        h = kc_susun()
    } tangkap {
        // galat antar berkas: modul tidak ada, atau nama yang sama dua kali
        h = [[KC_pesan], 1]
        KC_awal = 0
        KC_mod = []
    }
    KC_aman = 0
    KC_baris_awal = 1
    kembali h
}

fungsi kc_berubah(path) {
    // periksa lagi sesudah berkas-berkas ini berubah -> [laporan, banyak galat]
    jika panjang(KC_mod) == 0 maka kembali kc_mulai() akhir
    KC_aman = 1
    KC_ulang = 0
    KC_dicek = 0
    larik antre = []
    angka m = 0
    selama m < panjang(KC_mod) {
        jika cg_ud_ada(path, KC_mod[m][0]) == 1 atau petaAda(KC_tunda, m) maka antre = _dorong(antre, m) akhir
        m += 1
    }
    angka banyak = panjang(antre)
    // yang gagal dicoba lagi selama ada yang lain yang berhasil, misalnya fungsi yang pindah berkas
    angka maju = 1
    selama maju == 1 dan panjang(antre) > 0 dan KC_ulang == 0 {
        maju = 0
        larik sisa = []
        untuk x dalam antre {
            teks src = kc_isi(KC_mod[x][0])
            angka hasil = 0
            angka gagal = 0
            jika src != "" atau KC_uji_dir != "" maka
                coba { hasil = kc_sunting(x, src) } tangkap { gagal = 1 }
                KC_baris_awal = 1
                KC_kosong_paksa = 0
                jika gagal == 1 maka
                    petaIsi(KC_tunda, x, KC_pesan)
                    sisa = _dorong(sisa, x)
                selain
                    petaHapus(KC_tunda, x)
                    maju = 1
                    jika hasil == 0 maka KC_ulang = 1 akhir
                akhir
            akhir
        }
        antre = sisa
    }
    KC_aman = 0
    // fungsi yang bertukar tempat antar beberapa berkas tidak bisa diterapkan satu per satu
    jika banyak > 1 maka
        untuk y dalam antre {
            jika cariTeks(petaAmbil(KC_tunda, y, ""), "didefinisikan dua kali") >= 0 maka KC_ulang = 1 akhir
        }
    akhir
    jika KC_ulang == 1 maka kembali kc_mulai() akhir
    kembali kc_susun()
}

fungsi kc_tampil(h, waktu) {
    untuk t dalam h[0] { cetak t }
    jika waktu < 0 maka
        jika h[1] == 0 maka cetak "Tidak ada kesalahan" akhir
    selain
        teks w = "" + waktu + " ms"
        jika waktu < 1 maka w = "kurang dari 1 ms" akhir
        jika h[1] == 0 maka cetak "Tidak ada kesalahan (#{w})" selain cetak "#{h[1]} kesalahan (#{w})" akhir
    akhir
    kembali 0
}

fungsi kc_ruang(byte_) {
    // paling sedikit alokasi baru di antara dua GC
    mentah {
        angka64 b = byte_
        asm {
            "mov rax, #{b}"
            "mov qword [rel __gc_lantai], rax"
            "mov qword [rel __gc_ambang], rax"
        }
    }
    kembali 0
}

fungsi kc_bersih() {
    // bersihkan memori selagi menunggu bila sudah separuh jalan ke GC berikutnya, supaya tidak terjadi di tengah pemeriksaan
    angka perlu = 0
    mentah {
        angka64 kini = 0
        angka64 ambang = 0
        asm {
            "mov rax, qword [rel __gc_count]"
            "mov #{kini}, rax"
            "mov rax, qword [rel __gc_ambang]"
            "mov #{ambang}, rax"
        }
        jika kini * 2 > ambang maka
            perlu = 1
            asm { "mov qword [rel __gc_ambang], 0" }
        akhir
    }
    // alokasi besar menembus jalur cepat, sehingga ambang tadi langsung terbaca
    jika perlu == 1 maka kembali panjang(ulang_teks(200000)) akhir
    kembali 0
}

fungsi ulang_teks(n) {
    teks s = " "
    selama panjang(s) < n { s = "" + s + s }
    kembali s
}

fungsi kc_cek(path) {
    KC_utama = path
    larik h = kc_mulai()
    kc_tampil(h, -1)
    jika h[1] > 0 maka _sistemKeluar(1) akhir
    kembali 0
}

// menunggu berkas disimpan

angka KC_pantau = 0 - 1         // berkas inotify
milik KC_folder = petaBaru()    // folder yang sudah dipantau
milik KC_waktu  = petaBaru()    // berkas -> waktu ubah terakhir yang sudah diperiksa

fungsi kc_folder(path) {
    teks d = cg_induk(path)
    jika d == "" maka d = "./" akhir
    kembali d
}

fungsi kc_pasang_pantau() {
    // pantau folder semua berkas program, dan catat waktu ubahnya
    jika KC_pantau < 0 maka
        mentah {
            angka64 r = syscall(294, 0x800)
            KC_pantau = r
        }
    akhir
    untuk m dalam KC_mod {
        jika petaAda(KC_waktu, m[0]) == salah maka petaIsi(KC_waktu, m[0], kc_mtime(m[0])) akhir
        teks d = kc_folder(m[0])
        jika petaAda(KC_folder, d) == salah maka
            petaIsi(KC_folder, d, 1)
            angka fd = KC_pantau
            mentah {
                // selesai ditulis, dipindahkan ke sini, atau dibuat
                angka64 f = fd
                syscall(254, f, d, 0x188)
            }
        akhir
    }
    kembali 0
}

fungsi kc_tunggu_ubah() {
    // tidur sampai ada berkas program yang disimpan -> daftar berkas yang berubah
    selama benar {
        angka fd = KC_pantau
        angka ada = 0
        larik nama_ = []
        mentah {
            penunjuk<angka64> b = alokasi(65536)
            angka64 f = fd
            b[0] = f + 4294967296
            // paling lama setengah detik, untuk berkas yang tidak bisa dipantau (misalnya lewat jaringan)
            angka64 r = syscall(7, alamat(b), 1, 500)
            jika r > 0 maka
                angka64 n = syscall(0, f, alamat(b), 65536)
                ada = 1
                // setiap kabar: 16 byte kepala (panjang nama di byte 12), lalu namanya
                angka64 dasar = alamat(b)
                angka64 i = 0
                selama i + 16 <= n {
                    penunjuk<angka32> kepala = dasar + i
                    angka64 pj = kepala[3]
                    jika pj > 0 maka
                        penunjuk<angka8> huruf = dasar + i + 16
                        teks satu = bungkusTeks(huruf, pj)
                        jika cg_ud_ada(nama_, satu) == 0 maka nama_ = tambah(nama_, satu) akhir
                    akhir
                    i = i + 16 + pj
                }
            akhir
            bebas(b)
        }
        larik h = []
        // cukup periksa berkas yang disebut kernel; tanpa kabar, semuanya
        larik lihat = petaPasangan(KC_waktu)
        jika ada == 1 maka
            lihat = []
            untuk nm dalam nama_ {
                untuk d dalam petaKunci(KC_folder) {
                    teks jalur = d + nm
                    jika mulaiDengan(d, "./") maka jalur = nm akhir
                    milik w = petaAmbil(KC_waktu, jalur)
                    jika w == kosong dan mulaiDengan(d, "./") maka
                        jalur = d + nm
                        w = petaAmbil(KC_waktu, jalur)
                    akhir
                    jika w != kosong maka lihat = _dorong(lihat, [jalur, w]) akhir
                }
            }
        akhir
        untuk p dalam lihat {
            angka t = kc_mtime(p[0])
            jika t >= 0 dan t != p[1] maka
                petaIsi(KC_waktu, p[0], t)
                h = _dorong(h, p[0])
            akhir
        }
        // sudah setengah detik tidak ada yang disimpan: saat yang tepat untuk bersih-bersih
        jika ada == 0 dan panjang(h) == 0 maka kc_bersih() akhir
        jika panjang(h) > 0 maka
            // editor bisa mengosongkan berkas sesaat sebelum menulisnya
            untuk x dalam h {
                angka coba_ = 0
                selama kc_isi(x) == "" dan coba_ < 20 {
                    kc_tidur(5)
                    coba_ += 1
                }
            }
            kembali h
        akhir
    }
}

fungsi kc_awasi(path) {
    cetak "Mengawasi #{path}, Ctrl+C untuk berhenti"
    KC_utama = path
    angka t = waktumilisdetik()
    larik h = kc_mulai()
    kc_tampil(h, waktumilisdetik() - t)
    selama benar {
        kc_pasang_pantau()
        jika panjang(KC_mod) == 0 maka petaIsi(KC_waktu, path, kc_mtime(path)) akhir
        larik u = kc_tunggu_ubah()
        t = waktumilisdetik()
        h = kc_berubah(u)
        kc_tampil(h, waktumilisdetik() - t)
    }
}

// Galat saat menjalankan program di terminal tidak langsung mengakhiri loopc: ia menunggu berkasnya
// diperbaiki, memeriksa bagian yang berubah setiap kali disimpan, dan menjalankan programnya begitu benar.
larik CG_tunggu = []            // argumen loopc bila boleh menunggu; kosong untuk -o, pipa, dan skrip

fungsi cg_gagal() {
    // akhir dari setiap galat kompilasi
    jika panjang(CG_tunggu) > 0 maka
        cetak "Perbaiki lalu simpan, nanti dijalankan lagi. Ctrl+C untuk berhenti"
        // mulai dari proses baru, karena kompilasi yang terputus meninggalkan keadaan setengah jadi
        kc_ganti_diri(["loopc", "--tunggu"], CG_tunggu, 1)
    akhir
    _sistemKeluar(1)
}

fungsi kc_tunggu(argv) {
    // argv = [loopc, "--tunggu", berkas, argumen...]
    KC_utama = argv[2]
    petaIsi(KC_waktu, KC_utama, kc_mtime(KC_utama))
    // galatnya sudah dicetak; ini hanya menyiapkan simpanan supaya suntingan berikutnya cepat
    kc_mulai()
    angka jalan = 0
    selama jalan == 0 {
        kc_pasang_pantau()
        larik u = kc_tunggu_ubah()
        angka t = waktumilisdetik()
        larik h = kc_berubah(u)
        kc_tampil(h, waktumilisdetik() - t)
        jika h[1] == 0 maka jalan = 1 akhir
    }
    kc_ganti_diri(["loopc"], argv, 2)
    kembali 1
}

fungsi kc_uji(versi) {
    // untuk tes: periksa versi-versi ini berurutan seperti satu program yang disunting, dan pastikan
    // laporannya sama persis dengan pemeriksaan dari awal. Setiap versi berupa berkas, atau folder berisi utama.lp
    larik ink = []
    larik ms = []
    KC_utama = versi[0]
    angka folder = 1 - akhiriDengan(KC_utama, ".lp")
    jika akhiriDengan(KC_utama, ".lp") maka folder = 0 selain folder = 1 akhir
    jika folder == 1 maka
        CG_dir_program = KC_utama + "/"
        KC_utama = CG_dir_program + "utama.lp"
    akhir
    larik h = []
    angka i = 0
    untuk v dalam versi {
        kc_uji_versi(v, folder)
        angka t = 0
        jika i == 0 maka
            t = waktumilisdetik()
            h = kc_mulai()
        selain
            // yang berubah dicari dulu, seperti yang dilakukan pemantau
            larik u = []
            untuk m dalam KC_mod {
                jika kc_isi(m[0]) != m[2] atau petaUkuran(KC_tunda) > 0 maka u = _dorong(u, m[0]) akhir
            }
            t = waktumilisdetik()
            h = kc_berubah(u)
        akhir
        ms = _dorong(ms, "" + (waktumilisdetik() - t) + "/" + KC_dicek)
        ink = _dorong(ink, gabung(h[0], "\n"))
        kc_bersih()
        i += 1
    }
    angka beda = 0
    i = 0
    untuk v2 dalam versi {
        kc_uji_versi(v2, folder)
        teks penuh = gabung(kc_mulai()[0], "\n")
        jika penuh != ink[i] maka
            beda += 1
            cetak "BEDA di #{v2}\n--- bertahap\n#{ink[i]}\n--- dari awal\n#{penuh}"
        akhir
        i += 1
    }
    cetak "#{panjang(versi)} versi, #{beda} beda, ms/fungsi: " + gabung(ms, " ")
    jika beda > 0 maka _sistemKeluar(1) akhir
    kembali 0
}

fungsi kc_uji_versi(v, folder) {
    jika folder == 1 maka
        KC_uji_dir = v + "/"
    selain
        KC_uji_dir = CG_dir_program
        jika KC_uji_dir == "" maka KC_uji_dir = "./" akhir
        KC_uji_utama = v
    akhir
    kembali 0
}

fungsi kt_tampilkan(fungsi_nodes) {
    untuk f dalam fungsi_nodes {
        jika cg_strict(f[1]) == 1 dan panjang(f) <= 5 maka
            cetak "#{f[1]}(" + gabung(f[2], ", ") + ")"
            larik s = kt_syarat_fungsi(f, 0)
            larik j = kt_janji_fungsi(f)
            untuk x dalam s { cetak "  syarat " + kt_teks(x[0]) + "   [#{x[1]}]" }
            untuk y dalam j { cetak "  janji  " + kt_teks(y[0]) + "   [#{y[1]}]" }
            jika panjang(s) + panjang(j) == 0 maka cetak "  tanpa syarat khusus" akhir
        akhir
    }
    angka b = panjang(KT_akses[1])
    angka n = KT_akses[0] + b
    jika n > 0 maka
        teks h = "#{n} pengambilan data: #{KT_akses[0]} terbukti aman"
        jika b > 0 maka
            h = h + ", #{b} diperiksa saat program jalan (baris "
            larik baris = []
            untuk x2 dalam urut(KT_akses[1]) {
                jika cg_ud_ada(baris, "" + x2) == 0 maka baris = _dorong(baris, "" + x2) akhir
            }
            h = h + gabung(baris, ", ") + ")"
        akhir
        cetak h
    akhir
    kembali 0
}

// jalur cepat: versi kedua dari fungsi hitungan, dengan nilai tanpa tag dan alokasi register
//
// Fungsi yang hanya berisi hitungan, perulangan, larik angka, teks, dan peta buatannya sendiri tidak
// punya efek ke luar. Untuk fungsi seperti itu dibuat n_nama di samping f_nama. f_nama memeriksa
// argumennya lalu memanggil n_nama. Begitu ada yang di luar dugaan (bilangan melewati 62 bit, elemen
// bukan bilangan bulat, indeks di luar batas, bagi nol), n_nama melompat ke __nm_bail dan panggilan itu
// diulang dari awal lewat jalur biasa, yang memberi hasil atau galat seperti seharusnya.
//
// Bilangan bulat disimpan sebagai dua kali nilainya, jadi melewati 62 bit terdeteksi oleh jo dan
// alamat elemen larik cukup [awal + i*4]. Jenis nilai:
//   1 bilangan bulat   2 pecahan         4 teks tetap      5 satu karakter
//   6 teks argumen     7 larik argumen   8 peta            9 teks yang sedang disusun
//   10 + e larik berisi jenis e (0 belum tahu): 11, 12, 20, 21, 22
// Objek mentah di heap: [panjang*2][kapasitas*2][isi...]. Kapasitas 0 = dipegang lebih dari satu nama,
// jadi penambahan berikutnya menyalin dulu.
milik NM_info    = petaBaru()   // nama fungsi -> [status, node, lingkup, jenis hasil, jenis parameter, ukuran]
milik NM_node    = petaBaru()   // nama fungsi -> node AST
milik NM_tetap   = petaBaru()   // variabel global yang isinya konstanta -> node
milik NM_petunjuk = petaBaru()  // "nama fungsi:nomor" yang pernah dipanggil dengan pecahan
teks  NM_gagal   = ""
teks  NM_fungsi  = ""
milik NM_L       = kosong       // lingkup sekarang: [peta nama -> nomor, jenis, vreg, tak negatif, kecil, panjang tetap]
angka NM_hasil   = 0            // jenis nilai kembalian
larik NM_ir      = []
larik NM_kelas   = []           // 1 bilangan bulat/alamat, 2 pecahan
larik NM_bobot   = []
angka NM_dalam   = 1
larik NM_fakta   = []           // [vreg larik, jenis operan, isi, batas]: indeks yang sudah pasti sah
larik NM_henti   = []
larik NM_lanjut  = []
larik NM_balik   = []           // [label, vreg tujuan] saat menyisipkan fungsi lain
angka NM_sisip   = 0
larik NM_plen    = []           // vreg larik/teks argumen -> vreg panjangnya

fungsi nm_tolak(alasan) {
    jika NM_gagal == "" maka NM_gagal = alasan akhir
    kembali -1
}

fungsi nm_lingkup_baru() {
    kembali [petaBaru(), [], [], [], [], []]
}

fungsi nm_no(nama) {
    // nomor variabel di lingkup sekarang; dibuat bila belum ada
    angka i = petaAmbil(NM_L[0], nama, -1)
    jika i >= 0 maka kembali i akhir
    i = panjang(NM_L[1])
    petaIsi(NM_L[0], nama, i)
    NM_L[1] = tambah(NM_L[1], 0)
    NM_L[2] = tambah(NM_L[2], -1)
    NM_L[3] = tambah(NM_L[3], 1)
    NM_L[4] = tambah(NM_L[4], 1)
    NM_L[5] = tambah(NM_L[5], -1)
    kembali i
}

fungsi nm_gabung(a, b) {
    // jenis gabungan dua nilai yang mengisi variabel yang sama
    jika a == b atau b == 0 maka kembali a akhir
    jika a == 0 maka kembali b akhir
    jika a <= 2 dan b <= 2 maka kembali 2 akhir
    jika a >= 10 dan b >= 10 maka
        angka e = nm_gabung(a - 10, b - 10)
        jika e < 0 maka kembali e akhir
        kembali 10 + e
    akhir
    kembali nm_tolak("jenis variabel bercampur")
}

fungsi nm_isi_jenis(nama, j) {
    jika j < 0 maka kembali 0 akhir
    angka i = nm_no(nama)
    angka baru = nm_gabung(NM_L[1][i], j)
    jika baru >= 0 dan baru != NM_L[1][i] maka
        NM_L[1][i] = baru
        kembali 1
    akhir
    kembali 0
}

fungsi nm_rambat(e, j) {
    // larik yang dipegang dua nama harus sejenis: jenis tujuan j diteruskan ke asalnya. 1 bila ada yang berubah
    jika j < 10 atau NM_gagal != "" maka kembali 0 akhir
    jika e[0] == "VAR" maka
        jika petaAda(NM_L[0], e[1]) == salah maka kembali 0 akhir
        jika NM_L[1][nm_no(e[1])] < 10 maka kembali 0 akhir
        kembali nm_isi_jenis(e[1], j)
    akhir
    jika e[0] == "INDEX" maka kembali nm_rambat(e[1], 10 + j) akhir
    jika e[0] == "PANGGIL" maka
        jika nm_bawaan(e[1]) == 1 maka kembali 0 akhir
        jika e[1] == NM_fungsi maka
            angka baru = nm_gabung(NM_hasil, j)
            jika baru < 0 atau baru == NM_hasil maka kembali 0 akhir
            NM_hasil = baru
            kembali 1
        akhir
        jika nm_jenis(e) != j maka nm_tolak("jenis larik dari " + e[1]) akhir
    akhir
    kembali 0
}

fungsi nm_teks_kah(j) {
    kembali j == 4 atau j == 5 atau j == 9
}

fungsi nm_bawaan(nama) {
    // fungsi bawaan asli, bukan buatan pengguna
    jika cg_pengguna(nama) == 1 maka kembali 0 akhir
    kembali 1
}

fungsi nm_peta_kah(nama) {
    // fungsi peta dari modul struktur
    jika nama != "petaBaru" dan nama != "petaAmbil" dan nama != "petaIsi" dan nama != "petaAda" dan nama != "petaUkuran" dan nama != "petaTambahAngka" maka kembali 0 akhir
    jika nm_bawaan(nama) == 0 maka kembali 0 akhir
    kembali cg_fungsi_dikenal("_petaBuat")
}

fungsi nm_jenis_var(node) {
    teks nama = node[1]
    angka i = petaAmbil(NM_L[0], nama, -1)
    jika i >= 0 maka kembali NM_L[1][i] akhir
    jika petaAda(NM_tetap, nama) maka kembali nm_jenis(petaAmbil(NM_tetap, nama)) akhir
    kembali nm_tolak("variabel luar " + nama)
}

fungsi nm_jenis(node) {
    // jenis hasil ekspresi: 0 belum tahu, -1 tidak bisa lewat jalur cepat
    teks t = node[0]
    jika t == "NUM" maka
        jika node[1] < 1152921504606846976 maka kembali 1 akhir
        kembali nm_tolak("bilangan besar")
    akhir
    jika t == "DNUM" maka
        jika keAngka(node[1]) >= 9007199254740992 maka kembali nm_tolak("pecahan besar") akhir
        kembali 2
    akhir
    jika t == "STR" maka kembali 4 akhir
    jika t == "VAR" maka kembali nm_jenis_var(node) akhir
    jika t == "STRINTERP" maka
        untuk bagian dalam node[1] {
            jika bagian[0] == "EXPR" maka
                angka jb = nm_jenis(bagian[1])
                jika jb < 0 maka kembali -1 akhir
                jika jb != 0 dan jb != 1 dan nm_teks_kah(jb) == salah maka kembali nm_tolak("isi teks") akhir
            akhir
        }
        kembali 9
    akhir
    jika t == "BINOP" maka
        teks op = node[1]
        angka a = nm_jenis(node[2])
        jika a < 0 maka kembali a akhir
        angka b = nm_jenis(node[3])
        jika b < 0 maka kembali b akhir
        jika op == "+" dan (nm_teks_kah(a) atau nm_teks_kah(b)) maka
            jika (a <= 1 atau nm_teks_kah(a)) dan (b <= 1 atau nm_teks_kah(b)) maka kembali 9 akhir
            kembali nm_tolak("sambungan teks")
        akhir
        jika op == "+" atau op == "-" atau op == "*" maka
            jika a > 2 atau b > 2 maka kembali nm_tolak("hitungan bukan angka") akhir
            kembali nm_gabung(a, b)
        akhir
        jika op == "/" maka
            jika a > 2 atau b > 2 maka kembali nm_tolak("hitungan bukan angka") akhir
            kembali 2
        akhir
        jika op == "%" maka
            jika a > 1 atau b > 1 maka kembali nm_tolak("sisa bagi pecahan") akhir
            kembali 1
        akhir
        kembali nm_tolak("operator " + op)
    akhir
    jika t == "UNIOP" maka
        jika node[1] != "-" maka kembali nm_tolak("kondisi sebagai nilai") akhir
        angka u = nm_jenis(node[2])
        jika u > 2 maka kembali nm_tolak("hitungan bukan angka") akhir
        kembali u
    akhir
    jika t == "INDEX" maka
        angka ix = nm_jenis(node[2])
        jika ix < 0 maka kembali ix akhir
        jika ix > 2 maka kembali nm_tolak("indeks bukan angka") akhir
        angka bs = nm_jenis(node[1])
        jika bs <= 0 maka kembali bs akhir
        jika bs == 7 maka kembali 1 akhir
        jika bs >= 10 maka kembali bs - 10 akhir
        kembali nm_tolak("indeks bukan ke larik")
    akhir
    jika t == "ARRAY" maka
        angka je = 0
        untuk el dalam node[1] {
            angka j1 = nm_jenis(el)
            jika j1 < 0 maka kembali j1 akhir
            jika j1 > 2 dan j1 < 10 maka kembali nm_tolak("isi larik") akhir
            je = nm_gabung(je, j1)
            jika je < 0 atau je >= 20 maka kembali nm_tolak("isi larik") akhir
        }
        kembali 10 + je
    akhir
    jika t == "PANGGIL" maka kembali nm_jenis_panggil(node) akhir
    kembali nm_tolak("bentuk " + t)
}

fungsi nm_jenis_panggil(node) {
    teks nama = node[1]
    larik args = node[2]
    angka n = panjang(args)
    jika nm_peta_kah(nama) == 1 maka
        jika nama == "petaBaru" maka kembali 8 akhir
        jika nm_jenis(args[0]) != 8 maka kembali nm_tolak("bukan peta lokal") akhir
        jika nama == "petaUkuran" maka kembali 1 akhir
        jika nm_jenis(args[1]) > 1 maka kembali nm_tolak("kunci peta") akhir
        jika nama == "petaAmbil" dan n == 3 maka
            jika nm_jenis(args[2]) > 1 maka kembali nm_tolak("nilai peta") akhir
            jika NM_gagal != "" maka kembali -1 akhir
            kembali 1
        akhir
        kembali nm_tolak("peta: " + nama)
    akhir
    angka i = 0
    jika nm_bawaan(nama) == 1 maka
        jika nama == "panjang" dan n == 1 maka
            angka jp = nm_jenis(args[0])
            jika jp < 0 maka kembali jp akhir
            jika jp == 0 atau jp == 6 atau jp == 7 atau jp >= 9 maka kembali 1 akhir
            kembali nm_tolak("panjang")
        akhir
        jika nama == "karakter" dan n == 2 maka
            angka jk = nm_jenis(args[0])
            jika nm_jenis(args[1]) > 1 maka kembali nm_tolak("posisi karakter") akhir
            jika jk < 0 maka kembali jk akhir
            jika jk == 0 atau jk == 6 atau jk == 9 maka kembali 5 akhir
            kembali nm_tolak("karakter")
        akhir
        jika nama == "kodeKarakter" dan n == 1 maka
            jika nm_jenis(args[0]) == 5 maka kembali 1 akhir
            kembali nm_tolak("kodeKarakter")
        akhir
        jika (nama == "akarKuadrat" atau nama == "lantai" atau nama == "absolut") dan n == 1 maka
            angka jn = nm_jenis(args[0])
            jika jn < 0 maka kembali jn akhir
            jika jn > 2 maka kembali nm_tolak(nama) akhir
            jika nama == "akarKuadrat" maka kembali 2 akhir
            jika nama == "lantai" maka kembali 1 akhir
            kembali jn
        akhir
        jika cg_bit_nama(nama) == 1 dan n == 2 maka
            jika nm_jenis(args[0]) > 1 atau nm_jenis(args[1]) > 1 maka kembali nm_tolak("bit") akhir
            jika NM_gagal != "" maka kembali -1 akhir
            kembali 1
        akhir
    akhir
    // fungsi lain yang juga punya jalur cepat
    larik info = nm_periksa(nama)
    jika info[0] == 3 maka kembali nm_tolak("memanggil " + nama) akhir
    larik jp2 = info[4]
    jika n != panjang(jp2) maka kembali nm_tolak("jumlah argumen " + nama) akhir
    selama i < n {
        angka ja = nm_jenis(args[i])
        jika ja < 0 maka kembali ja akhir
        jika jp2[i] == 6 atau jp2[i] == 7 maka
            jika ja != 0 dan ja != jp2[i] maka kembali nm_tolak("argumen " + nama) akhir
        selain
            jika ja > 2 atau (ja == 2 dan jp2[i] == 1) maka kembali nm_tolak("argumen " + nama) akhir
        akhir
        i += 1
    }
    jika nama == NM_fungsi maka kembali NM_hasil akhir
    kembali info[3]
}

fungsi nm_potongan(node) {
    // pecah sambungan teks jadi potongan berurutan
    jika node[0] == "STRINTERP" maka
        larik h = []
        untuk b dalam node[1] {
            jika b[0] == "LIT" maka
                h = tambah(h, ["STR", b[1]])
            selain
                untuk x dalam nm_potongan(b[1]) { h = tambah(h, x) }
            akhir
        }
        kembali h
    akhir
    jika node[0] == "BINOP" maka
        jika nm_jenis(node) == 9 maka
            larik h2 = nm_potongan(node[2])
            untuk x2 dalam nm_potongan(node[3]) { h2 = tambah(h2, x2) }
            kembali h2
        akhir
    akhir
    kembali [node]
}

fungsi nm_tambah_kah(nama, e) {
    // e = tambah(nama, x)
    jika e[0] != "PANGGIL" maka kembali 0 akhir
    jika e[1] != "tambah" dan e[1] != "_dorong" maka kembali 0 akhir
    jika panjang(e[2]) != 2 atau nm_bawaan("tambah") == 0 maka kembali 0 akhir
    larik a0 = e[2][0]
    jika a0[0] != "VAR" maka kembali 0 akhir
    jika a0[1] != nama maka kembali 0 akhir
    kembali 1
}

fungsi nm_urut_kah(e) {
    jika e[0] != "PANGGIL" maka kembali 0 akhir
    jika e[1] != "urut" atau panjang(e[2]) != 1 atau nm_bawaan("urut") == 0 maka kembali 0 akhir
    jika e[2][0][0] != "VAR" maka kembali 0 akhir
    kembali 1
}

fungsi nm_periksa_teks(nama, e) {
    // potongan sesudah yang pertama tidak boleh menyebut teks yang sedang disusun
    larik d = nm_potongan(e)
    angka i = 0
    selama i < panjang(d) {
        jika (i > 0 atau d[i][0] != "VAR") dan nm_sebut(d[i], nama) == 1 maka nm_tolak("teks menyebut dirinya") akhir
        i += 1
    }
    kembali 0
}

fungsi nm_sebut(node, nama) {
    jika tipe(node) != "larik" maka kembali 0 akhir
    jika panjang(node) == 0 maka kembali 0 akhir
    jika tipe(node[0]) == "teks" maka
        jika node[0] == "VAR" maka
            jika node[1] == nama maka kembali 1 akhir
            kembali 0
        akhir
    akhir
    untuk x dalam node {
        jika nm_sebut(x, nama) == 1 maka kembali 1 akhir
    }
    kembali 0
}

fungsi nm_kumpul(daftar) {
    // satu putaran penebakan jenis; 1 bila ada yang berubah
    angka ubah = 0
    untuk st dalam daftar {
        ubah = bitOR(ubah, nm_kumpul_satu(st))
        jika NM_gagal != "" maka kembali 0 akhir
    }
    kembali ubah
}

fungsi nm_kumpul_satu(st) {
    teks t = st[0]
    angka j = 0
    jika t == "ASSIGN" maka
        teks nama = st[1]
        jika cg_is_global(nama) == 1 dan panjang(st) <= 4 dan petaAda(NM_L[0], nama) == salah maka
            nm_tolak("mengisi variabel global " + nama)
            kembali 0
        akhir
        teks td = ""
        jika panjang(st) > 5 maka td = st[5] akhir
        larik e = st[2]
        nm_no(nama)
        jika nm_tambah_kah(nama, e) == 1 maka
            j = nm_jenis(e[2][1])
            jika j < 0 maka kembali 0 akhir
            jika j > 2 dan (j < 10 atau j >= 20) maka
                nm_tolak("isi larik")
                kembali 0
            akhir
            angka ub = nm_isi_jenis(nama, 10 + j)
            jika j >= 10 dan NM_gagal == "" maka ub = bitOR(ub, nm_rambat(e[2][1], NM_L[1][nm_no(nama)] - 10)) akhir
            kembali ub
        akhir
        jika nm_urut_kah(e) == 1 maka
            j = nm_jenis(e[2][0])
            jika j == 7 maka j = 11 akhir
            jika j != 0 dan j != 10 dan j != 11 dan j != 12 maka nm_tolak("urut") akhir
        selain
            j = nm_jenis(e)
        akhir
        jika j < 0 maka kembali 0 akhir
        jika j == 4 maka j = 9 akhir
        jika j == 5 atau j == 6 atau j == 7 atau (j == 9 dan e[0] == "VAR") atau (j == 8 dan e[0] == "VAR") maka nm_tolak("nama lain untuk teks atau peta") akhir
        jika td == "bool" atau (td == "angka" dan j > 2) atau (td == "teks" dan j != 9 dan j != 0) atau (td == "larik" dan j < 10 dan j != 0) maka nm_tolak("jenis tidak cocok") akhir
        jika NM_gagal != "" maka kembali 0 akhir
        jika j == 9 maka nm_periksa_teks(nama, e) akhir
        angka ub2 = nm_isi_jenis(nama, j)
        jika j >= 10 dan nm_urut_kah(e) == 0 dan NM_gagal == "" maka ub2 = bitOR(ub2, nm_rambat(e, NM_L[1][nm_no(nama)])) akhir
        kembali ub2
    akhir
    jika t == "COMPOUND" maka
        jika petaAda(NM_L[0], st[1]) == salah maka
            nm_tolak("mengisi variabel global " + st[1])
            kembali 0
        akhir
        larik ec = ["BINOP", karakter(st[2], 0), ["VAR", st[1], 0, 0], st[3]]
        j = nm_jenis(ec)
        jika j == 9 maka nm_periksa_teks(st[1], ec) akhir
        kembali nm_isi_jenis(st[1], j)
    akhir
    jika t == "IDXASSIGN" maka
        j = nm_jenis(st[3])
        angka ji = nm_jenis(st[2])
        jika ji > 2 atau (j > 2 dan j < 10) maka nm_tolak("isi larik") akhir
        jika j < 0 atau ji < 0 atau NM_gagal != "" maka kembali 0 akhir
        larik bs = st[1]
        jika bs[0] == "VAR" maka
            jika nm_jenis(bs) == 7 maka nm_tolak("mengubah larik argumen") akhir
            jika NM_gagal != "" maka kembali 0 akhir
            angka ub3 = nm_isi_jenis(bs[1], 10 + j)
            jika j >= 10 dan NM_gagal == "" maka ub3 = bitOR(ub3, nm_rambat(st[3], NM_L[1][nm_no(bs[1])] - 10)) akhir
            kembali ub3
        akhir
        jika bs[0] == "INDEX" dan bs[1][0] == "VAR" dan j <= 2 maka
            jika nm_jenis(bs[2]) > 2 atau nm_jenis(bs[1]) == 7 maka nm_tolak("indeks") akhir
            jika NM_gagal != "" maka kembali 0 akhir
            kembali nm_isi_jenis(bs[1][1], 20 + j)
        akhir
        nm_tolak("isi larik bertingkat")
        kembali 0
    akhir
    jika t == "JIKA" maka
        nm_kondisi_jenis(st[1])
        kembali bitOR(nm_kumpul(st[2]), nm_kumpul(st[3]))
    akhir
    jika t == "SELAMA" maka
        nm_kondisi_jenis(st[1])
        kembali nm_kumpul(st[2])
    akhir
    jika t == "ULANG" maka
        jika nm_jenis(st[1]) > 1 maka nm_tolak("banyaknya ulangan") akhir
        kembali nm_kumpul(st[2])
    akhir
    jika t == "UNTUK" maka
        nm_no(st[1])
        jika st[2][0] != "VAR" maka
            nm_tolak("untuk")
            kembali 0
        akhir
        j = nm_jenis(st[2])
        jika j < 0 maka kembali 0 akhir
        jika j == 7 maka j = 11 akhir
        jika j != 0 dan j < 10 maka
            nm_tolak("untuk")
            kembali 0
        akhir
        jika j > 10 maka ubah_u = nm_isi_jenis(st[1], j - 10) selain ubah_u = 0 akhir
        jika j > 20 dan NM_gagal == "" maka ubah_u = bitOR(ubah_u, nm_rambat(st[2], 10 + NM_L[1][nm_no(st[1])])) akhir
        kembali bitOR(ubah_u, nm_kumpul(st[3]))
    akhir
    jika t == "KEMBALI" maka
        j = nm_jenis(st[1])
        jika j < 0 maka kembali 0 akhir
        jika j == 4 maka j = 9 akhir
        jika j == 5 atau j == 6 atau j == 7 atau j == 8 atau j >= 20 maka
            nm_tolak("jenis nilai kembalian")
            kembali 0
        akhir
        angka baru = nm_gabung(NM_hasil, j)
        jika baru < 0 maka kembali 0 akhir
        angka ub4 = nm_rambat(st[1], baru)
        jika baru == NM_hasil maka kembali ub4 akhir
        NM_hasil = baru
        kembali 1
    akhir
    jika t == "HENTIKAN" atau t == "LEWATI" maka kembali 0 akhir
    jika t == "PANGGIL" maka
        jika nm_peta_kah(st[1]) == 1 dan (st[1] == "petaIsi" atau st[1] == "petaTambahAngka") dan panjang(st[2]) == 3 maka
            jika st[2][0][0] != "VAR" atau nm_jenis(st[2][0]) != 8 maka nm_tolak("bukan peta lokal") akhir
            jika nm_jenis(st[2][1]) > 1 atau nm_jenis(st[2][2]) > 1 maka nm_tolak("isi peta") akhir
            kembali 0
        akhir
    akhir
    nm_tolak("pernyataan " + t)
    kembali 0
}

fungsi nm_kondisi_jenis(node) {
    // periksa kondisi: perbandingan, dan, atau, tidak, benar, salah
    teks t = node[0]
    jika t == "BOOL" maka kembali 0 akhir
    jika t == "UNIOP" maka
        jika node[1] == "tidak" maka kembali nm_kondisi_jenis(node[2]) akhir
    akhir
    jika t == "PANGGIL" maka
        jika nm_peta_kah(node[1]) == 1 dan node[1] == "petaAda" dan panjang(node[2]) == 2 maka
            jika nm_jenis(node[2][0]) != 8 atau nm_jenis(node[2][1]) > 1 maka nm_tolak("petaAda") akhir
            kembali 0
        akhir
    akhir
    jika t == "BINOP" maka
        teks op = node[1]
        jika op == "dan" atau op == "atau" maka
            nm_kondisi_jenis(node[2])
            kembali nm_kondisi_jenis(node[3])
        akhir
        jika op == "==" atau op == "!=" atau op == "<" atau op == ">" atau op == "<=" atau op == ">=" maka
            angka a = nm_jenis(node[2])
            angka b = nm_jenis(node[3])
            jika a < 0 atau b < 0 maka kembali 0 akhir
            jika a <= 2 dan b <= 2 maka kembali 0 akhir
            // karakter dengan satu huruf tetap
            jika op == "==" atau op == "!=" maka
                jika (a == 5 dan b == 4 dan panjang(node[3][1]) == 1) atau (a == 4 dan b == 5 dan panjang(node[2][1]) == 1) atau (a == 5 dan b == 5) maka kembali 0 akhir
            akhir
            kembali nm_tolak("perbandingan")
        akhir
    akhir
    kembali nm_tolak("kondisi")
}

fungsi nm_pakai(node, nama) {
    // cara sebuah parameter dipakai: 1 diindeks atau dijelajahi, 2 dibaca per karakter, 4 diminta panjangnya
    jika tipe(node) != "larik" maka kembali 0 akhir
    angka n = panjang(node)
    jika n == 0 maka kembali 0 akhir
    angka h = 0
    angka i = 0
    jika tipe(node[0]) == "teks" maka
        i = 1
        jika node[0] == "INDEX" maka
            jika node[1][0] == "VAR" maka
                jika node[1][1] == nama maka h = 1 akhir
            akhir
        akhir
        jika node[0] == "UNTUK" maka
            jika node[2][0] == "VAR" maka
                jika node[2][1] == nama maka h = 1 akhir
            akhir
        akhir
        jika node[0] == "PANGGIL" maka
            jika panjang(node[2]) > 0 maka
                jika node[2][0][0] == "VAR" maka
                    jika node[2][0][1] == nama maka
                        jika node[1] == "karakter" maka h = 2 akhir
                        jika node[1] == "panjang" maka h = 4 akhir
                    akhir
                akhir
            akhir
        akhir
    akhir
    selama i < n {
        h = bitOR(h, nm_pakai(node[i], nama))
        i += 1
    }
    kembali h
}

fungsi nm_ada_ulangan(node, nama) {
    // 1 bila ada perulangan, atau memanggil dirinya sendiri
    jika tipe(node) != "larik" maka kembali 0 akhir
    jika panjang(node) == 0 maka kembali 0 akhir
    jika tipe(node[0]) == "teks" maka
        jika node[0] == "SELAMA" atau node[0] == "ULANG" atau node[0] == "UNTUK" maka kembali 1 akhir
        jika node[0] == "PANGGIL" maka
            jika node[1] == nama maka kembali 1 akhir
        akhir
    akhir
    untuk x dalam node {
        jika nm_ada_ulangan(x, nama) == 1 maka kembali 1 akhir
    }
    kembali 0
}

fungsi nm_berakhir(daftar) {
    // 1 bila daftar pernyataan ini pasti berakhir dengan kembali
    angka n = panjang(daftar)
    jika n == 0 maka kembali 0 akhir
    larik s = daftar[n - 1]
    jika s[0] == "KEMBALI" maka kembali 1 akhir
    jika s[0] == "JIKA" maka
        jika nm_berakhir(s[2]) == 1 maka kembali nm_berakhir(s[3]) akhir
    akhir
    kembali 0
}

// sifat bilangan bulat: tak negatif, dan kecil (penghitung yang tidak mungkin meluap)
fungsi nm_tn(node) {
    teks t = node[0]
    jika t == "NUM" maka kembali 1 akhir
    jika t == "VAR" maka
        angka i = petaAmbil(NM_L[0], node[1], -1)
        jika i < 0 maka
            jika petaAda(NM_tetap, node[1]) maka kembali nm_tn(petaAmbil(NM_tetap, node[1])) akhir
            kembali 0
        akhir
        kembali NM_L[3][i]
    akhir
    jika t == "BINOP" maka
        teks op = node[1]
        jika op == "+" atau op == "*" maka kembali nm_tn(node[2]) * nm_tn(node[3]) akhir
        jika op == "%" maka kembali nm_tn(node[2]) * nm_tn(node[3]) akhir
        kembali 0
    akhir
    jika t == "PANGGIL" maka
        jika node[1] == "panjang" atau node[1] == "kodeKarakter" atau node[1] == "petaUkuran" maka kembali 1 akhir
        jika node[1] == "bitAND" maka
            jika nm_tn(node[2][0]) == 1 maka kembali 1 akhir
            kembali nm_tn(node[2][1])
        akhir
        jika node[1] == "bitKanan" maka kembali nm_tn(node[2][0]) akhir
        jika node[1] == "absolut" maka kembali cg_ya(nm_jenis(node[2][0]) == 1) akhir
        jika node[1] == "lantai" maka
            larik la = node[2][0]
            jika nm_jenis(la) == 1 maka kembali nm_tn(la) akhir
            jika nm_bagi_bulat(la) == 1 maka kembali nm_tn(la[2]) * nm_tn(la[3]) akhir
        akhir
    akhir
    kembali 0
}

fungsi nm_kc(node) {
    teks t = node[0]
    jika t == "NUM" maka
        jika node[1] < 4503599627370496 maka kembali 1 akhir
        kembali 0
    akhir
    jika t == "VAR" maka
        angka i = petaAmbil(NM_L[0], node[1], -1)
        jika i < 0 maka kembali 0 akhir
        kembali NM_L[4][i]
    akhir
    jika t == "BINOP" maka
        jika (node[1] == "+" atau node[1] == "-") dan node[3][0] == "NUM" maka
            jika node[3][1] <= 16 maka kembali nm_kc(node[2]) akhir
        akhir
        kembali 0
    akhir
    jika t == "PANGGIL" maka
        jika node[1] == "panjang" atau node[1] == "petaUkuran" maka kembali 1 akhir
    akhir
    kembali 0
}

fungsi nm_sifat(daftar) {
    angka ubah = 0
    untuk st dalam daftar {
        teks t = st[0]
        jika t == "ASSIGN" atau t == "COMPOUND" maka
            angka i = nm_no(st[1])
            larik e = []
            jika t == "COMPOUND" maka e = ["BINOP", karakter(st[2], 0), ["VAR", st[1], 0, 0], st[3]] selain e = st[2] akhir
            jika NM_L[1][i] == 1 maka
                jika NM_L[3][i] == 1 dan nm_tn(e) == 0 maka
                    NM_L[3][i] = 0
                    ubah = 1
                akhir
                jika NM_L[4][i] == 1 dan nm_kc(e) == 0 maka
                    NM_L[4][i] = 0
                    ubah = 1
                akhir
            akhir
        akhir
        jika t == "UNTUK" maka
            angka k = nm_no(st[1])
            jika NM_L[3][k] == 1 atau NM_L[4][k] == 1 maka ubah = 1 akhir
            NM_L[3][k] = 0
            NM_L[4][k] = 0
            ubah = bitOR(ubah, nm_sifat(st[3]))
        akhir
        jika t == "SELAMA" atau t == "ULANG" maka ubah = bitOR(ubah, nm_sifat(st[2])) akhir
        jika t == "JIKA" maka ubah = bitOR(ubah, bitOR(nm_sifat(st[2]), nm_sifat(st[3]))) akhir
    }
    kembali ubah
}

fungsi nm_periksa(nama) {
    // status: 1 sedang diperiksa, 2 bisa, 3 tidak bisa
    milik ada = petaAmbil(NM_info, nama)
    jika ada != kosong maka
        // saling memanggil selain diri sendiri tidak ditangani
        jika ada[0] == 1 dan nama != NM_fungsi maka kembali [3, 0, 0, 0, [], 0, 0] akhir
        kembali ada
    akhir
    larik info = [3, 0, 0, 0, [], 0, 0]
    petaIsi(NM_info, nama, info)
    milik node = petaAmbil(NM_node, nama)
    jika node == kosong maka kembali info akhir
    larik params = node[2]
    larik body = node[3]
    jika panjang(node) > 5 atau panjang(params) > 6 atau nm_berakhir(body) == 0 maka kembali info akhir
    info[1] = node
    info[5] = cg_ukuran(body)
    larik simpan = [NM_gagal, NM_fungsi, NM_L, NM_hasil]
    NM_gagal = ""
    NM_fungsi = nama
    NM_hasil = 0
    NM_L = nm_lingkup_baru()
    larik jp = []
    untuk p dalam params {
        angka cara = nm_pakai(body, p)
        angka j = 1
        jika bitAND(cara, 1) == 1 maka j = 7 akhir
        jika bitAND(cara, 2) == 2 maka
            jika j == 7 maka nm_tolak("parameter " + p) akhir
            j = 6
        akhir
        jika cara == 4 maka nm_tolak("parameter " + p) akhir
        jika j == 1 dan petaAda(NM_petunjuk, nama + ":" + panjang(jp)) maka j = 2 akhir
        angka i = nm_no(p)
        NM_L[1][i] = j
        NM_L[3][i] = 0
        NM_L[4][i] = 0
        jp = tambah(jp, j)
    }
    info[0] = 1
    info[4] = jp
    angka putaran = 0
    selama NM_gagal == "" dan putaran < 12 {
        angka hasil_lama = NM_hasil
        angka ubah = nm_kumpul(body)
        // parameter yang belakangan jadi pecahan diterima sebagai pecahan
        i = 0
        selama i < panjang(params) {
            jika jp[i] <= 2 dan NM_L[1][i] != jp[i] maka
                jp[i] = NM_L[1][i]
                ubah = 1
            akhir
            i += 1
        }
        jika ubah == 0 dan hasil_lama == NM_hasil maka hentikan akhir
        putaran += 1
    }
    jika putaran >= 12 maka nm_tolak("jenis tidak pasti") akhir
    i = 0
    selama i < panjang(NM_L[1]) {
        angka jv = NM_L[1][i]
        jika jv == 0 maka nm_tolak("jenis tidak diketahui") akhir
        jika jv == 10 maka NM_L[1][i] = 11 akhir
        jika jv == 20 maka NM_L[1][i] = 21 akhir
        i += 1
    }
    jika NM_hasil == 0 maka nm_tolak("tanpa hasil") akhir
    jika NM_hasil == 10 maka NM_hasil = 11 akhir
    jika NM_gagal == "" maka
        selama nm_sifat(body) == 1 { }
        info[0] = 2
        info[2] = NM_L
        info[3] = NM_hasil
    selain
        info[0] = 3
        jika _sistemEnvGet("LOOP_JALUR") != "" maka tulisError("jalur cepat: " + nama + ": " + NM_gagal) akhir
    akhir
    NM_gagal = simpan[0]
    NM_fungsi = simpan[1]
    NM_L = simpan[2]
    NM_hasil = simpan[3]
    kembali info
}

// kode antara. Operan: [0, vreg], [1, bilangan bulat], [2, alamat pecahan tetap], [3, angka mentah],
// [4, operan larik, operan indeks] = isi larik yang dibaca langsung oleh instruksi pemakainya
fungsi nm_vr(kelas) {
    NM_kelas = tambah(NM_kelas, kelas)
    NM_plen = tambah(NM_plen, -1)
    kembali panjang(NM_kelas) - 1
}

fungsi nm_op(op, d, a, b, x) {
    // operan: d vreg tujuan (-1 tanpa), a dan b operan atau 0
    NM_ir = tambah(NM_ir, [op, d, a, b, x, NM_dalam])
    kembali 0
}

fungsi nm_kelas_jenis(j) {
    jika j == 2 maka kembali 2 akhir
    kembali 1
}

fungsi nm_label() {
    kembali "__nl_" + cg_label_baru()
}

fungsi nm_taruh(l) {
    kembali nm_op("lab", -1, 0, 0, l)
}

fungsi nm_tujuan(dst, j) {
    jika dst >= 0 maka kembali dst akhir
    kembali nm_vr(nm_kelas_jenis(j))
}

fungsi nm_pindah(d, o) {
    jika o[0] == 0 dan o[1] == d maka kembali 0 akhir
    kembali nm_op("mov", d, o, 0, 0)
}

fungsi nm_lupa(v) {
    // vreg v berganti isi: fakta tentangnya tidak berlaku lagi
    larik h = []
    untuk f dalam NM_fakta {
        jika f[0] == -2 maka
            jika cariTeks(f[1], ";" + v + ";") < 0 maka h = tambah(h, f) akhir
        selain
            jika f[0] != v dan (f[1] != 0 atau f[2] != v) maka h = tambah(h, f) akhir
        akhir
    }
    NM_fakta = h
    kembali 0
}

// Nilai yang sudah dihitung dan masih berlaku dipakai lagi: [-2, kunci, vreg, kedalaman]. Kuncinya bentuk
// ekspresi dengan nomor vreg, misalnya "(;4;-1)" untuk j - 1 atau "[;7;;4;]" untuk a[j].
fungsi nm_kunci(node) {
    teks t = node[0]
    jika t == "NUM" maka kembali "" + node[1] akhir
    jika t == "VAR" maka
        jika petaAda(NM_L[0], node[1]) == salah maka kembali "" akhir
        kembali ";" + nm_var(node[1]) + ";"
    akhir
    teks a = ""
    teks b = ""
    jika t == "BINOP" maka
        a = nm_kunci(node[2])
        jika a == "" maka kembali "" akhir
        b = nm_kunci(node[3])
        jika b == "" maka kembali "" akhir
        kembali "(" + a + node[1] + b + ")"
    akhir
    jika t == "INDEX" maka
        jika node[1][0] != "VAR" maka kembali "" akhir
        a = nm_kunci(node[1])
        jika a == "" maka kembali "" akhir
        b = nm_kunci(node[2])
        jika b == "" maka kembali "" akhir
        kembali "[" + a + b + "]"
    akhir
    kembali ""
}

fungsi nm_ingat(kunci) {
    // vreg yang sudah berisi nilai ini, atau -1
    untuk f dalam NM_fakta {
        jika f[0] == -2 maka
            jika f[1] == kunci dan f[3] == NM_dalam maka kembali f[2] akhir
        akhir
    }
    kembali -1
}

fungsi nm_catat_nilai(kunci, v) {
    NM_fakta = tambah(NM_fakta, [-2, kunci, v, NM_dalam])
    kembali 0
}

fungsi nm_lupa_larik() {
    // ada elemen larik yang diganti: nilai yang dibaca dari larik mana pun tidak berlaku lagi
    larik h = []
    untuk f dalam NM_fakta {
        angka buang = 0
        jika f[0] == -2 maka
            jika cariTeks(f[1], "[") >= 0 maka buang = 1 akhir
        akhir
        jika buang == 0 maka h = tambah(h, f) akhir
    }
    NM_fakta = h
    kembali 0
}

fungsi nm_var(nama) {
    // vreg sebuah variabel
    angka i = petaAmbil(NM_L[0], nama)
    jika NM_L[2][i] < 0 maka NM_L[2][i] = nm_vr(nm_kelas_jenis(NM_L[1][i])) akhir
    kembali NM_L[2][i]
}

fungsi nm_lupa_isi(node) {
    // lupakan fakta tentang semua variabel yang diisi di dalam node; tambah() ke larik yang sama boleh
    jika tipe(node) != "larik" maka kembali 0 akhir
    jika panjang(node) == 0 maka kembali 0 akhir
    jika tipe(node[0]) == "teks" maka
        teks t = node[0]
        jika t == "VAR" atau t == "NUM" atau t == "BINOP" atau t == "PANGGIL" atau t == "INDEX" atau t == "KEMBALI" maka kembali 0 akhir
        jika t == "IDXASSIGN" maka kembali nm_lupa_larik() akhir
        jika t == "ASSIGN" maka
            jika nm_tambah_kah(node[1], node[2]) == 1 maka kembali 0 akhir
            kembali nm_lupa(nm_var(node[1]))
        akhir
        jika t == "COMPOUND" maka kembali nm_lupa(nm_var(node[1])) akhir
        jika t == "UNTUK" maka nm_lupa(nm_var(node[1])) akhir
    akhir
    untuk x dalam node { nm_lupa_isi(x) }
    kembali 0
}

fungsi nm_cek(la, lo, io, inode) {
    // pastikan indeks io sah untuk larik la (vreg lo)
    jika io[0] == 1 dan io[1] < 0 maka kembali nm_op("gagal", -1, 0, 0, 0) akhir
    untuk f dalam NM_fakta {
        jika f[0] == lo dan f[1] == io[0] dan f[2] == io[1] dan f[3] == 0 maka kembali 0 akhir
    }
    // larik tetap: panjangnya diketahui, cukup bukti indeksnya di bawah itu dan tidak negatif
    jika la[0] == "VAR" maka
        angka i = petaAmbil(NM_L[0], la[1], -1)
        jika i >= 0 maka
            angka pj = NM_L[5][i]
            jika pj > 0 maka
                jika io[0] == 1 dan io[1] < pj maka kembali 0 akhir
                jika io[0] == 0 dan nm_tn(inode) == 1 maka
                    untuk f2 dalam NM_fakta {
                        jika f2[0] == -1 dan f2[1] == 0 dan f2[2] == io[1] dan f2[3] <= pj maka kembali 0 akhir
                    }
                akhir
            akhir
        akhir
    akhir
    angka pl = NM_plen[lo]
    angka terpendek = -1
    jika la[0] == "INDEX" dan panjang(NM_kolom) > 0 maka
        jika la[1][0] == "VAR" maka
            untuk kl dalam NM_kolom {
                jika kl[0] == nm_var(la[1][1]) maka terpendek = kl[1] akhir
            }
        akhir
    akhir
    jika terpendek >= 0 maka nm_op("cekbaris", -1, io, [0, lo], terpendek) selain nm_op("cek", -1, io, [0, lo], pl) akhir
    NM_fakta = tambah(NM_fakta, [lo, io[0], io[1], 0])
    kembali 0
}

fungsi nm_indeks(node) {
    // operan indeks sebagai bilangan bulat; pecahan dipotong seperti di jalur biasa
    jika nm_bagi_bulat(node) == 1 dan nm_tn(["PANGGIL", "lantai", [node]]) == 1 maka kembali nm_bagi(node, -1) akhir
    jika nm_jenis(node) == 2 maka
        angka d = nm_vr(1)
        nm_op("potong", d, nm_x(node, -1), 0, 0)
        kembali [0, d]
    akhir
    kembali nm_x(node, -1)
}

fungsi nm_reg(o, kelas) {
    // operan sebagai vreg
    jika o[0] == 0 maka kembali o[1] akhir
    angka d = nm_vr(kelas)
    nm_op("mov", d, o, 0, 0)
    kembali d
}

fungsi nm_elemen(node, dst, boleh) {
    // node = INDEX. boleh = 1: boleh dikembalikan sebagai operan memori
    larik la = node[1]
    angka jb = nm_jenis(la)
    larik ob = nm_x(la, -1)
    angka vb = nm_reg(ob, 1)
    larik oi = nm_indeks(node[2])
    nm_cek(la, vb, oi, node[2])
    jika jb == 7 maka
        angka dg = nm_tujuan(dst, 1)
        nm_op("ambilg", dg, [0, vb], oi, 0)
        kembali [0, dg]
    akhir
    jika boleh == 1 dan dst < 0 maka kembali [4, [0, vb], oi] akhir
    angka d = nm_tujuan(dst, jb - 10)
    nm_op("ambil", d, [0, vb], oi, 0)
    kembali [0, d]
}

fungsi nm_xd(node, dst, boleh) {
    // nilai node sebagai pecahan
    angka j = nm_jenis(node)
    jika j == 2 maka
        jika node[0] == "INDEX" maka kembali nm_elemen(node, dst, boleh) akhir
        kembali nm_x(node, dst)
    akhir
    jika node[0] == "NUM" maka
        jika node[1] >= 9007199254740992 maka nm_tolak("bilangan besar dipakai sebagai pecahan") akhir
        larik k = [2, cg_dbl_operan(["DNUM", angkaTeks(node[1]) + ".0"])]
        jika dst >= 0 maka
            nm_pindah(dst, k)
            kembali [0, dst]
        akhir
        kembali k
    akhir
    larik o = nm_x(node, -1)
    angka d = nm_tujuan(dst, 2)
    nm_op("kepecahan", d, o, 0, 0)
    kembali [0, d]
}

fungsi nm_x(node, dst) {
    // hitung node; hasilnya operan, atau tepat di vreg dst bila dst >= 0
    teks t = node[0]
    jika t == "NUM" maka
        jika dst >= 0 maka
            nm_op("mov", dst, [1, node[1]], 0, 0)
            kembali [0, dst]
        akhir
        kembali [1, node[1]]
    akhir
    jika t == "DNUM" maka
        larik k = [2, cg_dbl_operan(node)]
        jika dst >= 0 maka
            nm_op("mov", dst, k, 0, 0)
            kembali [0, dst]
        akhir
        kembali k
    akhir
    jika t == "VAR" maka
        jika petaAda(NM_L[0], node[1]) == salah maka kembali nm_x(petaAmbil(NM_tetap, node[1]), dst) akhir
        angka v = nm_var(node[1])
        jika dst >= 0 dan dst != v maka
            nm_op("mov", dst, [0, v], 0, 0)
            kembali [0, dst]
        akhir
        kembali [0, v]
    akhir
    jika t == "INDEX" maka
        jika dst >= 0 atau nm_jenis(node) != 1 maka kembali nm_elemen(node, dst, 0) akhir
        teks kc = nm_kunci(node)
        jika kc == "" maka kembali nm_elemen(node, dst, 0) akhir
        angka vk = nm_ingat(kc)
        jika vk >= 0 maka kembali [0, vk] akhir
        larik oe = nm_elemen(node, -1, 0)
        jika oe[0] == 0 maka nm_catat_nilai(kc, oe[1]) akhir
        kembali oe
    akhir
    jika t == "UNIOP" maka
        jika node[2][0] == "NUM" maka kembali nm_x(["NUM", 0 - node[2][1]], dst) akhir
        jika nm_jenis(node[2]) == 2 maka
            larik of = nm_x(node[2], -1)
            angka df = nm_tujuan(dst, 2)
            nm_op("fneg", df, of, 0, 0)
            kembali [0, df]
        akhir
        larik oi = nm_x(node[2], -1)
        angka di_ = nm_tujuan(dst, 1)
        nm_op("sub", di_, [1, 0], oi, 1)
        kembali [0, di_]
    akhir
    jika t == "BINOP" maka kembali nm_binop(node, dst) akhir
    jika t == "PANGGIL" maka kembali nm_panggil(node, dst) akhir
    nm_tolak("nilai " + t)
    kembali [1, 0]
}

fungsi nm_binop(node, dst) {
    teks op = node[1]
    larik l = node[2]
    larik r = node[3]
    angka j = nm_jenis(node)
    jika j == 2 maka
        larik a = nm_xd(l, -1, 0)
        larik b = nm_xd(r, -1, 1)
        angka d = nm_tujuan(dst, 2)
        teks nf = "fadd"
        jika op == "-" maka nf = "fsub" akhir
        jika op == "*" maka nf = "fmul" akhir
        jika op == "/" maka
            nf = "fdiv"
            angka aman = 0
            jika r[0] == "DNUM" atau r[0] == "NUM" maka
                jika keAngka(r[1]) != 0 maka aman = 1 akhir
            akhir
            jika aman == 0 maka
                jika b[0] == 4 maka
                    angka vb = nm_vr(2)
                    nm_op("ambil", vb, b[1], b[2], 0)
                    b = [0, vb]
                akhir
                nm_op("ceknol", -1, b, 0, 0)
            akhir
        akhir
        nm_op(nf, d, a, b, 0)
        kembali [0, d]
    akhir
    teks kunci = ""
    jika dst < 0 maka
        kunci = nm_kunci(node)
        jika kunci != "" maka
            angka vk = nm_ingat(kunci)
            jika vk >= 0 maka kembali [0, vk] akhir
        akhir
    akhir
    larik ai = nm_x(l, -1)
    larik bi = nm_x(r, -1)
    // dua konstanta
    jika ai[0] == 1 dan bi[0] == 1 dan op != "%" maka
        angka h = ai[1] + bi[1]
        jika op == "-" maka h = ai[1] - bi[1] akhir
        jika op == "*" maka h = ai[1] * bi[1] akhir
        jika h < 1152921504606846976 dan h > -1152921504606846976 maka
            jika dst < 0 maka kembali [1, h] akhir
            nm_op("mov", dst, [1, h], 0, 0)
            kembali [0, dst]
        akhir
    akhir
    angka di_ = nm_tujuan(dst, 1)
    jika op == "%" maka
        jika bi[0] == 1 dan bi[1] == 0 maka nm_op("gagal", -1, 0, 0, 0) akhir
        nm_op("sisa", di_, ai, bi, nm_tn(l) * nm_tn(r))
        jika kunci != "" maka nm_catat_nilai(kunci, di_) akhir
        kembali [0, di_]
    akhir
    angka cek = 1
    jika nm_kc(node) == 1 maka cek = 0 akhir
    teks ni = "add"
    jika op == "-" maka ni = "sub" akhir
    jika op == "*" maka ni = "mul" akhir
    nm_op(ni, di_, ai, bi, cek)
    jika kunci != "" maka nm_catat_nilai(kunci, di_) akhir
    kembali [0, di_]
}

fungsi nm_bagi_bulat(e) {
    // e = a / b dengan dua bilangan bulat
    jika e[0] != "BINOP" maka kembali 0 akhir
    jika e[1] != "/" maka kembali 0 akhir
    kembali cg_ya(nm_jenis(e[2]) == 1 dan nm_jenis(e[3]) == 1)
}

fungsi nm_bagi(e, dst) {
    // lantai(a / b) langsung sebagai bilangan bulat
    larik a = nm_x(e[2], -1)
    larik b = nm_x(e[3], -1)
    angka d = nm_tujuan(dst, 1)
    jika b[0] == 1 dan b[1] == 0 maka nm_op("gagal", -1, 0, 0, 0) akhir
    nm_op("bagi", d, a, b, [nm_tn(e[2]) * nm_tn(e[3]), nm_kc(e[2])])
    kembali [0, d]
}

fungsi nm_panggil(node, dst) {
    teks nama = node[1]
    larik args = node[2]
    jika nm_peta_kah(nama) == 1 maka
        jika nama == "petaBaru" maka
            angka dm = nm_tujuan(dst, 8)
            nm_op("pbaru", dm, 0, 0, 0)
            kembali [0, dm]
        akhir
        larik op = nm_x(args[0], -1)
        jika nama == "petaUkuran" maka
            angka du = nm_tujuan(dst, 1)
            nm_op("muat", du, op, 0, 0)
            kembali [0, du]
        akhir
        larik ok = nm_x(args[1], -1)
        larik ob = nm_x(args[2], -1)
        angka da = nm_vr(1)
        nm_op("pambil", da, op, ok, ob)
        jika dst >= 0 maka
            nm_pindah(dst, [0, da])
            kembali [0, dst]
        akhir
        kembali [0, da]
    akhir
    jika nm_bawaan(nama) == 1 maka
        jika nama == "panjang" maka
            larik oa = nm_x(args[0], -1)
            angka dp = nm_tujuan(dst, 1)
            angka pl = NM_plen[oa[1]]
            jika pl >= 0 maka
                jika dst < 0 maka kembali [0, pl] akhir
                nm_pindah(dp, [0, pl])
            selain
                nm_op("muat", dp, oa, 0, 0)
            akhir
            kembali [0, dp]
        akhir
        jika nama == "karakter" maka
            larik ot = nm_x(args[0], -1)
            larik oi = nm_x(args[1], -1)
            nm_cek(args[0], ot[1], oi, args[1])
            angka dk = nm_tujuan(dst, 1)
            nm_op("byte", dk, ot, oi, NM_plen[ot[1]])
            kembali [0, dk]
        akhir
        jika nama == "kodeKarakter" maka
            larik oc = nm_x(args[0], -1)
            angka dc = nm_tujuan(dst, 1)
            nm_op("add", dc, oc, oc, 0)
            kembali [0, dc]
        akhir
        jika nama == "akarKuadrat" maka
            larik os = nm_xd(args[0], -1, 0)
            angka ds = nm_tujuan(dst, 2)
            nm_op("akar", ds, os, 0, 0)
            kembali [0, ds]
        akhir
        jika nama == "lantai" maka
            jika nm_jenis(args[0]) == 1 maka kembali nm_x(args[0], dst) akhir
            jika nm_bagi_bulat(args[0]) == 1 maka kembali nm_bagi(args[0], dst) akhir
            larik ol = nm_x(args[0], -1)
            angka dl = nm_tujuan(dst, 1)
            nm_op("lantai", dl, ol, 0, 0)
            kembali [0, dl]
        akhir
        jika nama == "absolut" maka
            angka jm = nm_jenis(args[0])
            larik om = nm_x(args[0], -1)
            angka dv = nm_tujuan(dst, jm)
            jika jm == 2 maka nm_op("fabs", dv, om, 0, 0) selain nm_op("iabs", dv, om, 0, 0) akhir
            kembali [0, dv]
        akhir
        jika cg_bit_nama(nama) == 1 maka
            larik o1 = nm_x(args[0], -1)
            larik o2 = nm_x(args[1], -1)
            angka db = nm_tujuan(dst, 1)
            teks nb = "and"
            jika nama == "bitOR" maka nb = "or" akhir
            jika nama == "bitXOR" maka nb = "xor" akhir
            jika nama == "bitKiri" maka nb = "shl" akhir
            jika nama == "bitKanan" maka nb = "sar" akhir
            nm_op(nb, db, o1, o2, 0)
            kembali [0, db]
        akhir
    akhir
    larik info = nm_periksa(nama)
    larik jp = info[4]
    larik ops = []
    angka i = 0
    selama i < panjang(args) {
        jika jp[i] == 2 maka
            ops = tambah(ops, nm_xd(args[i], -1, 0))
        selain
            ops = tambah(ops, nm_x(args[i], -1))
        akhir
        i += 1
    }
    angka jh = info[3]
    angka d = nm_tujuan(dst, jh)
    // fungsi kecil disalin ke tempat pemanggilannya; yang memanggil dirinya sendiri sampai tiga tingkat
    angka batas = 60
    jika nama == NM_fungsi maka batas = 45 akhir
    jika info[5] <= batas dan NM_sisip < 3 maka
        nm_sisipkan(info, ops, d)
        kembali [0, d]
    akhir
    larik kelas = []
    untuk jx dalam jp { kelas = tambah(kelas, nm_kelas_jenis(jx)) }
    larik semua = []
    i = 0
    selama i < panjang(ops) {
        // teks dan larik argumen membawa panjangnya sebagai argumen tersembunyi
        semua = tambah(semua, [ops[i], kelas[i]])
        i += 1
    }
    petaIsi(NM_dipanggil, nama, 1)
    nm_op("panggil", d, semua, 0, "n_" + nama)
    kembali [0, d]
}

milik NM_dipanggil = petaBaru()

fungsi nm_sisipkan(info, ops, d) {
    larik node = info[1]
    larik L_lama = NM_L
    larik fakta = NM_fakta
    larik asal = info[2]
    larik vr = []
    ulang panjang(asal[1]) { vr = tambah(vr, -1) }
    NM_L = [asal[0], asal[1], vr, asal[3], asal[4], asal[5]]
    angka i = 0
    larik params = node[2]
    selama i < panjang(params) {
        angka v = nm_var(params[i])
        nm_pindah(v, ops[i])
        jika ops[i][0] == 0 maka NM_plen[v] = NM_plen[ops[i][1]] akhir
        i += 1
    }
    teks selesai = nm_label()
    NM_balik = tambah(NM_balik, [selesai, d, info[3]])
    larik henti = NM_henti
    larik lanjut = NM_lanjut
    NM_henti = []
    NM_lanjut = []
    milik bocor = NM_bebas_bocor
    NM_bebas_bocor = petaBaru()
    nm_cari_bocor(node[3])
    NM_sisip += 1
    nm_blok(node[3])
    NM_sisip -= 1
    NM_bebas_bocor = bocor
    NM_henti = henti
    NM_lanjut = lanjut
    NM_balik = irisLarik(NM_balik, 0, panjang(NM_balik) - 2)
    nm_taruh(selesai)
    NM_L = L_lama
    NM_fakta = fakta
    kembali 0
}

fungsi nm_blok(daftar) {
    angka i = 0
    angka n = panjang(daftar)
    selama i < n {
        nm_stmt(daftar[i])
        // pernyataan sesudah kembali, hentikan, lewati tidak pernah jalan
        jika daftar[i][0] == "KEMBALI" atau daftar[i][0] == "HENTIKAN" atau daftar[i][0] == "LEWATI" maka kembali 0 akhir
        i += 1
    }
    kembali 0
}

fungsi nm_kondisi(node, l, arah) {
    // lompat ke l bila kebenaran node == arah
    teks t = node[0]
    jika t == "BOOL" maka
        jika node[1] == arah maka nm_op("lompat", -1, 0, 0, l) akhir
        kembali 0
    akhir
    jika t == "UNIOP" maka kembali nm_kondisi(node[2], l, 1 - arah) akhir
    jika t == "PANGGIL" maka
        larik op = nm_x(node[2][0], -1)
        larik ok = nm_x(node[2][1], -1)
        kembali nm_op("pada", -1, op, ok, [l, arah])
    akhir
    teks op = node[1]
    jika op == "dan" atau op == "atau" maka
        angka henti = 0
        jika op == "atau" maka henti = 1 akhir
        larik fk = []
        jika arah == henti maka
            nm_kondisi(node[2], l, arah)
            fk = NM_fakta
            nm_kondisi(node[3], l, arah)
            NM_fakta = fk
            kembali 0
        akhir
        teks ls = nm_label()
        nm_kondisi(node[2], ls, henti)
        fk = NM_fakta
        nm_kondisi(node[3], l, arah)
        NM_fakta = fk
        kembali nm_taruh(ls)
    akhir
    angka ja = nm_jenis(node[2])
    angka jb = nm_jenis(node[3])
    teks cc = "e"
    jika op == "!=" maka cc = "ne" akhir
    jika op == "<" maka cc = "l" akhir
    jika op == ">" maka cc = "g" akhir
    jika op == "<=" maka cc = "le" akhir
    jika op == ">=" maka cc = "ge" akhir
    jika ja == 2 atau jb == 2 maka
        larik fa = nm_xd(node[2], -1, 0)
        larik fb = nm_xd(node[3], -1, 0)
        kembali nm_op("fbr", -1, fa, fb, [l, cc, arah])
    akhir
    larik a = [1, 0]
    larik b = [1, 0]
    jika ja == 4 maka a = [3, kodeKarakter(node[2][1])] selain a = nm_x(node[2], -1) akhir
    jika jb == 4 maka b = [3, kodeKarakter(node[3][1])] selain b = nm_x(node[3], -1) akhir
    kembali nm_op("br", -1, a, b, [l, cc, arah])
}

fungsi nm_batas_syarat(e, c) {
    // e <= c dan e jumlah kuadrat: setiap variabel yang dikuadratkan tidak lebih dari akar c
    jika e[0] != "BINOP" maka kembali 0 akhir
    jika e[1] == "*" dan e[2][0] == "VAR" dan e[3][0] == "VAR" maka
        jika e[2][1] == e[3][1] dan petaAda(NM_L[0], e[2][1]) dan nm_jenis(e[2]) == 2 maka nm_op("batasi", -1, [0, nm_var(e[2][1])], 0, akarKuadrat(c) + 1) akhir
        kembali 0
    akhir
    jika e[1] == "+" dan nm_kuadrat_kah(e[2]) == 1 dan nm_kuadrat_kah(e[3]) == 1 maka
        nm_batas_syarat(e[2], c)
        nm_batas_syarat(e[3], c)
    akhir
    kembali 0
}

fungsi nm_kuadrat_kah(e) {
    // 1 bila e pasti tidak negatif: angka, x * x, atau jumlahnya
    jika e[0] == "NUM" atau e[0] == "DNUM" maka kembali 1 akhir
    jika e[0] != "BINOP" maka kembali 0 akhir
    jika e[1] == "*" dan e[2][0] == "VAR" dan e[3][0] == "VAR" maka kembali cg_ya(e[2][1] == e[3][1]) akhir
    jika e[1] == "+" maka kembali nm_kuadrat_kah(e[2]) * nm_kuadrat_kah(e[3]) akhir
    kembali 0
}

fungsi nm_fakta_kondisi(node) {
    // yang pasti berlaku sesudah node terbukti benar: variabel < konstanta
    jika node[0] != "BINOP" maka kembali 0 akhir
    jika node[1] == "dan" maka
        nm_fakta_kondisi(node[2])
        kembali nm_fakta_kondisi(node[3])
    akhir
    jika (node[1] == "<" atau node[1] == "<=") dan (node[3][0] == "NUM" atau node[3][0] == "DNUM") maka nm_batas_syarat(node[2], keAngka(node[3][1])) akhir
    jika (node[1] == "<" atau node[1] == "<=") dan node[2][0] == "VAR" dan node[3][0] == "NUM" maka
        jika petaAda(NM_L[0], node[2][1]) dan nm_jenis(node[2]) == 1 maka
            angka batas = node[3][1]
            jika node[1] == "<=" maka batas += 1 akhir
            NM_fakta = tambah(NM_fakta, [-1, 0, nm_var(node[2][1]), batas])
        akhir
    akhir
    kembali 0
}

// batas larik diperiksa sekali di depan perulangan
//
// Pada selama k < N { ... a[k] ... } dengan N dan panjang a tetap, cukup dipastikan N <= panjang a.
// Hanya berlaku bila a[k] pasti dibaca di setiap putaran sebelum k berubah dan perulangan tidak
// berhenti di tengah, jadi bila syarat ini gagal, program memang akan salah indeks di jalur biasa.

fungsi nm_ada_henti(node) {
    jika tipe(node) != "larik" maka kembali 0 akhir
    jika panjang(node) == 0 maka kembali 0 akhir
    jika tipe(node[0]) == "teks" maka
        jika node[0] == "HENTIKAN" atau node[0] == "KEMBALI" atau node[0] == "LEWATI" maka kembali 1 akhir
        jika node[0] == "VAR" atau node[0] == "BINOP" atau node[0] == "PANGGIL" atau node[0] == "INDEX" maka kembali 0 akhir
    akhir
    untuk x dalam node {
        jika nm_ada_henti(x) == 1 maka kembali 1 akhir
    }
    kembali 0
}

fungsi nm_diisi(node, nama) {
    // 1 bila variabel itu diisi di dalam node; menambah larik di ujungnya tidak dihitung
    jika tipe(node) != "larik" maka kembali 0 akhir
    jika panjang(node) == 0 maka kembali 0 akhir
    jika tipe(node[0]) == "teks" maka
        teks t = node[0]
        jika t == "VAR" atau t == "BINOP" atau t == "PANGGIL" atau t == "INDEX" atau t == "IDXASSIGN" maka kembali 0 akhir
        jika t == "ASSIGN" atau t == "COMPOUND" atau t == "UNTUK" maka
            jika node[1] == nama maka
                jika t == "ASSIGN" maka kembali 1 - nm_tambah_kah(nama, node[2]) akhir
                kembali 1
            akhir
        akhir
    akhir
    untuk x dalam node {
        jika nm_diisi(x, nama) == 1 maka kembali 1 akhir
    }
    kembali 0
}

fungsi nm_kumpul_indeks(node, k, h) {
    // nama larik yang pasti dibaca di posisi k oleh ekspresi ini
    jika tipe(node) != "larik" maka kembali h akhir
    jika panjang(node) == 0 maka kembali h akhir
    jika tipe(node[0]) == "teks" maka
        jika node[0] == "INDEX" maka
            jika node[1][0] == "VAR" dan node[2][0] == "VAR" maka
                jika node[2][1] == k dan cg_ud_ada(h, node[1][1]) == 0 maka h = tambah(h, node[1][1]) akhir
            akhir
        akhir
    akhir
    untuk x dalam node { h = nm_kumpul_indeks(x, k, h) }
    kembali h
}

fungsi nm_pesan_depan(badan, banyak, k, lebih) {
    // larik yang pasti bertambah satu di tiap putaran dipesan tempatnya sekali di depan;
    // barisnya jadi rapat di memori dan tidak disalin berulang selagi tumbuh
    jika nm_ada_henti(badan) == 1 maka kembali 0 akhir
    untuk st dalam badan {
        jika st[0] == "ASSIGN" maka
            jika nm_tambah_kah(st[1], st[2]) == 1 dan nm_diisi(badan, st[1]) == 0 maka
                angka va = nm_var(st[1])
                angka isi_ = 0
                jika NM_L[1][petaAmbil(NM_L[0], st[1])] >= 20 maka isi_ = 1 akhir
                nm_op("pesan", va, [0, va], banyak, [k, isi_, lebih])
            akhir
        akhir
    }
    kembali 0
}

// kolom matriks: b[k][j] dengan k berjalan tidak perlu membaca panjang tiap baris.
// Panjang baris terpendek dihitung sekali di depan perulangan terluar yang tidak mengubah barisnya;
// indeks yang tidak lolos di situ masih diperiksa lagi ke panjang baris yang sebenarnya.
larik NM_kolom = []

fungsi nm_baris_aman(node, b) {
    // 1 bila isi perulangan tidak mengganti larik b, baris milik larik mana pun, atau memanggil fungsi pemakai
    jika tipe(node) != "larik" maka kembali 1 akhir
    jika panjang(node) == 0 maka kembali 1 akhir
    jika tipe(node[0]) == "teks" maka
        teks t = node[0]
        jika t == "ASSIGN" atau t == "COMPOUND" atau t == "UNTUK" maka
            jika node[1] == b maka kembali 0 akhir
        akhir
        jika t == "IDXASSIGN" maka
            jika nm_jenis(node[1]) >= 20 maka kembali 0 akhir
        akhir
        jika t == "PANGGIL" maka
            jika nm_bawaan(node[1]) == 0 maka kembali 0 akhir
        akhir
    akhir
    untuk x dalam node {
        jika nm_baris_aman(x, b) == 0 maka kembali 0 akhir
    }
    kembali 1
}

fungsi nm_cari_kolom(node, badan, h) {
    // badan = isi perulangan dalam yang sedang dilihat, kosong di tingkat terluar
    jika tipe(node) != "larik" maka kembali h akhir
    jika panjang(node) == 0 maka kembali h akhir
    jika tipe(node[0]) == "teks" maka
        teks t = node[0]
        jika t == "SELAMA" atau t == "ULANG" maka kembali nm_cari_kolom(node[2], node[2], h) akhir
        jika t == "INDEX" dan panjang(badan) > 0 maka
            larik br = node[1]
            jika br[0] == "INDEX" maka
                jika br[1][0] == "VAR" dan br[2][0] == "VAR" maka
                    jika nm_diisi(badan, br[2][1]) == 1 dan nm_sebut(node[2], br[2][1]) == 0 dan cg_ud_ada(h, br[1][1]) == 0 maka h = tambah(h, br[1][1]) akhir
                akhir
            akhir
        akhir
    akhir
    untuk x dalam node { h = nm_cari_kolom(x, badan, h) }
    kembali h
}

fungsi nm_kolom_depan(badan) {
    untuk b dalam nm_cari_kolom(badan, [], []) {
        jika petaAda(NM_L[0], b) maka
            angka vb = nm_var(b)
            angka sudah = 0
            untuk kl dalam NM_kolom {
                jika kl[0] == vb maka sudah = 1 akhir
            }
            jika sudah == 0 dan nm_jenis(["VAR", b, 0, 0]) >= 20 dan nm_baris_aman(badan, b) == 1 maka
                angka vt = nm_vr(1)
                nm_op("terpendek", vt, [0, vb], 0, 0)
                NM_kolom = tambah(NM_kolom, [vb, vt])
            akhir
        akhir
    }
    kembali 0
}

fungsi nm_terhitung(kond, badan) {
    // 1 bila perulangan pasti selesai karena variabel bulat yang berjalan tetap
    jika kond[0] != "BINOP" maka kembali 0 akhir
    jika kond[1] == "dan" maka
        jika nm_terhitung(kond[2], badan) == 1 maka kembali 1 akhir
        kembali nm_terhitung(kond[3], badan)
    akhir
    jika kond[1] != "<" dan kond[1] != "<=" dan kond[1] != ">" dan kond[1] != ">=" maka kembali 0 akhir
    jika kond[2][0] != "VAR" maka kembali 0 akhir
    jika nm_jenis(kond[2]) != 1 maka kembali 0 akhir
    untuk st dalam badan {
        jika st[0] == "COMPOUND" maka
            jika st[1] == kond[2][1] dan st[3][0] == "NUM" maka kembali 1 akhir
        akhir
    }
    kembali 0
}

fungsi nm_naik_satu(badan, k) {
    untuk st dalam badan {
        jika st[0] == "COMPOUND" maka
            jika st[1] == k maka
                jika st[2] == "+=" dan st[3][0] == "NUM" maka
                    jika st[3][1] == 1 maka kembali 1 akhir
                akhir
                kembali 0
            akhir
        akhir
    }
    kembali 0
}

fungsi nm_batas_depan(kond, badan) {
    larik h = []
    jika kond[0] != "BINOP" maka kembali h akhir
    jika kond[1] != "<" dan kond[1] != "<=" maka kembali h akhir
    larik kv = kond[2]
    larik nn = kond[3]
    jika kv[0] != "VAR" atau (nn[0] != "VAR" dan nn[0] != "NUM") maka kembali h akhir
    jika petaAda(NM_L[0], kv[1]) == salah maka kembali h akhir
    jika nm_jenis(kv) != 1 atau nm_jenis(nn) != 1 atau nm_tn(kv) == 0 maka kembali h akhir
    jika nn[0] == "VAR" maka
        jika nm_diisi(badan, nn[1]) == 1 maka kembali h akhir
    akhir
    jika nm_ada_henti(badan) == 1 maka kembali h akhir
    larik calon = []
    untuk st dalam badan {
        teks t = st[0]
        jika t == "ASSIGN" maka calon = nm_kumpul_indeks(st[2], kv[1], calon) akhir
        jika t == "COMPOUND" maka calon = nm_kumpul_indeks(st[3], kv[1], calon) akhir
        jika t == "JIKA" atau t == "SELAMA" maka
            // syaratnya pasti dihitung, kecuali bagian kanan dan/atau
            jika st[1][0] == "BINOP" maka
                jika st[1][1] != "dan" dan st[1][1] != "atau" maka calon = nm_kumpul_indeks(st[1], kv[1], calon) akhir
            akhir
        akhir
        jika t == "IDXASSIGN" maka
            calon = nm_kumpul_indeks(st[3], kv[1], calon)
            calon = nm_kumpul_indeks(["INDEX", st[1], st[2]], kv[1], calon)
        akhir
        jika nm_diisi([st], kv[1]) == 1 maka hentikan akhir
    }
    untuk c dalam calon {
        jika petaAda(NM_L[0], c) dan nm_diisi(badan, c) == 0 maka
            angka i = petaAmbil(NM_L[0], c)
            jika NM_L[5][i] <= 0 maka h = tambah(h, c) akhir
        akhir
    }
    kembali h
}

fungsi nm_dalamkan(k) {
    jika k == 1 maka
        jika NM_dalam < 4096 maka NM_dalam = NM_dalam * 8 akhir
    akhir
    kembali 0
}

fungsi nm_sama(a, b) {
    // 1 bila dua ekspresi sederhana sama bentuknya
    jika a[0] != b[0] maka kembali 0 akhir
    jika a[0] == "NUM" atau a[0] == "VAR" maka kembali cg_ya(a[1] == b[1]) akhir
    jika a[0] == "BINOP" maka
        jika a[1] != b[1] maka kembali 0 akhir
        kembali nm_sama(a[2], b[2]) * nm_sama(a[3], b[3])
    akhir
    jika a[0] == "INDEX" maka kembali nm_sama(a[1], b[1]) * nm_sama(a[2], b[2]) akhir
    kembali 0
}

fungsi nm_pilih_nilai(st) {
    // jika a <banding> b maka v = e akhir, dengan e salah satu dari a dan b, atau variabel atau angka:
    // cmov, karena arahnya bergantung data. a[i] = e juga bisa bila a[i] ikut dibandingkan
    larik k = st[1]
    jika panjang(st[2]) != 1 atau panjang(st[3]) != 0 atau k[0] != "BINOP" maka kembali 0 akhir
    larik s = st[2][0]
    teks cc = nm_cc_dari(k[1])
    jika cc == "" maka kembali 0 akhir
    jika nm_jenis(k[2]) != 1 atau nm_jenis(k[3]) != 1 maka kembali 0 akhir
    larik oa = []
    larik ob = []
    larik oe = []
    jika s[0] == "ASSIGN" maka
        jika nm_jenis(["VAR", s[1], 0, 0]) != 1 atau nm_jenis(s[2]) != 1 maka kembali 0 akhir
        angka mana = nm_sama(s[2], k[2]) + 2 * nm_sama(s[2], k[3])
        jika mana == 0 dan s[2][0] != "VAR" dan s[2][0] != "NUM" maka kembali 0 akhir
        oa = nm_x(k[2], -1)
        ob = nm_x(k[3], -1)
        jika mana == 0 maka oe = nm_x(s[2], -1) selain
            jika mana == 2 maka oe = ob selain oe = oa akhir
        akhir
        angka v = nm_var(s[1])
        nm_op("pilihbila", v, oa, ob, [cc, [0, nm_reg(oe, 1)]])
        nm_lupa(v)
        kembali 1
    akhir
    jika s[0] == "IDXASSIGN" maka
        jika s[1][0] != "VAR" atau nm_jenis(s[1]) != 11 maka kembali 0 akhir
        larik el = ["INDEX", s[1], s[2], 0]
        angka kiri = nm_sama(el, k[2]) * nm_sama(s[3], k[3])
        angka kanan = nm_sama(el, k[3]) * nm_sama(s[3], k[2])
        jika kiri + kanan != 1 maka kembali 0 akhir
        oa = nm_x(k[2], -1)
        ob = nm_x(k[3], -1)
        larik lama = oa
        larik baru = ob
        jika kanan == 1 maka
            lama = ob
            baru = oa
        akhir
        angka d = nm_vr(1)
        nm_op("mov", d, lama, 0, 0)
        nm_op("pilihbila", d, oa, ob, [cc, [0, nm_reg(baru, 1)]])
        angka vb = nm_reg(nm_x(s[1], -1), 1)
        nm_op("isikan", -1, [0, vb], nm_indeks(s[2]), [0, d])
        nm_lupa_larik()
        kembali 1
    akhir
    kembali 0
}

fungsi nm_murah(e) {
    // banyaknya operasi bila e bisa dihitung lebih awal tanpa risiko: hitungan bulat tanpa larik dan tanpa pembagi berubah
    jika e[0] == "NUM" atau e[0] == "VAR" maka kembali 0 akhir
    jika e[0] == "BINOP" maka
        jika (e[1] == "/" atau e[1] == "%") maka
            jika e[3][0] != "NUM" maka kembali 100 akhir
            jika e[3][1] <= 0 maka kembali 100 akhir
        akhir
        kembali 1 + nm_murah(e[2]) + nm_murah(e[3])
    akhir
    jika e[0] == "PANGGIL" maka
        jika e[1] == "lantai" dan nm_bagi_bulat(e[2][0]) == 1 maka kembali nm_murah(e[2][0]) akhir
        jika cg_bit_nama(e[1]) == 1 maka kembali 1 + nm_murah(e[2][0]) + nm_murah(e[2][1]) akhir
    akhir
    kembali 100
}

fungsi nm_acak_kah(k) {
    // kondisi yang arahnya ditentukan isi data, jadi sering salah ditebak prosesor
    jika k[0] == "INDEX" maka kembali 1 akhir
    jika k[0] == "PANGGIL" maka kembali cg_ya(k[1] == "bitAND") akhir
    jika k[0] != "BINOP" maka kembali 0 akhir
    jika k[1] == "%" maka kembali 1 akhir
    jika nm_acak_kah(k[2]) == 1 maka kembali 1 akhir
    kembali nm_acak_kah(k[3])
}

fungsi nm_pilih_dua(st) {
    // jika <data> maka v = a selain v = b akhir: hitung keduanya, lalu cmov
    larik k = st[1]
    jika panjang(st[2]) != 1 atau panjang(st[3]) != 1 atau k[0] != "BINOP" maka kembali 0 akhir
    larik s1 = st[2][0]
    larik s2 = st[3][0]
    jika s1[0] != "ASSIGN" atau s2[0] != "ASSIGN" maka kembali 0 akhir
    jika s1[1] != s2[1] atau nm_acak_kah(k) == 0 maka kembali 0 akhir
    teks cc = nm_cc_dari(k[1])
    jika cc == "" maka kembali 0 akhir
    jika nm_jenis(k[2]) != 1 atau nm_jenis(k[3]) != 1 atau nm_jenis(["VAR", s1[1], 0, 0]) != 1 maka kembali 0 akhir
    jika nm_jenis(s1[2]) != 1 atau nm_jenis(s2[2]) != 1 atau nm_murah(s1[2]) + nm_murah(s2[2]) > 6 maka kembali 0 akhir
    larik oa = nm_x(k[2], -1)
    larik ob = nm_x(k[3], -1)
    angka a = nm_reg(nm_x(s1[2], -1), 1)
    larik b = nm_x(s2[2], -1)
    angka d = nm_vr(1)
    nm_op("mov", d, b, 0, 0)
    nm_op("pilihbila", d, oa, ob, [cc, [0, a]])
    angka v = nm_var(s1[1])
    nm_op("mov", v, [0, d], 0, 0)
    nm_lupa(v)
    kembali 1
}

fungsi nm_cc_dari(op) {
    jika op == "<" maka kembali "l" akhir
    jika op == ">" maka kembali "g" akhir
    jika op == "<=" maka kembali "le" akhir
    jika op == ">=" maka kembali "ge" akhir
    jika op == "==" maka kembali "e" akhir
    jika op == "!=" maka kembali "ne" akhir
    kembali ""
}

fungsi nm_pilih_langsung(st) {
    jika nm_pilih_dua(st) == 1 maka kembali 1 akhir
    jika nm_pilih_nilai(st) == 1 maka kembali 1 akhir
    // jika a <banding> b maka c += k akhir: tanpa lompatan, supaya tidak ada tebakan cabang yang meleset
    larik isi = st[2]
    jika panjang(isi) != 1 atau panjang(st[3]) != 0 maka kembali 0 akhir
    larik s = isi[0]
    jika s[0] != "COMPOUND" maka kembali 0 akhir
    jika s[2] != "+=" dan s[2] != "+" maka kembali 0 akhir
    larik e = s[3]
    jika e[0] != "NUM" maka kembali 0 akhir
    jika e[1] != 1 dan e[1] != 2 dan e[1] != 4 maka kembali 0 akhir
    jika nm_jenis(["VAR", s[1], 0, 0]) != 1 maka kembali 0 akhir
    jika NM_L[4][petaAmbil(NM_L[0], s[1])] == 0 maka kembali 0 akhir
    larik k = st[1]
    jika k[0] != "BINOP" maka kembali 0 akhir
    teks op = k[1]
    jika op == "dan" atau op == "atau" maka kembali 0 akhir
    angka ja = nm_jenis(k[2])
    angka jb = nm_jenis(k[3])
    jika ja == 2 atau jb == 2 maka kembali 0 akhir
    // hanya untuk data yang arahnya sulit ditebak: isi teks
    jika ja != 5 dan jb != 5 maka kembali 0 akhir
    teks cc = "e"
    jika op == "!=" maka cc = "ne" akhir
    larik a = [1, 0]
    larik b = [1, 0]
    jika ja == 4 maka a = [3, kodeKarakter(k[2][1])] selain a = nm_x(k[2], -1) akhir
    jika jb == 4 maka b = [3, kodeKarakter(k[3][1])] selain b = nm_x(k[3], -1) akhir
    angka v = nm_var(s[1])
    nm_op("tambahbila", v, a, b, [cc, e[1]])
    nm_lupa(v)
    kembali 1
}

fungsi nm_bocorkan(node) {
    // larik yang mulai dipegang lebih dari satu nama
    jika node[0] == "VAR" atau node[0] == "INDEX" maka
        larik o = nm_x(node, -1)
        nm_op("bocor", -1, o, 0, 0)
    akhir
    kembali 0
}

fungsi nm_tulis_teks(v, daftar, mulai) {
    // sambung potongan ke teks di vreg v
    angka i = mulai
    teks kumpul = ""
    selama i <= panjang(daftar) {
        angka tetap = 0
        jika i < panjang(daftar) maka
            jika daftar[i][0] == "STR" maka tetap = 1 akhir
        akhir
        jika tetap == 1 maka
            kumpul = kumpul + daftar[i][1]
        selain
            jika kumpul != "" maka
                nm_op("ttetap", v, [0, v], 0, kumpul)
                kumpul = ""
            akhir
            jika i < panjang(daftar) maka
                larik o = nm_x(daftar[i], -1)
                jika nm_jenis(daftar[i]) == 5 maka
                    nm_op("tkar", v, [0, v], o, 0)
                selain
                    nm_op("tangka", v, [0, v], o, 0)
                akhir
            akhir
        akhir
        i += 1
    }
    kembali 0
}

fungsi nm_potongan_sah(daftar, mulai) {
    angka i = mulai
    selama i < panjang(daftar) {
        angka j = nm_jenis(daftar[i])
        jika j != 1 dan j != 4 dan j != 5 maka kembali 0 akhir
        i += 1
    }
    kembali 1
}

fungsi nm_isi_teks(nama, e) {
    larik daftar = nm_potongan(e)
    angka v = nm_var(nama)
    angka mulai = 0
    jika daftar[0][0] == "VAR" maka
        jika daftar[0][1] == nama maka mulai = 1 akhir
    akhir
    jika nm_potongan_sah(daftar, mulai) == 0 maka kembali nm_tolak("potongan teks") akhir
    jika mulai == 0 maka nm_op("lkosong", v, 0, 0, 0) akhir
    nm_tulis_teks(v, daftar, mulai)
    kembali nm_lupa(v)
}

fungsi nm_assign(st) {
    teks nama = st[1]
    larik e = st[2]
    angka i = petaAmbil(NM_L[0], nama)
    angka j = NM_L[1][i]
    angka v = nm_var(nama)
    jika j == 9 maka kembali nm_isi_teks(nama, e) akhir
    jika nm_tambah_kah(nama, e) == 1 maka
        larik xn = e[2][1]
        larik ox = [1, 0]
        angka ptr = 0
        jika j >= 20 maka
            ptr = 1
            jika xn[0] == "ARRAY" maka
                angka vt = nm_vr(1)
                nm_larik_tetap(xn, vt, j - 20, 1)
                ox = [0, vt]
            selain
                nm_bocorkan(xn)
                ox = nm_x(xn, -1)
            akhir
        selain
            jika j == 12 maka ox = nm_xd(xn, -1, 0) selain ox = nm_x(xn, -1) akhir
        akhir
        kembali nm_op("sambung", v, [0, v], ox, ptr)
    akhir
    jika nm_urut_kah(e) == 1 maka
        larik os = nm_x(e[2][0], -1)
        angka js = nm_jenis(e[2][0])
        nm_op("urut", v, os, 0, js)
        kembali nm_lupa(v)
    akhir
    jika j >= 10 maka
        jika e[0] == "ARRAY" maka
            angka heap = 1
            jika petaAda(NM_bebas_bocor, nama) == salah maka heap = 0 akhir
            nm_larik_tetap(e, v, j - 10, heap)
        selain
            nm_bocorkan(e)
            nm_x(e, v)
        akhir
        kembali nm_lupa(v)
    akhir
    jika j == 2 maka
        larik od = nm_xd(e, v, 0)
        nm_pindah(v, od)
        kembali nm_lupa(v)
    akhir
    larik oi = nm_x(e, v)
    nm_pindah(v, oi)
    kembali nm_lupa(v)
}

// nama larik yang pernah dipegang nama lain (atau dikembalikan), jadi tidak boleh di stack
milik NM_bebas_bocor = petaBaru()

fungsi nm_cari_bocor(node) {
    jika tipe(node) != "larik" maka kembali 0 akhir
    angka n = panjang(node)
    jika n == 0 maka kembali 0 akhir
    angka i = 0
    jika tipe(node[0]) == "teks" maka
        teks t = node[0]
        jika t == "VAR" maka
            petaIsi(NM_bebas_bocor, node[1], 1)
            kembali 0
        akhir
        jika t == "INDEX" atau t == "IDXASSIGN" maka
            jika node[1][0] == "VAR" maka
                nm_cari_bocor(node[2])
                jika t == "IDXASSIGN" maka nm_cari_bocor(node[3]) akhir
                kembali 0
            akhir
        akhir
        jika t == "UNTUK" maka kembali nm_cari_bocor(node[3]) akhir
        jika t == "PANGGIL" maka
            jika node[1] == "panjang" maka kembali 0 akhir
        akhir
        jika t == "ASSIGN" maka
            jika nm_tambah_kah(node[1], node[2]) == 1 maka kembali nm_cari_bocor(node[2][2][1]) akhir
        akhir
        i = 1
    akhir
    selama i < n {
        nm_cari_bocor(node[i])
        i += 1
    }
    kembali 0
}

fungsi nm_larik_tetap(e, v, je, heap) {
    // larik dari daftar isi
    larik isi = e[1]
    jika panjang(isi) == 0 maka kembali nm_op("lkosong", v, 0, 0, 0) akhir
    larik ops = []
    untuk x dalam isi {
        jika je == 2 maka ops = tambah(ops, nm_xd(x, -1, 0)) selain ops = tambah(ops, nm_x(x, -1)) akhir
    }
    kembali nm_op("ltetap", v, ops, 0, [je, heap])
}

fungsi nm_stmt(st) {
    teks t = st[0]
    larik fk = []
    jika t == "ASSIGN" maka kembali nm_assign(st) akhir
    jika t == "COMPOUND" maka
        teks op = karakter(st[2], 0)
        larik e = ["BINOP", op, ["VAR", st[1], 0, 0], st[3]]
        kembali nm_assign(["ASSIGN", st[1], e, 0])
    akhir
    jika t == "IDXASSIGN" maka
        angka j = nm_jenis(st[1]) - 10
        larik ov = [1, 0]
        jika j >= 10 maka
            nm_bocorkan(st[3])
            ov = nm_x(st[3], -1)
            jika st[3][0] == "ARRAY" maka kembali nm_tolak("isi larik baru") akhir
        selain
            jika j == 2 maka ov = nm_xd(st[3], -1, 0) selain ov = nm_x(st[3], -1) akhir
        akhir
        larik ob = nm_x(st[1], -1)
        angka vb = nm_reg(ob, 1)
        larik oi = nm_indeks(st[2])
        nm_cek(st[1], vb, oi, st[2])
        nm_op("isikan", -1, [0, vb], oi, ov)
        kembali nm_lupa_larik()
    akhir
    jika t == "JIKA" maka
        jika nm_pilih_langsung(st) == 1 maka kembali 0 akhir
        teks lselain = nm_label()
        nm_kondisi(st[1], lselain, 0)
        fk = NM_fakta
        nm_fakta_kondisi(st[1])
        nm_blok(st[2])
        jika panjang(st[3]) > 0 maka
            teks lakhir = nm_label()
            jika an_putus(st[2]) == 0 maka nm_op("lompat", -1, 0, 0, lakhir) akhir
            nm_taruh(lselain)
            NM_fakta = fk
            nm_blok(st[3])
            nm_taruh(lakhir)
        selain
            nm_taruh(lselain)
        akhir
        NM_fakta = fk
        nm_lupa_isi(st[2])
        nm_lupa_isi(st[3])
        kembali 0
    akhir
    jika t == "SELAMA" maka
        teks lend = nm_label()
        teks lisi = nm_label()
        teks lcek = nm_label()
        angka dalam_ = NM_dalam
        nm_lupa_isi(st[2])
        fk = NM_fakta
        nm_kondisi(st[1], lend, 0)
        larik tetap = nm_batas_depan(st[1], st[2])
        untuk nl dalam tetap {
            angka vl4 = nm_var(nl)
            nm_op("cekdepan", -1, nm_x(st[1][3], -1), [0, vl4], [NM_plen[vl4], st[1][1]])
        }
        angka nkolom = panjang(NM_kolom)
        nm_kolom_depan(st[2])
        jika st[1][0] == "BINOP" maka
            larik nk = st[1][2]
            larik nn = st[1][3]
            jika (st[1][1] == "<" atau st[1][1] == "<=") dan nk[0] == "VAR" dan (nn[0] == "VAR" atau nn[0] == "NUM") maka
                jika nm_naik_satu(st[2], nk[1]) == 1 maka
                    jika nm_jenis(nk) == 1 dan nm_jenis(nn) == 1 maka nm_pesan_depan(st[2], nm_x(nn, -1), nm_x(nk, -1), cg_ya(st[1][1] == "<=")) akhir
                akhir
            akhir
        akhir
        nm_op("rata", -1, 0, 0, 0)
        nm_taruh(lisi)
        nm_dalamkan(1)
        NM_fakta = fk
        nm_fakta_kondisi(st[1])
        untuk nl2 dalam tetap { NM_fakta = tambah(NM_fakta, [nm_var(nl2), 0, nm_var(st[1][2][1]), 0]) }
        NM_henti = tambah(NM_henti, lend)
        NM_lanjut = tambah(NM_lanjut, lcek)
        nm_blok(st[2])
        nm_taruh(lcek)
        NM_fakta = fk
        jika nm_terhitung(st[1], st[2]) == 0 maka nm_op("cekluap", -1, 0, 0, 0) akhir
        nm_kondisi(st[1], lisi, 1)
        nm_taruh(lend)
        larik sisa_ = []
        untuk kl dalam NM_kolom {
            jika panjang(sisa_) < nkolom maka sisa_ = tambah(sisa_, kl) akhir
        }
        NM_kolom = sisa_
        NM_henti = irisLarik(NM_henti, 0, panjang(NM_henti) - 2)
        NM_lanjut = irisLarik(NM_lanjut, 0, panjang(NM_lanjut) - 2)
        NM_dalam = dalam_
        NM_fakta = fk
        kembali 0
    akhir
    jika t == "ULANG" maka
        larik on = nm_x(st[1], -1)
        // ulang n { a = tambah(a, tetap) }: pesan tempat sekaligus lalu isi
        jika panjang(st[2]) == 1 maka
            larik s1 = st[2][0]
            jika s1[0] == "ASSIGN" maka
                jika nm_tambah_kah(s1[1], s1[2]) == 1 maka
                    larik nx = s1[2][2][1]
                    angka ja = NM_L[1][petaAmbil(NM_L[0], s1[1])]
                    jika ja < 20 dan (nx[0] == "NUM" atau nx[0] == "DNUM" atau nx[0] == "VAR") maka
                        larik ov2 = [1, 0]
                        jika ja == 12 maka ov2 = nm_xd(nx, -1, 0) selain ov2 = nm_x(nx, -1) akhir
                        angka va = nm_var(s1[1])
                        kembali nm_op("isi", va, [0, va], on, ov2)
                    akhir
                akhir
            akhir
        akhir
        angka c = nm_vr(1)
        nm_op("mov", c, on, 0, 0)
        teks le = nm_label()
        teks li = nm_label()
        teks ln = nm_label()
        nm_op("br", -1, [0, c], [1, 0], [le, "le", 1])
        nm_lupa_isi(st[2])
        fk = NM_fakta
        nm_op("rata", -1, 0, 0, 0)
        nm_taruh(li)
        angka dalam2 = NM_dalam
        nm_dalamkan(1)
        NM_henti = tambah(NM_henti, le)
        NM_lanjut = tambah(NM_lanjut, ln)
        nm_blok(st[2])
        nm_taruh(ln)
        nm_op("sub", c, [0, c], [1, 1], 0)
        nm_op("br", -1, [0, c], [1, 0], [li, "g", 1])
        nm_taruh(le)
        NM_henti = irisLarik(NM_henti, 0, panjang(NM_henti) - 2)
        NM_lanjut = irisLarik(NM_lanjut, 0, panjang(NM_lanjut) - 2)
        NM_dalam = dalam2
        NM_fakta = fk
        kembali 0
    akhir
    jika t == "UNTUK" maka
        larik ol = nm_x(st[2], -1)
        angka jl = nm_jenis(st[2])
        angka vl = nm_vr(1)
        angka vi = nm_vr(1)
        angka vn = nm_vr(1)
        nm_op("mov", vl, ol, 0, 0)
        jika NM_plen[ol[1]] >= 0 maka nm_op("mov", vn, [0, NM_plen[ol[1]]], 0, 0) selain nm_op("muat", vn, ol, 0, 0) akhir
        nm_op("mov", vi, [1, 0], 0, 0)
        teks le3 = nm_label()
        teks li3 = nm_label()
        teks ln3 = nm_label()
        nm_op("br", -1, [0, vn], [1, 0], [le3, "le", 1])
        nm_lupa_isi(st)
        fk = NM_fakta
        nm_op("rata", -1, 0, 0, 0)
        nm_taruh(li3)
        angka dalam3 = NM_dalam
        nm_dalamkan(1)
        angka vx = nm_var(st[1])
        jika jl == 7 maka nm_op("ambilg", vx, [0, vl], [0, vi], 0) selain nm_op("ambil", vx, [0, vl], [0, vi], 0) akhir
        jika jl >= 20 maka nm_op("bocor", -1, [0, vx], 0, 0) akhir
        NM_henti = tambah(NM_henti, le3)
        NM_lanjut = tambah(NM_lanjut, ln3)
        nm_blok(st[3])
        nm_taruh(ln3)
        nm_op("add", vi, [0, vi], [1, 1], 0)
        nm_op("br", -1, [0, vi], [0, vn], [li3, "l", 1])
        nm_taruh(le3)
        NM_henti = irisLarik(NM_henti, 0, panjang(NM_henti) - 2)
        NM_lanjut = irisLarik(NM_lanjut, 0, panjang(NM_lanjut) - 2)
        NM_dalam = dalam3
        NM_fakta = fk
        kembali 0
    akhir
    jika t == "HENTIKAN" maka
        jika panjang(NM_henti) == 0 maka kembali nm_tolak("hentikan") akhir
        kembali nm_op("lompat", -1, 0, 0, NM_henti[panjang(NM_henti) - 1])
    akhir
    jika t == "LEWATI" maka
        jika panjang(NM_lanjut) == 0 maka kembali nm_tolak("lewati") akhir
        kembali nm_op("lompat", -1, 0, 0, NM_lanjut[panjang(NM_lanjut) - 1])
    akhir
    jika t == "KEMBALI" maka
        angka nb = panjang(NM_balik)
        jika nb == 0 maka
            // hasil fungsi: ditaruh di vreg khusus
            nm_hasilkan(st[1], NM_vhasil, NM_hasil)
            kembali nm_op("kembali", -1, [0, NM_vhasil], 0, NM_hasil)
        akhir
        larik bk = NM_balik[nb - 1]
        nm_hasilkan(st[1], bk[1], bk[2])
        kembali nm_op("lompat", -1, 0, 0, bk[0])
    akhir
    jika t == "PANGGIL" maka
        larik ar = st[2]
        larik op2 = nm_x(ar[0], -1)
        // petaIsi(p, k, petaAmbil(p, k, 0) + x) cukup mencari kuncinya sekali
        larik nv = ar[2]
        jika st[1] == "petaIsi" dan nv[0] == "BINOP" dan (ar[1][0] == "VAR" atau ar[1][0] == "NUM") maka
            larik la = nv[2]
            jika nv[1] == "+" dan la[0] == "PANGGIL" maka
                jika la[1] == "petaAmbil" maka
                    larik lb = la[2]
                    jika lb[0][1] == ar[0][1] dan lb[1][0] == ar[1][0] dan lb[1][1] == ar[1][1] dan lb[2][0] == "NUM" dan nm_sebut(nv[3], ar[0][1]) == 0 maka
                        jika lb[2][1] == 0 maka
                            larik ot = nm_x(nv[3], -1)
                            larik ok5 = nm_x(ar[1], -1)
                            kembali nm_op("pisi", op2[1], op2, ok5, [ot, "petaTambahAngka"])
                        akhir
                    akhir
                akhir
            akhir
        akhir
        larik ok2 = nm_x(ar[1], -1)
        larik ov3 = nm_x(ar[2], -1)
        kembali nm_op("pisi", op2[1], op2, ok2, [ov3, st[1]])
    akhir
    kembali nm_tolak("pernyataan " + t)
}

angka NM_vhasil = 0

fungsi nm_hasilkan(e, v, j) {
    jika j == 2 maka kembali nm_pindah(v, nm_xd(e, v, 0)) akhir
    jika j == 9 maka
        jika e[0] == "VAR" maka kembali nm_pindah(v, nm_x(e, -1)) akhir
        larik daftar = nm_potongan(e)
        // teks lokal yang disambung lagi: salin dulu supaya aslinya utuh
        jika nm_potongan_sah(daftar, 0) == 0 maka
            jika daftar[0][0] == "VAR" dan nm_jenis(daftar[0]) == 9 dan nm_potongan_sah(daftar, 1) == 1 maka
                nm_pindah(v, nm_x(daftar[0], -1))
                kembali nm_tulis_teks(v, daftar, 1)
            akhir
            kembali nm_tolak("potongan teks")
        akhir
        nm_op("lkosong", v, 0, 0, 0)
        kembali nm_tulis_teks(v, daftar, 0)
    akhir
    jika j >= 10 dan e[0] == "ARRAY" maka kembali nm_larik_tetap(e, v, j - 10, 1) akhir
    kembali nm_pindah(v, nm_x(e, v))
}

// menyiapkan satu fungsi: kode antara, umur vreg, lalu register

fungsi nm_hitung_pasti(daftar, hitung) {
    // larik yang diisi tepat sekali dengan daftar tetap dan tidak pernah ditambah: panjangnya diketahui
    untuk st dalam daftar {
        teks t = st[0]
        jika t == "ASSIGN" maka
            angka p = 0
            jika st[2][0] == "ARRAY" maka p = panjang(st[2][1]) akhir
            jika petaAda(hitung, st[1]) maka p = 0 akhir
            petaIsi(hitung, st[1], p)
        akhir
        jika t == "UNTUK" maka
            petaIsi(hitung, st[1], 0)
            nm_hitung_pasti(st[3], hitung)
        akhir
        jika t == "SELAMA" atau t == "ULANG" maka nm_hitung_pasti(st[2], hitung) akhir
        jika t == "JIKA" maka
            nm_hitung_pasti(st[2], hitung)
            nm_hitung_pasti(st[3], hitung)
        akhir
    }
    kembali 0
}

fungsi nm_bangun(nama) {
    // kode antara untuk satu fungsi; 0 bila ternyata tidak bisa
    larik info = nm_periksa(nama)
    larik node = info[1]
    NM_gagal = ""
    NM_fungsi = nama
    NM_ir = []
    NM_kelas = []
    NM_plen = []
    NM_dalam = 1
    NM_fakta = []
    NM_henti = []
    NM_lanjut = []
    NM_balik = []
    NM_sisip = 0
    NM_hasil = info[3]
    larik asal = info[2]
    larik vr = []
    ulang panjang(asal[1]) { vr = tambah(vr, -1) }
    NM_L = [asal[0], asal[1], vr, asal[3], asal[4], asal[5]]
    NM_bebas_bocor = petaBaru()
    nm_cari_bocor(node[3])
    larik params = node[2]
    larik jp = info[4]
    larik masuk = []
    untuk p dalam params { masuk = tambah(masuk, nm_var(p)) }
    NM_vhasil = nm_vr(nm_kelas_jenis(NM_hasil))
    nm_op("masuk", -1, masuk, 0, 0)
    angka i = 0
    selama i < panjang(params) {
        jika jp[i] == 7 atau jp[i] == 6 maka
            angka pl = nm_vr(1)
            jika jp[i] == 7 maka nm_op("panjangg", pl, [0, masuk[i]], 0, 0) selain nm_op("panjangu", pl, [0, masuk[i]], 0, 0) akhir
            NM_plen[masuk[i]] = pl
        akhir
        i += 1
    }
    nm_blok(node[3])
    nm_op("gagal", -1, 0, 0, 0)
    jika NM_gagal != "" maka
        info[0] = 3
        jika _sistemEnvGet("LOOP_JALUR") != "" maka tulisError("jalur cepat: " + nama + ": " + NM_gagal) akhir
        kembali 0
    akhir
    // 1 bila register pecahan yang harus dijaga mungkin terpakai
    untuk k dalam NM_kelas {
        jika k == 2 maka info[6] = 1 akhir
    }
    untuk ins dalam NM_ir {
        jika ins[0] == "panggil" maka
            jika ins[4] != "n_" + nama maka info[6] = 1 akhir
        akhir
    }
    nm_angkat()
    nm_rentang()
    kembali 1
}

fungsi nm_guna_op(h, o) {
    // tambahkan vreg yang dibaca operan o ke daftar h
    jika tipe(o) != "larik" maka kembali h akhir
    jika panjang(o) == 0 maka kembali h akhir
    jika o[0] == 0 maka kembali tambah(h, o[1]) akhir
    jika o[0] == 4 maka kembali nm_guna_op(nm_guna_op(h, o[1]), o[2]) akhir
    kembali h
}

fungsi nm_guna(ins) {
    teks op = ins[0]
    larik h = []
    jika op == "lab" atau op == "lompat" atau op == "masuk" atau op == "rata" atau op == "gagal" atau op == "cekluap" atau op == "batasi" maka kembali h akhir
    jika op == "panggil" maka
        untuk x dalam ins[2] { h = nm_guna_op(h, x[0]) }
        kembali h
    akhir
    jika op == "ltetap" maka
        untuk y dalam ins[2] { h = nm_guna_op(h, y) }
        kembali h
    akhir
    h = nm_guna_op(nm_guna_op(h, ins[2]), ins[3])
    jika op == "cek" atau op == "cekbaris" maka
        jika ins[4] >= 0 maka h = tambah(h, ins[4]) akhir
    akhir
    jika op == "cekdepan" maka
        jika ins[4][0] >= 0 maka h = tambah(h, ins[4][0]) akhir
    akhir
    jika op == "tambahbila" atau op == "pilihbila" maka h = tambah(h, ins[1]) akhir
    jika op == "pilihbila" maka h = nm_guna_op(h, ins[4][1]) akhir
    jika op == "pambil" atau op == "isikan" atau op == "isi" maka h = nm_guna_op(h, ins[4]) akhir
    jika op == "pisi" atau op == "pesan" maka h = nm_guna_op(h, ins[4][0]) akhir
    kembali h
}

larik NM_lok = []           // vreg -> register atau tempat di stack
larik NM_slot = []          // vreg -> nomor tempat di stack, -1 bila belum
angka NM_nslot = 0
milik NM_lintas = petaBaru() // nomor instruksi panggil -> vreg yang masih dipakai sesudahnya
larik NM_ireg = ["rbx", "rsi", "rdi", "r8", "r9", "r10", "r11", "r12", "r13", "r14", "r15", "rbp"]
larik NM_xreg = ["xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7", "xmm8", "xmm9", "xmm10", "xmm11", "xmm12", "xmm13"]
larik NM_iarg = ["rdi", "rsi", "r8", "r9", "r10", "r11"]
larik NM_xarg = ["xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"]

fungsi nm_slot(v) {
    jika NM_slot[v] < 0 maka
        NM_slot[v] = NM_nslot
        NM_nslot += 1
    akhir
    kembali "qword [rsp + " + NM_slot[v] * 8 + "]"
}

fungsi nm_alokasi() {
    angka nv = panjang(NM_kelas)
    angka nk = lantai(nv / 60) + 1
    larik nol = []
    ulang nk { nol = tambah(nol, 0) }
    larik kt = []       // kata ke berapa
    larik bt = []       // bit ke berapa
    angka i = 0
    selama i < nv {
        kt = tambah(kt, lantai(i / 60))
        bt = tambah(bt, bitKiri(1, i % 60))
        i += 1
    }
    NM_bobot = []
    ulang nv { NM_bobot = tambah(NM_bobot, 0) }
    angka ni = panjang(NM_ir)
    milik hidup_label = petaBaru()
    larik guna = []
    untuk ins dalam NM_ir {
        larik g = nm_guna(ins)
        guna = tambah(guna, g)
        untuk v dalam g { NM_bobot[v] = NM_bobot[v] + ins[5] }
        jika ins[1] >= 0 maka NM_bobot[ins[1]] = NM_bobot[ins[1]] + ins[5] akhir
        jika ins[0] == "lab" maka petaIsi(hidup_label, ins[4], salin(nol)) akhir
    }
    // tetangga: vreg yang hidup bersamaan
    larik tetangga = []
    ulang nv { tetangga = tambah(tetangga, salin(nol)) }
    NM_lintas = petaBaru()
    angka ubah = 1
    angka akhir_ = 0
    selama ubah == 1 atau akhir_ == 0 {
        jika ubah == 0 maka akhir_ = 1 akhir
        ubah = 0
        larik hidup = salin(nol)
        i = ni - 1
        selama i >= 0 {
            larik ins2 = NM_ir[i]
            teks op = ins2[0]
            angka w = 0
            larik lt = nol
            jika op == "lab" maka
                lt = petaAmbil(hidup_label, ins2[4])
                w = 0
                selama w < nk {
                    angka gb = bitOR(lt[w], hidup[w])
                    jika gb != lt[w] maka
                        lt[w] = gb
                        ubah = 1
                    akhir
                    w += 1
                }
            akhir
            jika op == "lompat" maka hidup = salin(petaAmbil(hidup_label, ins2[4])) akhir
            jika op == "br" atau op == "fbr" atau op == "pada" maka
                lt = petaAmbil(hidup_label, ins2[4][0])
                w = 0
                selama w < nk {
                    hidup[w] = bitOR(hidup[w], lt[w])
                    w += 1
                }
            akhir
            jika op == "kembali" atau op == "gagal" maka hidup = salin(nol) akhir
            angka d = ins2[1]
            jika op == "masuk" maka
                // semua parameter terisi bersamaan
                larik ms = ins2[2]
                untuk p dalam ms { hidup[kt[p]] = bitOR(hidup[kt[p]], bt[p]) }
                untuk p2 dalam ms {
                    larik tp = tetangga[p2]
                    w = 0
                    selama w < nk {
                        tp[w] = bitOR(tp[w], hidup[w])
                        w += 1
                    }
                }
            akhir
            jika d >= 0 maka
                angka kd = kt[d]
                angka punya = bitAND(hidup[kd], bt[d])
                jika punya != 0 maka hidup[kd] = hidup[kd] - bt[d] akhir
                jika akhir_ == 1 maka
                    larik td = tetangga[d]
                    angka sumber = -1
                    jika op == "mov" maka
                        jika ins2[2][0] == 0 maka sumber = ins2[2][1] akhir
                    akhir
                    w = 0
                    selama w < nk {
                        angka tb = hidup[w]
                        jika sumber >= 0 maka
                            jika kt[sumber] == w dan bitAND(tb, bt[sumber]) != 0 maka tb = tb - bt[sumber] akhir
                        akhir
                        td[w] = bitOR(td[w], tb)
                        w += 1
                    }
                akhir
            akhir
            jika op == "panggil" dan akhir_ == 1 maka
                larik ls = []
                angka q = 0
                selama q < nv {
                    jika bitAND(hidup[kt[q]], bt[q]) != 0 maka ls = tambah(ls, q) akhir
                    q += 1
                }
                petaIsi(NM_lintas, i, ls)
            akhir
            untuk g2 dalam guna[i] { hidup[kt[g2]] = bitOR(hidup[kt[g2]], bt[g2]) }
            i -= 1
        }
    }
    // hubungan dua arah
    i = 0
    selama i < nv {
        angka j = 0
        selama j < nv {
            jika bitAND(tetangga[i][kt[j]], bt[j]) != 0 maka tetangga[j][kt[i]] = bitOR(tetangga[j][kt[i]], bt[i]) akhir
            j += 1
        }
        i += 1
    }
    // yang sebaiknya satu register: pasangan mov, dan register argumen
    larik suka = []
    larik mau = []
    ulang nv {
        suka = tambah(suka, [])
        mau = tambah(mau, "")
    }
    untuk ins3 dalam NM_ir {
        jika ins3[0] == "mov" maka
            jika ins3[2][0] == 0 maka
                suka[ins3[1]] = tambah(suka[ins3[1]], ins3[2][1])
                suka[ins3[2][1]] = tambah(suka[ins3[2][1]], ins3[1])
            akhir
        akhir
        jika ins3[0] == "add" atau ins3[0] == "sub" atau ins3[0] == "fadd" atau ins3[0] == "fsub" atau ins3[0] == "fmul" atau ins3[0] == "fdiv" atau ins3[0] == "mul" maka
            jika ins3[2][0] == 0 maka suka[ins3[1]] = tambah(suka[ins3[1]], ins3[2][1]) akhir
        akhir
        jika ins3[0] == "masuk" maka
            angka a = 0
            selama a < panjang(ins3[2]) {
                jika NM_kelas[ins3[2][a]] == 2 maka mau[ins3[2][a]] = NM_xarg[a] selain mau[ins3[2][a]] = NM_iarg[a] akhir
                a += 1
            }
        akhir
        jika ins3[0] == "panggil" maka
            a = 0
            selama a < panjang(ins3[2]) {
                larik oa = ins3[2][a][0]
                jika oa[0] == 0 maka
                    jika mau[oa[1]] == "" maka
                        jika NM_kelas[oa[1]] == 2 maka mau[oa[1]] = NM_xarg[a] selain mau[oa[1]] = NM_iarg[a] akhir
                    akhir
                akhir
                a += 1
            }
        akhir
    }
    NM_lok = []
    NM_slot = []
    NM_nslot = 0
    larik sudah = []
    ulang nv {
        NM_lok = tambah(NM_lok, "")
        NM_slot = tambah(NM_slot, -1)
        sudah = tambah(sudah, 0)
    }
    ulang nv {
        angka terbaik = -1
        angka nilai = -1
        i = 0
        selama i < nv {
            jika sudah[i] == 0 dan NM_bobot[i] > nilai maka
                terbaik = i
                nilai = NM_bobot[i]
            akhir
            i += 1
        }
        sudah[terbaik] = 1
        larik daftar = NM_ireg
        jika NM_kelas[terbaik] == 2 maka daftar = NM_xreg akhir
        larik tt = tetangga[terbaik]
        // register yang sudah dipakai tetangga
        milik pakai_ = petaBaru()
        j = 0
        selama j < nv {
            jika NM_lok[j] != "" dan j != terbaik maka
                jika bitAND(tt[kt[j]], bt[j]) != 0 maka petaIsi(pakai_, NM_lok[j], 1) akhir
            akhir
            j += 1
        }
        teks pilih_ = ""
        untuk s dalam suka[terbaik] {
            jika pilih_ == "" dan NM_lok[s] != "" maka
                jika NM_kelas[s] == NM_kelas[terbaik] dan petaAda(pakai_, NM_lok[s]) == salah dan mulaiDengan(NM_lok[s], "q") == salah maka pilih_ = NM_lok[s] akhir
            akhir
        }
        jika pilih_ == "" dan mau[terbaik] != "" maka
            jika petaAda(pakai_, mau[terbaik]) == salah maka pilih_ = mau[terbaik] akhir
        akhir
        untuk r dalam daftar {
            jika pilih_ == "" maka
                jika petaAda(pakai_, r) == salah maka pilih_ = r akhir
            akhir
        }
        jika pilih_ == "" maka pilih_ = nm_slot(terbaik) akhir
        NM_lok[terbaik] = pilih_
    }
    kembali 0
}

// menulis assembly

fungsi nm_reg_kah(l) {
    kembali karakter(l, 0) != "q"
}

fungsi nm_alamat(oa, oi, geser, sa, si) {
    // [larik + indeks]
    teks a = nm_ra(oa, sa)
    jika oi[0] == 1 maka kembali "qword [#{a} + #{angkaTeks(geser + oi[1] * 8)}]" akhir
    kembali "qword [#{a} + #{nm_ra(oi, si)}*4 + #{angkaTeks(geser)}]"
}

fungsi nm_ra(o, s) {
    // bilangan bulat o di sebuah register; s dipakai bila perlu dimuat
    jika o[0] == 0 maka
        teks l = NM_lok[o[1]]
        jika nm_reg_kah(l) maka kembali l akhir
        cg_emit("    mov  #{s}, #{l}")
        kembali s
    akhir
    jika o[0] == 1 maka cg_emit("    mov  #{s}, #{angkaTeks(o[1] * 2)}") akhir
    jika o[0] == 3 maka cg_emit("    mov  #{s}, #{angkaTeks(o[1])}") akhir
    kembali s
}

fungsi nm_sb(o, s) {
    // bilangan bulat o sebagai operan kedua: register, memori, atau angka langsung
    jika o[0] == 0 maka kembali NM_lok[o[1]] akhir
    jika o[0] == 3 maka kembali angkaTeks(o[1]) akhir
    jika o[1] < 1073741824 dan o[1] >= -1073741824 maka kembali angkaTeks(o[1] * 2) akhir
    kembali nm_ra(o, s)
}

fungsi nm_fs(o) {
    // pecahan o sebagai operan kedua: register atau memori
    jika o[0] == 0 maka kembali NM_lok[o[1]] akhir
    jika o[0] == 2 maka kembali o[1] akhir
    kembali nm_alamat(o[1], o[2], 16, "rcx", "rax")
}

fungsi nm_fmuat(x, o) {
    teks s = nm_fs(o)
    jika s == x maka kembali 0 akhir
    jika karakter(s, 0) == "x" maka cg_emit("    movapd #{x}, #{s}") selain cg_emit("    movsd #{x}, #{s}") akhir
    kembali 0
}

fungsi nm_fra(o, s) {
    jika o[0] == 0 maka
        jika nm_reg_kah(NM_lok[o[1]]) maka kembali NM_lok[o[1]] akhir
    akhir
    nm_fmuat(s, o)
    kembali s
}

fungsi nm_d(v, s) {
    // register tempat menghitung hasil v
    jika nm_reg_kah(NM_lok[v]) maka kembali NM_lok[v] akhir
    kembali s
}

fungsi nm_selesai(v, r) {
    // simpan hasil dari register r ke tempat v
    jika NM_lok[v] == r maka kembali 0 akhir
    jika NM_kelas[v] == 2 maka
        jika nm_reg_kah(NM_lok[v]) maka cg_emit("    movapd #{NM_lok[v]}, #{r}") selain cg_emit("    movsd #{NM_lok[v]}, #{r}") akhir
    selain
        cg_emit("    mov  #{NM_lok[v]}, #{r}")
    akhir
    kembali 0
}

fungsi nm_salin_int(d, s) {
    jika d != s maka cg_emit("    mov  #{d}, #{s}") akhir
    kembali 0
}

fungsi nm_pindah_bersama(daftar) {
    // daftar [tujuan, asal, kelas] yang harus terjadi bersamaan. asal: register, memori, atau angka
    larik sisa = []
    untuk p dalam daftar {
        jika p[0] != p[1] maka sisa = tambah(sisa, p) akhir
    }
    selama panjang(sisa) > 0 {
        larik baru = []
        angka jadi = 0
        angka i = 0
        selama i < panjang(sisa) {
            angka terpakai = 0
            untuk q dalam sisa {
                jika q[1] == sisa[i][0] maka terpakai = 1 akhir
            }
            jika terpakai == 0 maka
                nm_satu_pindah(sisa[i])
                jadi = 1
                // yang lain menunggu putaran berikutnya karena daftarnya berubah
                angka k = 0
                selama k < panjang(sisa) {
                    jika k != i maka baru = tambah(baru, sisa[k]) akhir
                    k += 1
                }
                i = panjang(sisa)
            akhir
            i += 1
        }
        jika jadi == 0 maka
            // melingkar: titipkan asal pertama di register bantu
            teks bantu = "rax"
            jika sisa[0][2] == 2 maka bantu = "xmm0" akhir
            teks asal = sisa[0][1]
            nm_satu_pindah([bantu, asal, sisa[0][2]])
            untuk q2 dalam sisa {
                jika q2[1] == asal maka q2[1] = bantu akhir
            }
            baru = sisa
        akhir
        sisa = baru
    }
    kembali 0
}

fungsi nm_satu_pindah(p) {
    jika p[2] == 2 maka
        jika karakter(p[0], 0) == "x" dan karakter(p[1], 0) == "x" maka
            cg_emit("    movapd #{p[0]}, #{p[1]}")
        selain
            cg_emit("    movsd #{p[0]}, #{p[1]}")
        akhir
        kembali 0
    akhir
    jika p[1] == "0" dan karakter(p[0], 0) == "r" maka kembali cg_emit("    xor  #{cg_r32(p[0])}, #{cg_r32(p[0])}") akhir
    kembali cg_emit("    mov  #{p[0]}, #{p[1]}")
}

fungsi nm_balik_cc(cc) {
    jika cc == "e" maka kembali "ne" akhir
    jika cc == "ne" maka kembali "e" akhir
    jika cc == "l" maka kembali "ge" akhir
    jika cc == "ge" maka kembali "l" akhir
    jika cc == "g" maka kembali "le" akhir
    kembali "g"
}

fungsi nm_cermin_cc(cc) {
    jika cc == "l" maka kembali "g" akhir
    jika cc == "g" maka kembali "l" akhir
    jika cc == "le" maka kembali "ge" akhir
    jika cc == "ge" maka kembali "le" akhir
    kembali cc
}

fungsi nm_kali_ajaib(n) {
    // [2^(64+s)/n + 1 sebagai heksadesimal, s], s = lantai(log2 n): x / n = (x * itu) >> (64 + s) untuk 0 <= x < 2^62
    angka s = 0
    selama bitKanan(n, s + 1) > 0 { s += 1 }
    teks h = "0x"
    mentah {
        angka64 d = n
        angka64 r = bitKiri(1, angka64(s))
        angka64 q = 0
        angka64 i = 0
        selama i < 64 {
            r = r + r
            q = q + q
            jika r >= d maka
                r = r - d
                q = q + 1
            akhir
            i += 1
        }
        q = q + 1
        i = 60
        selama i >= 0 {
            h = h + karakter("0123456789ABCDEF", bitAND(bitKanan(q, i), 15))
            i -= 4
        }
    }
    kembali [h, s]
}

fungsi nm_tulis_sisa(ins) {
    larik oa = ins[2]
    larik ob = ins[3]
    angka pasti = ins[4]
    teks d = nm_d(ins[1], "rdx")
    teks id = nm_label()
    jika ob[0] == 1 maka
        angka n = ob[1]
        jika n > 0 dan n < 1152921504606846976 maka
            jika pasti == 1 dan bitAND(n, n - 1) == 0 dan n < 1073741824 maka
                nm_salin_int(d, nm_sb(oa, d))
                cg_emit("    and  #{d}, #{angkaTeks(n * 2 - 1)}")
                kembali nm_selesai(ins[1], d)
            akhir
            cg_emit("    mov  rax, #{nm_sb(oa, "rax")}")
            jika pasti == 0 maka
                cg_emit("    test rax, rax
    js   #{id}n")
            akhir
            jika bitAND(n, n - 1) == 0 maka
                jika n < 1073741824 maka
                    cg_emit("    and  rax, #{angkaTeks(n * 2 - 1)}")
                selain
                    cg_emit("    mov  rcx, #{angkaTeks(n * 2 - 1)}")
                    cg_emit("    and  rax, rcx")
                akhir
                nm_salin_int(d, "rax")
            selain
                larik aj = nm_kali_ajaib(n)
                cg_emit("    shr  rax, 1
    mov  rcx, rax")
                cg_emit("    mov  rdx, #{aj[0]}")
                cg_emit("    mul  rdx")
                jika aj[1] > 0 maka cg_emit("    shr  rdx, #{angkaTeks(aj[1])}") akhir
                jika n < 2147483648 maka
                    cg_emit("    imul rdx, rdx, #{angkaTeks(n)}")
                selain
                    cg_emit("    mov  rax, #{angkaTeks(n)}")
                    cg_emit("    imul rdx, rax")
                akhir
                cg_emit("    sub  rcx, rdx
    lea  #{d}, [rcx + rcx]")
            akhir
            jika pasti == 0 maka
                cg_emit("#{id}s:")
                cg_dingin("#{id}n:
    sar  rax, 1
    cqo")
                cg_dingin("    mov  rcx, #{angkaTeks(n)}")
                cg_dingin("    idiv rcx
    lea  #{d}, [rdx + rdx]
    jmp  #{id}s")
            akhir
            kembali nm_selesai(ins[1], d)
        akhir
    akhir
    // sisa 2a oleh 2b = dua kali sisa a oleh b, jadi tidak perlu digeser dulu
    nm_bagi_mesin(oa, ob, id)
    nm_salin_int(d, "rdx")
    kembali nm_selesai(ins[1], d)
}

fungsi nm_bagi_mesin(oa, ob, id) {
    // rax = 2a / 2b dipotong ke nol, rdx = sisanya; pembagian 32 bit lebih cepat bila keduanya muat
    cg_emit("    mov  rcx, #{nm_sb(ob, "rcx")}
    test rcx, rcx
    jz   __nm_bail")
    cg_emit("    mov  rax, #{nm_sb(oa, "rax")}
    mov  rdx, rax
    or   rdx, rcx
    shr  rdx, 32
    jnz  #{id}b
    xor  edx, edx
    div  ecx
#{id}c:")
    cg_dingin("#{id}b:
    cqo
    idiv rcx
    jmp  #{id}c")
    kembali 0
}

fungsi nm_tulis_bagi(ins) {
    // lantai(a / b). Tepat selama a di bawah 2^53, sama seperti lewat pecahan; selebihnya jalur biasa
    larik oa = ins[2]
    larik ob = ins[3]
    angka tn = ins[4][0]
    angka kecil = ins[4][1]
    teks d = nm_d(ins[1], "rax")
    teks id = nm_label()
    angka n = 0
    jika ob[0] == 1 maka n = ob[1] akhir
    jika kecil == 0 maka
        cg_emit("    mov  rcx, #{nm_sb(oa, "rcx")}")
        jika tn == 1 maka
            cg_emit("    shr  rcx, 54
    jnz  __nm_bail")
        selain
            cg_emit("    sar  rcx, 54
    inc  rcx
    cmp  rcx, 1
    ja   __nm_bail")
        akhir
    akhir
    jika n > 0 dan n < 4503599627370496 maka
        jika bitAND(n, n - 1) == 0 maka
            angka g = 0
            selama bitKiri(1, g) < n { g += 1 }
            nm_salin_int(d, nm_sb(oa, d))
            jika g > 0 maka cg_emit("    sar  #{d}, #{angkaTeks(g)}
    and  #{d}, -2") akhir
            kembali nm_selesai(ins[1], d)
        akhir
        jika tn == 1 maka
            larik aj = nm_kali_ajaib(n)
            cg_emit("    mov  rax, #{nm_sb(oa, "rax")}")
            cg_emit("    shr  rax, 1
    mov  rdx, #{aj[0]}
    mul  rdx")
            jika aj[1] > 0 maka cg_emit("    shr  rdx, #{angkaTeks(aj[1])}") akhir
            cg_emit("    lea  #{d}, [rdx + rdx]")
            kembali nm_selesai(ins[1], d)
        akhir
    akhir
    nm_bagi_mesin(oa, ob, id)
    jika tn == 0 maka
        // sisa yang berbeda tanda dengan pembagi berarti hasilnya masih satu di atas lantai
        cg_emit("    xor  rcx, rdx
    jns  #{id}d
    test rdx, rdx
    jz   #{id}d
    dec  rax
#{id}d:")
    akhir
    cg_emit("    lea  #{d}, [rax + rax]")
    kembali nm_selesai(ins[1], d)
}

fungsi nm_tulis_hitung(ins) {
    // add sub and or xor
    teks op = ins[0]
    larik a = ins[2]
    larik b = ins[3]
    teks d = nm_d(ins[1], "rax")
    jika op != "sub" dan a[0] == 1 maka
        larik t = a
        a = b
        b = t
    akhir
    angka cek = 0
    jika op == "add" atau op == "sub" maka cek = ins[4] akhir
    jika op == "add" dan cek == 0 dan a[0] == 0 maka
        teks la = NM_lok[a[1]]
        teks lb = nm_sb(b, "rcx")
        jika la != d dan nm_reg_kah(la) dan (b[0] == 1 atau nm_reg_kah(lb)) maka
            cg_emit("    lea  #{d}, [#{la} + #{lb}]")
            kembali nm_selesai(ins[1], d)
        akhir
    akhir
    teks sb = nm_sb(b, "rcx")
    teks sa = nm_sb(a, "rax")
    teks ins_ = potong(op + " ", 0, 4)
    jika sb == d dan sa != d maka
        jika op == "sub" maka
            nm_salin_int("rax", sa)
            cg_emit("    sub  rax, #{sb}")
            jika cek == 1 maka cg_emit("    jo   __nm_bail") akhir
            kembali nm_selesai(ins[1], "rax")
        akhir
        teks tt = sa
        sa = sb
        sb = tt
    akhir
    nm_salin_int(d, sa)
    cg_emit("    #{ins_} #{d}, #{sb}")
    jika cek == 1 maka cg_emit("    jo   __nm_bail") akhir
    kembali nm_selesai(ins[1], d)
}

// Di jalur biasa hasil bulat sampai 62 bit dihitung tepat, sedangkan pecahan hanya tepat sampai 2^53.
// Supaya hasil keduanya tidak pernah berbeda, setiap hasil pecahan dikalikan 2^971: kalau besarnya 2^53
// atau lebih, perkalian itu melampaui batas dan prosesor menyalakan tanda OE di MXCSR, yang menetap.
// f_nama memeriksa tanda itu sekali sesudah n_nama selesai dan mengulang lewat jalur biasa bila menyala.
// Penjaga sesungguhnya memakai batas 2^48 (dikali 2^976). Sisa ruang sampai 2^53 dipakai untuk melewati
// hasil yang batasnya sudah terbukti dari nilai lain di blok yang sama; lihat nm_tandai_tercakup.
larik NM_jaga = []              // nomor instruksi -> 1 bila hasil pecahannya harus dijaga
larik NM_aman = []              // nomor instruksi akar/ceknol -> 1 bila operannya terbukti sah
angka NM_ke = 0
angka NM_tunda = 0              // 1 bila ada penjagaan yang menunggu di xmm15
angka NM_batas_simpan = 562949953421312.0    // 2^49: nilai di variabel antarblok, larik, dan argumen
larik NM_atas = []                           // vreg -> batas nilainya di seluruh fungsi
milik NM_syarat = petaBaru()                 // vreg -> batas dari kondisi yang baru saja terbukti di blok ini
angka NM_batas_jaga   = 281474976710656.0    // 2^48: sesudah dijaga

fungsi nm_jaga_luap(d) {
    // dua penjagaan digabung: yang pertama menunggu di xmm15 sampai ada pasangannya
    jika NM_jaga[NM_ke] == 0 maka kembali 0 akhir
    jika NM_tunda == 0 maka
        NM_tunda = 1
        kembali cg_emit("    movapd xmm15, #{d}")
    akhir
    NM_tunda = 0
    cg_emit("    unpcklpd xmm15, #{d}")
    kembali cg_emit("    mulpd xmm15, oword [rel __k_luap]")
}

fungsi nm_jaga_tuntas() {
    jika NM_tunda == 0 maka kembali 0 akhir
    NM_tunda = 0
    kembali cg_emit("    mulsd xmm15, qword [rel __k_luap]")
}

fungsi nm_nilai_konst(s) {
    // nilai mutlak konstanta pecahan dari operan memorinya; -1 bila tidak dikenal
    angka i = cariTeks(s, "__kd_r + ")
    jika i < 0 maka kembali -1.0 akhir
    angka no = keAngka(potong(s, i + 9, panjang(s) - i - 10)) / 8
    kembali absolut(keAngka(CG_kd[no]))
}

fungsi nm_bawah_op(o, i, bawah) {
    // batas bawah operan yang pasti tidak negatif; -1 bila tidak diketahui
    jika i >= 0 maka kembali bawah[i] akhir
    jika tipe(o) == "larik" maka
        jika o[0] == 2 dan cariTeks(o[1], "__kd_r + ") >= 0 maka
            jika cg_teks_negatif(o[1]) == 0 maka kembali nm_nilai_konst(o[1]) akhir
        akhir
    akhir
    kembali -1.0
}

fungsi cg_teks_negatif(s) {
    angka i = cariTeks(s, "__kd_r + ")
    jika karakter(CG_kd[keAngka(potong(s, i + 9, panjang(s) - i - 10)) / 8], 0) == "-" maka kembali 1 akhir
    kembali 0
}

fungsi nm_larik_konst() {
    // vreg larik pecahan yang isinya konstanta dan tidak pernah diubah -> isi terbesarnya
    milik h = petaBaru()
    untuk ins dalam NM_ir {
        teks op = ins[0]
        jika op == "ltetap" maka
            jika ins[4][0] == 2 dan petaAda(h, ins[1]) == salah maka
                angka m = 0.0
                untuk o dalam ins[2] {
                    angka k = -1.0
                    jika o[0] == 2 maka k = nm_nilai_konst(o[1]) akhir
                    jika k < 0 maka m = NM_batas_simpan * 2 akhir
                    jika k > m maka m = k akhir
                }
                petaIsi(h, ins[1], m)
            selain
                petaIsi(h, ins[1], NM_batas_simpan * 2)
                untuk v dalam nm_guna(ins) { petaIsi(h, v, NM_batas_simpan * 2) }
            akhir
        selain
            jika ins[1] >= 0 maka petaIsi(h, ins[1], NM_batas_simpan * 2) akhir
            jika op != "ambil" dan op != "cek" dan op != "cekbaris" dan op != "cekdepan" dan op != "panjangg" maka
                untuk v dalam nm_guna_bukan_alamat(ins) { petaIsi(h, v, NM_batas_simpan * 2) }
            akhir
        akhir
    }
    kembali h
}

fungsi nm_guna_bukan_alamat(ins) {
    // vreg yang dibaca ins selain sebagai alamat operan memori
    larik h = []
    larik buang = []
    larik dua = [ins[2], ins[3], ins[4]]
    jika ins[0] == "isikan" maka h = nm_guna_op([], ins[2]) akhir
    untuk o dalam dua {
        jika tipe(o) == "larik" maka
            jika panjang(o) == 3 maka
                jika o[0] == 4 maka buang = nm_guna_op(buang, o[1]) akhir
            akhir
        akhir
    }
    untuk v dalam nm_guna(ins) {
        jika cg_ud_ada(buang, v) == 0 maka h = tambah(h, v) akhir
    }
    kembali h
}

fungsi nm_op_pecahan(op) {
    jika op == "fadd" atau op == "fsub" atau op == "fmul" atau op == "fdiv" maka kembali 1 akhir
    kembali 0
}

fungsi nm_tandai_tercakup() {
    // Tentukan hasil pecahan mana yang harus dijaga. Yang dijamin untuk setiap hasil: |r| <= 2^49 bila dipakai
    // di luar blok atau disimpan, |r| <= 2^53 bila hanya dipakai hitungan di blok yang sama. Jaminan itu datang
    // dari (a) penjagaan, (b) batas operannya, atau (c) hasil lain yang dijaga dan pasti tidak lebih kecil,
    // misalnya v*v, jumlah nilai tak negatif, atau r = v - u dengan v yang batasnya sudah diketahui.
    angka n = panjang(NM_ir)
    NM_jaga = nm_ulang(n, 0)
    NM_aman = nm_ulang(n, 0)
    jika nm_ada_pecahan() == 0 maka kembali 0 akhir
    milik konst = nm_larik_konst()
    // vreg pecahan yang hanya hidup di satu blok dan hanya dibaca hitungan
    larik luar = nm_ulang(panjang(NM_kelas), 0)
    larik blok_ = nm_ulang(panjang(NM_kelas), -1)
    angka nb = 0
    angka i = 0
    selama i < n {
        larik ins = NM_ir[i]
        teks op = ins[0]
        angka murni = nm_op_pecahan(op)
        jika op == "akar" atau op == "fabs" atau op == "fneg" atau op == "ceknol" atau op == "fbr" maka murni = 1 akhir
        untuk v dalam nm_guna(ins) {
            jika murni == 0 atau blok_[v] != nb maka luar[v] = 1 akhir
        }
        jika nm_batas_blok(op) == 1 maka nb += 1 akhir
        jika ins[1] >= 0 maka blok_[ins[1]] = nb akhir
        i += 1
    }
    larik batas = nm_ulang(n, 0.0)     // batas maju
    larik lim = nm_ulang(n, 0.0)
    larik asal = nm_ulang(n, 0)        // [instruksi asal kiri, kanan]; -1 memori/konstanta/luar blok
    larik bawah = nm_ulang(n, -1.0)    // batas bawah hasil yang pasti tidak negatif, -1 bila tidak tahu
    larik ketat = nm_ulang(n, -1.0)    // batas dari hasil sesudahnya yang dijaga
    larik cakup = nm_ulang(n, 0)       // 1 dijamin oleh hasil sesudahnya
    larik jangkar = nm_ulang(n, 0)     // 1 penjagaannya dipakai menjamin yang lain
    larik bebas = nm_ulang(n, 1)       // 1 batasnya tidak bergantung pada hasil lain yang masih harus dijamin
    // Putaran negatif mencari batas setiap variabel di seluruh fungsi (NM_atas) sampai tidak berubah lagi,
    // putaran 0 menentukan yang perlu dijaga, putaran 1 membatalkan yang ternyata tidak perlu.
    NM_atas = nm_ulang(panjang(NM_kelas), NM_batas_simpan)
    untuk ins0 dalam NM_ir {
        jika ins0[1] >= 0 dan ins0[0] != "masuk" maka NM_atas[ins0[1]] = 0.0 akhir
    }
    untuk ins1 dalam NM_ir {
        jika ins1[0] == "masuk" maka
            untuk vm dalam ins1[2] { NM_atas[vm] = NM_batas_simpan }
        akhir
    }
    angka putaran = -6
    selama putaran < 2 {
        milik kini = petaBaru()
        NM_syarat = petaBaru()
        angka berubah = 0
        i = 0
        selama i < n {
            larik ins2 = NM_ir[i]
            teks op2 = ins2[0]
            jika op2 == "fbr" dan putaran == 0 maka asal[i] = [nm_asal(kini, ins2[2]), nm_asal(kini, ins2[3])] akhir
            jika nm_batas_blok(op2) == 1 maka
                kini = petaBaru()
                NM_syarat = petaBaru()
            akhir
            jika op2 == "batasi" maka petaIsi(NM_syarat, ins2[2][1], ins2[4]) akhir
            angka v2 = ins2[1]
            jika putaran == 0 dan (op2 == "ceknol" atau op2 == "akar") maka
                angka bw = nm_bawah_op(ins2[2], nm_asal(kini, ins2[2]), bawah)
                jika bw > 0 atau (op2 == "akar" dan bw == 0) maka NM_aman[i] = 1 akhir
            akhir
            jika v2 >= 0 maka
                jika NM_kelas[v2] == 2 maka
                    angka m = NM_batas_simpan
                    angka p = -1.0
                    angka la = -1.0
                    angka lb = -1.0
                    angka bisa = nm_op_pecahan(op2)
                    angka a = -1
                    angka b = -1
                    angka ba = m
                    angka bb = m
                    jika bisa == 1 atau op2 == "fabs" atau op2 == "fneg" atau op2 == "akar" atau op2 == "mov" maka
                        a = nm_asal(kini, ins2[2])
                        ba = nm_batas_op(ins2[2], a, batas, ketat, konst)
                        la = nm_bawah_op(ins2[2], a, bawah)
                    akhir
                    jika bisa == 1 maka
                        b = nm_asal(kini, ins2[3])
                        bb = nm_batas_op(ins2[3], b, batas, ketat, konst)
                        lb = nm_bawah_op(ins2[3], b, bawah)
                    akhir
                    jika op2 == "ambil" maka m = nm_batas_op([4, ins2[2], ins2[3]], -1, batas, ketat, konst) akhir
                    jika op2 == "fadd" atau op2 == "fsub" maka
                        m = ba + bb
                        jika op2 == "fadd" dan la >= 0 dan lb >= 0 maka p = (la + lb) * 0.999 akhir
                    akhir
                    jika op2 == "fmul" maka
                        m = ba * bb
                        jika ins2[2][0] == 0 dan ins2[3][0] == 0 maka
                            jika ins2[2][1] == ins2[3][1] maka p = 0.0 akhir
                        akhir
                        jika la >= 0 dan lb >= 0 maka p = la * lb * 0.999 akhir
                    akhir
                    jika op2 == "fdiv" maka
                        m = NM_batas_simpan * NM_batas_simpan
                        jika ins2[3][0] == 2 maka
                            jika nm_nilai_konst(ins2[3][1]) > 0 maka m = ba / nm_nilai_konst(ins2[3][1]) akhir
                        akhir
                        jika lb > 0 maka
                            m = ba / lb
                            jika la >= 0 maka p = 0.0 akhir
                        akhir
                    akhir
                    jika op2 == "kepecahan" maka
                        m = NM_batas_simpan * 16384
                        bisa = 1
                        jika ins2[2][0] == 1 maka m = absolut(ins2[2][1]) + 0.0 akhir
                    akhir
                    jika op2 == "fabs" atau op2 == "fneg" atau op2 == "mov" maka m = ba akhir
                    jika op2 == "fabs" maka p = 0.0 akhir
                    jika op2 == "mov" maka p = la akhir
                    jika op2 == "akar" maka
                        m = akarKuadrat(ba) + 1
                        p = 0.0
                        jika la > 0 maka p = akarKuadrat(la) * 0.999 akhir
                    akhir
                    angka l = NM_batas_simpan
                    jika luar[v2] == 0 maka l = NM_batas_simpan * 16 akhir
                    // yang melewati batas akan dijaga, atau dijamin tidak lebih besar dari nilai yang dijaga
                    angka lj = l
                    jika luar[v2] == 1 dan bisa == 1 maka lj = NM_batas_jaga + 1 akhir
                    jika putaran < 0 maka
                        batas[i] = m
                        jika m > l maka batas[i] = lj akhir
                        bawah[i] = p
                        jika batas[i] > NM_atas[v2] maka
                            NM_atas[v2] = batas[i]
                            berubah = 1
                        akhir
                    akhir
                    jika putaran == 0 maka
                        asal[i] = [a, b]
                        bawah[i] = p
                        lim[i] = lj
                        batas[i] = m
                        jika m > l maka
                            batas[i] = lj
                            jika bisa == 1 maka NM_jaga[i] = 1 akhir
                            bebas[i] = 0
                        akhir
                        jika a >= 0 maka
                            jika bebas[a] == 0 maka bebas[i] = 0 akhir
                        akhir
                        jika b >= 0 maka
                            jika bebas[b] == 0 maka bebas[i] = 0 akhir
                        akhir
                    akhir
                    jika putaran == 1 maka
                        jika NM_jaga[i] == 1 dan jangkar[i] == 0 dan m <= l maka
                            NM_jaga[i] = 0
                            batas[i] = m
                        akhir
                    akhir
                    petaIsi(kini, v2, i)
                akhir
            akhir
            i += 1
        }
        jika putaran == 0 maka
            // jumlah kuadrat yang hanya dibandingkan dengan konstanta kecil: hasil bandingnya sama walau tidak tepat
            larik guna_ = nm_ulang(panjang(NM_kelas), 0)
            untuk ins4 dalam NM_ir {
                untuk vg dalam nm_guna(ins4) { guna_[vg] = guna_[vg] + 1 }
            }
            i = 0
            selama i < n {
                larik ins5 = NM_ir[i]
                jika ins5[0] == "fbr" dan ins5[3][0] == 2 maka
                    jika absolut(nm_batas_op(ins5[3], -1, batas, [], konst)) < NM_batas_simpan maka nm_longgar(asal[i][0], asal, bawah, guna_) akhir
                akhir
                i += 1
            }
            i = n - 1
            selama i >= 0 {
                jika NM_jaga[i] == 1 atau cakup[i] == 1 maka
                    // r pasti tidak lebih besar dari g
                    angka g = NM_batas_jaga
                    jika cakup[i] == 1 maka g = ketat[i] akhir
                    teks op3 = NM_ir[i][0]
                    angka a3 = asal[i][0]
                    angka b3 = asal[i][1]
                    angka terpakai = 0
                    jika op3 == "fmul" dan a3 >= 0 dan b3 >= 0 maka
                        jika a3 == b3 maka terpakai += nm_cakup(a3, akarKuadrat(g) + 1, ketat, cakup, lim) akhir
                        // v * akar(v) <= g berarti v <= g juga (atau v < 1)
                        jika NM_ir[b3][0] == "akar" dan a3 != b3 maka
                            jika asal[b3][0] == a3 maka terpakai += nm_cakup(a3, g + 1, ketat, cakup, lim) akhir
                        akhir
                    akhir
                    jika op3 == "fadd" atau op3 == "fsub" maka
                        angka serempak = 0
                        jika op3 == "fadd" maka
                            jika nm_bawah_op(NM_ir[i][2], a3, bawah) >= 0 dan nm_bawah_op(NM_ir[i][3], b3, bawah) >= 0 maka serempak = 1 akhir
                        akhir
                        jika serempak == 1 maka
                            jika a3 >= 0 maka terpakai += nm_cakup(a3, g, ketat, cakup, lim) akhir
                            jika b3 >= 0 maka terpakai += nm_cakup(b3, g, ketat, cakup, lim) akhir
                        selain
                            // hanya satu sisi, dan sisi lainnya harus punya batas sendiri
                            angka pasti_a = 1
                            jika a3 >= 0 maka pasti_a = bebas[a3] akhir
                            jika pasti_a == 1 dan b3 >= 0 maka
                                terpakai += nm_cakup(b3, g + nm_batas_op(NM_ir[i][2], a3, batas, [], konst), ketat, cakup, lim)
                            selain
                                angka pasti_b = 1
                                jika b3 >= 0 maka pasti_b = bebas[b3] akhir
                                jika pasti_b == 1 dan a3 >= 0 maka terpakai += nm_cakup(a3, g + nm_batas_op(NM_ir[i][3], b3, batas, [], konst), ketat, cakup, lim) akhir
                            akhir
                        akhir
                    akhir
                    jika terpakai > 0 maka jangkar[i] = 1 akhir
                akhir
                jika cakup[i] == 1 maka NM_jaga[i] = 0 akhir
                i -= 1
            }
        akhir
        putaran += 1
        jika putaran < 0 dan berubah == 0 maka putaran = 0 akhir
        jika putaran == 0 dan berubah == 1 maka
            // tidak kunjung tetap (misalnya penjumlahan berulang): pakai batas umum
            NM_atas = nm_ulang(panjang(NM_kelas), NM_batas_simpan)
        akhir
    }
    kembali 0
}

fungsi nm_longgar(i, asal, bawah, guna_) {
    // instruksi i tidak perlu dijaga: hasilnya tidak negatif dan hanya sampai ke satu perbandingan
    jika i < 0 maka kembali 0 akhir
    larik ins = NM_ir[i]
    jika guna_[ins[1]] != 1 atau bawah[i] < 0 maka kembali 0 akhir
    jika ins[0] == "fmul" maka
        jika asal[i][0] == asal[i][1] dan ins[2][1] == ins[3][1] maka NM_jaga[i] = 0 akhir
    akhir
    jika ins[0] == "fadd" maka
        NM_jaga[i] = 0
        nm_longgar(asal[i][0], asal, bawah, guna_)
        nm_longgar(asal[i][1], asal, bawah, guna_)
    akhir
    kembali 0
}

fungsi nm_cakup(i, g, ketat, cakup, lim) {
    // hasil instruksi i dijamin <= g oleh hasil sesudahnya; 1 bila jaminan itu dipakai
    jika ketat[i] >= 0 dan ketat[i] <= g maka kembali 0 akhir
    ketat[i] = g
    jika g <= lim[i] maka cakup[i] = 1 akhir
    kembali 1
}

fungsi nm_asal(kini, o) {
    jika tipe(o) != "larik" maka kembali -1 akhir
    jika o[0] != 0 maka kembali -1 akhir
    kembali petaAmbil(kini, o[1], -1)
}

fungsi nm_batas_op(o, i, batas, ketat, konst) {
    // batas mutlak operan pecahan o yang berasal dari instruksi i
    jika tipe(o) != "larik" maka kembali NM_batas_simpan akhir
    jika i < 0 dan o[0] == 0 maka
        jika petaAda(NM_syarat, o[1]) maka
            jika petaAmbil(NM_syarat, o[1]) < NM_atas[o[1]] maka kembali petaAmbil(NM_syarat, o[1]) akhir
        akhir
        kembali NM_atas[o[1]]
    akhir
    jika i >= 0 maka
        angka b = batas[i]
        jika panjang(ketat) > 0 maka
            jika ketat[i] >= 0 dan ketat[i] < b maka b = ketat[i] akhir
        akhir
        kembali b
    akhir
    jika o[0] == 2 maka
        angka k = nm_nilai_konst(o[1])
        jika k >= 0 maka kembali k akhir
    akhir
    jika o[0] == 4 maka
        jika o[1][0] == 0 maka
            angka m = petaAmbil(konst, o[1][1], NM_batas_simpan)
            jika m < NM_batas_simpan maka kembali m akhir
        akhir
    akhir
    kembali NM_batas_simpan
}

fungsi nm_batas_blok(op) {
    jika op == "lab" atau op == "lompat" atau op == "br" atau op == "fbr" atau op == "pada" atau op == "panggil" maka kembali 1 akhir
    jika op == "kembali" atau op == "gagal" atau op == "masuk" atau op == "cekluap" atau op == "tambahbila" maka kembali 1 akhir
    kembali 0
}

fungsi nm_tulis_pecahan(ins) {
    teks op = potong(ins[0], 1, 3) + "sd"
    larik a = ins[2]
    larik b = ins[3]
    teks d = nm_d(ins[1], "xmm0")
    teks sb = nm_fs(b)
    teks sa = ""
    jika a[0] == 0 maka sa = NM_lok[a[1]] akhir
    jika sb == d dan sa != d maka
        jika ins[0] == "fadd" atau ins[0] == "fmul" maka
            cg_emit("    #{op} #{d}, #{nm_fs(a)}")
            nm_jaga_luap(d)
            kembali nm_selesai(ins[1], d)
        akhir
        cg_emit("    movapd xmm1, #{sb}")
        sb = "xmm1"
    akhir
    nm_fmuat(d, a)
    cg_emit("    #{op} #{d}, #{sb}")
    nm_jaga_luap(d)
    kembali nm_selesai(ins[1], d)
}

fungsi nm_larik_reg(v) {
    // register berisi larik v untuk rutin tambah; rcx bila v ada di stack
    kembali nm_ra([0, v], "rcx")
}

fungsi nm_tulis_teks_pendek(v, n, isi, op) {
    // tambahkan n byte (paling banyak 8) ke teks v; isi = angka, atau operan bila op == 1
    teks a = nm_larik_reg(v)
    teks id = nm_label()
    cg_emit("    mov  rax, qword [#{a}]")
    cg_emit("    add  rax, #{angkaTeks(n * 2)}")
    cg_emit("    cmp  rax, qword [#{a} + 8]
    ja   #{id}t
#{id}s:
    mov  qword [#{a}], rax
    shr  rax, 1")
    teks di_ = "[#{a} + rax + #{angkaTeks(16 - n)}]"
    jika op == 1 maka
        cg_emit("    mov  rdx, #{nm_sb(isi, "rdx")}")
        cg_emit("    mov  byte #{di_}, dl")
    selain
        jika n == 1 maka cg_emit("    mov  byte #{di_}, #{isi}") akhir
        jika n == 2 maka cg_emit("    mov  word #{di_}, #{isi}") akhir
        jika n == 3 atau n == 4 maka cg_emit("    mov  dword #{di_}, #{isi}") akhir
        jika n > 4 maka
            cg_emit("    mov  rdx, #{isi}
    mov  qword #{di_}, rdx")
        akhir
    akhir
    cg_dingin("#{id}t:")
    jika a != "rcx" maka cg_dingin("    mov  rcx, #{a}") akhir
    cg_dingin("    mov  edx, #{angkaTeks(n * 2)}")
    cg_dingin("    call __nm_ttumbuh")
    jika a != "rcx" maka cg_dingin("    mov  #{a}, rcx") selain cg_dingin("    mov  #{NM_lok[v]}, rcx") akhir
    cg_dingin("    mov  rax, qword [rcx]")
    cg_dingin("    add  rax, #{angkaTeks(n * 2)}")
    cg_dingin("    jmp  #{id}s")
    kembali 0
}

fungsi nm_uji_bit(ins, br, pakai_) {
    // 1 bila pasangan and lalu br ini ditulis sebagai test dan lompat
    jika br[0] != "br" atau ins[1] < 0 maka kembali 0 akhir
    jika pakai_[ins[1]] != 1 atau br[2][0] != 0 atau br[3][0] != 1 maka kembali 0 akhir
    jika br[2][1] != ins[1] atau br[3][1] != 0 maka kembali 0 akhir
    larik a = ins[2]
    larik b = ins[3]
    jika a[0] == 1 maka
        larik t = a
        a = b
        b = t
    akhir
    jika a[0] != 0 maka kembali 0 akhir
    jika b[0] == 1 maka
        jika b[1] < 0 atau b[1] >= 1073741824 maka kembali 0 akhir
    akhir
    nm_jaga_tuntas()
    teks ra = nm_ra(a, "rax")
    teks rb = nm_sb(b, "rcx")
    jika b[0] == 0 maka rb = nm_ra(b, "rcx") akhir
    cg_emit("    test #{ra}, #{rb}")
    teks cc = br[4][1]
    jika br[4][2] == 0 maka cc = nm_balik_cc(cc) akhir
    cg_emit("    j" + potong(cc + "   ", 0, 3) + " " + br[4][0])
    kembali 1
}

fungsi nm_banding(a, b) {
    jika b == "0" maka kembali cg_emit("    test #{a}, #{a}") akhir
    kembali cg_emit("    cmp  #{a}, #{b}")
}

fungsi nm_tulis_br(ins) {
    larik a = ins[2]
    larik b = ins[3]
    teks l = ins[4][0]
    teks cc = ins[4][1]
    jika ins[4][2] == 0 maka cc = nm_balik_cc(cc) akhir
    jika a[0] != 0 dan b[0] == 0 maka
        larik t = a
        a = b
        b = t
        cc = nm_cermin_cc(cc)
    akhir
    nm_banding(nm_ra(a, "rax"), nm_sb(b, "rcx"))
    kembali cg_emit("    j" + potong(cc + "   ", 0, 3) + " " + l)
}

fungsi nm_tulis_fbr(ins) {
    larik a = ins[2]
    larik b = ins[3]
    teks l = ins[4][0]
    teks cc = ins[4][1]
    angka arah = ins[4][2]
    jika cc == "e" atau cc == "ne" maka
        jika cc == "ne" maka arah = 1 - arah akhir
        cg_emit("    ucomisd #{nm_fra(a, "xmm0")}, #{nm_fs(b)}")
        jika arah == 1 maka
            teks lewat = nm_label()
            cg_emit("    jp   #{lewat}
    je   #{l}")
            kembali cg_emit("#{lewat}:")
        akhir
        cg_emit("    jne  #{l}")
        kembali cg_emit("    jp   #{l}")
    akhir
    // a < b sama dengan b > a; bukan-bilangan selalu salah
    jika cc == "l" atau cc == "le" maka
        larik t = a
        a = b
        b = t
    akhir
    cg_emit("    ucomisd #{nm_fra(a, "xmm0")}, #{nm_fs(b)}")
    teks jj = "ja  "
    jika cc == "le" atau cc == "ge" maka jj = "jae " akhir
    jika arah == 0 maka
        jika jj == "ja  " maka jj = "jbe " selain jj = "jb  " akhir
    akhir
    kembali cg_emit("    #{jj} #{l}")
}

fungsi nm_ulang(n, isi) {
    // larik n elemen yang semuanya isi
    larik h = []
    ulang n { h = tambah(h, isi) }
    kembali h
}

fungsi nm_tulis_satu(ins, no) {
    teks op = ins[0]
    angka v = ins[1]
    larik a = [1, 0]
    larik b = [1, 0]
    jika tipe(ins[2]) == "larik" maka a = ins[2] akhir
    jika tipe(ins[3]) == "larik" maka b = ins[3] akhir
    milik x = ins[4]
    teks d = ""
    teks r = ""
    teks id = ""
    jika op == "lab" maka kembali cg_emit(x + ":") akhir
    jika op == "lompat" maka kembali cg_emit("    jmp  " + x) akhir
    jika op == "rata" maka kembali cg_emit("    align 16") akhir
    jika op == "cekluap" maka
        jika nm_ada_pecahan() == 0 maka kembali 0 akhir
        cg_emit("    stmxcsr dword [rsp - 8]
    test byte [rsp - 8], 8")
        kembali cg_emit("    jnz  __nm_bail")
    akhir
    jika op == "batasi" maka kembali 0 akhir
    jika op == "gagal" maka kembali cg_emit("    jmp  __nm_bail") akhir
    jika op == "br" maka kembali nm_tulis_br(ins) akhir
    jika op == "fbr" maka kembali nm_tulis_fbr(ins) akhir
    jika op == "mov" maka
        jika NM_kelas[v] == 2 maka
            d = nm_d(v, "xmm0")
            nm_fmuat(d, a)
            kembali nm_selesai(v, d)
        akhir
        r = nm_sb(a, "rax")
        jika nm_reg_kah(NM_lok[v]) == salah dan karakter(r, 0) == "q" maka
            cg_emit("    mov  rax, #{r}")
            r = "rax"
        akhir
        jika r != NM_lok[v] maka nm_satu_pindah([NM_lok[v], r, 1]) akhir
        kembali 0
    akhir
    jika op == "add" atau op == "sub" atau op == "and" atau op == "or" atau op == "xor" maka kembali nm_tulis_hitung(ins) akhir
    jika op == "mul" maka
        jika a[0] == 1 maka
            larik t = a
            a = b
            b = t
        akhir
        jika b[0] == 1 dan b[1] < 1073741824 dan b[1] > -1073741824 maka
            d = nm_d(v, "rax")
            teks ra3 = nm_ra(a, "rax")
            jika x == 0 dan (b[1] == 3 atau b[1] == 5 atau b[1] == 9) maka
                cg_emit("    lea  #{d}, [#{ra3} + #{ra3}*#{angkaTeks(b[1] - 1)}]")
                kembali nm_selesai(v, d)
            akhir
            cg_emit("    imul #{d}, #{ra3}, #{angkaTeks(b[1])}")
        selain
            d = "rax"
            nm_salin_int("rax", nm_sb(a, "rax"))
            cg_emit("    sar  rax, 1")
            cg_emit("    imul rax, #{nm_sb(b, "rcx")}")
        akhir
        jika x == 1 maka cg_emit("    jo   __nm_bail") akhir
        kembali nm_selesai(v, d)
    akhir
    jika op == "sisa" maka kembali nm_tulis_sisa(ins) akhir
    jika op == "bagi" maka kembali nm_tulis_bagi(ins) akhir
    jika op == "shl" atau op == "sar" maka
        jika b[0] == 1 maka
            jika b[1] < 0 atau b[1] > 60 maka kembali cg_emit("    jmp  __nm_bail") akhir
            nm_salin_int("rax", nm_sb(a, "rax"))
            jika op == "sar" maka
                cg_emit("    sar  rax, #{angkaTeks(b[1])}")
                cg_emit("    and  rax, -2")
            selain
                cg_emit("    mov  rcx, rax")
                cg_emit("    shl  rax, #{angkaTeks(b[1])}")
                cg_emit("    mov  rdx, rax")
                cg_emit("    sar  rdx, #{angkaTeks(b[1])}")
                cg_emit("    cmp  rdx, rcx
    jne  __nm_bail")
            akhir
            kembali nm_selesai(v, "rax")
        akhir
        nm_salin_int("rcx", nm_sb(b, "rcx"))
        cg_emit("    sar  rcx, 1
    cmp  rcx, 60
    ja   __nm_bail")
        jika op == "shl" dan a[0] == 1 dan a[1] == 1 maka
            // 1 digeser paling jauh 60 tidak mungkin meluap; nilainya disimpan dua kali, jadi bit ke rcx + 1
            d = nm_d(v, "rax")
            cg_emit("    inc  rcx
    xor  #{ganti(d, "rax", "eax")}, #{ganti(d, "rax", "eax")}
    bts  #{d}, rcx")
            kembali nm_selesai(v, d)
        akhir
        nm_salin_int("rax", nm_sb(a, "rax"))
        jika op == "sar" maka
            cg_emit("    sar  rax, cl
    and  rax, -2")
        selain
            cg_emit("    shl  rax, cl
    mov  rdx, rax
    sar  rdx, cl")
            // bandingkan dengan asalnya; rcx sudah tidak diperlukan
            cg_emit("    cmp  rdx, #{nm_sb(a, "rcx")}")
            cg_emit("    jne  __nm_bail")
        akhir
        kembali nm_selesai(v, "rax")
    akhir
    jika op == "iabs" maka
        nm_salin_int("rax", nm_sb(a, "rax"))
        cg_emit("    mov  rcx, rax
    sar  rcx, 63
    xor  rax, rcx
    sub  rax, rcx
    jo   __nm_bail")
        kembali nm_selesai(v, "rax")
    akhir
    jika op == "kepecahan" maka
        d = nm_d(v, "xmm0")
        nm_salin_int("rax", nm_sb(a, "rax"))
        cg_emit("    sar  rax, 1
    pxor #{d}, #{d}
    cvtsi2sd #{d}, rax")
        nm_jaga_luap(d)
        kembali nm_selesai(v, d)
    akhir
    jika op == "potong" atau op == "lantai" maka
        r = nm_fra(a, "xmm0")
        cg_emit("    cvttsd2si rax, #{r}")
        jika op == "lantai" maka
            id = nm_label()
            cg_emit("    pxor xmm1, xmm1
    cvtsi2sd xmm1, rax
    ucomisd xmm1, #{r}
    jbe  #{id}
    dec  rax
#{id}:")
        akhir
        cg_emit("    add  rax, rax
    jo   __nm_bail")
        kembali nm_selesai(v, "rax")
    akhir
    jika op == "fadd" atau op == "fsub" atau op == "fmul" atau op == "fdiv" maka kembali nm_tulis_pecahan(ins) akhir
    jika op == "fneg" atau op == "fabs" maka
        d = nm_d(v, "xmm0")
        nm_fmuat(d, a)
        jika op == "fneg" maka cg_emit("    xorpd #{d}, oword [rel __k_tanda]") selain cg_emit("    andpd #{d}, oword [rel __k_mutlak]") akhir
        kembali nm_selesai(v, d)
    akhir
    jika op == "ceknol" dan NM_aman[NM_ke] == 1 maka kembali 0 akhir
    jika op == "akar" dan NM_aman[NM_ke] == 1 maka
        r = nm_fs(a)
        d = nm_d(v, "xmm0")
        cg_emit("    sqrtsd #{d}, #{r}")
        kembali nm_selesai(v, d)
    akhir
    jika op == "akar" atau op == "ceknol" maka
        r = nm_fs(a)
        cg_emit("    xorpd xmm1, xmm1
    ucomisd xmm1, #{r}")
        jika op == "ceknol" maka kembali cg_emit("    je   __nm_bail") akhir
        cg_emit("    ja   __nm_bail")
        d = nm_d(v, "xmm0")
        cg_emit("    sqrtsd #{d}, #{r}")
        kembali nm_selesai(v, d)
    akhir
    jika op == "cek" maka
        // a = indeks, b = larik, x = vreg panjang untuk argumen
        teks pj = ""
        jika x >= 0 maka pj = NM_lok[x] selain pj = "qword [" + nm_ra(b, "rcx") + "]" akhir
        jika a[0] == 1 dan a[1] < 1073741824 maka
            cg_emit("    cmp  #{pj}, #{angkaTeks(a[1] * 2)}")
            kembali cg_emit("    jbe  __nm_bail")
        akhir
        cg_emit("    cmp  #{nm_ra(a, "rax")}, #{pj}")
        kembali cg_emit("    jae  __nm_bail")
    akhir
    jika op == "terpendek" maka
        nm_salin_int("rcx", nm_sb(a, "rcx"))
        cg_emit("    call __nm_terpendek")
        kembali nm_selesai(v, "rax")
    akhir
    jika op == "cekbaris" maka
        // x = panjang baris terpendek; yang tidak lolos diperiksa ke barisnya sendiri di kode dingin
        teks ls = nm_label()
        teks rb_ = nm_ra(b, "rcx")
        teks ri = ""
        jika a[0] == 1 maka
            cg_emit("    mov  eax, #{angkaTeks(a[1] * 2)}")
            jika a[1] >= 1073741824 maka kembali cg_emit("    jmp  __nm_bail") akhir
            ri = "rax"
        selain
            ri = nm_ra(a, "rax")
        akhir
        cg_emit("    cmp  #{ri}, #{NM_lok[x]}")
        cg_emit("    jae  #{ls}t
#{ls}s:")
        cg_dingin("#{ls}t:
    cmp  #{ri}, qword [#{rb_}]
    jae  __nm_bail")
        kembali cg_dingin("    jmp  #{ls}s")
    akhir
    jika op == "cekdepan" maka
        // a = batas perulangan, b = larik: batas <= panjang (atau < bila batasnya ikut dijalani)
        teks bt = nm_ra(a, "rax")
        jika x[0] >= 0 maka cg_emit("    cmp  #{bt}, #{NM_lok[x[0]]}") selain cg_emit("    cmp  #{bt}, qword [#{nm_ra(b, "rcx")}]") akhir
        jika x[1] == "<" maka kembali cg_emit("    jg   __nm_bail") akhir
        kembali cg_emit("    jge  __nm_bail")
    akhir
    jika op == "ambil" maka
        r = nm_alamat(a, b, 16, "rcx", "rax")
        jika NM_kelas[v] == 2 maka
            d = nm_d(v, "xmm0")
            cg_emit("    movsd #{d}, #{r}")
        selain
            d = nm_d(v, "rax")
            cg_emit("    mov  #{d}, #{r}")
        akhir
        kembali nm_selesai(v, d)
    akhir
    jika op == "ambilg" maka
        r = nm_alamat(a, b, 24, "rcx", "rax")
        d = nm_d(v, "rax")
        cg_emit("    mov  #{d}, #{r}")
        cg_emit("    test #{cg_r8(d)}, 1")
        cg_emit("    jz   __nm_bail
    dec  #{d}")
        kembali nm_selesai(v, d)
    akhir
    jika op == "byte" maka
        angka geser = 16
        jika x >= 0 maka geser = 0 akhir
        teks br = nm_ra(a, "rcx")
        d = nm_d(v, "rax")
        jika b[0] == 1 maka
            cg_emit("    movzx #{cg_r32(d)}, byte [#{br} + #{angkaTeks(b[1] + geser)}]")
        selain
            nm_salin_int("rax", nm_sb(b, "rax"))
            cg_emit("    shr  rax, 1")
            cg_emit("    movzx #{cg_r32(d)}, byte [#{br} + rax + #{angkaTeks(geser)}]")
        akhir
        kembali nm_selesai(v, d)
    akhir
    jika op == "isikan" maka
        r = nm_alamat(a, b, 16, "rcx", "rax")
        kembali nm_simpan_isi(r, x)
    akhir
    jika op == "muat" maka
        d = nm_d(v, "rax")
        cg_emit("    mov  #{d}, qword [#{nm_ra(a, "rcx")}]")
        kembali nm_selesai(v, d)
    akhir
    jika op == "panjangg" maka
        d = nm_d(v, "rax")
        cg_emit("    mov  #{d}, qword [#{nm_ra(a, "rcx")} + 8]")
        cg_emit("    add  #{d}, #{d}")
        kembali nm_selesai(v, d)
    akhir
    jika op == "panjangu" maka
        cg_emit("    mov  rcx, #{nm_sb(a, "rcx")}")
        cg_emit("    push rdi
    mov  rdi, rcx
    call __strlen
    pop  rdi
    add  rax, rax")
        kembali nm_selesai(v, "rax")
    akhir
    jika op == "bocor" maka
        kembali cg_emit("    mov  qword [#{nm_ra(a, "rcx")} + 8], 0")
    akhir
    jika op == "lkosong" maka
        d = nm_d(v, "rax")
        cg_emit("    lea  #{d}, [rel __nm_kosong]")
        kembali nm_selesai(v, d)
    akhir
    jika op == "ltetap" maka kembali nm_tulis_ltetap(v, ins[2], x) akhir
    jika op == "sambung" maka
        r = nm_larik_reg(v)
        id = nm_label()
        cg_emit("    mov  rax, qword [#{r}]
    cmp  rax, qword [#{r} + 8]
    jae  #{id}t
#{id}s:")
        nm_simpan_isi("qword [#{r} + rax*4 + 16]", b)
        cg_emit("    add  qword [#{r}], 2")
        cg_dingin("#{id}t:")
        jika r != "rcx" maka cg_dingin("    mov  rcx, #{r}") akhir
        cg_dingin("    mov  edx, #{angkaTeks(x)}")
        cg_dingin("    call __nm_tumbuh")
        cg_dingin("    mov  #{NM_lok[v]}, rcx")
        cg_dingin("    jmp  #{id}s")
        kembali 0
    akhir
    jika op == "pesan" maka
        nm_salin_int("rax", nm_sb(b, "rax"))
        cg_emit("    sub  rax, #{nm_sb(x[0], "rcx")}")
        jika x[2] == 1 maka cg_emit("    add  rax, 2") akhir
        nm_salin_int("rcx", nm_sb(a, "rcx"))
        cg_emit("    mov  edx, #{angkaTeks(x[1])}")
        cg_emit("    call __nm_pesan")
        kembali nm_selesai(v, "rcx")
    akhir
    jika op == "isi" maka
        jika NM_kelas_op(x) == 2 maka
            nm_fmuat("xmm0", x)
            cg_emit("    movq rax, xmm0")
        selain
            nm_salin_int("rax", nm_sb(x, "rax"))
        akhir
        nm_salin_int("rdx", nm_sb(b, "rdx"))
        nm_salin_int("rcx", nm_sb(a, "rcx"))
        cg_emit("    call __nm_isi")
        kembali nm_selesai(v, "rcx")
    akhir
    jika op == "urut" maka
        nm_salin_int("rcx", nm_sb(a, "rcx"))
        cg_emit("    mov  edx, #{angkaTeks(x)}")
        cg_emit("    call __nm_urut")
        kembali nm_selesai(v, "rcx")
    akhir
    jika op == "pbaru" maka
        cg_emit("    call __nm_pbaru")
        kembali nm_selesai(v, "rcx")
    akhir
    jika op == "pambil" maka
        id = nm_label()
        nm_salin_int("rax", nm_sb(b, "rax"))
        nm_salin_int("rcx", nm_sb(a, "rcx"))
        cg_emit("    call __nm_pcari
    cmp  qword [rdx], 0
    je   #{id}k
    mov  rax, qword [rdx + 8]
#{id}s:")
        nm_selesai(v, "rax")
        cg_dingin("#{id}k:")
        jika x[0] == 1 maka
            cg_dingin("    mov  rax, #{angkaTeks(x[1] * 2)}")
        selain
            cg_dingin("    mov  rax, #{NM_lok[x[1]]}")
        akhir
        cg_dingin("    jmp  #{id}s")
        kembali 0
    akhir
    jika op == "pada" maka
        nm_salin_int("rax", nm_sb(b, "rax"))
        nm_salin_int("rcx", nm_sb(a, "rcx"))
        cg_emit("    call __nm_pcari
    cmp  qword [rdx], 0")
        jika x[1] == 1 maka kembali cg_emit("    jne  " + x[0]) akhir
        kembali cg_emit("    je   " + x[0])
    akhir
    jika op == "pisi" maka
        nm_salin_int("rax", nm_sb(b, "rax"))
        nm_salin_int("rdx", nm_sb(x[0], "rdx"))
        nm_salin_int("rcx", nm_sb(a, "rcx"))
        jika x[1] == "petaIsi" maka cg_emit("    call __nm_pisi") selain cg_emit("    call __nm_ptambah") akhir
        kembali nm_selesai(v, "rcx")
    akhir
    jika op == "ttetap" maka
        angka n = panjang(x)
        jika n <= 8 maka
            angka dua = n
            // tanpa byte nol di ujung: hanya n byte yang berarti
            jika n == 3 maka
                nm_tulis_teks_pendek(v, 1, cg_byte_lit(potong(x, 0, 1), 1), 0)
                kembali nm_tulis_teks_pendek(v, 2, cg_byte_lit(potong(x, 1, 2), 2), 0)
            akhir
            jika n > 4 dan n < 8 maka
                nm_tulis_teks_pendek(v, 4, cg_byte_lit(potong(x, 0, 4), 4), 0)
                kembali nm_tulis_satu(["ttetap", v, [0, v], 0, potong(x, 4, n - 4)], no)
            akhir
            kembali nm_tulis_teks_pendek(v, n, cg_byte_lit(x, n), 0)
        akhir
        nm_salin_int("rcx", nm_sb(a, "rcx"))
        cg_emit("    lea  rdx, [rel #{cg_data_string(x)}]")
        cg_emit("    mov  eax, #{angkaTeks(n * 2)}")
        cg_emit("    call __nm_tsalin")
        kembali nm_selesai(v, "rcx")
    akhir
    jika op == "tkar" maka kembali nm_tulis_teks_pendek(v, 1, b, 1) akhir
    jika op == "tangka" maka
        nm_salin_int("rax", nm_sb(b, "rax"))
        nm_salin_int("rcx", nm_sb(a, "rcx"))
        cg_emit("    call __nm_tangka")
        kembali nm_selesai(v, "rcx")
    akhir
    jika op == "pilihbila" maka
        teks ce = x[0]
        jika a[0] != 0 dan b[0] == 0 maka
            larik t3 = a
            a = b
            b = t3
            ce = nm_cermin_cc(ce)
        akhir
        nm_banding(nm_ra(a, "rax"), nm_sb(b, "rcx"))
        teks rv = NM_lok[v]
        jika nm_reg_kah(rv) maka kembali cg_emit("    cmov#{ce} #{rv}, #{nm_sb(x[1], "rcx")}") akhir
        cg_emit("    mov  rdx, #{rv}")
        cg_emit("    cmov#{ce} rdx, #{nm_sb(x[1], "rcx")}")
        kembali cg_emit("    mov  #{rv}, rdx")
    akhir
    jika op == "tambahbila" maka
        cg_emit("    xor  edx, edx")
        teks cc = x[0]
        jika a[0] != 0 dan b[0] == 0 maka
            larik t2 = a
            a = b
            b = t2
        akhir
        cg_emit("    cmp  #{nm_ra(a, "rax")}, #{nm_sb(b, "rcx")}")
        cg_emit("    set#{cc} dl")
        jika nm_reg_kah(NM_lok[v]) maka
            kembali cg_emit("    lea  #{NM_lok[v]}, [#{NM_lok[v]} + rdx*#{angkaTeks(x[1] * 2)}]")
        akhir
        cg_emit("    imul edx, edx, #{angkaTeks(x[1] * 2)}")
        kembali cg_emit("    add  #{NM_lok[v]}, rdx")
    akhir
    jika op == "masuk" maka
        larik pm = []
        angka i = 0
        larik ms = ins[2]
        selama i < panjang(ms) {
            angka km = NM_kelas[ms[i]]
            teks asal = NM_iarg[i]
            jika km == 2 maka asal = NM_xarg[i] akhir
            pm = tambah(pm, [NM_lok[ms[i]], asal, km])
            i += 1
        }
        kembali nm_pindah_bersama(pm)
    akhir
    jika op == "panggil" maka
        larik ls = petaAmbil(NM_lintas, no)
        untuk s dalam ls {
            jika nm_reg_kah(NM_lok[s]) maka
                jika NM_kelas[s] == 2 maka cg_emit("    movsd #{nm_slot(s)}, #{NM_lok[s]}") selain cg_emit("    mov  #{nm_slot(s)}, #{NM_lok[s]}") akhir
            akhir
        }
        larik pp = []
        i = 0
        selama i < panjang(ins[2]) {
            larik oa = ins[2][i][0]
            angka ka = ins[2][i][1]
            jika ka == 2 maka pp = tambah(pp, [NM_xarg[i], nm_fs(oa), 2]) selain
                teks sa = ""
                jika oa[0] == 0 maka sa = NM_lok[oa[1]] selain sa = angkaTeks(oa[1] * 2) akhir
                pp = tambah(pp, [NM_iarg[i], sa, 1])
            akhir
            i += 1
        }
        nm_pindah_bersama(pp)
        cg_emit("    call #{x}")
        jika NM_kelas[v] == 2 maka nm_selesai(v, "xmm0") selain nm_selesai(v, "rax") akhir
        untuk s2 dalam ls {
            jika nm_reg_kah(NM_lok[s2]) maka
                jika NM_kelas[s2] == 2 maka cg_emit("    movsd #{NM_lok[s2]}, #{nm_slot(s2)}") selain cg_emit("    mov  #{NM_lok[s2]}, #{nm_slot(s2)}") akhir
            akhir
        }
        kembali 0
    akhir
    jika op == "kembali" maka
        jika x == 2 maka nm_fmuat("xmm0", a) selain nm_salin_int("rax", nm_sb(a, "rax")) akhir
        cg_emit("    NMKELUAR")
        kembali cg_emit("    ret")
    akhir
    nm_tolak("kode " + op)
    kembali 0
}

fungsi NM_kelas_op(o) {
    // 2 bila operan ini pecahan
    jika o[0] == 2 maka kembali 2 akhir
    jika o[0] == 0 maka kembali NM_kelas[o[1]] akhir
    kembali 1
}

fungsi nm_simpan_isi(tempat, o) {
    // simpan operan o ke memori; rdx dan xmm0 boleh rusak
    jika NM_kelas_op(o) == 2 maka
        teks r = nm_fra(o, "xmm0")
        kembali cg_emit("    movsd #{tempat}, #{r}")
    akhir
    teks s = nm_sb(o, "rdx")
    jika karakter(s, 0) == "q" maka
        cg_emit("    mov  rdx, #{s}")
        s = "rdx"
    akhir
    kembali cg_emit("    mov  #{tempat}, #{s}")
}

angka NM_area = 0       // byte di stack untuk larik tetap, di atas tempat vreg

fungsi nm_tulis_ltetap(v, ops, x) {
    angka n = panjang(ops)
    angka i = 0
    teks d = nm_d(v, "rax")
    jika x[1] == 1 maka
        cg_emit("    push rdi")
        cg_emit("    mov  edi, #{angkaTeks(16 + n * 8)}")
        cg_emit("    call __alloc_teks
    pop  rdi")
        cg_emit("    mov  qword [rax], #{angkaTeks(n * 2)}")
        cg_emit("    mov  qword [rax + 8], 0")
        selama i < n {
            nm_simpan_isi("qword [rax + #{angkaTeks(16 + i * 8)}]", ops[i])
            i += 1
        }
        kembali nm_selesai(v, "rax")
    akhir
    angka awal = NM_area
    NM_area += 16 + n * 8
    cg_emit("    mov  qword [rsp + NMAREA + #{angkaTeks(awal)}], #{angkaTeks(n * 2)}")
    cg_emit("    mov  qword [rsp + NMAREA + #{angkaTeks(awal + 8)}], 0")
    selama i < n {
        nm_simpan_isi("qword [rsp + NMAREA + #{angkaTeks(awal + 16 + i * 8)}]", ops[i])
        i += 1
    }
    cg_emit("    lea  #{d}, [rsp + NMAREA + #{angkaTeks(awal)}]")
    kembali nm_selesai(v, d)
}

fungsi nm_ada_pecahan() {
    untuk k dalam NM_kelas {
        jika k == 2 maka kembali 1 akhir
    }
    kembali 0
}

// perbaikan kode antara sebelum register dibagikan
//
// nm_angkat   : hitungan yang nilainya tetap selama perulangan dipindahkan ke depan perulangan itu
// nm_rentang  : batas nilai setiap bilangan bulat dilacak; pengaman luap yang terbukti tidak perlu dibuang
//
// Keduanya tidak mengubah hasil. Paling buruk sebuah pengaman menyala lebih awal, dan panggilan itu diulang
// lewat jalur biasa.
milik NM_boleh_angkat = petaBaru()
untuk opx dalam ["kepecahan", "fadd", "fsub", "fmul", "fdiv", "fneg", "fabs", "akar", "ceknol", "mul", "sisa", "bagi"] { petaIsi(NM_boleh_angkat, opx, 1) }

fungsi nm_banyak_isi() {
    // vreg -> berapa instruksi yang mengisinya
    larik h = []
    ulang panjang(NM_kelas) { h = _dorong(h, 0) }
    untuk ins dalam NM_ir {
        jika ins[0] == "masuk" maka
            untuk m dalam ins[2] {
                jika m >= 0 maka h[m] = h[m] + 1 akhir
            }
        selain
            jika ins[1] >= 0 maka h[ins[1]] = h[ins[1]] + 1 akhir
        akhir
    }
    kembali h
}

fungsi nm_angkat() {
    larik isi = nm_banyak_isi()
    angka i = panjang(NM_ir) - 1
    // dari perulangan terdalam ke luar: "rata" terakhir selalu yang paling dalam di antara yang bersarang
    selama i >= 0 {
        jika NM_ir[i][0] == "rata" maka nm_angkat_satu(i, isi) akhir
        i -= 1
    }
    kembali 0
}

fungsi nm_angkat_satu(awal, isi) {
    // awal = letak "rata" tepat sebelum label perulangan
    angka n = panjang(NM_ir)
    jika awal + 1 >= n maka kembali 0 akhir
    jika NM_ir[awal + 1][0] != "lab" maka kembali 0 akhir
    teks l = NM_ir[awal + 1][4]
    angka ujung = -1
    angka i = awal + 2
    selama i < n {
        larik x = NM_ir[i]
        jika x[0] == "br" atau x[0] == "fbr" maka
            jika x[4][0] == l maka ujung = i akhir
        akhir
        jika x[0] == "lompat" maka
            jika x[4] == l maka ujung = i akhir
        akhir
        i += 1
    }
    jika ujung < 0 maka kembali 0 akhir
    // vreg yang berubah di dalam perulangan
    milik ubah = petaBaru()
    i = awal + 2
    selama i <= ujung {
        jika NM_ir[i][0] == "panggil" maka kembali 0 akhir
        jika NM_ir[i][1] >= 0 maka petaIsi(ubah, NM_ir[i][1], 1) akhir
        i += 1
    }
    larik naik = []
    larik tetap = []
    angka bulat = 0
    // hanya dari blok pertama, yang pasti dijalankan setiap putaran
    angka lurus = 1
    i = awal + 2
    selama i <= ujung {
        larik y = NM_ir[i]
        teks op = y[0]
        jika op == "lab" atau op == "br" atau op == "fbr" atau op == "lompat" maka lurus = 0 akhir
        angka bisa = 0
        jika lurus == 1 dan petaAda(NM_boleh_angkat, op) maka
            bisa = 1
            jika y[1] >= 0 maka
                jika isi[y[1]] != 1 maka bisa = 0 akhir
            akhir
            untuk g dalam nm_guna(y) {
                jika petaAda(ubah, g) maka bisa = 0 akhir
            }
            jika op == "mul" atau op == "sisa" atau op == "bagi" maka
                jika bulat >= 2 maka bisa = 0 akhir
                bulat += bisa
            akhir
            jika panjang(naik) >= 12 maka bisa = 0 akhir
        akhir
        jika bisa == 1 maka
            jika y[1] >= 0 maka petaHapus(ubah, y[1]) akhir
            larik z = irisLarik(y, 0, panjang(y) - 1)
            z[5] = NM_ir[awal][5]
            naik = _dorong(naik, z)
        selain
            tetap = _dorong(tetap, y)
        akhir
        i += 1
    }
    jika panjang(naik) == 0 maka kembali 0 akhir
    larik h = irisLarik(NM_ir, 0, awal - 1)
    untuk a dalam naik { h = _dorong(h, a) }
    h = _dorong(h, NM_ir[awal])
    h = _dorong(h, NM_ir[awal + 1])
    untuk b dalam tetap { h = _dorong(h, b) }
    i = ujung + 1
    selama i < n {
        h = _dorong(h, NM_ir[i])
        i += 1
    }
    NM_ir = h
    kembali 0
}

angka NM_PENUH = 4611686018427387904.0       // 2^62: bilangan bulat jalur cepat selalu di bawah ini
angka NM_TEPAT = 9007199254740992.0          // 2^53
larik NM_lo = []                // vreg -> batas bawah di seluruh fungsi
larik NM_hi = []
milik NM_kini = petaBaru()      // vreg -> [bawah, atas] yang berlaku di titik ini saja

fungsi nm_batas_nilai(o) {
    // [bawah, atas] operan bilangan bulat
    jika tipe(o) != "larik" maka kembali [0 - NM_PENUH, NM_PENUH] akhir
    jika o[0] == 1 maka kembali [o[1] * 1.0, o[1] * 1.0] akhir
    jika o[0] != 0 maka kembali [0 - NM_PENUH, NM_PENUH] akhir
    milik k = petaAmbil(NM_kini, o[1])
    jika k != kosong maka kembali k akhir
    kembali [NM_lo[o[1]], NM_hi[o[1]]]
}

fungsi nm_jepit(r) {
    // hasil yang lolos pengaman pasti di antara -2^62 dan 2^62
    kembali [maks([r[0], 0 - NM_PENUH]), min([r[1], NM_PENUH])]
}

fungsi nm_batas_hasil(ins) {
    // batas hasil sebelum pengaman luapnya, atau kosong bila tidak diketahui
    teks op = ins[0]
    jika op == "mov" maka kembali nm_batas_nilai(ins[2]) akhir
    jika op == "add" atau op == "sub" atau op == "mul" atau op == "sisa" atau op == "bagi" atau op == "and" atau op == "iabs" maka
        larik a = nm_batas_nilai(ins[2])
        jika op == "iabs" maka kembali [0.0, maks([absolut(a[0]), absolut(a[1])])] akhir
        larik b = nm_batas_nilai(ins[3])
        jika op == "add" maka kembali [a[0] + b[0], a[1] + b[1]] akhir
        jika op == "sub" maka kembali [a[0] - b[1], a[1] - b[0]] akhir
        jika op == "mul" maka
            larik p = [a[0] * b[0], a[0] * b[1], a[1] * b[0], a[1] * b[1]]
            kembali [min(p), maks(p)]
        akhir
        jika op == "and" maka
            jika a[0] >= 0 dan b[0] >= 0 maka kembali [0.0, min([a[1], b[1]])] akhir
            jika b[0] >= 0 maka kembali [0.0, b[1]] akhir
            jika a[0] >= 0 maka kembali [0.0, a[1]] akhir
            kembali kosong
        akhir
        // pembagi harus tetap dan positif
        jika b[0] != b[1] atau b[0] < 1 maka kembali kosong akhir
        jika op == "sisa" maka
            jika a[0] >= 0 atau ins[4] == 1 maka kembali [0.0, min([b[0] - 1, maks([a[1], 0.0])])] akhir
            kembali [1 - b[0], b[0] - 1]
        akhir
        larik c = [maks([a[0], 0 - NM_TEPAT]), min([a[1], NM_TEPAT])]
        jika ins[4][0] == 1 maka c[0] = maks([c[0], 0.0]) akhir
        kembali [lantai(c[0] / b[0]) * 1.0, lantai(c[1] / b[0]) * 1.0]
    akhir
    jika op == "panjangg" atau op == "panjangu" maka kembali [0.0, 1152921504606846976.0] akhir
    jika op == "byte" maka kembali [0.0, 255.0] akhir
    kembali kosong
}

fungsi nm_syarat_batas(a, b, cc) {
    // a cc b terbukti benar: persempit batas keduanya di titik ini
    larik x = nm_batas_nilai(a)
    larik y = nm_batas_nilai(b)
    larik p = [x[0], x[1]]
    larik q = [y[0], y[1]]
    jika cc == "l" maka
        p[1] = min([x[1], y[1] - 1])
        q[0] = maks([y[0], x[0] + 1])
    akhir
    jika cc == "le" atau cc == "e" maka
        p[1] = min([x[1], y[1]])
        q[0] = maks([y[0], x[0]])
    akhir
    jika cc == "g" maka
        p[0] = maks([x[0], y[0] + 1])
        q[1] = min([y[1], x[1] - 1])
    akhir
    jika cc == "ge" atau cc == "e" maka
        p[0] = maks([p[0], y[0]])
        q[1] = min([q[1], x[1]])
    akhir
    // syarat yang mustahil berarti bagian ini tidak pernah dijalankan; batasnya dibiarkan
    jika a[0] == 0 dan p[0] <= p[1] maka petaIsi(NM_kini, a[1], p) akhir
    jika b[0] == 0 dan q[0] <= q[1] maka petaIsi(NM_kini, b[1], q) akhir
    kembali 0
}

fungsi nm_rentang() {
    larik ada = []
    NM_lo = []
    NM_hi = []
    NM_kini = petaBaru()
    ulang panjang(NM_kelas) {
        NM_lo = _dorong(NM_lo, 0.0)
        NM_hi = _dorong(NM_hi, 0.0)
        ada = _dorong(ada, 0)
    }
    // batas di seluruh fungsi: gabungan semua pengisian, diulang sampai tetap
    angka putaran = 0
    angka ubah = 1
    selama ubah == 1 {
        ubah = 0
        putaran += 1
        untuk ins dalam NM_ir {
            larik tujuan = []
            jika ins[0] == "masuk" maka tujuan = ins[2] selain tujuan = [ins[1]] akhir
            untuk v dalam tujuan {
                jika v >= 0 maka
                    jika NM_kelas[v] == 1 maka
                        milik r = kosong
                        angka siap = 1
                        jika ins[0] == "pilihbila" maka
                            r = nm_batas_nilai(ins[4][1])
                        selain
                            jika ins[0] != "masuk" maka
                                // operan yang belum pernah dihitung ditunggu putaran berikutnya
                                untuk g dalam nm_guna(ins) {
                                    jika NM_kelas[g] == 1 dan ada[g] == 0 maka siap = 0 akhir
                                }
                                r = nm_batas_hasil(ins)
                            akhir
                        akhir
                        jika r == kosong maka r = [0 - NM_PENUH, NM_PENUH] akhir
                        r = nm_jepit(r)
                        jika siap == 1 atau putaran > 6 maka
                            jika ada[v] == 0 maka
                                ada[v] = 1
                                NM_lo[v] = r[0]
                                NM_hi[v] = r[1]
                                ubah = 1
                            selain
                                jika r[0] < NM_lo[v] maka
                                    NM_lo[v] = r[0]
                                    jika putaran > 4 maka NM_lo[v] = 0 - NM_PENUH akhir
                                    ubah = 1
                                akhir
                                jika r[1] > NM_hi[v] maka
                                    NM_hi[v] = r[1]
                                    jika putaran > 4 maka NM_hi[v] = NM_PENUH akhir
                                    ubah = 1
                                akhir
                            akhir
                        akhir
                    akhir
                akhir
            }
        }
        jika putaran > 6 maka
            angka v2 = 0
            selama v2 < panjang(ada) {
                jika ada[v2] == 0 maka
                    ada[v2] = 1
                    NM_lo[v2] = 0 - NM_PENUH
                    NM_hi[v2] = NM_PENUH
                    ubah = 1
                akhir
                v2 += 1
            }
        akhir
    }
    // sekarang baris demi baris, dengan fakta yang berlaku di titik itu
    milik datang = petaBaru()
    untuk x dalam NM_ir {
        teks t = ""
        jika x[0] == "br" atau x[0] == "fbr" maka t = x[4][0] akhir
        jika x[0] == "lompat" maka t = x[4] akhir
        jika t != "" maka petaTambahAngka(datang, t, 1) akhir
    }
    angka i = 0
    angka n = panjang(NM_ir)
    selama i < n {
        larik y = NM_ir[i]
        teks op = y[0]
        angka v3 = y[1]
        jika op == "lab" maka
            NM_kini = petaBaru()
            nm_fakta_putaran(i, datang)
        selain
            jika op == "add" atau op == "sub" atau op == "mul" maka
                jika y[4] == 1 maka
                    larik hs = nm_batas_hasil(y)
                    jika hs[0] > 0 - NM_PENUH dan hs[1] < NM_PENUH maka NM_ir[i] = [op, v3, y[2], y[3], 0, y[5]] akhir
                akhir
            akhir
            jika op == "sisa" dan y[4] == 0 maka
                jika nm_batas_nilai(y[2])[0] >= 0 maka NM_ir[i] = [op, v3, y[2], y[3], 1, y[5]] akhir
            akhir
            jika op == "bagi" maka
                larik ba = nm_batas_nilai(y[2])
                angka tn = y[4][0]
                angka kecil = y[4][1]
                jika ba[0] >= 0 maka tn = 1 akhir
                jika ba[0] > 0 - NM_TEPAT dan ba[1] < NM_TEPAT maka kecil = 1 akhir
                NM_ir[i] = [op, v3, y[2], y[3], [tn, kecil], y[5]]
                // sesudah pengamannya lolos, yang dibagi pasti di bawah 2^53
                jika y[2][0] == 0 maka
                    larik bb = [maks([ba[0], 0 - NM_TEPAT]), min([ba[1], NM_TEPAT])]
                    jika tn == 1 maka bb[0] = maks([bb[0], 0.0]) akhir
                    petaIsi(NM_kini, y[2][1], bb)
                akhir
            akhir
            jika op == "cek" maka
                jika y[2][0] == 0 maka
                    larik bc = nm_batas_nilai(y[2])
                    petaIsi(NM_kini, y[2][1], [maks([bc[0], 0.0]), min([bc[1], 1152921504606846976.0])])
                akhir
            akhir
            jika op == "br" maka
                // yang diteruskan ke bawah: syaratnya bila lompat saat salah, kebalikannya bila lompat saat benar
                teks cc = y[4][1]
                jika y[4][2] == 1 maka cc = nm_balik_cc(cc) akhir
                nm_syarat_batas(y[2], y[3], cc)
            akhir
            jika v3 >= 0 maka
                jika NM_kelas[v3] == 1 maka
                    milik bh = kosong
                    jika op != "pilihbila" maka bh = nm_batas_hasil(NM_ir[i]) akhir
                    petaHapus(NM_kini, v3)
                    jika bh != kosong maka petaIsi(NM_kini, v3, nm_jepit(bh)) akhir
                akhir
            akhir
        akhir
        i += 1
    }
    kembali 0
}

fungsi nm_fakta_putaran(i, datang) {
    // label perulangan yang hanya dicapai dari pemeriksaan di depannya dan dari syarat yang sama di ujungnya:
    // syarat itu pasti benar di awal setiap putaran
    teks l = NM_ir[i][4]
    jika petaAmbil(datang, l, 0) != 1 maka kembali 0 akhir
    angka k = i - 1
    selama k > 0 dan (NM_ir[k][0] == "rata" atau petaAda(NM_boleh_angkat, NM_ir[k][0])) { k -= 1 }
    jika k < 0 maka kembali 0 akhir
    larik d = NM_ir[k]
    jika d[0] != "br" maka kembali 0 akhir
    jika d[4][2] != 0 maka kembali 0 akhir
    angka j = i + 1
    selama j < panjang(NM_ir) {
        larik u = NM_ir[j]
        jika u[0] == "br" maka
            jika u[4][0] == l maka
                jika u[4][2] == 1 dan u[4][1] == d[4][1] dan nm_operan_sama(u[2], d[2]) == 1 dan nm_operan_sama(u[3], d[3]) == 1 maka
                    nm_syarat_batas(d[2], d[3], d[4][1])
                akhir
                kembali 0
            akhir
        akhir
        j += 1
    }
    kembali 0
}

fungsi nm_operan_sama(a, b) {
    kembali cg_ya(a[0] == b[0] dan a[1] == b[1])
}

fungsi nm_tulis(nama) {
    // assembly n_nama; kode antaranya sudah siap di NM_ir
    nm_tandai_tercakup()
    nm_alokasi()
    NM_area = 0
    larik pakai_ = []
    ulang panjang(NM_kelas) { pakai_ = _dorong(pakai_, 0) }
    untuk iu dalam NM_ir {
        untuk gu dalam nm_guna(iu) { pakai_[gu] = pakai_[gu] + 1 }
    }
    larik simpan = CG_text
    larik dingin = CG_dingin
    CG_text = []
    CG_dingin = []
    angka i = 0
    angka n = panjang(NM_ir)
    selama i < n {
        // lompat ke label tepat di bawahnya tidak perlu ditulis
        angka perlu = 1
        jika NM_ir[i][0] == "lompat" maka
            angka k = i + 1
            selama k < n dan perlu == 1 {
                jika NM_ir[k][0] != "lab" maka hentikan akhir
                jika NM_ir[k][4] == NM_ir[i][4] maka perlu = 0 akhir
                k += 1
            }
        akhir
        NM_ke = i
        // penjagaan yang tertunda diselesaikan sebelum perataan, supaya awal perulangan tetap rata
        jika nm_batas_blok(NM_ir[i][0]) == 1 atau NM_ir[i][0] == "rata" maka nm_jaga_tuntas() akhir
        // bitAND yang hasilnya hanya dibandingkan dengan nol cukup satu test
        jika NM_ir[i][0] == "and" dan i + 1 < n maka
            jika nm_uji_bit(NM_ir[i], NM_ir[i + 1], pakai_) == 1 maka
                i += 1
                perlu = 0
            akhir
        akhir
        jika perlu == 1 maka nm_tulis_satu(NM_ir[i], i) akhir
        i += 1
    }
    larik isi = CG_text
    untuk b dalam CG_dingin { isi = tambah(isi, b) }
    CG_text = simpan
    CG_dingin = dingin
    angka bingkai = NM_nslot * 8 + NM_area
    teks area = angkaTeks(NM_nslot * 8)
    cg_emit("
; jalur cepat #{nama}
    align 16
n_#{nama}:")
    jika bingkai > 0 maka cg_emit("    sub  rsp, #{angkaTeks(bingkai)}") akhir
    untuk c dalam isi {
        jika c == "    NMKELUAR" maka
            jika bingkai > 0 maka cg_emit("    add  rsp, #{angkaTeks(bingkai)}") akhir
        selain
            jika NM_area > 0 maka c = ganti(c, "NMAREA", area) akhir
            cg_emit(c)
        akhir
    }
    kembali 0
}

fungsi nm_stub(nama, info) {
    // dipasang di awal f_nama: periksa argumen, panggil n_nama, beri tag hasilnya
    larik jp = info[4]
    angka n = panjang(jp)
    angka i = 0
    angka ada_x = info[6]
    cg_emit("    cmp  qword [rel __nmx_#{nama}], 3
    jae  __ng_#{nama}")
    cg_emit_bss("    __nmx_#{nama}: resq 1")
    selama i < n {
        teks r = ABI_REGS[i]
        jika jp[i] == 1 maka
            cg_emit("    test #{cg_r8(r)}, 1")
            cg_emit("    jz   __ng_#{nama}")
        akhir
        jika jp[i] == 2 maka
            // bilangan bulat atau pecahan bertag
            cg_emit("    test #{cg_r8(r)}, 3")
            cg_emit("    jz   __ng_#{nama}
    cmp  #{r}, 2
    je   __ng_#{nama}")
        akhir
        jika jp[i] >= 6 maka
            cg_emit("    test #{cg_r8(r)}, 7")
            cg_emit("    jnz  __ng_#{nama}
    test #{r}, #{r}
    jz   __ng_#{nama}
    cmp  qword [#{r}], TANDA_LARIK")
            jika jp[i] == 7 maka
                cg_emit("    jne  __ng_#{nama}")
            selain
                cg_emit("    je   __ng_#{nama}
    cmp  qword [#{r}], TANDA_PECAHAN
    je   __ng_#{nama}")
            akhir
        akhir
        i += 1
    }
    larik jaga = ["rbx", "rbp", "r12", "r13", "r14", "r15"]
    untuk j dalam jaga { cg_emit("    push #{j}") }
    i = 0
    selama i < n {
        cg_emit("    push #{ABI_REGS[i]}")
        i += 1
    }
    angka geser = 8
    jika ada_x == 1 maka
        cg_emit("    sub  rsp, 48")
        i = 0
        selama i < 6 {
            cg_emit("    movsd qword [rsp + #{angkaTeks(i * 8)}], xmm#{angkaTeks(i + 8)}")
            i += 1
        }
        geser = 56
    akhir
    cg_emit("    lea  rax, [rel __nb_#{nama}]
    push rax
    mov  qword [rel __nm_rsp], rsp")
    jika ada_x == 1 maka cg_emit("    ldmxcsr dword [rel __nm_mx]") akhir
    i = 0
    selama i < n {
        jika jp[i] == 2 maka
            cg_emit("    mov  rdi, qword [rsp + #{angkaTeks(geser + (n - 1 - i) * 8)}]")
            cg_emit("    call __to_dbl")
            cg_emit("    movapd #{NM_xarg[i]}, xmm0")
            cg_emit("    mulsd xmm0, qword [rel __k_luap]")
        akhir
        i += 1
    }
    i = 0
    selama i < n {
        jika jp[i] != 2 maka
            cg_emit("    mov  #{NM_iarg[i]}, qword [rsp + #{angkaTeks(geser + (n - 1 - i) * 8)}]")
            jika jp[i] == 1 maka cg_emit("    dec  #{NM_iarg[i]}") akhir
        akhir
        i += 1
    }
    cg_emit("    call n_#{nama}")
    jika ada_x == 1 maka
        cg_emit("    stmxcsr dword [rsp - 8]
    test byte [rsp - 8], 8
    jnz  __nm_bail")
    akhir
    cg_emit("    add  rsp, 8")
    nm_stub_pulih(ada_x)
    jika n > 0 maka cg_emit("    add  rsp, #{angkaTeks(n * 8)}") akhir
    i = 5
    selama i >= 0 {
        cg_emit("    pop  #{jaga[i]}")
        i -= 1
    }
    // pemanggil membaca ZF = 1 sebagai "tidak ada galat"
    angka jh = info[3]
    jika jh == 1 maka cg_emit("    inc  rax") akhir
    jika jh == 2 maka cg_emit("    call __norm_dbl") akhir
    jika jh == 9 maka cg_emit("    call __nm_ke_teks") akhir
    jika jh >= 10 maka
        cg_emit("    mov  edx, #{angkaTeks(jh - 10)}")
        cg_emit("    call __nm_ke_larik")
    akhir
    cg_emit("    cmp  eax, eax
    ret
__nb_#{nama}:
    inc  qword [rel __nmx_#{nama}]")
    nm_stub_pulih(ada_x)
    i = n - 1
    selama i >= 0 {
        cg_emit("    pop  #{ABI_REGS[i]}")
        i -= 1
    }
    i = 5
    selama i >= 0 {
        cg_emit("    pop  #{jaga[i]}")
        i -= 1
    }
    cg_emit("__ng_#{nama}:")
    kembali 0
}

fungsi nm_stub_pulih(ada_x) {
    jika ada_x == 0 maka kembali 0 akhir
    angka i = 0
    selama i < 6 {
        cg_emit("    movsd xmm#{angkaTeks(i + 8)}, qword [rsp + #{angkaTeks(i * 8)}]")
        i += 1
    }
    kembali cg_emit("    add  rsp, 48")
}

fungsi nm_cari_petunjuk(node) {
    // catat argumen yang jelas pecahan di setiap pemanggilan
    jika tipe(node) != "larik" maka kembali 0 akhir
    angka n = panjang(node)
    jika n == 0 maka kembali 0 akhir
    jika tipe(node[0]) == "teks" maka
        jika node[0] == "PANGGIL" maka
            angka i = 0
            selama i < panjang(node[2]) {
                larik a = node[2][i]
                jika a[0] == "UNIOP" dan panjang(a) > 2 maka a = a[2] akhir
                jika a[0] == "DNUM" maka petaIsi(NM_petunjuk, node[1] + ":" + i, 1) akhir
                i += 1
            }
        akhir
    akhir
    untuk x dalam node { nm_cari_petunjuk(x) }
    kembali 0
}

fungsi nm_hitung_isian(node, hitung) {
    // berapa kali setiap nama diisi di seluruh program
    jika tipe(node) != "larik" maka kembali 0 akhir
    jika panjang(node) == 0 maka kembali 0 akhir
    jika tipe(node[0]) == "teks" maka
        jika node[0] == "ASSIGN" atau node[0] == "COMPOUND" atau node[0] == "UNTUK" maka petaTambahAngka(hitung, node[1], 1) akhir
    akhir
    untuk x dalam node { nm_hitung_isian(x, hitung) }
    kembali 0
}

fungsi nm_siapkan(fungsi_nodes, top_stmts) {
    // tentukan fungsi mana yang mendapat jalur cepat
    NM_info = petaBaru()
    NM_node = petaBaru()
    NM_tetap = petaBaru()
    NM_petunjuk = petaBaru()
    NM_dipanggil = petaBaru()
    jika _sistemEnvGet("LOOP_JALUR") == "mati" maka kembali 0 akhir
    larik calon = []
    untuk f dalam fungsi_nodes {
        petaIsi(NM_node, f[1], f)
        nm_cari_petunjuk(f[3])
    }
    nm_cari_petunjuk(top_stmts)
    // konstanta global: diisi sekali di awal program, sebelum apa pun sempat memanggil fungsi
    milik hitung = petaBaru()
    nm_hitung_isian(top_stmts, hitung)
    untuk f2 dalam fungsi_nodes { nm_hitung_isian(f2[3], hitung) }
    untuk st dalam top_stmts {
        jika st[0] != "ASSIGN" maka hentikan akhir
        larik e = st[2]
        angka tetap = 0
        jika e[0] == "NUM" atau e[0] == "DNUM" maka tetap = 1 akhir
        jika e[0] == "UNIOP" maka
            jika e[2][0] == "NUM" atau e[2][0] == "DNUM" maka tetap = 1 akhir
        akhir
        jika tetap == 0 dan e[0] != "STR" dan e[0] != "ARRAY" dan e[0] != "BOOL" dan e[0] != "NULL" maka hentikan akhir
        jika tetap == 1 dan petaAmbil(hitung, st[1], 0) == 1 dan panjang(st) <= 6 maka
            angka polos = 1
            jika panjang(st) > 5 maka
                jika st[5] != "angka" dan st[5] != "milik" maka polos = 0 akhir
            akhir
            jika polos == 1 maka petaIsi(NM_tetap, st[1], e) akhir
        akhir
    }
    untuk f3 dalam fungsi_nodes {
        jika nm_ada_ulangan(f3[3], f3[1]) == 1 dan cg_strict(f3[1]) == 1 maka
            jika nm_periksa(f3[1])[0] == 2 maka calon = tambah(calon, f3[1]) akhir
        akhir
    }
    // panjang larik tetap
    untuk nm dalam calon { nm_catat_pasti(nm) }
    // buang yang gagal saat dibangun, ulangi sampai tidak ada lagi yang gagal
    angka ubah = 1
    selama ubah == 1 {
        ubah = 0
        larik sisa = []
        untuk nm2 dalam calon {
            jika petaAmbil(NM_info, nm2)[0] == 2 maka
                jika nm_bangun(nm2) == 1 maka sisa = tambah(sisa, nm2) selain ubah = 1 akhir
            akhir
        }
        // fungsi lain yang dipanggil n_* ikut dibangun
        untuk nm3 dalam petaKunci(NM_dipanggil) {
            jika cg_ud_ada(sisa, nm3) == 0 dan petaAmbil(NM_info, nm3)[0] == 2 maka
                nm_catat_pasti(nm3)
                sisa = tambah(sisa, nm3)
                ubah = 1
            akhir
        }
        calon = sisa
        // info yang bergantung pada fungsi gagal harus diperiksa ulang
        jika ubah == 1 maka NM_dipanggil = petaBaru() akhir
    }
    NM_calon = petaBaru()
    untuk nm4 dalam calon { petaIsi(NM_calon, nm4, 1) }
    kembali 0
}

milik NM_calon = petaBaru()

fungsi nm_catat_pasti(nama) {
    larik info = petaAmbil(NM_info, nama)
    milik hitung = petaBaru()
    nm_hitung_pasti(info[1][3], hitung)
    larik L = info[2]
    untuk p dalam petaPasangan(hitung) {
        angka i = petaAmbil(L[0], p[0], -1)
        jika i >= 0 maka L[5][i] = p[1] akhir
    }
    // larik yang pernah ditambah di mana pun tidak pasti; nm_hitung_pasti sudah memberi 0
    kembali 0
}

fungsi nm_tulis_semua() {
    // assembly semua jalur cepat
    untuk nama dalam petaKunci(NM_calon) {
        nm_bangun(nama)
        nm_tulis(nama)
    }
    kembali 0
}

fungsi nm_ada(nama) {
    kembali petaAda(NM_calon, nama)
}

// rutin pembantu jalur cepat; yang tidak terpakai dibuang oleh rk_pangkas
fungsi nm_runtime() {
    cg_emit("; jalur cepat: semua rutin __nm_* menjaga register selain rax, rcx, rdx, xmm0, xmm1
__nm_bail:
    mov  rsp, qword [rel __nm_rsp]
    ret
")
    cg_emit("; rcx = larik, rdx = 1 bila isinya alamat -> rcx = larik baru yang lebih lapang, rax = panjang*2
__nm_tumbuh:
    push rdi
    push r9
    push rsi
    push r8
    mov  rsi, rcx
    mov  r8, qword [rsi]
    lea  r9, [r8 + r8]
    cmp  r9, 16
    jae  __nm_pindah
    mov  r9d, 16
__nm_pindah:
    lea  rdi, [r9*4 + 16]
    test rdx, rdx
    jnz  .alamat
    call __alloc_teks
    jmp  .salin
.alamat:
    call __alloc
.salin:
    mov  qword [rax], r8
    mov  qword [rax + 8], r9
    mov  rdx, rax
    lea  rdi, [rax + 16]
    add  rsi, 16
    mov  rcx, r8
    shr  rcx, 1
    rep  movsq
    mov  rcx, rdx
    mov  rax, r8
    pop  r8
    pop  rsi
    pop  r9
    pop  rdi
    ret
")
    cg_emit("; rcx = larik, rdx = 1 bila isinya alamat, rax = tambahan*2 yang akan masuk -> rcx yang muat
__nm_pesan:
    push rdi
    push r9
    lea  rdi, [rax - 2]
    cmp  rdi, 0x7FFFFFF0
    ja   .cukup
    mov  r9, qword [rcx]
    add  r9, rax
    cmp  r9, qword [rcx + 8]
    jbe  .cukup
    push rsi
    push r8
    mov  rsi, rcx
    mov  r8, qword [rcx]
    jmp  __nm_pindah
.cukup:
    pop  r9
    pop  rdi
    ret
")
    cg_emit("; rcx = larik, rdx = banyak*2, rax = isi -> rcx
__nm_isi:
    test rdx, rdx
    jle  .selesai
    push rdi
    push rsi
    push r8
    push r9
    push r10
    mov  r10, rax
    mov  rsi, rcx
    mov  r8, qword [rsi]
    lea  r9, [r8 + rdx]
    cmp  r9, qword [rsi + 8]
    jbe  .muat
    lea  rdi, [r9*4 + 16]
    call __alloc_teks
    mov  qword [rax + 8], r9
    push rax
    lea  rdi, [rax + 16]
    lea  rsi, [rsi + 16]
    mov  rcx, r8
    shr  rcx, 1
    rep  movsq
    pop  rsi
.muat:
    mov  qword [rsi], r9
    lea  rdi, [rsi + r8*4 + 16]
    mov  rcx, rdx
    shr  rcx, 1
    mov  rax, r10
    rep  stosq
    mov  rcx, rsi
    pop  r10
    pop  r9
    pop  r8
    pop  rsi
    pop  rdi
.selesai:
    ret
")
    cg_emit("; rcx = larik berisi larik -> rax = panjang*2 baris terpendek, 0 bila barisnya terlalu banyak untuk dilihat
__nm_terpendek:
    push rsi
    mov  rsi, qword [rcx]
    xor  eax, eax
    cmp  rsi, 8192
    ja   .selesai
    mov  rax, -1
.lagi:
    sub  rsi, 2
    js   .selesai
    mov  rdx, qword [rcx + rsi*4 + 16]
    cmp  rax, qword [rdx]
    jbe  .lagi
    mov  rax, qword [rdx]
    jmp  .lagi
.selesai:
    pop  rsi
    ret
")
    cg_emit("; rcx = teks, rdx = tambahan*2 -> rcx yang muat. 24 byte sesudah kapasitas selalu boleh ditulis
__nm_ttumbuh:
    push rdi
    push rsi
    push r8
    push r9
    mov  rsi, rcx
    mov  r8, qword [rsi]
    lea  r9, [r8 + r8]
    add  r9, rdx
    cmp  r9, 128
    jae  .cukup
    mov  r9d, 128
.cukup:
    mov  rdi, r9
    shr  rdi, 1
    add  rdi, 40
    call __alloc_teks
    mov  qword [rax], r8
    mov  qword [rax + 8], r9
    mov  rdx, rax
    lea  rdi, [rax + 16]
    add  rsi, 16
    mov  rcx, r8
    shr  rcx, 1
    rep  movsb
    mov  rcx, rdx
    pop  r9
    pop  r8
    pop  rsi
    pop  rdi
    ret
")
    cg_emit("; rcx = teks, rdx = asal, rax = banyak byte*2 -> rcx
__nm_tsalin:
    push rdi
    push rsi
    push r8
    mov  rsi, rdx
    mov  r8, rax
    add  rax, qword [rcx]
    cmp  rax, qword [rcx + 8]
    jbe  .muat
    mov  rdx, r8
    call __nm_ttumbuh
.muat:
    mov  rax, qword [rcx]
    shr  rax, 1
    lea  rdi, [rcx + rax + 16]
    add  qword [rcx], r8
    mov  rax, rcx
    mov  rcx, r8
    shr  rcx, 1
    rep  movsb
    mov  rcx, rax
    pop  r8
    pop  rsi
    pop  rdi
    ret
")
    cg_emit("; rcx = teks, rax = bilangan*2 -> rcx dengan angka desimalnya di ujung
__nm_tangka:
    push rdi
    push rsi
    push r8
    push r9
    mov  rdx, qword [rcx]
    add  rdx, 64
    cmp  rdx, qword [rcx + 8]
    jbe  .muat
    push rax
    mov  edx, 64
    call __nm_ttumbuh
    pop  rax
.muat:
    sar  rax, 1
    mov  r8, qword [rcx]
    shr  r8, 1
    lea  r8, [rcx + r8 + 16]
    test rax, rax
    jns  .tulis
    mov  byte [r8], 45
    inc  r8
    add  qword [rcx], 2
    neg  rax
.tulis:
    sub  rsp, 32
    lea  rdi, [rsp + 24]
    lea  r9, [rel __nm_dua]
.dua:
    cmp  rax, 100
    jb   .akhir
    mov  rsi, rax
    shr  rax, 2
    mov  rdx, 0x28F5C28F5C28F5C3
    mul  rdx
    shr  rdx, 2
    mov  rax, rdx
    imul rdx, rdx, 100
    sub  rsi, rdx
    movzx edx, word [r9 + rsi*2]
    sub  rdi, 2
    mov  word [rdi], dx
    jmp  .dua
.akhir:
    cmp  rax, 10
    jb   .satu
    movzx edx, word [r9 + rax*2]
    sub  rdi, 2
    mov  word [rdi], dx
    jmp  .salin
.satu:
    add  eax, 48
    dec  rdi
    mov  byte [rdi], al
.salin:
    lea  rax, [rsp + 24]
    sub  rax, rdi
    add  rax, rax
    add  qword [rcx], rax
    mov  rdx, qword [rdi]
    mov  qword [r8], rdx
    mov  rdx, qword [rdi + 8]
    mov  qword [r8 + 8], rdx
    mov  rdx, qword [rdi + 16]
    mov  qword [r8 + 16], rdx
    add  rsp, 32
    pop  r9
    pop  r8
    pop  rsi
    pop  rdi
    ret
")
    cg_emit("; peta bilangan bulat: [banyak*2][topeng][ukuran][-] lalu pasangan [kunci*2+1, nilai*2]; kunci 0 = kosong.
; tempat = bit teratas kunci * rasio emas: rata untuk kunci apa pun, hampir tanpa tabrakan untuk yang berurutan
__nm_pbaru:
    mov  edx, 16
__nm_ppesan:
    push rdi
    mov  rdi, rdx
    shl  rdi, 4
    add  rdi, 32
    call __alloc_teks
    mov  rdi, rax
    push rax
    push rdx
    lea  rcx, [rdx + rdx + 4]
    xor  eax, eax
    rep  stosq
    pop  rdx
    pop  rcx
    dec  rdx
    mov  qword [rcx + 8], rdx
    inc  rdx
    mov  qword [rcx + 16], rdx
    pop  rdi
    ret
")
    cg_emit("; rcx = peta, rax = kunci*2 -> rdx = pasangannya (kunci 0 bila tidak ada), rax = kunci*2+1
__nm_pcari:
    push rsi
    push rdi
    or   rax, 1
    mov  rdi, rax
    mov  rsi, 0x9E3779B97F4A7C15
    imul rax, rsi
    mul  qword [rcx + 16]
    mov  rsi, rdx
    mov  rax, rdi
    mov  rdi, qword [rcx + 8]
.lagi:
    and  rsi, rdi
    mov  rdx, rsi
    shl  rdx, 4
    lea  rdx, [rcx + rdx + 32]
    cmp  qword [rdx], rax
    je   .ada
    cmp  qword [rdx], 0
    je   .ada
    inc  rsi
    jmp  .lagi
.ada:
    pop  rdi
    pop  rsi
    ret
")
    cg_emit("; rcx = peta, rax = kunci*2, rdx = nilai*2 -> rcx
__nm_ptambah:
    push r8
    mov  r8, rdx
    call __nm_pcari
    cmp  qword [rdx], 0
    je   __nm_pisi_baru
    add  r8, qword [rdx + 8]
    jo   __nm_bail
    mov  qword [rdx + 8], r8
    pop  r8
    ret
__nm_pisi:
    push r8
    mov  r8, rdx
    call __nm_pcari
    cmp  qword [rdx], 0
    je   __nm_pisi_baru
    mov  qword [rdx + 8], r8
    pop  r8
    ret
__nm_pisi_baru:
    mov  qword [rdx], rax
    mov  qword [rdx + 8], r8
    add  qword [rcx], 2
    ; paling penuh 13/16, lalu ukurannya dua kali lipat
    mov  rax, qword [rcx + 8]
    lea  rdx, [rax + rax*2]
    shr  rdx, 3
    neg  rdx
    lea  rdx, [rdx + rax*2]
    cmp  qword [rcx], rdx
    ja   .perbesar
    pop  r8
    ret
.perbesar:
    push r9
    push r10
    push r11
    mov  r8, rcx
    lea  rdx, [rax + rax + 2]
    call __nm_ppesan
    mov  r9, qword [r8 + 8]
    lea  r10, [r8 + 32]
.salin:
    mov  rax, qword [r10]
    test rax, rax
    jz   .lewat
    call __nm_pcari
    mov  qword [rdx], rax
    mov  r11, qword [r10 + 8]
    mov  qword [rdx + 8], r11
.lewat:
    add  r10, 16
    dec  r9
    jns  .salin
    mov  rax, qword [r8]
    mov  qword [rcx], rax
    pop  r11
    pop  r10
    pop  r9
    pop  r8
    ret
")
    cg_emit("; rax = teks susunan -> rax = teks Loop
__nm_ke_teks:
    push rax
    mov  rdi, qword [rax]
    shr  rdi, 1
    lea  rax, [rel __tabel_kar]
    jz   .kosong
    push rdi
    add  rdi, 8
    call __alloc_teks
    pop  rcx
    mov  rsi, qword [rsp]
    add  rsi, 16
    mov  rdi, rax
    mov  rdx, rcx
    rep  movsb
    mov  byte [rax + rdx], 0
.kosong:
    add  rsp, 8
    ret
")
    cg_emit("; rax = larik mentah, edx = jenis isi -> rax = larik Loop
__nm_ke_larik:
    push rbx
    push r12
    push r13
    push rdx
    push rax
    mov  r12, rax
    mov  r13, qword [r12]
    shr  r13, 1
    lea  rdi, [r13*8 + 24]
    call __alloc
    mov  qword [rax], TANDA_LARIK
    mov  qword [rax + 8], r13
    mov  qword [rax + 16], r13
    mov  rbx, rax
    push rax
    cmp  dword [rsp + 16], 2
    je   .pecahan
    xor  ecx, ecx
.lagi:
    cmp  rcx, r13
    jae  .selesai
    mov  rax, qword [r12 + rcx*8 + 16]
    inc  rax
    mov  qword [rbx + rcx*8 + 24], rax
    inc  rcx
    jmp  .lagi
.pecahan:
    xor  r12d, r12d
.lagi2:
    cmp  r12, r13
    jae  .selesai
    mov  rax, qword [rsp + 8]
    movsd xmm0, qword [rax + r12*8 + 16]
    call __norm_dbl
    mov  qword [rbx + r12*8 + 24], rax
    inc  r12
    jmp  .lagi2
.selesai:
    mov  rax, rbx
    add  rsp, 24
    pop  r13
    pop  r12
    pop  rbx
    ret
")
    cg_emit("; rcx = larik, edx = 7 larik Loop berisi bilangan bulat, 11 bulat, 12 pecahan -> rcx = larik baru yang urut
__nm_urut:
    push rdi
    push rsi
    push r8
    push r9
    push r10
    push r11
    push r12
    push r13
    push r14
    mov  r12, rcx
    mov  r14, rdx
    mov  r13, qword [r12]
    shr  r13, 1
    lea  rsi, [r12 + 16]
    cmp  r14d, 7
    jne  .pesan
    mov  r13, qword [r12 + 8]
    lea  rsi, [r12 + 24]
.pesan:
    lea  rdi, [r13*8 + 16]
    call __alloc_teks
    push rax
    lea  rcx, [r13 + r13]
    mov  qword [rax], rcx
    mov  qword [rax + 8], rcx
    lea  rdi, [r13*8 + 16]
    call __alloc_teks
    push rax
    lea  rcx, [r13 + r13]
    mov  qword [rax], rcx
    mov  qword [rax + 8], rcx
    mov  r8, qword [rsp + 8]
    xor  ecx, ecx
    test r13, r13
    jz   .urutkan
.muat:
    mov  rax, qword [rsi + rcx*8]
    cmp  r14d, 11
    je   .taruh
    cmp  r14d, 7
    jne  .muat_pecahan
    test al, 1
    jz   __nm_bail
    dec  rax
    jmp  .taruh
.muat_pecahan:
    ; pecahan dibalik bitnya bila negatif, jadi urutannya sama dengan bilangan bulat
    lea  rdx, [rax + rax]
    mov  r9, 0xFFE0000000000000
    cmp  rdx, r9
    ja   __nm_bail
    mov  rdx, rax
    sar  rdx, 63
    shr  rdx, 1
    xor  rax, rdx
.taruh:
    mov  qword [r8 + rcx*8 + 16], rax
    inc  rcx
    cmp  rcx, r13
    jb   .muat
.urutkan:
    lea  rdi, [r8 + 16]
    mov  rsi, qword [rsp]
    add  rsi, 16
    mov  rdx, r13
    call __radix
    sub  rax, 16
    mov  r8, rax
    cmp  r14d, 12
    jne  .selesai
    xor  ecx, ecx
.balik:
    cmp  rcx, r13
    jae  .selesai
    mov  rax, qword [r8 + rcx*8 + 16]
    mov  rdx, rax
    sar  rdx, 63
    shr  rdx, 1
    xor  rax, rdx
    mov  qword [r8 + rcx*8 + 16], rax
    inc  rcx
    jmp  .balik
.selesai:
    mov  rcx, r8
    add  rsp, 16
    pop  r14
    pop  r13
    pop  r12
    pop  r11
    pop  r10
    pop  r9
    pop  r8
    pop  rsi
    pop  rdi
    ret
")
    cg_emit("; rdi = bilangan bulat bertanda, rsi = penyangga sebesar itu, rdx = banyaknya -> rax = tempat hasil (rdi atau rsi)
; rcx, rdx, rdi, rsi, r8 sampai r11 rusak
__radix:
    push rbx
    push r12
    push r13
    push r14
    push r15
    mov  r12, rdi
    mov  r13, rsi
    mov  r14, rdx
    cmp  r14, 40
    ja   .besar
    ; sedikit: sisipkan satu per satu
    mov  ecx, 1
.sisip:
    cmp  rcx, r14
    jae  .pulang
    mov  rax, qword [r12 + rcx*8]
    mov  rdx, rcx
.geser:
    test rdx, rdx
    jz   .pasang
    mov  r8, qword [r12 + rdx*8 - 8]
    cmp  r8, rax
    jle  .pasang
    mov  qword [r12 + rdx*8], r8
    dec  rdx
    jmp  .geser
.pasang:
    mov  qword [r12 + rdx*8], rax
    inc  rcx
    jmp  .sisip
.besar:
    ; r15 = bit yang tidak sama di semua bilangan; hanya itu yang perlu diurutkan
    mov  rax, qword [r12]
    mov  r8, rax
    mov  r9, rax
    xor  ecx, ecx
    xor  r10d, r10d
    mov  r11, rax
.beda:
    mov  rax, qword [r12 + rcx*8]
    or   r8, rax
    and  r9, rax
    cmp  rax, r11
    jge  .naik
    inc  r10
.naik:
    mov  r11, rax
    inc  rcx
    cmp  rcx, r14
    jb   .beda
    test r10, r10
    jz   .pulang
    mov  r15, r8
    xor  r15, r9
    mov  r10, 0x8000000000000000
    test r15, r15
    jns  .siap
    xor  ecx, ecx
.tanda:
    xor  qword [r12 + rcx*8], r10
    inc  rcx
    cmp  rcx, r14
    jb   .tanda
.siap:
    xor  ebx, ebx
    sub  rsp, 16384
.angka:
    mov  ecx, ebx
    mov  rax, r15
    shr  rax, cl
    test rax, rax
    jz   .habis
    and  eax, 2047
    jz   .lanjut
    mov  rdi, rsp
    mov  ecx, 2048
    xor  eax, eax
    rep  stosq
    mov  ecx, ebx
    xor  r8d, r8d
.hitung:
    mov  rax, qword [r12 + r8*8]
    shr  rax, cl
    and  eax, 2047
    inc  qword [rsp + rax*8]
    inc  r8
    cmp  r8, r14
    jb   .hitung
    xor  eax, eax
    xor  r8d, r8d
.letak:
    mov  r9, qword [rsp + r8*8]
    mov  qword [rsp + r8*8], rax
    add  rax, r9
    inc  r8
    cmp  r8, 2048
    jb   .letak
    xor  r8d, r8d
.sebar:
    mov  rax, qword [r12 + r8*8]
    mov  r9, rax
    shr  r9, cl
    and  r9d, 2047
    mov  r11, qword [rsp + r9*8]
    mov  qword [r13 + r11*8], rax
    inc  r11
    mov  qword [rsp + r9*8], r11
    inc  r8
    cmp  r8, r14
    jb   .sebar
    mov  rax, r12
    mov  r12, r13
    mov  r13, rax
.lanjut:
    add  ebx, 11
    cmp  ebx, 64
    jb   .angka
.habis:
    add  rsp, 16384
    test r15, r15
    jns  .pulang
    xor  ecx, ecx
.tanda2:
    xor  qword [r12 + rcx*8], r10
    inc  rcx
    cmp  rcx, r14
    jb   .tanda2
.pulang:
    mov  rax, r12
    pop  r15
    pop  r14
    pop  r13
    pop  r12
    pop  rbx
    ret
")
    cg_emit("; rdi = larik Loop -> salinan yang urut bila isinya bilangan bulat semua, atau kosong
_urutBulat:
    test dil, 7
    jnz  .tidak
    test rdi, rdi
    jz   .tidak
    cmp  qword [rdi], TANDA_LARIK
    jne  .tidak
    mov  rdx, qword [rdi + 8]
    xor  ecx, ecx
.cek:
    cmp  rcx, rdx
    jae  .bisa
    test byte [rdi + rcx*8 + 24], 1
    jz   .tidak
    inc  rcx
    jmp  .cek
.tidak:
    xor  eax, eax
    ret
.bisa:
    push r12
    push r13
    mov  r12, rdi
    mov  r13, rdx
    lea  rdi, [r13*8 + 24]
    call __alloc_teks
    push rax
    lea  rdi, [r13*8 + 24]
    call __alloc_teks
    push rax
    mov  rdi, qword [rsp + 8]
    add  rdi, 24
    lea  rsi, [r12 + 24]
    mov  rcx, r13
    rep  movsq
    mov  rdi, qword [rsp + 8]
    add  rdi, 24
    mov  rsi, qword [rsp]
    add  rsi, 24
    mov  rdx, r13
    call __radix
    sub  rax, 24
    mov  qword [rax], TANDA_LARIK
    mov  qword [rax + 8], r13
    mov  qword [rax + 16], r13
    add  rsp, 16
    pop  r13
    pop  r12
    ret
")
    cg_emit_data("    align 8
    __nm_kosong: dq 0, 0
    align 8")
    teks dua = ""
    angka i = 0
    selama i < 100 {
        dua = dua + lantai(i / 10) + i % 10
        i += 1
    }
    cg_emit_data("    __nm_dua: db '#{dua}'
    align 16
    __k_luap: dq 0x7CF0000000000000, 0x7CF0000000000000
    __nm_mx: dd 0x1F80, 0")
    cg_emit_bss("    __nm_rsp: resq 1")
    kembali 0
}

// perakit: teks assembly buatan compiler -> biner ELF, tanpa nasm dan ld
//
// Penulisannya mengikuti NASM. Baris yang tidak dikenal membuat rk_rakit() mengembalikan 0 dan ditolak
// dengan pesan; instruksi yang belum ada bisa ditulis dengan db. Hasilnya sengaja dibuat sama persis
// dengan nasm -Ox, jadi keduanya bisa diadu byte per byte (tes/alat/perakit.py).
//
// Satu kali jalan: kode ditulis ke penyangga, lompatan dan align hanya dicatat. Setelah semua label
// diketahui, lompatan dibuat sependek mungkin, lalu kode disalin ke tempat akhirnya.
//
// Tabel nama (64 byte per isi): 0 hash, 1 alamat nama, 2 panjang, 3 lingkup, 4 jenis, 5 nilai, 6 urutan
// jenis: 0 belum ada, 1 label kode, 2 label data, 3 label bss, 4 tetapan, 5 register, 6 instruksi,
//        7 makro, 8 ukuran operan, 9 nama extern
angka64 RK_tab = 0
angka64 RK_topeng = 0
angka64 RK_isi = 0
angka64 RK_lihat = 0         // 1: rk_cari tidak menambah nama baru
angka64 RK_kata = 0          // isi tabel untuk kata yang terakhir dibaca
angka64 RK_lingkup = 0       // nomor pemakaian makro, untuk label %%nama
angka64 RK_hitung = 0
angka64 RK_induk = 0         // label biasa terakhir, untuk label .nama
angka64 RK_bagian = 0        // 1 kode, 2 data, 3 bss
angka64 RK_kode = 0          // ujung penyangga kode
angka64 RK_kode0 = 0
angka64 RK_data = 0
angka64 RK_data0 = 0
angka64 RK_bss = 0
angka64 RK_tambal = 0        // 0 posisi, 1 isi tabel, 2 tambahan, 3 jenis (1 rel32, 2 abs64, 3 abs32, 4 abs64 di data, 9 lewat GOT)
angka64 RK_tambal0 = 0
angka64 RK_lompat = 0        // 0 posisi, 1 isi tabel, 2 kondisi (16 jmp, 32 align), 3 panjang
angka64 RK_lompat0 = 0
angka64 RK_op = 0            // operan, 8 angka masing-masing
angka64 RK_nilai = 0         // hasil rk_hitungan
angka64 RK_simbol = 0
angka64 RK_penuh = 0         // 1: tabel nama penuh
angka64 RK_kali = 1          // tabel nama diperbesar sekian kali
angka64 RK_nisbi = 0         // 1 sesudah "default rel": [nama] berarti [rel nama]
// berkas objek untuk program yang memanggil C: 1 bila hasilnya .o, bukan program jadi
angka64 RK_objek = 0
angka64 RK_luar = 0          // banyaknya nama extern
angka64 RK_got = 0           // 1: operan yang sedang dibaca memakai "wrt ..got"
angka64 RK_rela_kode = 0     // ujung catatan relokasi kode dan data, 24 byte per isi
angka64 RK_rela_data = 0
angka64 RK_di_kode = 0       // 1: db, dw, dd, dq sedang menulis ke bagian kode
angka64 RK_segmen = 0        // awalan segmen (fs:, gs:, ...) operan memori yang sedang dibaca
teks RK_baris_gagal = ""    // baris atau nama yang tidak dikenal

tak_aman fungsi rk_cari(angka64 p, angka64 n, angka64 h, angka64 lingkup) -> angka64 {
    // isi tabel untuk nama n byte di p; dibuat bila belum ada
    h = h * 0x2545F4914F6CDD1D + lingkup
    h = bitXOR(h, bitKanan(h, 29))
    jika h == 0 maka h = 1 akhir
    angka64 i = bitAND(h, RK_topeng)
    penunjuk<angka8> a = p
    selama 1 == 1 {
        penunjuk<angka64> e_ = RK_tab + i * 64
        jika e_[0] == 0 maka
            jika RK_lihat == 1 maka kembali 0 akhir
            // tabel hampir penuh: kembalikan isi cadangan yang tidak cocok dengan apa pun, jadi gagal rapi
            jika RK_isi * 8 > RK_topeng * 7 maka
                RK_penuh = 1
                kembali RK_tab + (RK_topeng + 1) * 64
            akhir
            e_[0] = h
            e_[1] = p
            e_[2] = n
            e_[3] = lingkup
            RK_isi += 1
            kembali alamat(e_)
        akhir
        jika e_[0] == h dan e_[2] == n dan e_[3] == lingkup maka
            penunjuk<angka8> b = e_[1]
            angka64 k = 0
            selama k < n dan a[k] == b[k] { k += 1 }
            jika k == n maka kembali alamat(e_) akhir
        akhir
        i = bitAND(i + 1, RK_topeng)
    }
    kembali 0
}

tak_aman fungsi rk_baca_kata(angka64 p0) -> angka64 {
    // baca nama mulai p0; RK_kata diisi. Mengembalikan alamat sesudahnya, atau 0 bila bukan nama
    penunjuk<angka8> p = p0
    angka64 lingkup = 0
    angka64 c = p[0]
    jika c == 37 dan p[1] == 37 maka
        lingkup = RK_lingkup
        p = p + 2
        c = p[0]
    selain
        jika c == 46 maka lingkup = 0 - RK_induk akhir
    akhir
    penunjuk<angka8> awal = p
    angka64 h = 0
    selama (c >= 97 dan c <= 122) atau c == 95 atau (c >= 48 dan c <= 57) atau (c >= 65 dan c <= 90) atau c == 46 atau c == 37 {
        h = h * 131 + c
        p = p + 1
        c = p[0]
    }
    angka64 n = alamat(p) - alamat(awal)
    jika n == 0 maka kembali 0 akhir
    c = awal[0]
    jika c >= 48 dan c <= 57 maka kembali 0 akhir
    RK_kata = rk_cari(alamat(awal), n, h, lingkup)
    kembali alamat(p)
}

tak_aman fungsi rk_daftar(teks nama, angka64 jenis, angka64 nilai) {
    penunjuk<angka8> p = alamat(nama)
    angka64 h = 0
    angka64 i = 0
    selama p[i] != 0 {
        h = h * 131 + p[i]
        i += 1
    }
    penunjuk<angka64> e_ = rk_cari(alamat(p), i, h, 0)
    e_[4] = jenis
    e_[5] = nilai
    kembali 0
}

tak_aman fungsi rk_daftar_semua(teks daftar, angka64 jenis, angka64 nilai, angka64 langkah) {
    // nama dipisah spasi; nilainya naik sebesar langkah
    penunjuk<angka8> p = alamat(daftar)
    selama p[0] != 0 {
        angka64 h = 0
        penunjuk<angka8> awal = p
        selama p[0] > 32 {
            h = h * 131 + p[0]
            p = p + 1
        }
        angka64 n = alamat(p) - alamat(awal)
        // tanda - melewati satu nomor
        jika n != 1 atau awal[0] != 45 maka
            penunjuk<angka64> e_ = rk_cari(alamat(awal), n, h, 0)
            e_[4] = jenis
            e_[5] = nilai
        akhir
        nilai += langkah
        selama p[0] == 32 { p = p + 1 }
    }
    kembali 0
}

fungsi rk_kamus() {
    // instruksi: nilai = kelas * 2^32 + kode
    angka K = 4294967296
    mentah {
        angka64 k = K
        rk_daftar_semua("rax rcx rdx rbx rsp rbp rsi rdi r8 r9 r10 r11 r12 r13 r14 r15", 5, 0x800, 1)
        rk_daftar_semua("eax ecx edx ebx esp ebp esi edi r8d r9d r10d r11d r12d r13d r14d r15d", 5, 0x400, 1)
        rk_daftar_semua("ax cx dx bx sp bp si di r8w r9w r10w r11w r12w r13w r14w r15w", 5, 0x200, 1)
        rk_daftar_semua("al cl dl bl spl bpl sil dil r8b r9b r10b r11b r12b r13b r14b r15b", 5, 0x100, 1)
        // register byte atas: nomor 4 sampai 7 tanpa REX
        rk_daftar_semua("ah ch dh bh", 5, 0x30104, 1)
        rk_daftar_semua("xmm0 xmm1 xmm2 xmm3 xmm4 xmm5 xmm6 xmm7 xmm8 xmm9 xmm10 xmm11 xmm12 xmm13 xmm14 xmm15", 5, 0x11000, 1)
        rk_daftar_semua("ymm0 ymm1 ymm2 ymm3 ymm4 ymm5 ymm6 ymm7 ymm8 ymm9 ymm10 ymm11 ymm12 ymm13 ymm14 ymm15", 5, 0x42000, 1)
        rk_daftar_semua("st0 st1 st2 st3 st4 st5 st6 st7", 5, 0x20A00, 1)
        // register kendali, debug, dan segmen
        rk_daftar_semua("cr0 - cr2 cr3 cr4 - - - cr8", 5, 0x50800, 1)
        rk_daftar_semua("dr0 dr1 dr2 dr3 - - dr6 dr7", 5, 0x60800, 1)
        rk_daftar_semua("es cs ss ds fs gs", 5, 0x70200, 1)
        rk_daftar_semua("byte word", 8, 1, 1)
        rk_daftar_semua("dword qword", 8, 4, 4)
        rk_daftar_semua("tword oword", 8, 10, 6)
        rk_daftar("yword", 8, 32)
        rk_daftar_semua("add or adc sbb and sub xor cmp", 6, k, 1)
        rk_daftar("mov", 6, 2 * k)
        rk_daftar("test", 6, 3 * k)
        rk_daftar_semua("rol ror rcl rcr shl shr - sar", 6, 4 * k, 1)
        rk_daftar_semua("not neg mul - div idiv", 6, 5 * k + 2, 1)
        rk_daftar("imul", 6, 6 * k)
        rk_daftar_semua("inc dec", 6, 7 * k, 1)
        rk_daftar("push", 6, 8 * k)
        rk_daftar("pop", 6, 9 * k)
        rk_daftar_semua("jo jno jb jae jz jnz jbe ja js jns jp jnp jl jge jle jg", 6, 10 * k, 1)
        rk_daftar_semua("- - jc jnc je jne jna jnbe - - jpe jpo jnge jnl jng jnle", 6, 10 * k, 1)
        rk_daftar_semua("- - jnae jnb", 6, 10 * k, 1)
        rk_daftar("jmp", 6, 11 * k)
        rk_daftar("call", 6, 12 * k)
        rk_daftar_semua("cmovo cmovno cmovb cmovae cmovz cmovnz cmovbe cmova cmovs cmovns cmovp cmovnp cmovl cmovge cmovle cmovg", 6, 13 * k, 1)
        rk_daftar_semua("- - cmovc cmovnc cmove cmovne", 6, 13 * k, 1)
        rk_daftar_semua("seto setno setb setae setz setnz setbe seta sets setns setp setnp setl setge setle setg", 6, 14 * k, 1)
        rk_daftar_semua("- - setc setnc sete setne", 6, 14 * k, 1)
        rk_daftar_semua("bt bts btr btc", 6, 15 * k + 4, 1)
        rk_daftar_semua("bsf bsr", 6, 16 * k + 0x100BC, 1)
        rk_daftar_semua("popcnt - - - tzcnt lzcnt", 6, 16 * k + 0xF30100B8, 1)
        rk_daftar_semua("movzx movsx", 6, 17 * k + 0x100B6, 8)
        rk_daftar("movsxd", 6, 18 * k)
        rk_daftar("lea", 6, 19 * k)
        // xmm, xmm/memori: awalan * 2^24 + 0x10000 + kode, kelas 20 memori 8 byte, 21 4 byte, 22 16 byte
        rk_daftar_semua("sqrtsd - - - - - - addsd mulsd - - subsd minsd divsd maxsd", 6, 20 * k + 0xF2010051, 1)
        rk_daftar_semua("sqrtss - - - - - - addss mulss - - subss minss divss maxss", 6, 21 * k + 0xF3010051, 1)
        rk_daftar_semua("ucomisd comisd", 6, 20 * k + 0x6601002E, 1)
        rk_daftar("cvtsd2ss", 6, 20 * k + 0xF201005A)
        rk_daftar("cvtss2sd", 6, 21 * k + 0xF301005A)
        rk_daftar_semua("andpd andnpd orpd xorpd addpd mulpd - - subpd minpd divpd maxpd", 6, 22 * k + 0x66010054, 1)
        rk_daftar_semua("pcmpeqb pcmpeqw pcmpeqd", 6, 22 * k + 0x66010074, 1)
        rk_daftar("pxor", 6, 22 * k + 0x660100EF)
        rk_daftar("por", 6, 22 * k + 0x660100EB)
        rk_daftar("pand", 6, 22 * k + 0x660100DB)
        rk_daftar_semua("unpcklpd unpckhpd", 6, 22 * k + 0x66010014, 1)
        rk_daftar_semua("paddb paddw paddd", 6, 22 * k + 0x660100FC, 1)
        rk_daftar("paddq", 6, 22 * k + 0x660100D4)
        rk_daftar("movsd", 6, 23 * k + 0xF2010010)
        rk_daftar("movss", 6, 24 * k + 0xF3010010)
        rk_daftar("movapd", 6, 25 * k + 0x66010028)
        rk_daftar("movaps", 6, 25 * k + 0x10028)
        rk_daftar("movupd", 6, 25 * k + 0x66010010)
        rk_daftar("movups", 6, 25 * k + 0x10010)
        rk_daftar("movdqa", 6, 26 * k + 0x6601006F)
        rk_daftar("movdqu", 6, 26 * k + 0xF301006F)
        // AES-NI, PCLMULQDQ, SSSE3: xmm, xmm/m128 (kelas 22) atau dengan angka 8 bit (kelas 47, 48)
        rk_daftar_semua("aesimc aesenc aesenclast aesdec aesdeclast", 6, 22 * k + 0x660300DB, 1)
        rk_daftar("pshufb", 6, 22 * k + 0x66030000)
        rk_daftar_semua("punpcklqdq punpckhqdq", 6, 22 * k + 0x6601006C, 1)
        rk_daftar("aeskeygenassist", 6, 47 * k + 0x660500DF)
        rk_daftar("pclmulqdq", 6, 47 * k + 0x66050044)
        rk_daftar("pshufd", 6, 47 * k + 0x66010070)
        rk_daftar("palignr", 6, 47 * k + 0x6605000F)
        rk_daftar_semua("psrlq psllq", 6, 48 * k + 0x66210073, 0x400000)
        rk_daftar_semua("psrld pslld", 6, 48 * k + 0x66210072, 0x400000)
        rk_daftar_semua("psrldq pslldq", 6, 48 * k + 0x66310073, 0x400000)
        rk_daftar("movq", 6, 27 * k)
        rk_daftar("movd", 6, 28 * k)
        rk_daftar("cvtsi2sd", 6, 29 * k + 0xF201002A)
        rk_daftar_semua("cvttsd2si cvtsd2si", 6, 30 * k + 0xF201002C, 1)
        rk_daftar("pmovmskb", 6, 31 * k)
        rk_kamus_tambahan(k)
        // tanpa operan: byte kodenya apa adanya, yang pertama di bawah
        rk_daftar("ret", 6, 32 * k + 0xC3)
        rk_daftar("leave", 6, 32 * k + 0xC9)
        rk_daftar("syscall", 6, 32 * k + 0x050F)
        rk_daftar("ud2", 6, 32 * k + 0x0B0F)
        rk_daftar("cpuid", 6, 32 * k + 0xA20F)
        rk_daftar("rdtsc", 6, 32 * k + 0x310F)
        rk_daftar("pause", 6, 32 * k + 0x90F3)
        rk_daftar("cqo", 6, 32 * k + 0x9948)
        rk_daftar("cdqe", 6, 32 * k + 0x9848)
        rk_daftar_semua("cwde cdq", 6, 32 * k + 0x98, 1)
        rk_daftar_semua("nop", 6, 32 * k + 0x90, 1)
        rk_daftar_semua("cld std", 6, 32 * k + 0xFC, 1)
        rk_daftar_semua("clc stc", 6, 32 * k + 0xF8, 1)
        rk_daftar_semua("fchs fabs", 6, 32 * k + 0xE0D9, 256)
        rk_daftar_semua("fld1 fldl2t fldl2e fldpi fldlg2 fldln2 fldz - f2xm1 fyl2x fptan fpatan", 6, 32 * k + 0xE8D9, 256)
        rk_daftar_semua("fprem fyl2xp1 fsqrt fsincos frndint fscale fsin fcos", 6, 32 * k + 0xF8D9, 256)
        rk_daftar("fnclex", 6, 32 * k + 0xE2DB)
        rk_daftar("fninit", 6, 32 * k + 0xE3DB)
        rk_daftar("movsb", 6, 33 * k + 0xA4)
        rk_daftar("stosb", 6, 33 * k + 0xAA)
        rk_daftar("lodsb", 6, 33 * k + 0xAC)
        rk_daftar("movsq", 6, 33 * k + 0xA548)
        rk_daftar("stosq", 6, 33 * k + 0xAB48)
        rk_daftar("lodsq", 6, 33 * k + 0xAD48)
        rk_daftar_semua("rep lock", 6, 34 * k, 1)
        rk_daftar("xadd", 6, 44 * k)
        rk_daftar_semua("prefetchnta prefetcht0 prefetcht1 prefetcht2", 6, 46 * k, 1)
        rk_daftar("vzeroupper", 6, 32 * k + 0x77F8C5)
        // AVX: tambahan * 2^24 + bentuk * 2^20 + awalan * 2^12 + peta * 2^8 + kode, lihat rk_avx
        rk_daftar_semua("vandps vandnps vorps vxorps vaddps vmulps - - vsubps vminps vdivps vmaxps", 6, 45 * k + 0x154, 1)
        rk_daftar_semua("vfmadd132ps vfmadd213ps vfmadd231ps", 6, 45 * k + 0x1298, 16)
        rk_daftar("vpmaddubsw", 6, 45 * k + 0x1204)
        rk_daftar("vpsignb", 6, 45 * k + 0x1208)
        rk_daftar("vpmaddwd", 6, 45 * k + 0x11F5)
        rk_daftar_semua("vpaddb vpaddw vpaddd", 6, 45 * k + 0x11FC, 1)
        rk_daftar_semua("vpsubb vpsubw vpsubd", 6, 45 * k + 0x11F8, 1)
        rk_daftar_semua("vpand - - - - - - - - - - - - - - - vpor - - - vpxor", 6, 45 * k + 0x11DB, 1)
        rk_daftar("vsqrtps", 6, 45 * k + 0x100151)
        rk_daftar_semua("vcvtdq2ps vcvtps2dq vcvttps2dq", 6, 45 * k + 0x10015B, 0x1000)
        rk_daftar_semua("vunpcklpd vunpckhpd", 6, 45 * k + 0x1114, 1)
        rk_daftar("vmovshdup", 6, 45 * k + 0x102116)
        rk_daftar_semua("vaddss vmulss - - vsubss vminss vdivss vmaxss", 6, 45 * k + 0x702158, 1)
        rk_daftar("vmovss", 6, 45 * k + 0x1802110)
        rk_daftar("vcvtps2ph", 6, 45 * k + 0x60131D)
        rk_daftar("vpabsb", 6, 45 * k + 0x10121C)
        rk_daftar("vmovups", 6, 45 * k + 0x1200110)
        rk_daftar("vmovaps", 6, 45 * k + 0x1200128)
        rk_daftar_semua("vmovdqa vmovdqu", 6, 45 * k + 0x1020116F, 0x1000)
        rk_daftar("vbroadcastss", 6, 45 * k + 0x301218)
        rk_daftar("vcvtph2ps", 6, 45 * k + 0x401213)
        rk_daftar("vpmovsxbw", 6, 45 * k + 0x401220)
        rk_daftar_semua("vpsrld vpsrad vpslld", 6, 45 * k + 0x2501172, 0x2000000)
        rk_daftar("vextractf128", 6, 45 * k + 0x601319)
        rk_daftar("vextracti128", 6, 45 * k + 0x601339)
        // x87 dengan memori: nomor di modrm * 256 + kode, untuk 4, 8, 10, 2 byte
        rk_daftar("fld", 6, 35 * k)
        rk_daftar("fstp", 6, 35 * k + 1)
        rk_daftar("fild", 6, 35 * k + 2)
        rk_daftar("fistp", 6, 35 * k + 3)
        rk_daftar("fldcw", 6, 36 * k + 5)
        rk_daftar("fnstcw", 6, 36 * k + 7)
        rk_daftar("fnstsw", 6, 37 * k)
        // x87 st1, st0
        rk_daftar("faddp", 6, 38 * k + 0xC0DE)
        rk_daftar("fmulp", 6, 38 * k + 0xC8DE)
        rk_daftar("fsubrp", 6, 38 * k + 0xE0DE)
        rk_daftar("fsubp", 6, 38 * k + 0xE8DE)
        rk_daftar("fdivrp", 6, 38 * k + 0xF0DE)
        rk_daftar("fdivp", 6, 38 * k + 0xF8DE)
        // x87 st0, sti
        rk_daftar("fadd", 6, 39 * k + 0xC0D8)
        rk_daftar("fmul", 6, 39 * k + 0xC8D8)
        rk_daftar("fsub", 6, 39 * k + 0xE0D8)
        rk_daftar("fsubr", 6, 39 * k + 0xE8D8)
        rk_daftar("fdiv", 6, 39 * k + 0xF0D8)
        rk_daftar("fdivr", 6, 39 * k + 0xF8D8)
        rk_daftar("fcomip", 6, 39 * k + 0xF0DF)
        rk_daftar("fucomip", 6, 39 * k + 0xE8DF)
        rk_daftar("fxch", 6, 40 * k + 0xC8D9)
        rk_daftar("xchg", 6, 41 * k)
        rk_daftar("bswap", 6, 42 * k)
        rk_daftar_semua("ldmxcsr stmxcsr", 6, 43 * k + 2, 1)
        rk_daftar("section", 6, 50 * k)
        rk_daftar("global", 6, 51 * k)
        rk_daftar_semua("alignmode bits", 6, 51 * k, 0)
        rk_daftar_semua("default extern", 6, 51 * k + 1, 1)
        rk_daftar_semua("db dw", 6, 52 * k + 1, 1)
        rk_daftar_semua("dd dq", 6, 52 * k + 4, 4)
        rk_daftar("align", 6, 53 * k)
        rk_daftar("alignb", 6, 54 * k)
        rk_daftar_semua("resb resw", 6, 55 * k + 1, 1)
        rk_daftar_semua("resd resq", 6, 55 * k + 4, 4)
        // hanya untuk ARM64: urutan memori di asm { }, dan instruksi ARM64 apa adanya
        rk_daftar_semua("urut a64", 6, 56 * k, k)
    }
}

tak_aman fungsi rk_kamus_tambahan(angka64 k) {
    // yang tidak dipakai compiler sendiri. Bit 19 (0x80000) di kelas 20 sampai 48: hanya untuk x86-64
    rk_daftar_semua("punpcklbw punpcklwd punpckldq packsswb pcmpgtb pcmpgtw pcmpgtd packuswb punpckhbw punpckhwd punpckhdq packssdw", 6, 22 * k + 0x66090060, 1)
    rk_daftar_semua("psrlw - - - pmullw - - psubusb psubusw pminub - paddusb paddusw pmaxub pandn", 6, 22 * k + 0x660900D1, 1)
    rk_daftar_semua("pavgb psraw psrad pavgw pmulhuw pmulhw - - psubsb psubsw pminsw - paddsb paddsw pmaxsw", 6, 22 * k + 0x660900E0, 1)
    rk_daftar_semua("pmuludq pmaddwd psadbw - psubb psubw psubd psubq", 6, 22 * k + 0x660900F4, 1)
    rk_daftar_semua("phaddw phaddd phaddsw pmaddubsw phsubw phsubd phsubsw psignb psignw psignd pmulhrsw", 6, 22 * k + 0x660B0001, 1)
    rk_daftar_semua("ptest - - - - pabsb pabsw pabsd", 6, 22 * k + 0x660B0017, 1)
    rk_daftar_semua("pmuldq pcmpeqq - packusdw", 6, 22 * k + 0x660B0028, 1)
    rk_daftar_semua("pcmpgtq pminsb pminsd pminuw pminud pmaxsb pmaxsd pmaxuw pmaxud pmulld phminposuw", 6, 22 * k + 0x660B0037, 1)
    rk_daftar_semua("sha1nexte sha1msg1 sha1msg2 - sha256msg1 sha256msg2", 6, 22 * k + 0x0B00C8, 1)
    rk_daftar_semua("sqrtps rsqrtps rcpps andps andnps orps xorps addps mulps - cvtdq2ps subps minps divps maxps", 6, 22 * k + 0x090051, 1)
    rk_daftar_semua("unpcklps unpckhps", 6, 22 * k + 0x090014, 1)
    rk_daftar("sqrtpd", 6, 22 * k + 0x66090051)
    rk_daftar_semua("cvtpd2ps cvtps2dq", 6, 22 * k + 0x6609005A, 1)
    rk_daftar("cvttps2dq", 6, 22 * k + 0xF309005B)
    rk_daftar("cvttpd2dq", 6, 22 * k + 0x660900E6)
    rk_daftar("cvtpd2dq", 6, 22 * k + 0xF20900E6)
    rk_daftar_semua("haddpd hsubpd", 6, 22 * k + 0x6609007C, 1)
    rk_daftar_semua("haddps hsubps", 6, 22 * k + 0xF209007C, 1)
    rk_daftar("addsubpd", 6, 22 * k + 0x660900D0)
    rk_daftar("addsubps", 6, 22 * k + 0xF20900D0)
    rk_daftar("movshdup", 6, 22 * k + 0xF3090016)
    rk_daftar("movsldup", 6, 22 * k + 0xF3090012)
    rk_daftar_semua("rsqrtss rcpss", 6, 21 * k + 0xF3090052, 1)
    rk_daftar_semua("ucomiss comiss", 6, 21 * k + 0x09002E, 1)
    rk_daftar("pshuflw", 6, 47 * k + 0xF2090070)
    rk_daftar("pshufhw", 6, 47 * k + 0xF3090070)
    rk_daftar("shufps", 6, 47 * k + 0x0900C6)
    rk_daftar("shufpd", 6, 47 * k + 0x660900C6)
    rk_daftar("cmpps", 6, 47 * k + 0x0900C2)
    rk_daftar("cmppd", 6, 47 * k + 0x660900C2)
    rk_daftar_semua("roundps roundpd - - blendps blendpd pblendw", 6, 47 * k + 0x660D0008, 1)
    rk_daftar_semua("dpps dppd mpsadbw", 6, 47 * k + 0x660D0040, 1)
    rk_daftar_semua("pcmpestrm pcmpestri pcmpistrm pcmpistri", 6, 47 * k + 0x660D0060, 1)
    rk_daftar("sha1rnds4", 6, 47 * k + 0x0D00CC)
    rk_daftar_semua("psrlw psraw psllw", 6, 48 * k + 0x66290071, 0x200000)
    rk_daftar("psrad", 6, 48 * k + 0x66490072)
    // tanpa operan
    rk_daftar_semua("int3 - - iret", 6, 32 * k + 0xCC, 1)
    rk_daftar_semua("hlt cmc", 6, 32 * k + 0xF4, 1)
    rk_daftar_semua("cli sti", 6, 32 * k + 0xFA, 1)
    rk_daftar_semua("fwait pushfq popfq sahf lahf", 6, 32 * k + 0x9B, 1)
    rk_daftar_semua("pushf popf", 6, 32 * k + 0x9C, 1)
    rk_daftar_semua("cbw cwd", 6, 32 * k + 0x9866, 256)
    rk_daftar_semua("iretd retf", 6, 32 * k + 0xCF, 0 - 4)
    rk_daftar("iretq", 6, 32 * k + 0xCF48)
    rk_daftar("retfq", 6, 32 * k + 0xCB48)
    rk_daftar("xlatb", 6, 32 * k + 0xD7)
    rk_daftar_semua("clts sysret invd wbinvd", 6, 32 * k + 0x060F, 256)
    rk_daftar_semua("wrmsr - rdmsr rdpmc sysenter sysexit", 6, 32 * k + 0x300F, 256)
    rk_daftar("sysretq", 6, 32 * k + 0x070F48)
    rk_daftar("sysexitq", 6, 32 * k + 0x350F48)
    rk_daftar("emms", 6, 32 * k + 0x770F)
    rk_daftar_semua("swapgs rdtscp", 6, 32 * k + 0xF8010F, 0x10000)
    rk_daftar_semua("vmcall vmlaunch vmresume vmxoff", 6, 32 * k + 0xC1010F, 0x10000)
    rk_daftar_semua("monitor mwait clac stac", 6, 32 * k + 0xC8010F, 0x10000)
    rk_daftar_semua("xgetbv xsetbv", 6, 32 * k + 0xD0010F, 0x10000)
    rk_daftar_semua("lfence mfence sfence", 6, 32 * k + 0xE8AE0F, 0x80000)
    rk_daftar("endbr64", 6, 32 * k + 0xFA1E0FF3)
    rk_daftar("vzeroall", 6, 32 * k + 0x77FCC5)
    // teks, selain yang dipakai compiler
    rk_daftar_semua("insb insd outsb outsd", 6, 63 * k + 0x6C, 1)
    rk_daftar_semua("insw outsw", 6, 63 * k + 0x6D66, 512)
    rk_daftar_semua("cmpsb - - - - - - - scasb scasd", 6, 63 * k + 0xA6, 1)
    rk_daftar("stosd", 6, 63 * k + 0xAB)
    rk_daftar("lodsd", 6, 63 * k + 0xAD)
    rk_daftar_semua("movsw - cmpsw - - - stosw - lodsw - scasw", 6, 63 * k + 0xA566, 256)
    rk_daftar_semua("cmpsq - - - - - - - scasq", 6, 63 * k + 0xA748, 256)
    rk_daftar_semua("repe repne", 6, 34 * k + 2, 1)
    rk_daftar_semua("repz repnz", 6, 34 * k + 2, 1)
    // bentuk lain, lihat rk_umum
    rk_daftar_semua("sgdt sidt lgdt lidt - - - invlpg", 6, 60 * k + 0x010101, 0x100000)
    rk_daftar_semua("- - lldt ltr verr verw", 6, 60 * k + 0x010200, 0x100000)
    rk_daftar_semua("sldt str", 6, 60 * k + 0x010300, 0x100000)
    rk_daftar("smsw", 6, 60 * k + 0x410301)
    rk_daftar("lmsw", 6, 60 * k + 0x610201)
    rk_daftar_semua("fxsave fxrstor - - xsave xrstor xsaveopt clflush", 6, 60 * k + 0x0101AE, 0x100000)
    rk_daftar_semua("fxsave64 fxrstor64 - - xsave64 xrstor64 xsaveopt64", 6, 60 * k + 0x8101AE, 0x100000)
    rk_daftar_semua("clwb clflushopt", 6, 60 * k + 0x666101AE, 0x100000)
    rk_daftar("prefetchw", 6, 60 * k + 0x11010D)
    rk_daftar("cmpxchg8b", 6, 60 * k + 0x1101C7)
    rk_daftar("cmpxchg16b", 6, 60 * k + 0x9101C7)
    rk_daftar_semua("rdrand rdseed", 6, 60 * k + 0x6104C7, 0x100000)
    rk_daftar_semua("rdfsbase rdgsbase wrfsbase wrgsbase", 6, 60 * k + 0xF30105AE, 0x100000)
    rk_daftar("cmpxchg", 6, 60 * k + 0x0106B0)
    rk_daftar("movnti", 6, 60 * k + 0x0107C3)
    rk_daftar("adcx", 6, 60 * k + 0x660308F6)
    rk_daftar("adox", 6, 60 * k + 0xF30308F6)
    rk_daftar("movbe", 6, 60 * k + 0x0309F0)
    rk_daftar_semua("shld shrd", 6, 60 * k + 0x010AA4, 8)
    rk_daftar("in", 6, 60 * k + 0x0BE4)
    rk_daftar("out", 6, 60 * k + 0x0CE6)
    rk_daftar("int", 6, 60 * k + 0x0DCD)
    rk_daftar_semua("loopne loope loop jrcxz", 6, 60 * k + 0x19E0, 1)
    rk_daftar_semua("loopnz loopz", 6, 60 * k + 0x19E0, 1)
    rk_daftar_semua("pmovsxbw - - pmovsxwd - pmovsxdq", 6, 60 * k + 0x66330E20, 1)
    rk_daftar_semua("pmovzxbw - - pmovzxwd - pmovzxdq", 6, 60 * k + 0x66330E30, 1)
    rk_daftar_semua("pmovsxbd - - pmovsxwq", 6, 60 * k + 0x66230E21, 1)
    rk_daftar_semua("pmovzxbd - - pmovzxwq", 6, 60 * k + 0x66230E31, 1)
    rk_daftar_semua("pmovsxbq pmovzxbq", 6, 60 * k + 0x66130E22, 16)
    rk_daftar("movddup", 6, 60 * k + 0xF2310E12)
    rk_daftar("cvtps2pd", 6, 60 * k + 0x310E5A)
    rk_daftar("cvtdq2pd", 6, 60 * k + 0xF3310EE6)
    rk_daftar_semua("movhlps - - - movlhps", 6, 60 * k + 0x010F12, 1)
    rk_daftar("maskmovdqu", 6, 60 * k + 0x66010FF7)
    rk_daftar_semua("movlps - - - movhps", 6, 60 * k + 0x011012, 1)
    rk_daftar_semua("movlpd - - - movhpd", 6, 60 * k + 0x66011012, 1)
    rk_daftar("movntps", 6, 60 * k + 0x01112B)
    rk_daftar("movntpd", 6, 60 * k + 0x6601112B)
    rk_daftar("movntdq", 6, 60 * k + 0x660111E7)
    rk_daftar("lddqu", 6, 60 * k + 0xF24112F0)
    rk_daftar("movntdqa", 6, 60 * k + 0x6643122A)
    rk_daftar("movmskps", 6, 60 * k + 0x011350)
    rk_daftar("movmskpd", 6, 60 * k + 0x66011350)
    rk_daftar("pextrb", 6, 60 * k + 0x66051414)
    rk_daftar("pextrw", 6, 60 * k + 0x66151415)
    rk_daftar_semua("pextrd pextrq", 6, 60 * k + 0x66251416, 0x100000)
    rk_daftar("pinsrb", 6, 60 * k + 0x66051520)
    rk_daftar("pinsrw", 6, 60 * k + 0x661115C4)
    rk_daftar_semua("pinsrd pinsrq", 6, 60 * k + 0x66251522, 0x100000)
    rk_daftar("roundss", 6, 60 * k + 0x6625160A)
    rk_daftar("roundsd", 6, 60 * k + 0x6635160B)
    rk_daftar("insertps", 6, 60 * k + 0x66251621)
    rk_daftar("cmpss", 6, 60 * k + 0xF32116C2)
    rk_daftar("cmpsd", 6, 60 * k + 0xF23116C2)
    rk_daftar("cvtsi2ss", 6, 60 * k + 0xF301172A)
    rk_daftar_semua("cvttss2si cvtss2si", 6, 60 * k + 0xF301182C, 1)
    // BMI, lihat rk_bmi
    rk_daftar("andn", 6, 61 * k + 0x2F2)
    rk_daftar("pdep", 6, 61 * k + 0x32F5)
    rk_daftar("pext", 6, 61 * k + 0x22F5)
    rk_daftar("mulx", 6, 61 * k + 0x32F6)
    rk_daftar("bzhi", 6, 61 * k + 0x1002F5)
    rk_daftar_semua("bextr shlx sarx shrx", 6, 61 * k + 0x1002F7, 0x1000)
    rk_daftar_semua("blsr blsmsk blsi", 6, 61 * k + 0x12002F3, 0x1000000)
    rk_daftar("rorx", 6, 61 * k + 0x3033F0)
    // AVX dan AVX2 selebihnya, lihat rk_avx
    rk_daftar_semua("vpunpcklbw vpunpcklwd vpunpckldq vpacksswb vpcmpgtb vpcmpgtw vpcmpgtd vpackuswb vpunpckhbw vpunpckhwd vpunpckhdq vpackssdw vpunpcklqdq vpunpckhqdq", 6, 45 * k + 0x1160, 1)
    rk_daftar_semua("vpcmpeqb vpcmpeqw vpcmpeqd", 6, 45 * k + 0x1174, 1)
    rk_daftar_semua("vpaddq vpmullw - - vpsubusb vpsubusw vpminub - vpaddusb vpaddusw vpmaxub vpandn vpavgb - - vpavgw vpmulhuw vpmulhw - - vpsubsb vpsubsw vpminsw - vpaddsb vpaddsw vpmaxsw", 6, 45 * k + 0x11D4, 1)
    rk_daftar_semua("vpmuludq - vpsadbw - - - - vpsubq", 6, 45 * k + 0x11F4, 1)
    rk_daftar_semua("vpshufb vphaddw vphaddd vphaddsw - vphsubw vphsubd vphsubsw - vpsignw vpsignd vpmulhrsw vpermilps vpermilpd", 6, 45 * k + 0x1200, 1)
    rk_daftar_semua("vpmuldq vpcmpeqq - vpackusdw", 6, 45 * k + 0x1228, 1)
    rk_daftar_semua("vpcmpgtq vpminsb vpminsd vpminuw vpminud vpmaxsb vpmaxsd vpmaxuw vpmaxud vpmulld", 6, 45 * k + 0x1237, 1)
    rk_daftar_semua("vpsrlvd vpsravd vpsllvd", 6, 45 * k + 0x1245, 1)
    rk_daftar_semua("vpsrlvq - vpsllvq", 6, 45 * k + 0x5245, 1)
    rk_daftar_semua("vaesenc vaesenclast vaesdec vaesdeclast", 6, 45 * k + 0x12DC, 1)
    rk_daftar_semua("vandpd vandnpd vorpd vxorpd vaddpd vmulpd - - vsubpd vminpd vdivpd vmaxpd", 6, 45 * k + 0x1154, 1)
    rk_daftar_semua("vunpcklps vunpckhps", 6, 45 * k + 0x114, 1)
    rk_daftar_semua("vhaddpd vhsubpd", 6, 45 * k + 0x117C, 1)
    rk_daftar_semua("vhaddps vhsubps", 6, 45 * k + 0x317C, 1)
    rk_daftar_semua("vfmadd132pd vfmadd213pd vfmadd231pd", 6, 45 * k + 0x5298, 16)
    rk_daftar_semua("vfmsub132ps vfmsub213ps vfmsub231ps", 6, 45 * k + 0x129A, 16)
    rk_daftar_semua("vfmsub132pd vfmsub213pd vfmsub231pd", 6, 45 * k + 0x529A, 16)
    rk_daftar_semua("vfnmadd132ps vfnmadd213ps vfnmadd231ps", 6, 45 * k + 0x129C, 16)
    rk_daftar_semua("vfnmadd132pd vfnmadd213pd vfnmadd231pd", 6, 45 * k + 0x529C, 16)
    rk_daftar_semua("vfmadd132ss vfmadd213ss vfmadd231ss", 6, 45 * k + 0x701299, 16)
    rk_daftar_semua("vfmadd132sd vfmadd213sd vfmadd231sd", 6, 45 * k + 0x905299, 16)
    rk_daftar("vsqrtss", 6, 45 * k + 0x702151)
    rk_daftar_semua("vsqrtsd - - - - - - vaddsd vmulsd - - vsubsd vminsd vdivsd vmaxsd", 6, 45 * k + 0x903151, 1)
    rk_daftar("vcvtss2sd", 6, 45 * k + 0x70215A)
    rk_daftar("vcvtsd2ss", 6, 45 * k + 0x90315A)
    rk_daftar("vsqrtpd", 6, 45 * k + 0x101151)
    rk_daftar_semua("vrsqrtps vrcpps", 6, 45 * k + 0x100152, 1)
    rk_daftar("vmovsldup", 6, 45 * k + 0x102112)
    rk_daftar_semua("vtestps vtestpd - - - - - - - vptest - - - - - vpabsw vpabsd", 6, 45 * k + 0x10120E, 1)
    rk_daftar("vlddqu", 6, 45 * k + 0x11031F0)
    rk_daftar("vmovupd", 6, 45 * k + 0x1201110)
    rk_daftar("vmovapd", 6, 45 * k + 0x1201128)
    rk_daftar("vmovsd", 6, 45 * k + 0x1A03110)
    rk_daftar("vpbroadcastd", 6, 45 * k + 0x301258)
    rk_daftar("vpbroadcastq", 6, 45 * k + 0x8301259)
    rk_daftar("vpbroadcastb", 6, 45 * k + 0x1301278)
    rk_daftar("vpbroadcastw", 6, 45 * k + 0x2301279)
    rk_daftar("vbroadcastsd", 6, 45 * k + 0x28301219)
    rk_daftar("vbroadcastf128", 6, 45 * k + 0x3030121A)
    rk_daftar("vbroadcasti128", 6, 45 * k + 0x3030125A)
    rk_daftar("vcvtps2pd", 6, 45 * k + 0x40015A)
    rk_daftar("vcvtdq2pd", 6, 45 * k + 0x4021E6)
    rk_daftar_semua("vpmovsxwd - vpmovsxdq", 6, 45 * k + 0x401223, 1)
    rk_daftar_semua("vpmovzxbw - - vpmovzxwd - vpmovzxdq", 6, 45 * k + 0x401230, 1)
    rk_daftar_semua("vpmovsxbd - - vpmovsxwq", 6, 45 * k + 0x4401221, 1)
    rk_daftar_semua("vpmovzxbd - - vpmovzxwq", 6, 45 * k + 0x4401231, 1)
    rk_daftar_semua("vpmovsxbq vpmovzxbq", 6, 45 * k + 0x8401222, 16)
    rk_daftar_semua("vpsrlw vpsraw vpsllw", 6, 45 * k + 0x2501171, 0x2000000)
    rk_daftar_semua("vpsrlq vpsrldq - - vpsllq vpslldq", 6, 45 * k + 0x2501173, 0x1000000)
    rk_daftar("vperm2f128", 6, 45 * k + 0x20B01306)
    rk_daftar("vperm2i128", 6, 45 * k + 0x20B01346)
    rk_daftar_semua("vblendps vblendpd vpblendw vpalignr", 6, 45 * k + 0xB0130C, 1)
    rk_daftar("vpblendd", 6, 45 * k + 0xB01302)
    rk_daftar("vshufps", 6, 45 * k + 0xB001C6)
    rk_daftar("vshufpd", 6, 45 * k + 0xB011C6)
    rk_daftar("vcmpps", 6, 45 * k + 0xB001C2)
    rk_daftar("vcmppd", 6, 45 * k + 0xB011C2)
    rk_daftar("vdpps", 6, 45 * k + 0xB01340)
    rk_daftar("vpshufd", 6, 45 * k + 0xC01170)
    rk_daftar("vpshufhw", 6, 45 * k + 0xC02170)
    rk_daftar("vpshuflw", 6, 45 * k + 0xC03170)
    rk_daftar_semua("vpermq vpermpd", 6, 45 * k + 0x20C05300, 1)
    rk_daftar_semua("vroundps vroundpd", 6, 45 * k + 0xC01308, 1)
    rk_daftar("vpermps", 6, 45 * k + 0x20001216)
    rk_daftar("vpermd", 6, 45 * k + 0x20001236)
    rk_daftar("vinsertf128", 6, 45 * k + 0xD01318)
    rk_daftar("vinserti128", 6, 45 * k + 0xD01338)
    rk_daftar("vmovmskps", 6, 45 * k + 0xE00150)
    rk_daftar("vmovmskpd", 6, 45 * k + 0xE01150)
    rk_daftar("vpmovmskb", 6, 45 * k + 0xE011D7)
    kembali 0
}

// hitungan: angka, tetapan, + - * / ( ), dan paling banyak satu label

tak_aman fungsi rk_bagi(angka64 a, angka64 b) -> angka64 {
    // pembagian tak bertanda, seperti nasm
    jika b <= 0 maka kembali 0 akhir
    jika a >= 0 maka kembali a / b akhir
    angka64 q = bitAND(bitKanan(a, 1), 0x7FFFFFFFFFFFFFFF) / b * 2
    angka64 s = a - q * b
    jika s < 0 atau s >= b maka q += 1 akhir
    kembali q
}

tak_aman fungsi rk_angka(angka64 p0) -> angka64 {
    // bilangan desimal atau heksadesimal bulat; hasil di RK_nilai
    penunjuk<angka8> p = p0
    angka64 v = 0
    angka64 c = p[0]
    jika c == 48 dan p[1] == 120 maka
        p = p + 2
        penunjuk<angka8> awal = p
        selama 1 == 1 {
            c = p[0]
            angka64 d = 0 - 1
            jika c >= 48 dan c <= 57 maka d = c - 48 akhir
            jika c >= 65 dan c <= 70 maka d = c - 55 akhir
            jika c >= 97 dan c <= 102 maka d = c - 87 akhir
            jika d < 0 maka hentikan akhir
            v = v * 16 + d
            p = p + 1
        }
        jika alamat(p) == alamat(awal) atau alamat(p) - alamat(awal) > 16 maka kembali 0 akhir
    selain
        jika c < 48 atau c > 57 maka kembali 0 akhir
        selama c >= 48 dan c <= 57 {
            v = v * 10 + c - 48
            p = p + 1
            c = p[0]
        }
        jika alamat(p) - p0 > 20 maka kembali 0 akhir
    akhir
    // 10h, 1_000, 1.5, 1e5: bukan bentuk yang ditangani di sini
    jika (c >= 48 dan c <= 57) atau (c >= 97 dan c <= 122) atau (c >= 65 dan c <= 90) atau c == 95 atau c == 46 maka kembali 0 akhir
    RK_nilai = v
    kembali alamat(p)
}

tak_aman fungsi rk_prima(angka64 p0) -> angka64 {
    penunjuk<angka8> p = p0
    selama p[0] == 32 { p = p + 1 }
    angka64 c = p[0]
    RK_simbol = 0
    jika c >= 48 dan c <= 57 maka kembali rk_angka(alamat(p)) akhir
    jika c == 45 atau c == 43 maka
        p = rk_prima(alamat(p) + 1)
        jika alamat(p) == 0 maka kembali 0 akhir
        jika c == 45 maka
            jika RK_simbol != 0 maka kembali 0 akhir
            RK_nilai = 0 - RK_nilai
        akhir
        kembali alamat(p)
    akhir
    jika c == 40 maka
        p = rk_hitungan(alamat(p) + 1)
        jika alamat(p) == 0 maka kembali 0 akhir
        jika p[0] != 41 maka kembali 0 akhir
        kembali alamat(p) + 1
    akhir
    jika c == 39 atau c == 34 maka
        // 'abc' sebagai angka, byte pertama di bawah
        angka64 v = 0
        angka64 geser = 0
        p = p + 1
        selama p[0] != c {
            jika p[0] == 10 atau geser > 56 maka kembali 0 akhir
            v = bitOR(v, bitKiri(angka64(p[0]), geser))
            geser += 8
            p = p + 1
        }
        RK_nilai = v
        kembali alamat(p) + 1
    akhir
    angka64 q = rk_baca_kata(alamat(p))
    jika q == 0 maka kembali 0 akhir
    penunjuk<angka64> e_ = RK_kata
    jika e_[4] == 4 maka
        RK_nilai = e_[5]
        kembali q
    akhir
    jika e_[4] > 4 dan e_[4] != 9 maka kembali 0 akhir
    RK_nilai = 0
    RK_simbol = RK_kata
    jika e_[4] == 9 maka
        p = q
        selama p[0] == 32 { p = p + 1 }
        jika p[0] == 119 dan p[1] == 114 dan p[2] == 116 maka
            jika p[4] != 46 atau p[5] != 46 atau p[6] != 103 atau p[7] != 111 atau p[8] != 116 maka kembali 0 akhir
            RK_got = 1
            kembali alamat(p) + 9
        akhir
    akhir
    kembali q
}

tak_aman fungsi rk_kali(angka64 p0) -> angka64 {
    penunjuk<angka8> p = rk_prima(p0)
    selama alamat(p) != 0 {
        selama p[0] == 32 { p = p + 1 }
        angka64 c = p[0]
        jika c != 42 dan c != 47 maka kembali alamat(p) akhir
        jika RK_simbol != 0 maka kembali 0 akhir
        angka64 a = RK_nilai
        p = rk_prima(alamat(p) + 1)
        jika alamat(p) == 0 atau RK_simbol != 0 maka kembali 0 akhir
        jika c == 42 maka
            RK_nilai = a * RK_nilai
        selain
            jika RK_nilai <= 0 maka kembali 0 akhir
            RK_nilai = rk_bagi(a, RK_nilai)
        akhir
    }
    kembali 0
}

tak_aman fungsi rk_hitungan(angka64 p0) -> angka64 {
    penunjuk<angka8> p = rk_kali(p0)
    selama alamat(p) != 0 {
        angka64 c = p[0]
        jika c != 43 dan c != 45 maka kembali alamat(p) akhir
        angka64 a = RK_nilai
        angka64 s = RK_simbol
        p = rk_kali(alamat(p) + 1)
        jika alamat(p) == 0 maka kembali 0 akhir
        jika c == 43 maka
            jika s != 0 dan RK_simbol != 0 maka kembali 0 akhir
            RK_nilai = a + RK_nilai
        selain
            jika RK_simbol != 0 maka kembali 0 akhir
            RK_nilai = a - RK_nilai
        akhir
        jika s != 0 maka RK_simbol = s akhir
    }
    kembali 0
}

// operan. isi: 0 jenis (1 register, 2 memori, 3 angka), 1 ukuran byte (0 tidak disebut),
// 2 register atau basis (-1 tanpa), 3 kelas register atau indeks (-1 tanpa), 4 skala,
// 5 nilai atau jarak, 6 label, 7 register alamat 32 bit

tak_aman fungsi rk_operan(angka64 p0, penunjuk<angka64> o) -> angka64 {
    penunjuk<angka8> p = p0
    selama p[0] == 32 { p = p + 1 }
    o[0] = 0
    o[1] = 0
    angka64 c = p[0]
    jika c >= 97 dan c <= 122 maka
        angka64 q = rk_baca_kata(alamat(p))
        penunjuk<angka64> e_ = RK_kata
        jika e_[4] == 5 maka
            o[0] = 1
            o[1] = bitAND(bitKanan(e_[5], 8), 255)
            o[2] = bitAND(e_[5], 255)
            o[3] = bitKanan(e_[5], 16)
            kembali q
        akhir
        jika e_[4] == 8 maka
            o[1] = e_[5]
            p = q
            selama p[0] == 32 { p = p + 1 }
            c = p[0]
        akhir
    akhir
    jika c == 91 maka kembali rk_memori(alamat(p) + 1, o) akhir
    jika c == 10 atau c == 59 maka kembali 0 akhir
    jika c == 36 dan p[1] <= 32 dan o[1] == 0 maka
        // $: alamat instruksi ini sendiri, untuk jmp $
        o[0] = 4
        kembali alamat(p) + 1
    akhir
    angka64 r = rk_hitungan(alamat(p))
    o[0] = 3
    o[5] = RK_nilai
    o[6] = RK_simbol
    kembali r
}

tak_aman fungsi rk_memori(angka64 p0, penunjuk<angka64> o) -> angka64 {
    // isi kurung siku: suku-suku yang dijumlahkan
    penunjuk<angka8> p = p0
    o[0] = 2
    o[2] = 0 - 1
    o[3] = 0 - 1
    o[4] = 1
    o[5] = 0
    o[6] = 0
    o[7] = 0
    angka64 tanda = 1
    angka64 nisbi = 0
    selama p[0] == 32 { p = p + 1 }
    jika p[1] == 115 dan (p[2] == 58 atau p[2] == 32) dan A6 == 0 maka
        angka64 sg = rk_baca_kata(alamat(p))
        penunjuk<angka64> es_ = RK_kata
        jika sg != 0 dan es_[4] == 5 dan bitKanan(es_[5], 16) == 7 maka
            penunjuk<angka8> titik = sg
            selama titik[0] == 32 { titik = titik + 1 }
            jika titik[0] != 58 maka kembali 0 akhir
            angka64 nomor = bitAND(es_[5], 255)
            RK_segmen = 0x26 + nomor * 8
            jika nomor >= 4 maka RK_segmen = 0x60 + nomor akhir
            p = titik + 1
        akhir
    akhir
    selama 1 == 1 {
        selama p[0] == 32 { p = p + 1 }
        angka64 c = p[0]
        angka64 reg = 0 - 1
        angka64 kali = 1
        jika c >= 97 dan c <= 122 maka
            angka64 q = rk_baca_kata(alamat(p))
            penunjuk<angka64> e_ = RK_kata
            jika e_[4] == 5 maka
                angka64 v = e_[5]
                jika v >= 0x800 dan v < 0x810 maka
                    jika o[7] == 1 maka kembali 0 akhir
                selain
                    jika v < 0x400 atau v >= 0x410 maka kembali 0 akhir
                    jika o[7] == 0 dan (o[2] >= 0 atau o[3] >= 0) maka kembali 0 akhir
                    o[7] = 1
                akhir
                reg = bitAND(v, 15)
                p = q
                selama p[0] == 32 { p = p + 1 }
                jika p[0] == 42 maka
                    p = rk_prima(alamat(p) + 1)
                    jika alamat(p) == 0 atau RK_simbol != 0 maka kembali 0 akhir
                    kali = RK_nilai
                akhir
            akhir
        akhir
        jika reg >= 0 maka
            jika tanda < 0 maka kembali 0 akhir
            jika kali == 1 dan o[2] < 0 maka
                o[2] = reg
            selain
                jika o[3] >= 0 maka kembali 0 akhir
                jika kali != 1 dan kali != 2 dan kali != 4 dan kali != 8 maka kembali 0 akhir
                o[3] = reg
                o[4] = kali
            akhir
        selain
            // rel di depan nama, selain itu hitungan biasa sampai + atau - berikutnya
            jika c == 114 dan p[1] == 101 dan p[2] == 108 dan p[3] == 32 maka
                nisbi = 1
                p = p + 4
                lewati
            akhir
            p = rk_kali(alamat(p))
            jika alamat(p) == 0 maka kembali 0 akhir
            o[5] = o[5] + tanda * RK_nilai
            jika RK_simbol != 0 maka
                jika o[6] != 0 atau tanda < 0 maka kembali 0 akhir
                o[6] = RK_simbol
            akhir
        akhir
        selama p[0] == 32 { p = p + 1 }
        c = p[0]
        jika c == 93 maka hentikan akhir
        tanda = 1
        jika c == 45 maka
            tanda = 0 - 1
        selain
            jika c != 43 maka kembali 0 akhir
        akhir
        p = p + 1
    }
    jika RK_nisbi == 1 dan o[6] != 0 dan o[2] < 0 dan o[3] < 0 maka nisbi = 1 akhir
    jika nisbi == 1 maka
        jika o[2] >= 0 atau o[3] >= 0 atau o[6] == 0 maka kembali 0 akhir
        o[2] = 0 - 2
    selain
        // alamat mutlak ditulis 32 bit bertanda
        jika A6 == 1 dan (o[6] != 0 atau (o[2] < 0 dan o[3] < 0)) maka kembali 0 akhir
        jika o[5] < 0 - 2147483648 atau o[5] > 2147483647 maka kembali 0 akhir
    akhir
    // [r*2] tanpa basis lebih pendek sebagai [r + r]
    jika o[2] == 0 - 1 dan o[4] == 2 maka
        o[2] = o[3]
        o[4] = 1
    akhir
    // rsp tidak bisa jadi indeks
    jika o[3] == 4 maka
        jika o[4] != 1 atau o[2] == 4 maka kembali 0 akhir
        o[3] = o[2]
        o[2] = 4
    akhir
    kembali alamat(p) + 1
}

// menulis instruksi

tak_aman fungsi rk_byte(angka64 v) -> angka64 {
    penunjuk<angka8> k = RK_kode
    k[0] = angka8(v)
    RK_kode += 1
    kembali 1
}

tak_aman fungsi rk_tulis(angka64 v, angka64 n) -> angka64 {
    penunjuk<angka8> k = RK_kode
    angka64 i = 0
    selama i < n {
        k[i] = angka8(v)
        v = bitKanan(v, 8)
        i += 1
    }
    RK_kode += n
    kembali 1
}

tak_aman fungsi rk_catat(angka64 simbol, angka64 tambahan, angka64 jenis, angka64 posisi) -> angka64 {
    penunjuk<angka64> t = RK_tambal
    t[0] = posisi
    t[1] = simbol
    t[2] = tambahan
    t[3] = jenis
    RK_tambal += 32
    kembali 1
}

tak_aman fungsi rk_inti(angka64 kode, angka64 reg, penunjuk<angka64> o, angka64 w, angka64 sisa) -> angka64 {
    // satu instruksi dengan modrm. kode: awalan * 2^24 + (1 bila 0F) * 2^16 + byte kode
    // w: bit 0 REX.W, bit 1 awalan 66, bit 2 REX wajib ada (sil, dil). sisa: byte angka sesudahnya
    penunjuk<angka8> k = RK_kode
    angka64 n = 0
    angka64 rex = bitAND(w, 1) * 8 + bitAND(bitKanan(reg, 1), 4)
    angka64 mem = 0
    jika o[0] == 2 maka mem = 1 akhir
    jika mem == 1 dan RK_segmen != 0 maka
        k[n] = angka8(RK_segmen)
        n += 1
        RK_segmen = 0
    akhir
    jika bitAND(w, 2) != 0 maka
        k[n] = 0x66
        n += 1
    akhir
    angka64 b = o[2]
    angka64 x = 0 - 1
    jika mem == 1 maka
        x = o[3]
        jika b >= 0 maka rex += bitKanan(b, 3) akhir
        jika x >= 8 maka rex += 2 akhir
        jika o[7] == 1 maka
            k[n] = 0x67
            n += 1
        akhir
    selain
        rex += bitKanan(b, 3)
    akhir
    jika kode >= 0x1000000 maka
        k[n] = angka8(bitKanan(kode, 24))
        n += 1
    akhir
    jika rex != 0 atau bitAND(w, 4) != 0 maka
        k[n] = angka8(64 + rex)
        n += 1
    akhir
    jika bitAND(kode, 0x10000) != 0 maka
        k[n] = 15
        n += 1
    akhir
    // peta 0F 38 dan 0F 3A (AES-NI, PCLMULQDQ, PSHUFB)
    jika bitAND(kode, 0x20000) != 0 maka
        k[n] = 0x38
        n += 1
    akhir
    jika bitAND(kode, 0x40000) != 0 maka
        k[n] = 0x3A
        n += 1
    akhir
    k[n] = angka8(kode)
    n += 1
    reg = bitAND(reg, 7) * 8
    jika mem == 0 maka
        k[n] = angka8(192 + reg + bitAND(b, 7))
        RK_kode += n + 1
        kembali 1
    akhir
    angka64 d = o[5]
    jika b == 0 - 2 maka
        // [rel nama]
        k[n] = angka8(reg + 5)
        RK_kode += n + 5
        angka64 jenis = 1
        jika RK_got == 1 maka jenis = 9 akhir
        RK_got = 0
        kembali rk_catat(o[6], d - 4 - sisa, jenis, RK_kode - 4 - RK_kode0)
    akhir
    angka64 mod = 128
    angka64 nd = 4
    jika b < 0 maka
        mod = 0
    selain
        // jarak berupa label selalu 4 byte
        jika o[6] == 0 maka
            jika d == 0 dan bitAND(b, 7) != 5 maka
                mod = 0
                nd = 0
            selain
                jika d >= 0 - 128 dan d <= 127 maka
                    mod = 64
                    nd = 1
                akhir
            akhir
        akhir
    akhir
    jika x >= 0 atau b < 0 atau bitAND(b, 7) == 4 maka
        k[n] = angka8(mod + reg + 4)
        angka64 sib = 0
        jika o[4] == 2 maka sib = 64 akhir
        jika o[4] == 4 maka sib = 128 akhir
        jika o[4] == 8 maka sib = 192 akhir
        jika x < 0 maka sib = 32 selain sib += bitAND(x, 7) * 8 akhir
        jika b < 0 maka sib += 5 selain sib += bitAND(b, 7) akhir
        k[n + 1] = angka8(sib)
        n += 2
    selain
        k[n] = angka8(mod + reg + bitAND(b, 7))
        n += 1
    akhir
    RK_kode += n
    jika o[6] != 0 maka
        rk_tulis(0, 4)
        kembali rk_catat(o[6], d, 3, RK_kode - 4 - RK_kode0)
    akhir
    jika nd > 0 maka kembali rk_tulis(d, nd) akhir
    kembali 1
}

tak_aman fungsi rk_w(angka64 ukuran, penunjuk<angka64> a, penunjuk<angka64> b) -> angka64 {
    // bendera w untuk rk_inti
    angka64 w = 0
    jika ukuran == 8 maka w = 1 akhir
    jika ukuran == 2 maka w = 2 akhir
    jika ukuran == 1 maka
        jika a[0] == 1 dan a[2] >= 4 dan a[1] == 1 dan a[3] == 0 maka w = 4 akhir
        jika b[0] == 1 dan b[2] >= 4 dan b[1] == 1 dan b[3] == 0 maka w = 4 akhir
    akhir
    kembali w
}

tak_aman fungsi rk_angka_operan(penunjuk<angka64> o, angka64 ukuran) -> angka64 {
    // tulis angka selebar operan (paling lebar 4 byte)
    jika ukuran == 8 maka kembali rk_tulis(o[5], 4) akhir
    kembali rk_tulis(o[5], ukuran)
}

tak_aman fungsi rk_muat(angka64 v, angka64 ukuran) -> angka64 {
    // 1 bila angka v sah untuk operan selebar ini
    jika ukuran == 8 maka
        jika v >= 0 - 2147483648 dan v <= 2147483647 maka kembali 1 akhir
        kembali 0
    akhir
    jika ukuran == 4 maka
        jika v >= 0 - 2147483648 dan v <= 4294967295 maka kembali 1 akhir
        kembali 0
    akhir
    jika ukuran == 2 maka
        jika v >= 0 - 32768 dan v <= 65535 maka kembali 1 akhir
        kembali 0
    akhir
    jika v >= 0 - 128 dan v <= 255 maka kembali 1 akhir
    kembali 0
}

tak_aman fungsi rk_kecil(angka64 v, angka64 ukuran) -> angka64 {
    // 1 bila v bisa ditulis sebagai satu byte bertanda untuk operan selebar ini
    jika ukuran == 4 dan v > 2147483647 maka v -= 4294967296 akhir
    jika ukuran == 2 dan v > 32767 maka v -= 65536 akhir
    jika v >= 0 - 128 dan v <= 127 maka kembali 1 akhir
    kembali 0
}

tak_aman fungsi rk_gpr(penunjuk<angka64> o) -> angka64 {
    jika o[0] == 1 dan o[3] == 0 maka kembali 1 akhir
    kembali 0
}

tak_aman fungsi rk_dua(angka64 kelas, angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b, angka64 n) -> angka64 {
    // instruksi yang paling sering: hitungan, mov, test
    jika n != 2 maka kembali 0 akhir
    angka64 atas = 0
    jika a[0] == 1 dan a[3] != 0 maka
        jika a[3] != 3 maka kembali 0 akhir
        atas = 1
    akhir
    jika b[0] == 1 dan b[3] != 0 maka
        jika b[3] != 3 maka kembali 0 akhir
        atas = 1
    akhir
    jika atas == 1 maka
        // ah dan kawan-kawan tidak bisa bersama REX
        jika a[0] == 2 dan (a[2] >= 8 atau a[3] >= 8) maka kembali 0 akhir
        jika b[0] == 2 dan (b[2] >= 8 atau b[3] >= 8) maka kembali 0 akhir
        jika a[0] == 1 dan a[3] == 0 dan a[2] > 3 maka kembali 0 akhir
        jika b[0] == 1 dan b[3] == 0 dan b[2] > 3 maka kembali 0 akhir
    akhir
    jika a[0] == 3 maka kembali 0 akhir
    angka64 u = a[1]
    jika a[0] == 2 dan b[0] == 1 maka
        jika u != 0 dan u != b[1] maka kembali 0 akhir
        u = b[1]
    akhir
    jika b[0] != 3 dan b[1] != 0 dan b[1] != u maka kembali 0 akhir
    jika u != 1 dan u != 2 dan u != 4 dan u != 8 maka kembali 0 akhir
    angka64 w = rk_w(u, a, b)
    angka64 lebar = 1
    jika u == 1 maka lebar = 0 akhir
    angka64 v = b[5]
    jika b[0] != 3 maka
        angka64 dasar = kode * 8
        jika kelas == 2 maka dasar = 0x88 akhir
        jika kelas == 3 maka
            dasar = 0x84
            jika b[0] == 2 maka
                jika a[0] != 1 maka kembali 0 akhir
                kembali rk_inti(dasar + lebar, a[2], b, w, 0)
            akhir
        akhir
        jika b[0] == 1 maka kembali rk_inti(dasar + lebar, b[2], a, w, 0) akhir
        jika a[0] != 1 maka kembali 0 akhir
        kembali rk_inti(dasar + 2 + lebar, a[2], b, w, 0)
    akhir
    jika b[1] != 0 maka kembali 0 akhir
    angka64 lebar_angka = u
    jika u == 8 maka lebar_angka = 4 akhir
    jika kelas == 2 maka
        jika a[0] == 1 maka
            jika b[6] != 0 maka
                jika u != 8 maka kembali 0 akhir
                rk_byte(72 + bitKanan(a[2], 3))
                rk_byte(0xB8 + bitAND(a[2], 7))
                rk_tulis(0, 8)
                kembali rk_catat(b[6], v, 2, RK_kode - 8 - RK_kode0)
            akhir
            jika u == 8 maka
                jika v >= 0 dan v <= 4294967295 maka
                    // mov eax, v sekaligus mengosongkan bagian atas
                    jika a[2] >= 8 maka rk_byte(0x41) akhir
                    rk_byte(0xB8 + bitAND(a[2], 7))
                    kembali rk_tulis(v, 4)
                akhir
                jika v < 0 dan v >= 0 - 2147483648 maka
                    rk_inti(0xC7, 0, a, 1, 4)
                    kembali rk_tulis(v, 4)
                akhir
                rk_byte(72 + bitKanan(a[2], 3))
                rk_byte(0xB8 + bitAND(a[2], 7))
                kembali rk_tulis(v, 8)
            akhir
            jika rk_muat(v, u) == 0 maka kembali 0 akhir
            jika u == 2 maka rk_byte(0x66) akhir
            jika a[2] >= 8 maka
                rk_byte(0x41)
            selain
                jika w == 4 maka rk_byte(0x40) akhir
            akhir
            rk_byte(0xB0 + lebar * 8 + bitAND(a[2], 7))
            kembali rk_tulis(v, u)
        akhir
        jika b[6] != 0 atau rk_muat(v, u) == 0 maka kembali 0 akhir
        rk_inti(0xC6 + lebar, 0, a, w, lebar_angka)
        kembali rk_tulis(v, lebar_angka)
    akhir
    jika b[6] != 0 atau rk_muat(v, u) == 0 maka kembali 0 akhir
    jika kelas == 1 dan lebar == 1 maka
        jika rk_kecil(v, u) == 1 maka
            rk_inti(0x83, kode, a, w, 1)
            kembali rk_byte(v)
        akhir
    akhir
    jika a[0] == 1 dan a[2] == 0 maka
        // bentuk pendek untuk al/ax/eax/rax
        jika u == 2 maka rk_byte(0x66) akhir
        jika u == 8 maka rk_byte(0x48) akhir
        jika kelas == 1 maka rk_byte(kode * 8 + 4 + lebar) selain rk_byte(0xA8 + lebar) akhir
        kembali rk_tulis(v, lebar_angka)
    akhir
    jika kelas == 1 maka
        rk_inti(0x80 + lebar, kode, a, w, lebar_angka)
    selain
        rk_inti(0xF6 + lebar, 0, a, w, lebar_angka)
    akhir
    kembali rk_tulis(v, lebar_angka)
}

tak_aman fungsi rk_catat_lompat(angka64 simbol, angka64 kondisi) -> angka64 {
    penunjuk<angka64> t = RK_lompat
    t[0] = RK_kode - RK_kode0
    t[1] = simbol
    t[2] = kondisi
    t[3] = 2
    RK_lompat += 32
    kembali 1
}

tak_aman fungsi rk_lain(angka64 kelas, angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b, angka64 n) -> angka64 {
    // instruksi bilangan bulat selain rk_dua. 0 bila bentuknya tidak dikenal
    penunjuk<angka64> c = b + 8
    jika kelas == 47 maka
        // xmm, xmm/m128, angka 8 bit
        jika n != 3 atau a[0] != 1 atau a[3] != 1 atau a[1] != 16 maka kembali 0 akhir
        jika b[0] == 3 atau (b[0] == 1 dan (b[3] != 1 atau b[1] != 16)) maka kembali 0 akhir
        // nasm menolak ukuran tertulis (oword) di bentuk ini, jadi di sini juga
        jika b[0] == 2 dan b[1] != 0 maka kembali 0 akhir
        jika c[0] != 3 atau c[1] != 0 atau c[6] != 0 atau c[5] < 0 atau c[5] > 255 maka kembali 0 akhir
        rk_inti(kode, a[2], b, 0, 1)
        kembali rk_byte(c[5])
    akhir
    jika kelas == 48 maka
        // xmm, angka 8 bit; nomor /r ada di bit 20-22 kodenya
        jika n != 2 atau a[0] != 1 atau a[3] != 1 atau a[1] != 16 maka kembali 0 akhir
        angka64 nomor = bitAND(bitKanan(kode, 20), 7)
        jika b[0] != 3 maka
            // jumlah geserannya di xmm atau memori
            jika bitAND(nomor, 1) == 1 atau (b[0] == 1 dan b[3] != 1) atau (b[0] == 2 dan b[1] != 0 dan b[1] != 16) maka kembali 0 akhir
            kembali rk_inti(0x660100C0 + nomor * 8 + bitAND(kode, 15), a[2], b, 0, 0)
        akhir
        jika b[0] != 3 atau b[1] != 0 atau b[6] != 0 atau b[5] < 0 atau b[5] > 255 maka kembali 0 akhir
        rk_inti(kode - nomor * 0x100000, nomor, a, 0, 1)
        kembali rk_byte(b[5])
    akhir
    // ukuran memori yang tidak disebut mengikuti registernya; setcc selalu satu byte
    jika a[0] == 2 dan a[1] == 0 maka
        jika kelas == 14 maka a[1] = 1 akhir
        jika (kelas == 15 atau kelas == 41 atau kelas == 44) dan n == 2 dan rk_gpr(b) == 1 maka a[1] = b[1] akhir
    akhir
    angka64 u = a[1]
    angka64 lebar = 1
    jika u == 1 maka lebar = 0 akhir
    jika kelas == 46 maka
        jika n != 1 atau a[0] != 2 atau (u != 0 dan u != 1) maka kembali 0 akhir
        kembali rk_inti(0x10018, kode, a, 0, 0)
    akhir
    jika kelas == 43 maka
        jika n != 1 atau a[0] != 2 atau (u != 0 dan u != 4) maka kembali 0 akhir
        kembali rk_inti(0x100AE, kode, a, 0, 0)
    akhir
    jika kelas >= 13 dan kelas <= 19 dan kelas != 14 dan kelas != 15 maka
        // register, register/memori
        jika n != 2 atau rk_gpr(a) == 0 atau b[0] == 3 atau u == 1 maka kembali 0 akhir
        jika b[0] == 1 dan b[3] != 0 maka
            // movzx eax, ah: hanya tanpa REX
            jika kelas != 17 atau b[3] != 3 atau u == 8 atau a[2] >= 8 maka kembali 0 akhir
        akhir
        jika kelas == 13 atau kelas == 16 maka
            jika b[1] != 0 dan b[1] != u maka kembali 0 akhir
            jika kelas == 13 maka kode += 0x10040 akhir
            // F3 dan 66 bersamaan: segmen dulu, lalu 66, lalu F3
            kembali rk_inti(kode, a[2], b, rk_w(u, a, a), 0)
        akhir
        jika kelas == 17 maka
            jika b[0] == 2 dan b[1] == 0 dan u == 2 maka b[1] = 1 akhir
            jika b[1] != 1 dan b[1] != 2 maka kembali 0 akhir
            jika b[1] >= u maka kembali 0 akhir
            angka64 w = rk_w(u, a, a)
            jika b[1] == 1 maka w = bitOR(w, rk_w(1, b, b)) akhir
            kembali rk_inti(kode + b[1] - 1, a[2], b, w, 0)
        akhir
        jika kelas == 18 maka
            jika u != 8 atau (b[1] != 4 dan b[1] != 0) maka kembali 0 akhir
            kembali rk_inti(0x63, a[2], b, 1, 0)
        akhir
        jika b[0] != 2 atau (b[1] != 0 dan b[1] != u) maka kembali 0 akhir
        kembali rk_inti(0x8D, a[2], b, rk_w(u, a, a), 0)
    akhir
    jika kelas == 41 dan n == 2 dan ((a[0] == 1 dan a[3] == 3) atau (b[0] == 1 dan b[3] == 3)) maka
        // xchg al, ah dan sejenisnya, hanya tanpa REX
        penunjuk<angka64> r1 = a
        penunjuk<angka64> r2 = b
        jika a[0] == 2 maka
            r1 = b
            r2 = a
        akhir
        jika r1[0] != 1 atau r1[1] != 1 atau r2[0] == 3 atau (r1[3] == 0 dan r1[2] > 3) atau (r1[3] != 0 dan r1[3] != 3) maka kembali 0 akhir
        jika r2[0] == 1 dan (r2[1] != 1 atau (r2[3] == 0 dan r2[2] > 3) atau (r2[3] != 0 dan r2[3] != 3)) maka kembali 0 akhir
        jika r2[0] == 2 dan ((r2[1] != 0 dan r2[1] != 1) atau r2[2] >= 8 atau r2[3] >= 8) maka kembali 0 akhir
        kembali rk_inti(0x86, r1[2], r2, 0, 0)
    akhir
    // ah dan kawan-kawan boleh untuk geseran, not, neg, mul, div, inc, dec, dan setcc
    jika a[0] == 1 dan a[3] != 0 dan (a[3] != 3 atau (kelas != 4 dan kelas != 5 dan kelas != 7 dan kelas != 14)) maka kembali 0 akhir
    jika kelas == 10 atau kelas == 11 atau kelas == 12 maka
        jika n != 1 maka kembali 0 akhir
        jika a[0] == 3 maka
            jika a[6] == 0 atau a[5] != 0 atau a[1] != 0 maka kembali 0 akhir
            jika kelas == 10 maka kembali rk_catat_lompat(a[6], kode) akhir
            jika kelas == 11 maka kembali rk_catat_lompat(a[6], 16) akhir
            rk_byte(0xE8)
            rk_tulis(0, 4)
            kembali rk_catat(a[6], 0 - 4, 1, RK_kode - 4 - RK_kode0)
        akhir
        jika kelas == 10 atau (u != 8 dan (u != 0 atau a[0] == 1)) maka kembali 0 akhir
        jika kelas == 11 maka kembali rk_inti(0xFF, 4, a, 0, 0) akhir
        kembali rk_inti(0xFF, 2, a, 0, 0)
    akhir
    jika kelas == 8 atau kelas == 9 maka
        jika n != 1 maka kembali 0 akhir
        jika a[0] == 1 maka
            jika u != 8 dan u != 2 maka kembali 0 akhir
            jika u == 2 maka rk_byte(0x66) akhir
            jika a[2] >= 8 maka rk_byte(0x41) akhir
            jika kelas == 8 maka kembali rk_byte(0x50 + bitAND(a[2], 7)) akhir
            kembali rk_byte(0x58 + bitAND(a[2], 7))
        akhir
        jika a[0] == 2 maka
            jika u != 8 maka kembali 0 akhir
            jika kelas == 8 maka kembali rk_inti(0xFF, 6, a, 0, 0) akhir
            kembali rk_inti(0x8F, 0, a, 0, 0)
        akhir
        jika kelas == 9 atau a[6] != 0 atau u != 0 atau rk_muat(a[5], 8) == 0 maka kembali 0 akhir
        jika rk_kecil(a[5], 8) == 1 maka
            rk_byte(0x6A)
            kembali rk_byte(a[5])
        akhir
        rk_byte(0x68)
        kembali rk_tulis(a[5], 4)
    akhir
    jika kelas == 6 maka
        // imul a, b | a, angka | a, b, angka | a
        jika n == 1 maka
            jika a[0] == 3 atau u == 0 atau u > 8 maka kembali 0 akhir
            kembali rk_inti(0xF6 + lebar, 5, a, rk_w(u, a, a), 0)
        akhir
        jika rk_gpr(a) == 0 atau u == 1 maka kembali 0 akhir
        jika b[0] == 1 dan (b[3] != 0 atau b[1] != u) maka kembali 0 akhir
        jika b[0] == 2 dan b[1] != 0 dan b[1] != u maka kembali 0 akhir
        jika n == 2 dan b[0] != 3 maka kembali rk_inti(0x100AF, a[2], b, rk_w(u, a, a), 0) akhir
        penunjuk<angka64> s = a
        penunjuk<angka64> v = b
        jika n == 3 maka
            s = b
            v = c
        akhir
        jika v[0] != 3 atau v[1] != 0 atau v[6] != 0 atau rk_muat(v[5], u) == 0 atau s[0] == 3 maka kembali 0 akhir
        jika rk_kecil(v[5], u) == 1 maka
            rk_inti(0x6B, a[2], s, rk_w(u, a, a), 1)
            kembali rk_byte(v[5])
        akhir
        jika u == 2 maka
            rk_inti(0x69, a[2], s, 2, 2)
            kembali rk_tulis(v[5], 2)
        akhir
        rk_inti(0x69, a[2], s, rk_w(u, a, a), 4)
        kembali rk_tulis(v[5], 4)
    akhir
    jika a[0] == 3 atau (u != 1 dan u != 2 dan u != 4 dan u != 8) maka kembali 0 akhir
    angka64 wa = rk_w(u, a, a)
    jika kelas == 4 maka
        jika n != 2 maka kembali 0 akhir
        jika b[0] == 1 maka
            jika b[1] != 1 atau b[2] != 1 atau b[3] != 0 maka kembali 0 akhir
            kembali rk_inti(0xD2 + lebar, kode, a, wa, 0)
        akhir
        jika b[0] != 3 atau b[6] != 0 atau b[1] != 0 atau b[5] < 0 atau b[5] > 255 maka kembali 0 akhir
        jika b[5] == 1 maka kembali rk_inti(0xD0 + lebar, kode, a, wa, 0) akhir
        rk_inti(0xC0 + lebar, kode, a, wa, 1)
        kembali rk_byte(b[5])
    akhir
    jika kelas == 5 atau kelas == 7 maka
        jika n != 1 maka kembali 0 akhir
        jika kelas == 7 maka kembali rk_inti(0xFE + lebar, kode, a, wa, 0) akhir
        kembali rk_inti(0xF6 + lebar, kode, a, wa, 0)
    akhir
    jika kelas == 14 maka
        jika n != 1 atau u != 1 maka kembali 0 akhir
        kembali rk_inti(0x10090 + kode, 0, a, wa, 0)
    akhir
    jika kelas == 15 maka
        jika n != 2 atau u == 1 maka kembali 0 akhir
        jika b[0] == 1 maka
            jika b[1] != u atau b[3] != 0 maka kembali 0 akhir
            kembali rk_inti(0x10083 + kode * 8, b[2], a, wa, 0)
        akhir
        jika b[0] != 3 atau b[6] != 0 atau b[1] != 0 atau b[5] < 0 atau b[5] > 127 maka kembali 0 akhir
        rk_inti(0x100BA, kode, a, wa, 1)
        kembali rk_byte(b[5])
    akhir
    jika kelas == 41 maka
        jika n != 2 atau b[0] == 3 maka kembali 0 akhir
        jika a[0] == 2 maka
            jika rk_gpr(b) == 0 atau b[1] != u maka kembali 0 akhir
            kembali rk_inti(0x86 + lebar, b[2], a, rk_w(u, a, b), 0)
        akhir
        jika b[0] == 2 maka
            jika b[1] != 0 dan b[1] != u maka kembali 0 akhir
            kembali rk_inti(0x86 + lebar, a[2], b, wa, 0)
        akhir
        jika b[3] != 0 atau b[1] != u maka kembali 0 akhir
        jika u == 1 maka kembali rk_inti(0x86, a[2], b, rk_w(1, a, b), 0) akhir
        jika a[2] == 0 atau b[2] == 0 maka
            // bentuk pendek 90 + r; xchg eax, eax tidak boleh menjadi nop
            angka64 lawan = a[2] + b[2]
            jika u == 4 dan lawan == 0 maka kembali rk_inti(0x87, 0, b, 0, 0) akhir
            jika u == 2 maka rk_byte(0x66) akhir
            angka64 rx = bitAND(u, 8) + bitKanan(lawan, 3)
            jika rx != 0 maka rk_byte(64 + rx) akhir
            kembali rk_byte(0x90 + bitAND(lawan, 7))
        akhir
        kembali rk_inti(0x87, a[2], b, wa, 0)
    akhir
    jika kelas == 44 maka
        jika n != 2 atau b[0] != 1 atau b[3] != 0 atau b[1] != u maka kembali 0 akhir
        kembali rk_inti(0x100C0 + lebar, b[2], a, rk_w(u, a, b), 0)
    akhir
    jika kelas == 42 maka
        jika n != 1 atau a[0] != 1 atau u < 4 maka kembali 0 akhir
        angka64 rex = bitAND(u, 8) + bitKanan(a[2], 3)
        jika rex != 0 maka rk_byte(64 + rex) akhir
        rk_byte(15)
        kembali rk_byte(0xC8 + bitAND(a[2], 7))
    akhir
    kembali 0
}

tak_aman fungsi rk_avx(angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b, angka64 n) -> angka64 {
    // instruksi AVX. bentuk 0: r, r, r/m   1: r, r/m   2: muat atau simpan   3: r, xmm/m32
    // 4: r, separuhnya   5: r, r, angka   6: xmm/m, ymm, angka   7: xmm, xmm, xmm/m32   8: xmm dan m32
    // 9 dan 10 seperti 7 dan 8 dengan m64   11: r, r, r/m, angka   12: r, r/m, angka
    // 13: ymm, ymm, xmm/m, angka   14: r32, r
    // tambahan (bit 24 ke atas): di bentuk 3 lebar memori (ditambah 32 bila tujuannya harus ymm), di bentuk 4
    // pembaginya, di bentuk 5 nomor di modrm, di bentuk 2, 8, dan 10 selisih kode untuk menyimpan, selain itu
    // 32 bila hanya untuk ymm
    penunjuk<angka64> c = b + 8
    angka64 bentuk = bitAND(bitKanan(kode, 20), 15)
    angka64 lengkap = 0
    jika bentuk == 0 atau bentuk == 5 atau bentuk == 7 atau bentuk == 9 maka lengkap = 3 akhir
    jika bentuk == 11 atau bentuk == 13 maka lengkap = 4 akhir
    // vfmadd dan kawan-kawan (peta 2, kode 90 sampai BF) selalu tiga operan
    jika bitAND(kode, 0xF00) == 0x200 dan bitAND(kode, 255) >= 0x90 dan bitAND(kode, 255) < 0xC0 maka lengkap = 0 akhir
    jika lengkap > 0 dan n == lengkap - 1 maka
        // vaddps a, b sama dengan vaddps a, a, b
        n = lengkap
        c = b
        b = a
    akhir
    jika bentuk == 5 dan n == 3 dan c[0] != 3 maka kembali rk_avx_geser(kode, a, b, c) akhir
    angka64 tambahan = bitKanan(kode, 24)
    angka64 v = 0
    angka64 skalar = 0
    jika bentuk == 7 atau bentuk == 8 maka skalar = 4 akhir
    jika bentuk == 9 atau bentuk == 10 maka
        skalar = 8
        bentuk -= 2
    akhir
    penunjuk<angka64> r = a
    penunjuk<angka64> m = b
    penunjuk<angka64> i8 = c
    jika (bentuk == 2 atau bentuk == 8) dan a[0] == 2 maka
        r = b
        m = a
        kode += tambahan
    akhir
    jika bentuk == 6 maka
        r = b
        m = a
    akhir
    jika bentuk == 14 maka
        jika n != 2 atau rk_gpr(a) == 0 atau a[1] != 4 atau b[0] != 1 maka kembali 0 akhir
        r = b
    akhir
    jika r[0] != 1 atau (r[3] != 1 dan r[3] != 4) maka kembali 0 akhir
    angka64 lebar = r[1]
    angka64 reg = r[2]
    jika bentuk == 14 maka reg = a[2] akhir
    angka64 lebar_m = lebar
    angka64 lebar_r = lebar
    jika bentuk == 0 atau bentuk == 5 atau bentuk == 7 atau bentuk == 11 atau bentuk == 13 maka
        jika b[0] != 1 atau b[1] != lebar atau b[3] != r[3] maka kembali 0 akhir
        jika bentuk < 11 dan n != 3 maka kembali 0 akhir
        jika bentuk >= 11 dan n != 4 maka kembali 0 akhir
        v = b[2]
        m = c
        i8 = c + 8
        jika bentuk == 5 maka
            reg = tambahan
            v = a[2]
            m = b
            i8 = c
        akhir
    akhir
    jika (bentuk == 0 atau bentuk == 11 atau bentuk == 12) dan tambahan == 32 dan lebar != 32 maka kembali 0 akhir
    jika (bentuk == 6 atau bentuk == 12) dan n != 3 maka kembali 0 akhir
    angka64 berangka = 0
    jika bentuk == 5 atau bentuk == 6 atau (bentuk >= 11 dan bentuk <= 13) maka
        jika rk_i8(i8) == 0 maka kembali 0 akhir
        berangka = 1
    akhir
    jika ((bentuk >= 1 dan bentuk <= 4) atau bentuk == 8) dan n != 2 maka kembali 0 akhir
    jika skalar != 0 maka
        jika lebar != 16 atau (bentuk == 8 dan m[0] != 2) maka kembali 0 akhir
        lebar_m = skalar
        lebar_r = 16
    akhir
    jika bentuk == 3 maka
        lebar_m = bitAND(tambahan, 31)
        jika tambahan == 0 maka lebar_m = 4 akhir
        jika tambahan >= 32 dan lebar != 32 maka kembali 0 akhir
        lebar_r = 16
        // siaran 128 bit hanya dari memori
        jika lebar_m == 16 dan m[0] == 1 maka kembali 0 akhir
    akhir
    jika bentuk == 4 maka
        lebar_m = lebar / 2
        jika tambahan != 0 maka lebar_m = lebar / tambahan akhir
        lebar_r = 16
    akhir
    jika bentuk == 6 atau bentuk == 13 maka
        jika lebar != 32 maka kembali 0 akhir
        lebar_m = 16
        lebar_r = 16
    akhir
    jika m[0] == 1 maka
        jika m[1] != lebar_r atau (m[3] != 1 dan m[3] != 4) maka kembali 0 akhir
    selain
        jika m[0] != 2 atau (m[1] != 0 dan m[1] != lebar_m) maka kembali 0 akhir
    akhir
    jika bentuk == 1 dan tambahan == 1 dan m[0] == 1 maka kembali 0 akhir
    // tulis dengan REX, lalu ganti REX dengan awalan VEX
    angka64 awal = RK_kode + rk_awalan_memori(m)
    rk_inti(bitAND(kode, 255), reg, m, 1, berangka)
    angka64 isi_ = (15 - v) * 8 + bitAND(bitKanan(kode, 12), 3) + bitAND(bitKanan(kode, 14), 1) * 128
    jika lebar == 32 maka isi_ += 4 akhir
    rk_vex(awal, bitAND(bitKanan(kode, 8), 15), isi_, m)
    jika berangka == 1 maka rk_byte(i8[5]) akhir
    kembali 1
}

tak_aman fungsi rk_avx_geser(angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b, penunjuk<angka64> c) -> angka64 {
    // vpsrld dan kawan-kawan dengan jumlah geseran di xmm atau memori 16 byte
    angka64 nomor = bitKanan(kode, 24)
    jika bitAND(nomor, 1) == 1 atau a[0] != 1 atau (a[3] != 1 dan a[3] != 4) atau b[0] != 1 atau b[3] != a[3] maka kembali 0 akhir
    jika (c[0] == 1 dan c[3] != 1) atau (c[0] == 2 dan c[1] != 0 dan c[1] != 16) maka kembali 0 akhir
    angka64 awal = RK_kode + rk_awalan_memori(c)
    rk_inti(0xC0 + nomor * 8 + bitAND(kode, 15), a[2], c, 1, 0)
    rk_vex(awal, 1, (15 - b[2]) * 8 + 1 + a[3] - bitAND(a[3], 1), c)
    kembali 1
}

tak_aman fungsi rk_kosong(penunjuk<angka8> p) -> angka64 {
    // 1 bila sisa barisnya kosong
    selama p[0] == 32 { p = p + 1 }
    jika p[0] == 10 atau p[0] == 59 atau p[0] == 0 maka kembali 1 akhir
    kembali 0
}

tak_aman fungsi rk_istimewa(angka64 kelas, penunjuk<angka64> a, penunjuk<angka64> b, angka64 n) -> angka64 {
    // mov, push, dan pop dengan register kendali (kelas 5), debug (6), dan segmen (7)
    jika kelas == 8 atau kelas == 9 maka
        jika n != 1 atau a[3] != 7 atau a[2] < 4 maka kembali 0 akhir
        rk_byte(15)
        kembali rk_byte(0xA0 + (a[2] - 4) * 8 + kelas - 8)
    akhir
    jika kelas != 2 atau n != 2 maka kembali 0 akhir
    penunjuk<angka64> s = a
    penunjuk<angka64> g = b
    angka64 arah = 2
    jika a[0] != 1 atau a[3] < 5 maka
        s = b
        g = a
        arah = 0
    akhir
    jika s[0] != 1 atau s[3] < 5 maka kembali 0 akhir
    jika s[3] < 7 maka
        jika rk_gpr(g) == 0 atau g[1] != 8 maka kembali 0 akhir
        kembali rk_inti(0x10020 + arah + s[3] - 5, s[2], g, 0, 0)
    akhir
    jika g[0] == 2 maka
        jika g[1] != 0 dan g[1] != 2 maka kembali 0 akhir
        kembali rk_inti(0x8C + arah, s[2], g, 0, 0)
    akhir
    jika rk_gpr(g) == 0 atau g[1] == 1 atau (arah == 2 dan s[2] == 1) maka kembali 0 akhir
    // ke segmen hanya 16 bit bawah yang dibaca, jadi tanpa awalan
    jika arah == 2 maka kembali rk_inti(0x8E, s[2], g, 0, 0) akhir
    jika g[1] == 2 maka kembali rk_inti(0x8C, s[2], g, 2, 0) akhir
    kembali rk_inti(0x8C, s[2], g, 0, 0)
}

tak_aman fungsi rk_i8(penunjuk<angka64> o) -> angka64 {
    // 1 bila o angka 0 sampai 255
    jika o[0] == 3 dan o[1] == 0 dan o[6] == 0 dan o[5] >= 0 dan o[5] <= 255 maka kembali 1 akhir
    kembali 0
}

tak_aman fungsi rk_xmm(penunjuk<angka64> o) -> angka64 {
    jika o[0] == 1 dan o[3] == 1 maka kembali 1 akhir
    kembali 0
}

tak_aman fungsi rk_umum(angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b, angka64 n) -> angka64 {
    // instruksi yang jarang, menurut bentuknya. kode: awalan * 2^24 + REX.W * 2^23 + nomor * 2^20 +
    // peta * 2^16 + bentuk * 2^8 + byte kode
    penunjuk<angka64> c = b + 8
    angka64 bentuk = bitAND(bitKanan(kode, 8), 255)
    angka64 nomor = bitAND(bitKanan(kode, 20), 7)
    angka64 w = bitAND(bitKanan(kode, 23), 1)
    kode = bitAND(kode, 0xFF0700FF)
    angka64 u = a[1]
    jika bentuk == 13 maka
        jika n != 1 atau rk_i8(a) == 0 maka kembali 0 akhir
        rk_byte(kode)
        kembali rk_byte(a[5])
    akhir
    jika bentuk == 25 maka
        // loop dan jrcxz hanya punya lompatan 8 bit
        jika n != 1 atau a[0] != 3 atau a[6] == 0 atau a[5] != 0 atau a[1] != 0 maka kembali 0 akhir
        kembali rk_catat_lompat(a[6], kode)
    akhir
    jika n == 0 maka kembali 0 akhir
    jika bentuk <= 5 maka
        jika n != 1 maka kembali 0 akhir
        jika bentuk == 1 maka
            jika a[0] != 2 atau u != 0 maka kembali 0 akhir
            kembali rk_inti(kode, nomor, a, w, 0)
        akhir
        jika bentuk == 2 atau bentuk == 3 maka
            // r/m16; yang menyimpan (3) juga ke register 32 dan 64 bit
            jika a[0] == 2 maka
                jika u != 0 dan u != 2 maka kembali 0 akhir
                kembali rk_inti(kode, nomor, a, 0, 0)
            akhir
            jika rk_gpr(a) == 0 atau u == 1 atau (bentuk == 2 dan u != 2) maka kembali 0 akhir
            // sldt ke register 64 bit sama dengan ke 32 bit, seperti yang ditulis nasm
            jika bentuk == 3 dan (u != 8 atau bitAND(kode, 255) == 1 atau nomor == 1) maka w = rk_w(u, a, a) akhir
            kembali rk_inti(kode, nomor, a, w, 0)
        akhir
        jika rk_gpr(a) == 0 atau u == 1 atau (bentuk == 5 dan u == 2) maka kembali 0 akhir
        kembali rk_inti(kode, nomor, a, rk_w(u, a, a), 0)
    akhir
    jika n < 2 maka kembali 0 akhir
    jika bentuk == 6 atau bentuk == 7 maka
        // r/m, r
        jika n != 2 atau rk_gpr(b) == 0 atau a[0] == 3 atau (u != 0 dan u != b[1]) atau (a[0] == 1 dan a[3] != 0) maka kembali 0 akhir
        jika bentuk == 7 maka
            jika a[0] != 2 atau b[1] < 4 maka kembali 0 akhir
        selain
            jika b[1] != 1 maka kode += 1 akhir
        akhir
        kembali rk_inti(kode, b[2], a, rk_w(b[1], a, b), 0)
    akhir
    jika bentuk == 8 maka
        jika n != 2 atau rk_gpr(a) == 0 atau u < 4 atau b[0] == 3 atau (b[1] != 0 dan b[1] != u) atau (b[0] == 1 dan b[3] != 0) maka kembali 0 akhir
        kembali rk_inti(kode, a[2], b, bitKanan(u, 3), 0)
    akhir
    jika bentuk == 9 maka
        // movbe
        jika n != 2 maka kembali 0 akhir
        penunjuk<angka64> r = a
        penunjuk<angka64> m = b
        jika a[0] == 2 maka
            r = b
            m = a
            kode += 1
        akhir
        jika rk_gpr(r) == 0 atau m[0] != 2 atau r[1] == 1 atau (m[1] != 0 dan m[1] != r[1]) maka kembali 0 akhir
        kembali rk_inti(kode, r[2], m, rk_w(r[1], r, r), 0)
    akhir
    jika bentuk == 10 maka
        // shld, shrd
        jika n != 3 atau rk_gpr(b) == 0 atau b[1] == 1 atau a[0] == 3 atau (u != 0 dan u != b[1]) atau (a[0] == 1 dan a[3] != 0) maka kembali 0 akhir
        w = rk_w(b[1], b, b)
        jika c[0] == 1 maka
            jika c[1] != 1 atau c[2] != 1 atau c[3] != 0 maka kembali 0 akhir
            kembali rk_inti(kode + 1, b[2], a, w, 0)
        akhir
        jika rk_i8(c) == 0 maka kembali 0 akhir
        rk_inti(kode, b[2], a, w, 1)
        kembali rk_byte(c[5])
    akhir
    jika bentuk == 11 atau bentuk == 12 maka
        // in al/ax/eax, dx atau angka; out sebaliknya
        jika n != 2 maka kembali 0 akhir
        penunjuk<angka64> r = a
        penunjuk<angka64> pintu = b
        jika bentuk == 12 maka
            r = b
            pintu = a
        akhir
        jika rk_gpr(r) == 0 atau r[2] != 0 atau r[1] == 8 maka kembali 0 akhir
        jika r[1] == 2 maka rk_byte(0x66) akhir
        jika r[1] != 1 maka kode += 1 akhir
        jika pintu[0] == 1 maka
            jika pintu[1] != 2 atau pintu[2] != 2 atau pintu[3] != 0 maka kembali 0 akhir
            kembali rk_byte(kode + 8)
        akhir
        jika rk_i8(pintu) == 0 maka kembali 0 akhir
        rk_byte(kode)
        kembali rk_byte(pintu[5])
    akhir
    // sisanya memakai xmm
    jika bentuk == 14 atau bentuk == 15 atau bentuk == 18 maka
        // xmm, xmm/memori; ukuran memorinya di nomor
        jika n != 2 atau rk_xmm(a) == 0 maka kembali 0 akhir
        jika b[0] == 1 maka
            jika b[3] != 1 atau bentuk == 18 maka kembali 0 akhir
        selain
            jika b[0] != 2 atau bentuk == 15 atau (b[1] != 0 dan b[1] != bitKiri(1, nomor)) maka kembali 0 akhir
        akhir
        kembali rk_inti(kode, a[2], b, 0, 0)
    akhir
    jika bentuk == 16 atau bentuk == 17 maka
        jika n != 2 maka kembali 0 akhir
        angka64 lebar = 16
        jika bentuk == 16 maka lebar = 8 akhir
        jika a[0] == 2 dan rk_xmm(b) == 1 dan (u == 0 atau u == lebar) maka
            jika bentuk == 16 maka kode += 1 akhir
            kembali rk_inti(kode, b[2], a, 0, 0)
        akhir
        jika bentuk == 17 atau rk_xmm(a) == 0 atau b[0] != 2 atau (b[1] != 0 dan b[1] != 8) maka kembali 0 akhir
        kembali rk_inti(kode, a[2], b, 0, 0)
    akhir
    jika bentuk == 19 maka
        jika n != 2 atau rk_gpr(a) == 0 atau u != 4 atau rk_xmm(b) == 0 maka kembali 0 akhir
        kembali rk_inti(kode, a[2], b, 0, 0)
    akhir
    jika bentuk == 20 atau bentuk == 21 maka
        // pextr/pinsr: xmm, register atau memori selebar 2^nomor, angka
        penunjuk<angka64> x = b
        penunjuk<angka64> g = a
        jika bentuk == 21 maka
            x = a
            g = b
        akhir
        angka64 lebar = bitKiri(1, nomor)
        angka64 lebar_r = 4
        jika nomor == 3 maka lebar_r = 8 akhir
        jika n != 3 atau rk_xmm(x) == 0 atau rk_i8(c) == 0 atau g[0] == 3 maka kembali 0 akhir
        jika g[0] == 1 dan (g[3] != 0 atau g[1] != lebar_r) maka kembali 0 akhir
        jika g[0] == 2 dan g[1] != 0 dan g[1] != lebar maka kembali 0 akhir
        jika bentuk == 20 dan nomor == 1 dan g[0] == 1 maka
            // pextrw ke register memakai kode lama
            rk_inti(0x660100C5, g[2], x, 0, 1)
        selain
            rk_inti(kode, x[2], g, bitKanan(nomor, 1) * bitAND(nomor, 1), 1)
        akhir
        kembali rk_byte(c[5])
    akhir
    jika bentuk == 22 maka
        jika n != 3 atau rk_xmm(a) == 0 atau rk_i8(c) == 0 atau b[0] == 3 atau (b[0] == 1 dan b[3] != 1) maka kembali 0 akhir
        jika b[0] == 2 dan b[1] != 0 dan b[1] != bitKiri(1, nomor) maka kembali 0 akhir
        rk_inti(kode, a[2], b, 0, 1)
        kembali rk_byte(c[5])
    akhir
    jika bentuk == 23 maka
        // cvtsi2ss
        jika n != 2 atau rk_xmm(a) == 0 atau b[0] == 3 atau (b[1] != 4 dan b[1] != 8) atau (b[0] == 1 dan b[3] != 0) maka kembali 0 akhir
        kembali rk_inti(kode, a[2], b, bitKanan(b[1], 3), 0)
    akhir
    jika bentuk == 24 maka
        jika n != 2 atau rk_gpr(a) == 0 atau u < 4 atau b[0] == 3 atau (b[0] == 1 dan b[3] != 1) atau (b[0] == 2 dan b[1] != 0 dan b[1] != 4) maka kembali 0 akhir
        kembali rk_inti(kode, a[2], b, bitKanan(u, 3), 0)
    akhir
    kembali 0
}

tak_aman fungsi rk_bmi(angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b, angka64 n) -> angka64 {
    // BMI: register umum dengan awalan VEX. kode seperti rk_avx; bentuk 0: r, r, r/m   1: r, r/m, r
    // 2: r, r/m dengan nomor di modrm   3: r, r/m, angka
    penunjuk<angka64> c = b + 8
    angka64 bentuk = bitAND(bitKanan(kode, 20), 15)
    angka64 u = a[1]
    angka64 v = 0
    angka64 reg = a[2]
    penunjuk<angka64> m = b
    jika rk_gpr(a) == 0 atau u < 4 maka kembali 0 akhir
    jika bentuk == 2 maka
        jika n != 2 maka kembali 0 akhir
        v = a[2]
        reg = bitKanan(kode, 24)
    selain
        jika n != 3 maka kembali 0 akhir
        jika bentuk < 2 maka
            penunjuk<angka64> r = b
            jika bentuk == 0 maka m = c selain r = c akhir
            jika rk_gpr(r) == 0 atau r[1] != u maka kembali 0 akhir
            v = r[2]
        selain
            jika rk_i8(c) == 0 maka kembali 0 akhir
        akhir
    akhir
    jika m[0] == 3 atau (m[0] == 1 dan (m[3] != 0 atau m[1] != u)) atau (m[0] == 2 dan m[1] != 0 dan m[1] != u) maka kembali 0 akhir
    angka64 awal = RK_kode + rk_awalan_memori(m)
    rk_inti(bitAND(kode, 255), reg, m, 1, bitKanan(bentuk + 1, 2))
    rk_vex(awal, bitAND(bitKanan(kode, 8), 15), (15 - v) * 8 + bitAND(bitKanan(kode, 12), 3) + bitAND(u, 8) * 16, m)
    jika bentuk == 3 maka rk_byte(c[5]) akhir
    kembali 1
}

tak_aman fungsi rk_awalan_memori(penunjuk<angka64> m) -> angka64 {
    // banyaknya byte yang ditulis rk_inti sebelum REX untuk operan ini
    angka64 h = 0
    jika m[0] == 2 maka
        jika m[7] == 1 maka h += 1 akhir
        jika RK_segmen != 0 maka h += 1 akhir
    akhir
    kembali h
}

tak_aman fungsi rk_vex(penunjuk<angka8> k, angka64 peta, angka64 isi_, penunjuk<angka64> m) {
    // instruksi di k sudah ditulis dengan REX tanpa peta; REX diganti awalan VEX 2 atau 3 byte.
    // m: operan memorinya, karena letak labelnya ikut bergeser
    angka64 rex = k[0]
    angka64 ujung = RK_kode - alamat(k)
    angka64 geser = 2
    jika bitAND(rex, 3) == 0 dan peta == 1 dan isi_ < 128 maka geser = 1 akhir
    angka64 i = ujung - 1
    selama i > 0 {
        k[i + geser] = k[i]
        i -= 1
    }
    angka64 atas = 128
    jika bitAND(rex, 4) != 0 maka atas = 0 akhir
    jika geser == 1 maka
        k[0] = 0xC5
        k[1] = angka8(atas + isi_)
    selain
        jika bitAND(rex, 2) == 0 maka atas += 64 akhir
        jika bitAND(rex, 1) == 0 maka atas += 32 akhir
        k[0] = 0xC4
        k[1] = angka8(atas + peta)
        k[2] = angka8(isi_)
    akhir
    RK_kode += geser
    jika m[0] == 2 dan m[6] != 0 maka
        penunjuk<angka64> t = RK_tambal - 32
        t[0] = t[0] + geser
    akhir
    kembali 0
}

tak_aman fungsi rk_pecahan(angka64 kelas, angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b, angka64 n) -> angka64 {
    // SSE dan x87
    angka64 xa = 0
    angka64 xb = 0
    jika a[0] == 1 dan a[3] == 1 maka xa = 1 akhir
    jika b[0] == 1 dan b[3] == 1 maka xb = 1 akhir
    jika kelas <= 31 maka
        jika n != 2 maka kembali 0 akhir
        jika kelas <= 28 maka
            angka64 lebar = 16
            jika kelas == 20 atau kelas == 23 atau kelas == 27 maka lebar = 8 akhir
            jika kelas == 21 atau kelas == 24 atau kelas == 28 maka lebar = 4 akhir
            jika a[0] == 3 atau b[0] == 3 maka kembali 0 akhir
            jika a[0] == 2 dan a[1] != 0 dan a[1] != lebar maka kembali 0 akhir
            jika b[0] == 2 dan b[1] != 0 dan b[1] != lebar maka kembali 0 akhir
            jika kelas >= 27 maka
                angka64 w = 0
                jika kelas == 27 maka w = 1 akhir
                jika xa == 1 dan xb == 1 maka
                    jika kelas == 28 maka kembali 0 akhir
                    kembali rk_inti(0xF301007E, a[2], b, 0, 0)
                akhir
                jika kelas == 27 dan xa == 1 dan b[0] == 2 maka kembali rk_inti(0xF301007E, a[2], b, 0, 0) akhir
                jika kelas == 27 dan xb == 1 dan a[0] == 2 maka kembali rk_inti(0x660100D6, b[2], a, 0, 0) akhir
                jika xa == 1 maka
                    jika b[0] == 1 dan (b[3] != 0 atau b[1] != lebar) maka kembali 0 akhir
                    kembali rk_inti(0x6601006E, a[2], b, w, 0)
                akhir
                jika xb == 0 atau (a[0] == 1 dan (a[3] != 0 atau a[1] != lebar)) maka kembali 0 akhir
                kembali rk_inti(0x6601007E, b[2], a, w, 0)
            akhir
            jika xa == 1 maka
                jika b[0] == 1 dan xb == 0 maka kembali 0 akhir
                kembali rk_inti(kode, a[2], b, 0, 0)
            akhir
            jika kelas < 23 atau a[0] != 2 atau xb == 0 maka kembali 0 akhir
            jika kelas == 26 maka kembali rk_inti(kode + 16, b[2], a, 0, 0) akhir
            kembali rk_inti(kode + 1, b[2], a, 0, 0)
        akhir
        jika kelas == 29 maka
            jika xa == 0 atau b[0] == 3 atau xb == 1 atau (b[1] != 8 dan b[1] != 4) maka kembali 0 akhir
            kembali rk_inti(kode, a[2], b, bitKanan(b[1], 3), 0)
        akhir
        jika rk_gpr(a) == 0 maka kembali 0 akhir
        jika kelas == 30 maka
            jika a[1] < 4 atau b[0] == 3 atau (b[0] == 1 dan xb == 0) atau (b[0] == 2 dan b[1] != 0 dan b[1] != 8) maka kembali 0 akhir
            kembali rk_inti(kode, a[2], b, bitKanan(a[1], 3), 0)
        akhir
        jika xb == 0 atau a[1] != 4 maka kembali 0 akhir
        kembali rk_inti(0x660100D7, a[2], b, 0, 0)
    akhir
    jika kelas == 35 maka
        jika n != 1 maka kembali 0 akhir
        jika a[0] == 1 maka
            jika a[3] != 2 maka kembali 0 akhir
            jika kode == 0 maka kembali rk_tulis(0xC0D9 + a[2] * 256, 2) akhir
            jika kode == 1 maka kembali rk_tulis(0xD8DD + a[2] * 256, 2) akhir
            kembali 0
        akhir
        jika a[0] != 2 maka kembali 0 akhir
        jika kode < 2 maka
            jika a[1] == 4 maka kembali rk_inti(0xD9, kode * 3, a, 0, 0) akhir
            jika a[1] == 8 maka kembali rk_inti(0xDD, kode * 3, a, 0, 0) akhir
            jika a[1] == 10 maka kembali rk_inti(0xDB, 5 + kode * 2, a, 0, 0) akhir
            kembali 0
        akhir
        jika a[1] == 2 maka kembali rk_inti(0xDF, (kode - 2) * 3, a, 0, 0) akhir
        jika a[1] == 4 maka kembali rk_inti(0xDB, (kode - 2) * 3, a, 0, 0) akhir
        jika a[1] == 8 maka kembali rk_inti(0xDF, 5 + (kode - 2) * 2, a, 0, 0) akhir
        kembali 0
    akhir
    jika kelas == 36 maka
        jika n != 1 atau a[0] != 2 atau (a[1] != 2 dan a[1] != 0) maka kembali 0 akhir
        kembali rk_inti(0xD9, kode, a, 0, 0)
    akhir
    jika kelas == 37 maka
        jika n != 1 atau rk_gpr(a) == 0 atau a[1] != 2 atau a[2] != 0 maka kembali 0 akhir
        kembali rk_tulis(0xE0DF, 2)
    akhir
    jika kelas == 40 dan n == 0 maka kembali rk_tulis(kode + 256, 2) akhir
    jika n != 2 atau a[0] != 1 atau b[0] != 1 atau a[3] != 2 atau b[3] != 2 maka kembali 0 akhir
    jika kelas == 38 dan b[2] == 0 maka kembali rk_tulis(kode + a[2] * 256, 2) akhir
    jika kelas == 39 dan b[2] == 0 dan bitAND(kode, 255) == 0xD8 maka
        // arah sebaliknya: pasangan fsub/fsubr dan fdiv/fdivr bertukar kode
        jika kode >= 0xE000 maka kode = bitXOR(kode, 0x800) akhir
        kembali rk_tulis(kode + 4 + a[2] * 256, 2)
    akhir
    jika kelas == 39 dan a[2] == 0 maka kembali rk_tulis(kode + b[2] * 256, 2) akhir
    kembali 0
}

// data

tak_aman fungsi rk_tulis_data(angka64 v, angka64 n) -> angka64 {
    penunjuk<angka8> k = RK_data
    angka64 i = 0
    selama i < n {
        k[i] = angka8(v)
        v = bitKanan(v, 8)
        i += 1
    }
    RK_data += n
    kembali 1
}

tak_aman fungsi rk_isi_data(angka64 p0, angka64 ukuran) -> angka64 {
    // daftar sesudah db/dw/dd/dq; alamat sesudahnya, atau 0
    penunjuk<angka8> p = p0
    selama 1 == 1 {
        selama p[0] == 32 { p = p + 1 }
        angka64 kutip = p[0]
        jika (kutip == 39 atau kutip == 34) dan ukuran == 1 maka
            penunjuk<angka8> d = RK_data
            angka64 i = 1
            selama p[i] != kutip {
                jika p[i] == 10 maka kembali 0 akhir
                d[i - 1] = p[i]
                i += 1
            }
            RK_data += i - 1
            p = p + i + 1
        selain
            angka64 q = rk_hitungan(alamat(p))
            jika q == 0 maka kembali 0 akhir
            p = q
            jika RK_simbol != 0 maka
                jika ukuran != 8 maka kembali 0 akhir
                jika RK_di_kode == 1 maka rk_catat(RK_simbol, RK_nilai, 2, RK_data - RK_kode0) selain rk_catat(RK_simbol, RK_nilai, 4, RK_data - RK_data0) akhir
                RK_nilai = 0
            akhir
            jika ukuran != 8 dan rk_muat(RK_nilai, ukuran) == 0 maka kembali 0 akhir
            rk_tulis_data(RK_nilai, ukuran)
        akhir
        selama p[0] == 32 { p = p + 1 }
        jika p[0] != 44 maka kembali alamat(p) akhir
        p = p + 1
    }
    kembali 0
}

tak_aman fungsi rk_arahan(angka64 kelas, angka64 kode, angka64 p0) -> angka64 {
    // section, align, db, resq, dan sejenisnya; alamat sesudahnya, atau 0
    penunjuk<angka8> p = p0
    jika kelas == 52 maka
        jika RK_bagian == 1 dan A6 == 0 maka
            // instruksi yang belum dikenal perakit ini: byte ditulis langsung ke kode
            angka64 simpan = RK_data
            RK_data = RK_kode
            RK_di_kode = 1
            angka64 sesudah = rk_isi_data(p0, kode)
            RK_di_kode = 0
            RK_kode = RK_data
            RK_data = simpan
            kembali sesudah
        akhir
        jika RK_bagian != 2 maka kembali 0 akhir
        kembali rk_isi_data(p0, kode)
    akhir
    jika kelas == 50 maka
        selama p[0] == 32 { p = p + 1 }
        jika p[0] != 46 maka kembali 0 akhir
        jika p[1] == 116 dan p[2] == 101 maka RK_bagian = 1 akhir
        jika p[1] == 100 dan p[2] == 97 maka RK_bagian = 2 akhir
        jika p[1] == 98 dan p[2] == 115 maka RK_bagian = 3 akhir
        selama p[0] != 10 dan p[0] != 0 { p = p + 1 }
        kembali alamat(p)
    akhir
    jika kelas == 51 dan kode == 2 maka
        // extern nama atau extern nama:weak
        jika RK_objek == 0 maka kembali 0 akhir
        selama p[0] == 32 { p = p + 1 }
        angka64 ql = rk_baca_kata(alamat(p))
        penunjuk<angka64> el = RK_kata
        jika ql == 0 atau el[4] != 0 maka kembali 0 akhir
        p = ql
        el[4] = 9
        el[5] = 0
        jika p[0] == 58 maka
            jika rk_kata_sama(p, ":weak") == 0 maka kembali 0 akhir
            el[5] = 1
            p = p + 5
        akhir
        // tiga simbol pertama bagian kode, data, dan bss
        RK_luar += 1
        el[6] = RK_luar + 3
        kembali alamat(p)
    akhir
    jika kelas == 51 dan kode == 1 maka
        selama p[0] == 32 { p = p + 1 }
        jika rk_kata_sama(p, "rel") == 0 maka kembali 0 akhir
        RK_nisbi = 1
    akhir
    jika kelas == 51 maka
        selama p[0] != 10 dan p[0] != 0 { p = p + 1 }
        kembali alamat(p)
    akhir
    angka64 q = rk_hitungan(p0)
    jika q == 0 atau RK_simbol != 0 atau RK_nilai < 0 maka kembali 0 akhir
    angka64 v = RK_nilai
    jika kelas == 56 atau kelas == 57 maka
        jika A6 == 0 atau RK_bagian != 1 maka kembali 0 akhir
        jika kelas == 56 maka A6_urut = v selain a6_w(v) akhir
        kembali q
    akhir
    jika kelas == 55 maka
        jika RK_bagian != 3 maka kembali 0 akhir
        RK_bss += v * kode
        kembali q
    akhir
    jika v != 1 dan v != 2 dan v != 4 dan v != 8 dan v != 16 dan v != 32 dan v != 64 maka kembali 0 akhir
    jika kelas == 54 maka
        jika RK_bagian != 3 maka kembali 0 akhir
        jika v > 16 maka kembali 0 akhir
        RK_bss = bitAND(RK_bss + v - 1, 0 - v)
        kembali q
    akhir
    jika v > 16 atau RK_bagian == 3 maka kembali 0 akhir
    jika RK_bagian == 1 maka
        rk_catat_lompat(v, 32)
        kembali q
    akhir
    rk_ganjal(RK_data, bitAND(0 - (RK_data - RK_data0), v - 1))
    RK_data = RK_data0 + bitAND(RK_data - RK_data0 + v - 1, 0 - v)
    kembali q
}

tak_aman fungsi rk_ganjal(penunjuk<angka8> k, angka64 n) {
    // n byte yang tidak melakukan apa-apa, instruksi sepanjang mungkin
    selama n > 0 {
        angka64 m = n
        jika m > 8 maka m = 8 akhir
        angka64 i = 0
        selama i < m {
            k[i] = 0
            i += 1
        }
        i = 0
        jika m == 2 atau m == 6 maka
            k[0] = 0x66
            i = 1
        akhir
        jika m <= 2 maka
            k[i] = 0x90
        selain
            k[i] = 0x0F
            k[i + 1] = 0x1F
            jika m == 4 maka k[2] = 0x40 akhir
            jika m == 5 atau m == 6 maka k[i + 2] = 0x44 akhir
            jika m == 7 maka k[2] = 0x80 akhir
            jika m == 8 maka k[2] = 0x84 akhir
        akhir
        k = k + m
        n -= m
    }
    kembali 0
}

// membaca baris demi baris

tak_aman fungsi rk_lewati_baris(penunjuk<angka8> p) -> angka64 {
    selama p[0] != 10 dan p[0] != 0 { p = p + 1 }
    jika p[0] == 10 maka p = p + 1 akhir
    kembali alamat(p)
}

tak_aman fungsi rk_kata_sama(penunjuk<angka8> p, teks kata) -> angka64 {
    // panjang kata bila p diawali kata itu, atau 0
    penunjuk<angka8> k = alamat(kata)
    angka64 i = 0
    selama k[i] != 0 {
        jika k[i] != p[i] maka kembali 0 akhir
        i += 1
    }
    jika p[i] > 32 maka kembali 0 akhir
    kembali i
}

tak_aman fungsi rk_cari_akhir(penunjuk<angka8> p, angka64 selain_juga) -> angka64 {
    // lewati sampai sesudah %endif (atau %else bila selain_juga) pasangannya; 0 bila tidak ada
    angka64 dalam_ = 0
    selama p[0] != 0 {
        penunjuk<angka8> q = p
        selama q[0] == 32 { q = q + 1 }
        jika q[0] == 37 maka
            jika q[1] == 105 dan q[2] == 102 maka dalam_ += 1 akhir
            jika rk_kata_sama(q, "%endif") > 0 maka
                jika dalam_ == 0 maka kembali rk_lewati_baris(q) akhir
                dalam_ -= 1
            akhir
            jika selain_juga == 1 dan dalam_ == 0 maka
                jika rk_kata_sama(q, "%else") > 0 maka kembali rk_lewati_baris(q) akhir
            akhir
        akhir
        p = rk_lewati_baris(q)
    }
    kembali 0
}

tak_aman fungsi rk_persen(penunjuk<angka8> p, angka64 m1, angka64 m2) -> angka64 {
    // baris %...; alamat baris berikutnya, atau 0
    angka64 n = rk_kata_sama(p, "%if")
    jika n > 0 maka
        p = p + n
        selama p[0] == 32 { p = p + 1 }
        jika p[0] != 37 atau p[2] > 32 maka kembali 0 akhir
        angka64 v = m1
        jika p[1] == 50 maka v = m2 akhir
        jika p[1] != 49 dan p[1] != 50 maka kembali 0 akhir
        jika v != 0 maka kembali rk_lewati_baris(p) akhir
        kembali rk_cari_akhir(rk_lewati_baris(p), 1)
    akhir
    jika rk_kata_sama(p, "%else") > 0 maka kembali rk_cari_akhir(rk_lewati_baris(p), 0) akhir
    jika rk_kata_sama(p, "%endif") > 0 maka kembali rk_lewati_baris(p) akhir
    jika rk_kata_sama(p, "%use") > 0 maka kembali rk_lewati_baris(p) akhir
    // %ifdef ADA_C: benar bila programnya memanggil C
    jika rk_kata_sama(p, "%ifdef") > 0 maka
        jika rk_kata_sama(p + 7, "ADA_C") == 0 maka kembali 0 akhir
        jika RK_objek == 1 maka kembali rk_lewati_baris(p) akhir
        kembali rk_cari_akhir(rk_lewati_baris(p), 1)
    akhir
    n = rk_kata_sama(p, "%define")
    jika n > 0 maka
        p = p + n
        selama p[0] == 32 { p = p + 1 }
        angka64 q = rk_baca_kata(alamat(p))
        jika q == 0 maka kembali 0 akhir
        penunjuk<angka64> d = RK_kata
        jika d[4] != 0 maka kembali 0 akhir
        penunjuk<angka8> isi_ = q
        jika rk_kosong(isi_) == 1 maka
            d[4] = 4
            d[5] = 1
            kembali rk_akhir_baris(isi_)
        akhir
        q = rk_hitungan(q)
        jika q == 0 atau RK_simbol != 0 maka kembali 0 akhir
        d[4] = 4
        d[5] = RK_nilai
        kembali rk_akhir_baris(q)
    akhir
    n = rk_kata_sama(p, "%macro")
    jika n > 0 maka
        p = p + n
        selama p[0] == 32 { p = p + 1 }
        angka64 q = rk_baca_kata(alamat(p))
        jika q == 0 maka kembali 0 akhir
        penunjuk<angka64> m = RK_kata
        jika m[4] != 0 maka kembali 0 akhir
        p = q
        selama p[0] == 32 { p = p + 1 }
        jika p[0] < 48 atau p[0] > 50 maka kembali 0 akhir
        m[4] = 7
        m[6] = p[0] - 48
        p = rk_lewati_baris(p)
        m[5] = alamat(p)
        selama p[0] != 0 {
            jika rk_kata_sama(p, "%endmacro") > 0 maka kembali rk_lewati_baris(p) akhir
            p = rk_lewati_baris(p)
        }
    akhir
    kembali 0
}

tak_aman fungsi rk_akhir_baris(penunjuk<angka8> p) -> angka64 {
    // pastikan sisa baris hanya komentar; alamat baris berikutnya, atau 0
    selama p[0] == 32 { p = p + 1 }
    angka64 c = p[0]
    jika c == 10 maka kembali alamat(p) + 1 akhir
    jika c == 0 maka kembali alamat(p) akhir
    jika c != 59 maka kembali 0 akhir
    selama p[0] != 10 dan p[0] != 0 { p = p + 1 }
    // \ di ujung komentar menyambung baris berikutnya di nasm
    penunjuk<angka8> q = p - 1
    jika q[0] == 92 maka kembali 0 akhir
    jika p[0] == 10 maka p = p + 1 akhir
    kembali alamat(p)
}

tak_aman fungsi rk_pasang_label(penunjuk<angka64> e_, angka64 biasa) -> angka64 {
    jika e_[4] != 0 maka kembali 0 akhir
    e_[4] = RK_bagian
    jika RK_bagian == 1 maka
        A6_bendera = 0
        e_[5] = RK_kode - RK_kode0
        e_[6] = (RK_lompat - RK_lompat0) / 32
    selain
        jika RK_bagian == 2 maka
            e_[5] = RK_data - RK_data0
        selain
            jika RK_bagian != 3 maka kembali 0 akhir
            e_[5] = RK_bss
        akhir
    akhir
    jika biasa == 1 maka RK_induk = alamat(e_) akhir
    kembali 1
}

tak_aman fungsi rk_blok(angka64 mulai, angka64 m1, angka64 m2, angka64 makro) -> angka64 {
    // rakit sampai akhir teks (atau %endmacro). 0 bila selesai, atau alamat baris yang tidak dikenal
    penunjuk<angka8> p = mulai
    penunjuk<angka64> o = RK_op
    selama 1 == 1 {
        penunjuk<angka8> baris = p
        selama p[0] == 32 { p = p + 1 }
        angka64 c = p[0]
        jika c == 10 maka
            p = p + 1
            lewati
        akhir
        jika c == 0 maka kembali 0 akhir
        jika c == 59 maka
            p = rk_akhir_baris(p)
            jika alamat(p) == 0 maka kembali alamat(baris) akhir
            lewati
        akhir
        jika c == 37 dan p[1] != 37 maka
            jika makro == 1 maka
                jika rk_kata_sama(p, "%endmacro") > 0 maka kembali 0 akhir
            akhir
            p = rk_persen(p, m1, m2)
            jika alamat(p) == 0 maka kembali alamat(baris) akhir
            lewati
        akhir
        angka64 q = rk_baca_kata(alamat(p))
        jika q == 0 maka kembali alamat(baris) akhir
        penunjuk<angka64> e_ = RK_kata
        p = q
        jika p[0] == 58 maka
            angka64 biasa = 1
            jika c == 37 atau c == 46 maka biasa = 0 akhir
            jika rk_pasang_label(e_, biasa) == 0 maka kembali alamat(baris) akhir
            p = p + 1
            selama p[0] == 32 { p = p + 1 }
            c = p[0]
            jika c == 10 maka
                p = p + 1
                lewati
            akhir
            jika c == 59 atau c == 0 maka
                jika A6 == 1 maka a6_petunjuk(p) akhir
                p = rk_akhir_baris(p)
                jika alamat(p) == 0 maka kembali alamat(baris) akhir
                lewati
            akhir
            q = rk_baca_kata(alamat(p))
            jika q == 0 maka kembali alamat(baris) akhir
            e_ = RK_kata
            p = q
        akhir
        jika e_[4] != 6 maka
            jika e_[4] != 7 maka kembali alamat(baris) akhir
            // makro dengan 0 sampai 2 angka
            angka64 a1 = 0
            angka64 a2 = 0
            jika e_[6] > 0 maka
                p = rk_hitungan(alamat(p))
                jika alamat(p) == 0 maka kembali alamat(baris) akhir
                a1 = RK_nilai
            akhir
            jika e_[6] > 1 maka
                jika p[0] != 44 maka kembali alamat(baris) akhir
                p = rk_hitungan(alamat(p) + 1)
                jika alamat(p) == 0 maka kembali alamat(baris) akhir
                a2 = RK_nilai
            akhir
            p = rk_akhir_baris(p)
            jika alamat(p) == 0 maka kembali alamat(baris) akhir
            angka64 luar = RK_lingkup
            RK_hitung += 1
            RK_lingkup = RK_hitung
            jika rk_blok(e_[5], a1, a2, 1) != 0 maka kembali alamat(baris) akhir
            RK_lingkup = luar
            lewati
        akhir
        angka64 kelas = bitKanan(e_[5], 32)
        angka64 kode = bitAND(e_[5], 0xFFFFFFFF)
        angka64 dikunci = 0
        angka64 awalan = 0
        RK_segmen = 0
        jika kelas == 34 maka
            // rep: awalan untuk instruksi teks sesudahnya. lock: untuk hitungan yang tujuannya memori
            angka64 kunci = kode
            selama p[0] == 32 { p = p + 1 }
            q = rk_baca_kata(alamat(p))
            jika q == 0 maka kembali alamat(baris) akhir
            e_ = RK_kata
            p = q
            kelas = bitKanan(e_[5], 32)
            kode = bitAND(e_[5], 0xFFFFFFFF)
            jika e_[4] != 6 maka kembali alamat(baris) akhir
            jika kunci == 1 maka
                // cmpxchg, cmpxchg8b/16b, bts, btr, btc, not, neg, dan xchg juga boleh, selain di ARM64
                angka64 boleh = 0
                jika kelas == 44 atau kelas == 7 atau (kelas == 1 dan kode != 7) maka boleh = 1 akhir
                jika A6 == 0 maka
                    jika kelas == 41 atau (kelas == 15 dan kode != 4) atau (kelas == 5 dan kode <= 3) maka boleh = 1 akhir
                    jika kelas == 60 dan (bitAND(kode, 0xFFFF) == 0x06B0 atau bitAND(kode, 0xFFFF) == 0x01C7) maka boleh = 1 akhir
                akhir
                jika boleh == 0 maka kembali alamat(baris) akhir
                jika A6 == 0 maka rk_byte(0xF0) akhir
                dikunci = 1
                awalan = 1
            selain
                // movsd dan cmpsd tanpa operan adalah instruksi teks
                jika kelas == 23 atau (kelas == 60 dan kode == 0xF23116C2) maka
                    jika rk_kosong(p) == 0 maka kembali alamat(baris) akhir
                    jika kelas == 23 maka kode = 0xA5 selain kode = 0xA7 akhir
                    kelas = 63
                akhir
                jika kelas != 33 dan kelas != 63 maka kembali alamat(baris) akhir
                jika kunci == 3 maka
                    jika A6 == 1 maka kembali alamat(baris) akhir
                    rk_byte(0xF2)
                selain
                    jika A6 == 0 maka rk_byte(0xF3) akhir
                akhir
                awalan = 2
            akhir
        akhir
        jika (kelas == 23 atau (kelas == 60 dan kode == 0xF23116C2)) dan awalan == 0 maka
            jika rk_kosong(p) == 1 maka
                jika kelas == 23 maka kode = 0xA5 selain kode = 0xA7 akhir
                kelas = 63
            akhir
        akhir
        jika A6 == 1 dan kelas >= 60 maka kembali alamat(baris) akhir
        jika (kelas >= 20 dan kelas <= 31) atau kelas == 47 atau kelas == 48 maka
            jika bitAND(kode, 0x80000) != 0 maka
                kode -= 0x80000
                // ARM64 punya padanan untuk geseran, dan untuk SSE2 bilangan bulat; sisanya ditolak di a6_bulat
                jika A6 == 1 dan kelas != 48 dan (kelas != 22 atau bitAND(kode, 0xFF070000) != 0x66010000) maka kembali alamat(baris) akhir
            akhir
        akhir
        jika kelas >= 50 dan kelas < 60 maka
            p = rk_arahan(kelas, kode, alamat(p))
            jika alamat(p) == 0 maka kembali alamat(baris) akhir
            p = rk_akhir_baris(p)
            jika alamat(p) == 0 maka kembali alamat(baris) akhir
            lewati
        akhir
        jika RK_bagian != 1 maka kembali alamat(baris) akhir
        jika kelas == 32 dan kode == 0xC3 dan A6 == 0 dan rk_kosong(p) == 0 maka
            // ret n
            p = rk_hitungan(alamat(p))
            jika alamat(p) == 0 atau RK_simbol != 0 atau RK_nilai < 0 atau RK_nilai > 65535 maka kembali alamat(baris) akhir
            rk_byte(0xC2)
            rk_tulis(RK_nilai, 2)
            kode = 0
        akhir
        jika A6 == 0 dan (kelas == 32 atau kelas == 33 atau kelas == 63) maka
            selama kode > 0 {
                rk_byte(kode)
                kode = bitKanan(kode, 8)
            }
            p = rk_akhir_baris(p)
            jika alamat(p) == 0 maka kembali alamat(baris) akhir
            lewati
        akhir
        // operan dipisah koma
        angka64 n = 0
        o[0] = 0
        o[8] = 0
        o[16] = 0
        selama p[0] == 32 { p = p + 1 }
        jika p[0] != 10 dan p[0] != 59 dan p[0] != 0 maka
            selama 1 == 1 {
                jika n == 4 maka kembali alamat(baris) akhir
                p = rk_operan(alamat(p), o + n * 8)
                jika alamat(p) == 0 maka kembali alamat(baris) akhir
                n += 1
                selama p[0] == 32 { p = p + 1 }
                jika p[0] != 44 maka hentikan akhir
                p = p + 1
            }
        akhir
        jika dikunci == 1 dan o[0] != 2 maka kembali alamat(baris) akhir
        angka64 jadi = 0
        jika n == 4 dan kelas != 45 maka kembali alamat(baris) akhir
        jika kelas == 11 dan n == 1 dan o[0] == 4 maka
            // jmp $
            jika A6 == 1 maka a6_w(0x14000000) selain rk_tulis(0xFEEB, 2) akhir
            p = rk_akhir_baris(p)
            jika alamat(p) == 0 maka kembali alamat(baris) akhir
            lewati
        akhir
        jika o[0] == 4 atau o[8] == 4 atau (A6 == 1 dan kelas == 32 dan n > 0) maka kembali alamat(baris) akhir
        jika A6 == 1 maka
            jadi = a6_baris(kelas, kode, o, n, awalan, alamat(p))
            jika jadi == 0 maka kembali alamat(baris) akhir
            p = rk_akhir_baris(p)
            jika alamat(p) == 0 maka kembali alamat(baris) akhir
            lewati
        akhir
        angka64 khusus = 0
        jika kelas == 2 atau kelas == 8 atau kelas == 9 maka
            jika (o[0] == 1 dan o[3] >= 5) atau (n == 2 dan o[8] == 1 dan o[11] >= 5) maka khusus = 1 akhir
        akhir
        jika kelas >= 60 maka khusus = kelas akhir
        jika khusus == 1 maka jadi = rk_istimewa(kelas, o, o + 8, n) akhir
        jika khusus == 60 maka jadi = rk_umum(kode, o, o + 8, n) akhir
        jika khusus == 61 maka jadi = rk_bmi(kode, o, o + 8, n) akhir
        jika khusus == 0 dan kelas <= 3 maka jadi = rk_dua(kelas, kode, o, o + 8, n) akhir
        jika khusus == 0 dan kelas > 3 maka
            jika kelas == 45 maka
                jadi = rk_avx(kode, o, o + 8, n)
            selain
                jika kelas <= 19 atau kelas >= 41 maka
                    jadi = rk_lain(kelas, kode, o, o + 8, n)
                selain
                    jadi = rk_pecahan(kelas, kode, o, o + 8, n)
                akhir
            akhir
        akhir
        jika jadi == 0 maka kembali alamat(baris) akhir
        p = rk_akhir_baris(p)
        jika alamat(p) == 0 maka kembali alamat(baris) akhir
    }
    kembali 0
}

// menyusun hasil akhir

tak_aman fungsi rk_tak_ada(penunjuk<angka64> e_) -> angka64 {
    penunjuk<angka8> p = e_[1]
    RK_baris_gagal = bungkusTeks(p, e_[2])
    kembali 0
}

tak_aman fungsi rk_ringkas() -> angka64 {
    // panjang akhir setiap lompatan. Mulai dari paling pendek, dipanjangkan bila tidak sampai.
    // Isi ke-0 tiap catatan diganti jumlah byte tambahan sebelum catatan itu
    penunjuk<angka64> t = RK_lompat0
    angka64 n = (RK_lompat - RK_lompat0) / 32
    // salinan posisi asli diperlukan sampai akhir, jadi geseran ditaruh di larik sendiri
    penunjuk<angka64> geser = RK_lompat
    angka64 berubah = 1
    selama berubah == 1 {
        berubah = 0
        angka64 g = 0
        angka64 i = 0
        penunjuk<angka64> r = t
        selama i < n {
            geser[i] = g
            jika r[2] == 32 maka
                g += bitAND(0 - (r[0] + g), r[1] - 1)
            selain
                g += r[3]
            akhir
            r = r + 4
            i += 1
        }
        geser[n] = g
        i = 0
        r = t
        selama i < n {
            jika r[3] == 2 dan r[2] != 32 maka
                penunjuk<angka64> e_ = r[1]
                jika e_[4] != 1 maka kembali rk_tak_ada(alamat(e_)) akhir
                angka64 jauh = e_[5] + geser[e_[6]] - (r[0] + geser[i] + 2)
                jika jauh < 0 - 128 atau jauh > 127 maka
                    // loop dan jrcxz tidak punya bentuk panjang
                    jika r[2] >= 0xE0 maka kembali rk_tak_ada(alamat(e_)) akhir
                    r[3] = 6
                    jika r[2] == 16 maka r[3] = 5 akhir
                    berubah = 1
                akhir
            akhir
            r = r + 4
            i += 1
        }
    }
    kembali 1
}

tak_aman fungsi rk_alamat_simbol(penunjuk<angka64> e_, angka64 dasar_data, angka64 dasar_bss) -> angka64 {
    penunjuk<angka64> geser = RK_lompat
    jika e_[4] == 1 maka kembali 0x4000F0 + e_[5] + geser[e_[6]] akhir
    jika e_[4] == 2 maka kembali dasar_data + e_[5] akhir
    jika e_[4] == 3 maka kembali dasar_bss + e_[5] akhir
    kembali 0 - 1
}

tak_aman fungsi rk_susun(penunjuk<angka8> k, angka64 dasar_data, angka64 dasar_bss, angka64 berkas_data) -> angka64 {
    // salin kode ke k + 240 sambil menulis lompatan, lalu isi alamat-alamatnya
    penunjuk<angka64> geser = RK_lompat
    penunjuk<angka64> r = RK_lompat0
    angka64 n = (RK_lompat - RK_lompat0) / 32
    angka64 dari_ = RK_kode0
    penunjuk<angka8> ke = k + 240
    angka64 i = 0
    selama i <= n {
        angka64 sampai = RK_kode
        jika i < n maka sampai = RK_kode0 + r[0] akhir
        rk_salin(alamat(ke), dari_, sampai - dari_)
        ke = ke + (sampai - dari_)
        dari_ = sampai
        jika i < n maka
            jika r[2] == 32 maka
                angka64 ganjal = geser[i + 1] - geser[i]
                rk_ganjal(ke, ganjal)
                ke = ke + ganjal
            selain
                penunjuk<angka64> e_ = r[1]
                angka64 jauh = e_[5] + geser[e_[6]] - (alamat(ke) - alamat(k) - 240 + r[3])
                angka64 m = 1
                jika r[2] == 16 maka
                    ke[0] = 0xE9
                    jika r[3] == 2 maka ke[0] = 0xEB akhir
                selain
                    jika r[3] == 2 maka
                        ke[0] = angka8(0x70 + r[2])
                        jika r[2] >= 0xE0 maka ke[0] = angka8(r[2]) akhir
                    selain
                        ke[0] = 15
                        ke[1] = angka8(0x80 + r[2])
                        m = 2
                    akhir
                akhir
                selama m < r[3] {
                    ke[m] = angka8(jauh)
                    jauh = bitKanan(jauh, 8)
                    m += 1
                }
                ke = ke + r[3]
            akhir
        akhir
        r = r + 4
        i += 1
    }
    // tambalan urut menurut posisi, jadi cukup satu penunjuk ke catatan lompatan
    penunjuk<angka64> t = RK_tambal0
    r = RK_lompat0
    i = 0
    selama alamat(t) < RK_tambal {
        penunjuk<angka64> es_ = t[1]
        angka64 v = rk_alamat_simbol(es_, dasar_data, dasar_bss)
        jika v == 0 - 1 dan es_[4] != 9 maka kembali rk_tak_ada(es_) akhir
        v += t[2]
        // di berkas objek, alamat yang baru diketahui ld dicatat sebagai relokasi dan diisi nol
        angka64 dicatat = 0
        jika RK_objek == 1 dan (t[3] != 1 atau es_[4] != 1) maka dicatat = 1 akhir
        penunjuk<angka8> di_ = k
        angka64 lebar = 8
        jika t[3] == 4 maka
            di_ = k + berkas_data + t[0]
            jika dicatat == 1 maka
                RK_rela_data = rk_rela(RK_rela_data, t, t[0])
                v = 0
            akhir
        selain
            selama i < n dan r[0] <= t[0] {
                i += 1
                r = r + 4
            }
            angka64 pos = t[0] + geser[i]
            di_ = k + 240 + pos
            jika t[3] == 1 maka v -= 0x4000F0 + pos akhir
            jika t[3] != 2 maka lebar = 4 akhir
            jika dicatat == 1 maka
                RK_rela_kode = rk_rela(RK_rela_kode, t, pos)
                v = 0
            akhir
        akhir
        angka64 b = 0
        selama b < lebar {
            di_[b] = angka8(v)
            v = bitKanan(v, 8)
            b += 1
        }
        t = t + 4
    }
    kembali 1
}

tak_aman fungsi rk_rela(penunjuk<angka64> r, penunjuk<angka64> t, angka64 pos) -> angka64 {
    // satu relokasi: letak, simbol * 2^32 + jenis, tambahan. Alamat isi berikutnya
    penunjuk<angka64> e_ = t[1]
    penunjuk<angka64> geser = RK_lompat
    angka64 simbol = e_[4]
    angka64 tambahan = t[2]
    jika simbol == 9 maka
        simbol = e_[6]
    selain
        // nama di program ini dicatat sebagai jarak dari awal bagiannya
        tambahan += e_[5]
        jika simbol == 1 maka tambahan += geser[e_[6]] akhir
    akhir
    // R_X86_64_PC32, _64, _32S, _GOTPCREL
    angka64 jenis = 1
    jika t[3] == 1 maka jenis = 2 akhir
    jika t[3] == 3 maka jenis = 11 akhir
    jika t[3] == 9 maka jenis = 9 akhir
    r[0] = pos
    r[1] = simbol * 4294967296 + jenis
    r[2] = tambahan
    kembali alamat(r) + 24
}

tak_aman fungsi rk_teks_ke(penunjuk<angka8> ke, penunjuk<angka8> dari_, angka64 n) -> angka64 {
    // salin n byte lalu nol; alamat sesudahnya
    angka64 i = 0
    selama i < n {
        ke[i] = dari_[i]
        i += 1
    }
    ke[n] = 0
    kembali alamat(ke) + n + 1
}

tak_aman fungsi rk_bagian_elf(penunjuk<angka64> b, angka64 nama_jenis, angka64 bendera, angka64 letak, angka64 besar, angka64 taut) {
    // satu kepala bagian 64 byte. nama_jenis: nama + jenis * 2^32; taut: link + info * 2^32
    b[0] = nama_jenis
    b[1] = bendera
    b[2] = 0
    b[3] = letak
    b[4] = besar
    b[5] = taut
    b[6] = 16
    b[7] = 0
    kembali 0
}

tak_aman fungsi rk_berkas_objek(penunjuk<angka8> k, angka64 n_kode, angka64 n_data, angka64 f_data, angka64 rela0, angka64 rela1) -> angka64 {
    // lengkapi berkas objek ELF di k: kode di 240 dan data di f_data sudah tersusun, relokasi data mulai di
    // rela0 dan relokasi kode mulai di rela1. Hasilnya besar berkasnya
    angka64 dasar = alamat(k)
    // simbol: kosong, tiga bagian, nama extern menurut urutannya, _start
    penunjuk<angka64> sim = RK_rela_kode
    angka64 n_sim = RK_luar + 5
    angka64 i = 0
    selama i < n_sim * 3 {
        sim[i] = 0
        i += 1
    }
    i = 1
    selama i < 4 {
        // STT_SECTION
        sim[i * 3] = 3 * 4294967296 + i * 0x1000000000000
        i += 1
    }
    angka64 nama0 = alamat(sim) + n_sim * 24
    penunjuk<angka8> kosong_ = nama0
    kosong_[0] = 0
    angka64 nama = nama0 + 1
    i = 0
    selama i <= RK_topeng {
        penunjuk<angka64> e_ = RK_tab + i * 64
        jika e_[0] != 0 dan e_[4] == 9 maka
            // STB_GLOBAL atau STB_WEAK
            angka64 ke_ = e_[6] * 3
            sim[ke_] = nama - nama0 + (16 + e_[5] * 16) * 4294967296
            nama = rk_teks_ke(nama, e_[1], e_[2])
        akhir
        i += 1
    }
    penunjuk<angka64> m = rk_label_mulai()
    penunjuk<angka64> geser = RK_lompat
    sim[n_sim * 3 - 3] = nama - nama0 + 16 * 4294967296 + 0x1000000000000
    sim[n_sim * 3 - 2] = m[5] + geser[m[6]]
    penunjuk<angka8> tm = alamat("_start")
    nama = rk_teks_ke(nama, tm, 6)
    angka64 bag = nama
    penunjuk<angka8> tb = alamat("|.text|.data|.bss|.rela.text|.rela.data|.symtab|.strtab|.shstrtab|.note.GNU-stack|")
    nama = rk_teks_ke(nama, tb, 82)
    penunjuk<angka8> pb = bag
    i = 0
    selama i < 82 {
        jika pb[i] == 124 maka pb[i] = 0 akhir
        i += 1
    }
    angka64 kepala = bitAND(nama - dasar + 15, 0 - 16)
    penunjuk<angka64> b = dasar + kepala
    angka64 s = 4294967296
    i = 0
    selama i < 8 {
        b[i] = 0
        i += 1
    }
    // jenis: 1 isi program, 2 simbol, 3 teks, 4 relokasi, 8 tanpa isi di berkas
    rk_bagian_elf(b + 8, 1 + s, 6, 240, n_kode, 0)
    rk_bagian_elf(b + 16, 7 + s, 3, f_data, n_data, 0)
    rk_bagian_elf(b + 24, 13 + 8 * s, 3, f_data + n_data, RK_bss, 0)
    rk_bagian_elf(b + 32, 18 + 4 * s, 64, rela1 - dasar, RK_rela_kode - rela1, 6 + s)
    rk_bagian_elf(b + 40, 29 + 4 * s, 64, rela0 - dasar, rela1 - rela0, 6 + 2 * s)
    rk_bagian_elf(b + 48, 40 + 2 * s, 0, alamat(sim) - dasar, n_sim * 24, 7 + 4 * s)
    rk_bagian_elf(b + 56, 48 + 3 * s, 0, nama0 - dasar, bag - nama0, 0)
    rk_bagian_elf(b + 64, 56 + 3 * s, 0, bag - dasar, 82, 0)
    rk_bagian_elf(b + 72, 66 + s, 0, kepala, 0, 0)
    i = 4
    selama i < 9 {
        b[i * 8 + 6] = 8
        jika i < 7 maka b[i * 8 + 7] = 24 selain b[i * 8 + 6] = 1 akhir
        i += 1
    }
    penunjuk<angka64> q = dasar
    q[0] = 0x00010102464C457F
    q[1] = 0
    q[2] = 0x00000001003E0001
    q[3] = 0
    q[4] = 0
    q[5] = kepala
    q[6] = 0x0000004000000000
    q[7] = 0x0008000A00400000
    kembali kepala + 640
}

tak_aman fungsi rk_salin(angka64 ke, angka64 dari_, angka64 n) {
    penunjuk<angka64> a = ke
    penunjuk<angka64> b = dari_
    angka64 m = n / 8
    angka64 i = 0
    selama i < m {
        a[i] = b[i]
        i += 1
    }
    penunjuk<angka8> c = ke
    penunjuk<angka8> d = dari_
    i = m * 8
    selama i < n {
        c[i] = d[i]
        i += 1
    }
    kembali 0
}

tak_aman fungsi rk_kepala(penunjuk<angka8> k, angka64 n_kode, angka64 n_data, angka64 a_data, angka64 f_data, angka64 a_bss) -> angka64 {
    // kepala ELF 240 byte, disusul kode lalu data tanpa ganjalan. Di memori data tetap mulai di halaman
    // baru: alamatnya digeser satu halaman, sisa baginya dengan 4096 sama dengan letaknya di berkas
    penunjuk<angka64> q = alamat(k)
    penunjuk<angka32> d = alamat(k)
    q[0] = 0x00010102464C457F
    d[4] = 0x003E0002
    // EM_AARCH64
    jika A6 == 1 maka d[4] = 0x00B70002 akhir
    d[5] = 1
    penunjuk<angka64> e_ = rk_label_mulai()
    q[3] = rk_alamat_simbol(e_, 0, 0)
    q[4] = 64
    d[13] = 0x00380040
    d[14] = 3
    penunjuk<angka64> s = q + 8
    angka64 i = 0
    selama i < 3 {
        penunjuk<angka32> t = alamat(s)
        t[0] = 1
        s[6] = 4096
        jika A6 == 1 maka s[6] = 65536 akhir
        jika i == 0 maka
            t[1] = 5
            s[2] = 0x400000
            s[4] = n_kode + 240
            s[5] = n_kode + 240
        akhir
        jika i == 1 maka
            t[1] = 6
            s[1] = f_data
            s[2] = a_data
            s[4] = n_data
            s[5] = a_bss + RK_bss - a_data
        akhir
        jika i == 2 maka
            // tumpukan tidak boleh dijalankan
            t[0] = 0x6474E551
            t[1] = 6
            s[6] = 16
        akhir
        s[3] = s[2]
        s = s + 7
        i += 1
    }
    kembali 1
}

tak_aman fungsi rk_label_mulai() -> angka64 {
    penunjuk<angka8> p = alamat("_start")
    rk_baca_kata(alamat(p))
    kembali RK_kata
}

// ARM64 (AArch64)
//
// Perakit yang sama dengan sasaran lain: operan yang sudah dibaca rk_operan() ditulis sebagai instruksi
// ARM64, jadi codegen, optimasi, GC, dan runtime tidak perlu tahu bedanya. Setiap instruksi x86 menjadi
// satu sampai beberapa instruksi ARM64 dengan arti yang sama, termasuk benderanya.
//
// Register: rdi rsi rdx r10 r8 r9 = x0..x5 dan rax = x8, letak yang diminta kernel, jadi syscall tidak
// memindahkan apa-apa. rcx = x6, r11 = x7, rbx = x19, rsp = x20, r12..r15 = x21..x24, rbp = x29.
// rsp bukan sp sungguhan karena sp harus kelipatan 16. Bebas dipakai di dalam satu instruksi: x9..x17.
// xmm0..xmm15 = v0..v15; bebas dipakai: v16..v31.
//
// Bendera: ARM64 menyimpan C terbalik sesudah pengurangan dan tidak menyetelnya untuk or, xor, dan geser.
// Karena itu jenis penyetel terakhir diingat di A6_bendera, dan setiap syarat x86 diterjemahkan menurut
// jenis itu. Syarat yang tidak bisa dijawab dengan pasti membuat perakitan gagal, bukan salah diam-diam.
angka64 A6 = 0               // 1: hasilnya ARM64
angka64 A6_reg = 0           // nomor register ARM64 untuk setiap register x86
angka64 A6_bendera = 0       // 0 tidak ada, 1 kurang, 2 tambah, 3 logika, 4 inc/dec, 5 geser, 6 kali (NE = luap),
                             // 7 pecahan, 8 bit (NE = CF), 9 hanya nol, 10 sesudah call (hanya nol)
angka64 A6_perlu = 0         // syarat x86 (satu bit setiap nomor) yang dibaca sebelum bendera disetel lagi
angka64 A6_urut = 0          // 1: di dalam asm { }, urutan memori mengikuti x86
angka64 A6_dasar = 0         // hasil a6_alamat: register dasar, jarak, register indeks (-1 tanpa), geseran, label
angka64 A6_jarak = 0
angka64 A6_indeks = 0
angka64 A6_skala = 0
angka64 A6_label = 0

tak_aman fungsi a6_w(angka64 v) -> angka64 {
    penunjuk<angka32> k = RK_kode
    k[0] = angka32(v)
    RK_kode += 4
    kembali 1
}

tak_aman fungsi a6_siapkan() -> angka64 {
    penunjuk<angka64> r = A6_reg
    jika A6_reg == 0 maka
        r = alokasi(128)
        A6_reg = alamat(r)
    akhir
    r[0] = 8 r[1] = 6 r[2] = 2 r[3] = 19 r[4] = 20 r[5] = 29 r[6] = 1 r[7] = 0
    r[8] = 4 r[9] = 5 r[10] = 3 r[11] = 7 r[12] = 21 r[13] = 22 r[14] = 23 r[15] = 24
    A6_bendera = 0
    A6_urut = 0
    kembali 1
}

tak_aman fungsi a6_r(angka64 x) -> angka64 {
    penunjuk<angka64> r = A6_reg
    kembali r[x]
}

// tiga register: d = n op m; kode sudah memuat bit 31 (64 bit) bila perlu
tak_aman fungsi a6_3(angka64 kode, angka64 d, angka64 n, angka64 m) -> angka64 {
    kembali a6_w(bitOR(bitOR(kode, d), bitOR(bitKiri(n, 5), bitKiri(m, 16))))
}

tak_aman fungsi a6_sf(angka64 u) -> angka64 {
    jika u == 8 maka kembali 0x80000000 akhir
    kembali 0
}

tak_aman fungsi a6_salin_reg(angka64 d, angka64 n, angka64 u) -> angka64 {
    // salinan 32 bit mengosongkan bagian atas, sama seperti x86
    jika d == n dan u == 8 maka kembali 1 akhir
    kembali a6_3(0x2A0003E0 + a6_sf(u), d, 0, n)
}

tak_aman fungsi a6_logika(angka64 v, angka64 lebar) -> angka64 {
    // angka v sebagai immediate instruksi logika (N:immr:imms di bit 10), atau -1 bila tidak bisa
    jika lebar == 32 maka
        v = bitAND(v, 0xFFFFFFFF)
        v = bitOR(v, bitKiri(v, 32))
    akhir
    jika v == 0 atau v == 0 - 1 maka kembali 0 - 1 akhir
    // panjang pola yang berulang
    angka64 e = 64
    selama e > 2 {
        angka64 h = e / 2
        angka64 topeng = bitKiri(1, h) - 1
        jika bitAND(v, topeng) != bitAND(bitKanan(v, h), topeng) maka hentikan akhir
        e = h
    }
    angka64 t = 0 - 1
    jika e < 64 maka t = bitKiri(1, e) - 1 akhir
    angka64 x = bitAND(v, t)
    // putar sampai semua bit 1 berkumpul di bawah
    angka64 r = 0
    selama r < e {
        angka64 n1 = 0
        angka64 y = x
        selama bitAND(y, 1) == 1 dan n1 < e {
            y = bitAND(bitKanan(y, 1), 0x7FFFFFFFFFFFFFFF)
            n1 += 1
        }
        jika y == 0 dan n1 > 0 maka
            angka64 s = bitOR(bitAND(0 - bitKiri(e, 1), 63), n1 - 1)
            angka64 nn = 0
            jika e == 64 maka
                nn = 1
                s = n1 - 1
            akhir
            kembali bitOR(bitOR(bitKiri(nn, 22), bitKiri(bitAND(e - r, e - 1), 16)), bitKiri(s, 10))
        akhir
        // x = x diputar satu bit ke kanan
        angka64 b0 = bitAND(x, 1)
        x = bitOR(bitAND(bitKanan(x, 1), bitKanan(t, 1)), bitKiri(b0, e - 1))
        jika e == 64 maka x = bitOR(bitAND(x, 0x7FFFFFFFFFFFFFFF), bitKiri(b0, 63)) akhir
        r += 1
    }
    kembali 0 - 1
}

tak_aman fungsi a6_konst(angka64 d, angka64 v, angka64 u) -> angka64 {
    // register d = v, instruksi sesedikit mungkin
    angka64 sf = a6_sf(u)
    angka64 n = 4
    jika u != 8 maka
        v = bitAND(v, 0xFFFFFFFF)
        n = 2
    akhir
    angka64 nol = 0
    angka64 satu = 0
    angka64 i = 0
    selama i < n {
        angka64 h = bitAND(bitKanan(v, i * 16), 0xFFFF)
        jika h == 0 maka nol += 1 akhir
        jika h == 0xFFFF maka satu += 1 akhir
        i += 1
    }
    jika nol < n - 1 dan satu < n - 1 maka
        angka64 l = a6_logika(v, n * 16)
        // orr d, xzr, #v
        jika l >= 0 maka kembali a6_w(0x320003E0 + sf + l + d) akhir
    akhir
    angka64 balik = 0
    jika satu > nol maka balik = 1 akhir
    angka64 pertama = 1
    i = 0
    selama i < n {
        angka64 g = bitAND(bitKanan(v, i * 16), 0xFFFF)
        jika g != balik * 0xFFFF atau (i == n - 1 dan pertama == 1) maka
            jika pertama == 1 maka
                jika balik == 1 maka
                    a6_w(0x12800000 + sf + i * 0x200000 + bitXOR(g, 0xFFFF) * 32 + d)
                selain
                    a6_w(0x52800000 + sf + i * 0x200000 + g * 32 + d)
                akhir
                pertama = 0
            selain
                a6_w(0x72800000 + sf + i * 0x200000 + g * 32 + d)
            akhir
        akhir
        i += 1
    }
    kembali 1
}

tak_aman fungsi a6_tambah(angka64 d, angka64 n, angka64 v, angka64 u, angka64 s) -> angka64 {
    // d = n + v, atau n - v bila s bit 1. s bit 0 menyetel bendera (d = 31: hanya bendera).
    // Tambah v dan kurang -v memberi N, Z, C, V yang sama kecuali v = 0. x17 dipakai bila v besar
    jika u == 4 maka
        v = bitAND(v, 0xFFFFFFFF)
        jika v > 0x7FFFFFFF maka v -= 0x100000000 akhir
    akhir
    angka64 kurang = bitKanan(s, 1)
    s = bitAND(s, 1)
    // bilangan paling negatif tidak punya lawan positif, jadi V-nya akan salah bila dibalik
    angka64 terkecil = 0 - 0x80000000
    jika u == 8 maka terkecil = 0 - 0x7FFFFFFFFFFFFFFF - 1 akhir
    jika v < 0 dan v != terkecil maka
        v = 0 - v
        kurang = 1 - kurang
    akhir
    angka64 kode = 0x11000000 + a6_sf(u) + s * 0x20000000 + kurang * 0x40000000
    jika v >= 0 dan v < 4096 maka kembali a6_w(kode + v * 1024 + n * 32 + d) akhir
    jika v > 0 dan v < 0x1000000 maka
        jika bitAND(v, 4095) == 0 maka kembali a6_w(kode + 0x400000 + v / 4096 * 1024 + n * 32 + d) akhir
        jika s == 0 maka
            a6_w(kode + 0x400000 + v / 4096 * 1024 + n * 32 + d)
            kembali a6_w(kode + bitAND(v, 4095) * 1024 + d * 32 + d)
        akhir
    akhir
    a6_konst(17, v, u)
    kembali a6_3(kode - 0x06000000, d, n, 17)
}

tak_aman fungsi a6_geser_kiri(angka64 d, angka64 n, angka64 g, angka64 u) -> angka64 {
    // lsl d, n, #g
    jika g == 0 maka kembali a6_salin_reg(d, n, u) akhir
    jika u == 8 maka kembali a6_w(0xD3400000 + bitAND(0 - g, 63) * 0x10000 + (63 - g) * 1024 + n * 32 + d) akhir
    kembali a6_w(0x53000000 + bitAND(0 - g, 31) * 0x10000 + (31 - g) * 1024 + n * 32 + d)
}

tak_aman fungsi a6_geser_kanan(angka64 d, angka64 n, angka64 g, angka64 u, angka64 tanda) -> angka64 {
    // lsr d, n, #g, atau asr bila tanda = 1
    angka64 kode = 0x53007C00
    jika u == 8 maka kode = 0xD340FC00 akhir
    kembali a6_w(kode - tanda * 0x40000000 + g * 0x10000 + n * 32 + d)
}

// memori

tak_aman fungsi a6_catat_label(angka64 d, angka64 simbol, angka64 tambahan) -> angka64 {
    // d = halaman 4 KB tempat label berada; sisa 12 bitnya ditulis instruksi berikutnya
    rk_catat(simbol, tambahan, 5, RK_kode - RK_kode0)
    kembali a6_w(0x90000000 + d)
}

tak_aman fungsi a6_alamat(penunjuk<angka64> o, angka64 ukuran) -> angka64 {
    // siapkan alamat operan memori untuk a6_muat() dengan akses 2^ukuran byte. x16 dan x17 dipakai
    A6_label = 0
    A6_indeks = 0 - 1
    A6_skala = 0
    A6_jarak = o[5]
    angka64 b = o[2]
    jika b == 0 - 2 maka
        a6_catat_label(16, o[6], o[5])
        A6_dasar = 16
        A6_label = o[6]
        kembali 1
    akhir
    angka64 x = o[3]
    angka64 g = 0
    jika o[4] == 2 maka g = 1 akhir
    jika o[4] == 4 maka g = 2 akhir
    jika o[4] == 8 maka g = 3 akhir
    jika b >= 0 maka b = a6_r(b) akhir
    jika x >= 0 maka x = a6_r(x) akhir
    jika o[7] == 1 maka
        // alamat 32 bit: hitungannya dipotong 32 bit
        jika x >= 0 maka
            jika b < 0 maka b = 31 akhir
            a6_w(0x0B000000 + x * 0x10000 + g * 1024 + b * 32 + 16)
        selain
            a6_salin_reg(16, b, 4)
        akhir
        jika A6_jarak != 0 maka a6_tambah(16, 16, A6_jarak, 4, 0) akhir
        A6_jarak = 0
        A6_dasar = 16
        kembali 1
    akhir
    jika x >= 0 maka
        jika b >= 0 dan A6_jarak == 0 dan (g == 0 atau g == ukuran) maka
            A6_dasar = b
            A6_indeks = x
            A6_skala = g
            kembali 1
        akhir
        jika b < 0 maka
            a6_geser_kiri(16, x, g, 8)
        selain
            a6_w(0x8B000000 + x * 0x10000 + g * 1024 + b * 32 + 16)
        akhir
        b = 16
    akhir
    A6_dasar = b
    kembali a6_jangkau(ukuran)
}

tak_aman fungsi a6_jangkau(angka64 ukuran) -> angka64 {
    // pastikan jaraknya muat di dalam instruksi
    angka64 v = A6_jarak
    jika v >= 0 - 256 dan v <= 255 maka kembali 1 akhir
    jika v >= 0 dan bitAND(v, bitKiri(1, ukuran) - 1) == 0 dan bitKanan(v, ukuran) < 4096 maka kembali 1 akhir
    a6_konst(17, v, 8)
    a6_3(0x8B000000, 16, A6_dasar, 17)
    A6_dasar = 16
    A6_jarak = 0
    kembali 1
}

tak_aman fungsi a6_ls(angka64 ukuran, angka64 opc, angka64 t) -> angka64 {
    // muat atau simpan register t di alamat dari a6_alamat(). ukuran 0..4 (4: 16 byte, vektor)
    // opc: 0 simpan, 1 muat, 2 muat bertanda ke 64 bit; ditambah 16 untuk register vektor
    angka64 dasar_ = bitAND(ukuran, 3) * 0x40000000 + bitAND(opc, 3) * 0x400000
    jika opc >= 16 maka dasar_ += 0x4000000 akhir
    jika ukuran == 4 maka dasar_ += 0x800000 akhir
    dasar_ += A6_dasar * 32 + t
    jika A6_label != 0 maka
        rk_catat(A6_label, A6_jarak, 8 + ukuran, RK_kode - RK_kode0)
        kembali a6_w(0x39000000 + dasar_)
    akhir
    jika A6_indeks >= 0 maka
        angka64 s = 0
        jika A6_skala > 0 maka s = 0x1000 akhir
        kembali a6_w(0x38206800 + dasar_ + s + A6_indeks * 0x10000)
    akhir
    angka64 v = A6_jarak
    jika v >= 0 dan bitAND(v, bitKiri(1, ukuran) - 1) == 0 maka kembali a6_w(0x39000000 + dasar_ + bitKanan(v, ukuran) * 1024) akhir
    kembali a6_w(0x38000000 + dasar_ + bitAND(v, 511) * 0x1000)
}

tak_aman fungsi a6_log2(angka64 u) -> angka64 {
    jika u == 1 maka kembali 0 akhir
    jika u == 2 maka kembali 1 akhir
    jika u == 4 maka kembali 2 akhir
    jika u == 8 maka kembali 3 akhir
    kembali 4
}

tak_aman fungsi a6_muat(angka64 t, penunjuk<angka64> o, angka64 u) -> angka64 {
    // t = isi memori u byte, bagian atasnya nol
    angka64 z = a6_log2(u)
    a6_alamat(o, z)
    a6_ls(z, 1, t)
    // di asm { }: bacaan sesudahnya tidak boleh mendahului yang ini (dmb ishld)
    jika A6_urut == 1 maka a6_w(0xD50339BF) akhir
    kembali 1
}

tak_aman fungsi a6_simpan(angka64 t, penunjuk<angka64> o, angka64 u) -> angka64 {
    angka64 z = a6_log2(u)
    a6_alamat(o, z)
    // di asm { }: semua akses sebelumnya harus terlihat lebih dulu (dmb ish)
    jika A6_urut == 1 maka a6_w(0xD5033BBF) akhir
    kembali a6_ls(z, 0, t)
}

tak_aman fungsi a6_simpan_lagi(angka64 t, angka64 u) -> angka64 {
    // tulis kembali ke alamat yang baru saja dibaca a6_muat()
    jika A6_urut == 1 maka a6_w(0xD5033BBF) akhir
    kembali a6_ls(a6_log2(u), 0, t)
}

// syarat

tak_aman fungsi a6_intip(penunjuk<angka8> p) -> angka64 {
    // syarat yang membaca bendera sebelum disetel lagi. Dibaca maju sampai penyetel berikutnya; ret, jmp,
    // dan label berarti ZF mungkin dibaca pemanggil
    angka64 h = 0
    angka64 baris = 0
    selama baris < 64 {
        baris += 1
        p = rk_lewati_baris(p)
        selama p[0] == 32 atau p[0] == 10 { p = p + 1 }
        angka64 c = p[0]
        jika c == 59 maka lewati akhir
        // %%label, %if, %endmacro: sesudahnya tidak diketahui
        jika c == 37 maka kembali bitOR(h, 0xFFFF) akhir
        jika c < 97 atau c > 122 maka kembali bitOR(h, 0x30) akhir
        // nama label tidak perlu dicari di tabel: cukup lihat titik dua di belakangnya
        penunjuk<angka8> q = p
        selama q[0] > 32 dan q[0] != 58 { q = q + 1 }
        jika q[0] == 58 maka kembali bitOR(h, 0x30) akhir
        RK_lihat = 1
        angka64 ada = rk_baca_kata(alamat(p))
        RK_lihat = 0
        jika ada == 0 atau RK_kata == 0 maka kembali bitOR(h, 0xFFFF) akhir
        penunjuk<angka64> e_ = RK_kata
        jika e_[4] != 6 maka kembali bitOR(h, 0xFFFF) akhir
        angka64 kelas = bitKanan(e_[5], 32)
        angka64 kode = bitAND(e_[5], 0xFFFFFFFF)
        jika kelas == 10 atau kelas == 13 atau kelas == 14 maka
            h = bitOR(h, bitKiri(1, kode))
            lewati
        akhir
        // adc dan sbb membaca CF lalu menyetel semuanya
        jika kelas == 1 dan (kode == 2 atau kode == 3) maka kembali bitOR(h, 4) akhir
        // penyetel semua bendera yang dipakai
        jika kelas == 1 atau kelas == 3 atau kelas == 6 maka kembali h akhir
        jika kelas == 5 dan kode != 2 maka kembali h akhir
        jika (kelas == 20 dan bitAND(kode, 0xFE) == 0x2E) atau (kelas == 39 dan bitAND(kode, 255) == 0xDF) maka kembali h akhir
        // geseran dan inc/dec bisa membiarkan sebagian; bit hanya menyetel CF
        jika kelas == 4 atau kelas == 7 atau kelas == 15 atau kelas == 16 maka
            jika kelas == 16 atau kelas == 7 maka kembali h akhir
            lewati
        akhir
        jika kelas == 11 atau kelas == 12 atau kelas == 32 maka
            // syscall dan call tidak meneruskan bendera; ret meneruskan ZF
            jika kelas == 12 atau kode == 0x050F maka kembali h akhir
            jika kelas == 11 atau kode == 0xC3 atau kode == 0x0B0F maka kembali bitOR(h, 0x30) akhir
        akhir
    }
    kembali bitOR(h, 0xFFFF)
}

tak_aman fungsi a6_petunjuk(penunjuk<angka8> p) -> angka64 {
    // "nama:   ; bendera N": label ini hanya dicapai dengan bendera jenis N yang masih berlaku
    jika p[0] != 59 atau p[1] != 32 maka kembali 0 akhir
    jika rk_kata_sama(p + 2, "bendera") == 0 maka kembali 0 akhir
    A6_bendera = p[10] - 48
    kembali 1
}

tak_aman fungsi a6_syarat(angka64 k) -> angka64 {
    // syarat x86 nomor k -> syarat ARM64 menurut jenis bendera terakhir.
    // 100: EQ atau VS, 101: MI atau GT, 102: EQ atau CS, 103: NE dan CC, -1: tidak bisa dijawab
    angka64 j = A6_bendera
    jika j == 0 maka kembali 0 - 1 akhir
    jika k == 4 dan j != 6 dan j != 7 dan j != 8 maka kembali 0 akhir
    jika k == 5 dan j != 6 dan j != 7 dan j != 8 maka kembali 1 akhir
    jika j == 6 atau j == 8 maka
        jika k == 2 atau (k == 0 dan j == 6) maka kembali 1 akhir
        jika k == 3 atau (k == 1 dan j == 6) maka kembali 0 akhir
        kembali 0 - 1
    akhir
    jika j == 7 maka
        jika k == 2 maka kembali 11 akhir
        jika k == 3 maka kembali 10 akhir
        jika k == 4 maka kembali 100 akhir
        jika k == 5 maka kembali 101 akhir
        jika k == 6 maka kembali 13 akhir
        jika k == 7 maka kembali 12 akhir
        jika k == 10 maka kembali 6 akhir
        jika k == 11 maka kembali 7 akhir
        kembali 0 - 1
    akhir
    jika j >= 9 maka kembali 0 - 1 akhir
    jika k == 8 maka kembali 4 akhir
    jika k == 9 maka kembali 5 akhir
    jika j == 5 atau k == 10 atau k == 11 maka kembali 0 - 1 akhir
    jika k == 0 maka kembali 6 akhir
    jika k == 1 maka kembali 7 akhir
    jika k == 12 maka kembali 11 akhir
    jika k == 13 maka kembali 10 akhir
    jika k == 14 maka kembali 13 akhir
    jika k == 15 maka kembali 12 akhir
    // tinggal b, ae, be, a
    jika j == 1 maka
        jika k == 2 maka kembali 3 akhir
        jika k == 3 maka kembali 2 akhir
        jika k == 6 maka kembali 9 akhir
        kembali 8
    akhir
    jika j == 2 maka
        jika k == 2 maka kembali 2 akhir
        jika k == 3 maka kembali 3 akhir
        kembali 96 + k
    akhir
    jika j == 3 maka
        // CF selalu 0: b tidak pernah, ae selalu (V juga selalu 0)
        jika k == 2 maka kembali 6 akhir
        jika k == 3 maka kembali 7 akhir
        jika k == 6 maka kembali 0 akhir
        kembali 1
    akhir
    kembali 0 - 1
}

tak_aman fungsi a6_uji(angka64 r, angka64 u, angka64 jenis) -> angka64 {
    // setel bendera dari isi r bila masih akan dibaca
    A6_bendera = 0
    jika A6_perlu == 0 maka kembali 1 akhir
    A6_bendera = jenis
    // ands xzr, r, r
    kembali a6_3(0x6A000000 + a6_sf(u), 31, r, r)
}

tak_aman fungsi a6_pilih(angka64 d, angka64 n, angka64 m, angka64 c, angka64 sf) -> angka64 {
    // d = c ? n : m (csel). Untuk syarat gabungan dua kali
    jika c >= 100 maka
        angka64 c1 = 0
        angka64 c2 = 6
        jika c == 101 maka
            c1 = 4
            c2 = 12
        akhir
        jika c >= 102 maka c2 = 2 akhir
        jika c == 103 maka
            // kebalikan 102: kedua sumbernya bertukar
            angka64 tukar_ = n
            n = m
            m = tukar_
        akhir
        a6_w(0x1A800000 + sf + m * 0x10000 + c1 * 0x1000 + n * 32 + 17)
        kembali a6_w(0x1A800000 + sf + 17 * 0x10000 + c2 * 0x1000 + n * 32 + d)
    akhir
    kembali a6_w(0x1A800000 + sf + m * 0x10000 + c * 0x1000 + n * 32 + d)
}

// lompatan dan panggilan

tak_aman fungsi a6_lompat(angka64 simbol, angka64 syarat) -> angka64 {
    // syarat ARM64, atau 14 tanpa syarat. Panjangnya 4 byte, 8 bila sasaran bersyaratnya terlalu jauh
    penunjuk<angka64> t = RK_lompat
    t[0] = RK_kode - RK_kode0
    t[1] = simbol
    t[2] = 64 + syarat
    t[3] = 4
    RK_lompat += 32
    kembali 1
}

tak_aman fungsi a6_lompat_gabungan(angka64 simbol, angka64 c) -> angka64 {
    jika c == 103 maka
        // b.cs melewati dua instruksi berikutnya, yang panjangnya dibuat tetap
        a6_w(0x54000062)
        a6_lompat(simbol, 1)
        penunjuk<angka64> t = RK_lompat - 32
        t[3] = 8
        kembali 1
    akhir
    jika c == 101 maka
        a6_lompat(simbol, 4)
        kembali a6_lompat(simbol, 12)
    akhir
    a6_lompat(simbol, 0)
    jika c == 102 maka kembali a6_lompat(simbol, 2) akhir
    kembali a6_lompat(simbol, 6)
}

tak_aman fungsi a6_panggil(angka64 simbol) -> angka64 {
    // call: alamat kembali tetap ditaruh di tumpukan. bl mengisi x30 dengan nilai yang sama dan
    // memberi tahu penebak lompatan, jadi ret di ujungnya tidak salah tebak
    a6_w(0x1000007E)
    a6_w(0xF81F8E9E)
    rk_catat(simbol, 0, 7, RK_kode - RK_kode0)
    A6_bendera = 10
    kembali a6_w(0x94000000)
}

tak_aman fungsi a6_panggil_nama(teks nama) -> angka64 {
    penunjuk<angka8> p = alamat(nama)
    rk_baca_kata(alamat(p))
    kembali a6_panggil(RK_kata)
}

// register 8 dan 16 bit

tak_aman fungsi a6_sisip(penunjuk<angka64> o, angka64 r) -> angka64 {
    // tulis r ke register x86 sebagian; sisa bitnya tidak berubah
    angka64 u = o[1]
    jika u == 4 atau u == 8 maka kembali a6_salin_reg(a6_r(o[2]), r, u) akhir
    // ah, ch, dh, bh: bit 8 sampai 15
    jika o[3] == 3 maka kembali a6_w(0xB3781C00 + r * 32 + a6_r(o[2] - 4)) akhir
    kembali a6_w(0xB3400000 + (u * 8 - 1) * 1024 + r * 32 + a6_r(o[2]))
}

tak_aman fungsi a6_isi(penunjuk<angka64> o, angka64 u, angka64 bantu) -> angka64 {
    // register ARM64 yang memuat isi operan; bit di atas u byte tidak dijamin nol untuk register kecil
    jika o[0] == 1 maka
        jika o[3] == 3 maka
            a6_w(0x53083C00 + a6_r(o[2] - 4) * 32 + bantu)
            kembali bantu
        akhir
        kembali a6_r(o[2])
    akhir
    jika o[0] == 2 maka
        a6_muat(bantu, o, u)
        kembali bantu
    akhir
    a6_konst(bantu, o[5], u)
    kembali bantu
}

// bilangan bulat

tak_aman fungsi a6_hitung(angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b) -> angka64 {
    // add or adc sbb and sub xor cmp (0..7), dan test (8)
    angka64 u = a[1]
    jika u == 0 dan b[0] == 1 maka u = b[1] akhir
    jika u == 0 maka kembali 0 akhir
    jika b[0] != 3 dan b[1] != 0 dan b[1] != u maka kembali 0 akhir
    jika b[0] == 3 dan b[6] != 0 maka kembali 0 akhir
    jika u < 4 maka kembali a6_hitung_kecil(kode, a, b, u) akhir
    angka64 sf = a6_sf(u)
    angka64 v = b[5]
    angka64 angka_ = 0
    jika b[0] == 3 maka angka_ = 1 akhir
    // xor r, r: nol
    jika kode == 6 dan a[0] == 1 dan b[0] == 1 dan a[2] == b[2] maka
        a6_konst(a6_r(a[2]), 0, u)
        kembali a6_uji(31, u, 3)
    akhir
    angka64 m = 0
    jika b[0] == 2 maka
        a6_muat(9, b, u)
        m = 9
    akhir
    jika b[0] == 1 maka m = a6_r(b[2]) akhir
    angka64 n = 17
    jika a[0] == 1 maka n = a6_r(a[2]) akhir
    jika a[0] == 2 maka
        // angka yang butuh register disiapkan sebelum alamat, karena x16 dan x17 dipakai alamat
        a6_muat(10, a, u)
        n = 10
    akhir
    angka64 d = n
    jika kode == 7 atau kode == 8 maka d = 31 akhir
    jika kode == 0 atau kode == 5 atau kode == 7 maka
        // add, sub, cmp
        angka64 kurang = 1
        jika kode == 0 maka kurang = 0 akhir
        angka64 s = 0
        jika A6_perlu != 0 atau kode == 7 maka s = 1 akhir
        jika angka_ == 1 maka
            a6_tambah(d, n, v, u, kurang * 2 + s)
        selain
            a6_3(0x0B000000 + sf + s * 0x20000000 + kurang * 0x40000000, d, n, m)
        akhir
        A6_bendera = (2 - kurang) * s
    selain
        jika kode == 2 atau kode == 3 maka
            // adc butuh bendera dari penjumlahan, sbb dari pengurangan
            jika A6_bendera != 4 - kode maka kembali 0 akhir
            jika angka_ == 1 maka
                a6_konst(9, v, u)
                m = 9
            akhir
            a6_3(0x3A000000 + sf + (kode - 2) * 0x40000000, d, n, m)
        selain
            // and or xor test
            angka64 op = 0x0A000000
            jika kode == 1 maka op = 0x2A000000 akhir
            jika kode == 6 maka op = 0x4A000000 akhir
            // and dan test bisa menyetel bendera sendiri
            angka64 sendiri = 0
            jika kode == 8 atau (kode == 4 dan A6_perlu != 0) maka
                op = 0x6A000000
                sendiri = 1
            akhir
            angka64 l = 0 - 1
            jika angka_ == 1 maka
                l = a6_logika(v, u * 8)
                jika l < 0 maka
                    a6_konst(9, v, u)
                    m = 9
                akhir
            akhir
            jika l >= 0 maka
                a6_w(op + 0x08000000 + sf + l + n * 32 + d)
            selain
                a6_3(op + sf, d, n, m)
            akhir
            jika sendiri == 1 maka A6_bendera = 3 akhir
            jika sendiri == 0 maka
                jika a[0] == 2 maka a6_simpan_lagi(d, u) akhir
                kembali a6_uji(d, u, 3)
            akhir
        akhir
    akhir
    jika a[0] == 2 dan d != 31 maka kembali a6_simpan_lagi(d, u) akhir
    kembali 1
}

tak_aman fungsi a6_hitung_kecil(angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b, angka64 u) -> angka64 {
    // operan 8 dan 16 bit. Bila bendera lengkap dibutuhkan, kedua operan digeser ke ujung atas register
    // 32 bit dulu, sehingga N, Z, C, dan V-nya persis milik hitungan selebar itu
    jika kode == 2 atau kode == 3 atau a[0] == 3 maka kembali 0 akhir
    angka64 g = 32 - u * 8
    angka64 topeng = bitKiri(1, u * 8) - 1
    angka64 tanda = bitAND(A6_perlu, 0xF303)
    angka64 v = bitAND(b[5], topeng)
    angka64 logika = 0
    jika kode == 1 atau kode == 4 atau kode == 6 atau kode == 8 maka logika = 1 akhir
    angka64 m = 9
    jika b[0] != 3 maka m = a6_isi(b, u, 9) akhir
    jika kode == 7 dan b[0] == 3 dan (a[0] == 2 atau a[3] == 3) maka
        // yang paling sering: byte di memori dibandingkan dengan angka
        jika tanda == 0 maka
            a6_isi(a, u, 10)
            A6_bendera = 1
            kembali a6_tambah(31, 10, v, 4, 3)
        akhir
    akhir
    angka64 n = a6_isi(a, u, 10)
    jika logika == 1 maka
        jika kode == 8 maka
            jika b[0] == 3 maka
                // bit tanda hanya mungkin menyala bila ada di v
                jika bitAND(v, bitKiri(1, u * 8 - 1)) == 0 atau tanda == 0 maka
                    A6_bendera = 3
                    angka64 l8 = a6_logika(v, 32)
                    jika l8 >= 0 maka kembali a6_w(0x72000000 + l8 + n * 32 + 31) akhir
                    a6_konst(9, v, 4)
                    kembali a6_3(0x6A000000, 31, n, 9)
                akhir
                a6_konst(9, v, 4)
            akhir
            a6_3(0x0A000000, 10, n, m)
        selain
            angka64 op = 0x0A000000
            jika kode == 1 maka op = 0x2A000000 akhir
            jika kode == 6 maka op = 0x4A000000 akhir
            jika b[0] == 3 maka a6_konst(9, v, 4) akhir
            a6_3(op, 10, n, m)
            jika a[0] == 2 maka a6_simpan_lagi(10, u) selain a6_sisip(a, 10) akhir
        akhir
        jika A6_perlu != 0 maka a6_geser_kiri(10, 10, g, 4) akhir
        kembali a6_uji(10, 4, 3)
    akhir
    angka64 kurang = 1
    jika kode == 0 maka kurang = 0 akhir
    a6_geser_kiri(10, n, g, 4)
    jika b[0] == 3 maka a6_konst(9, bitKiri(v, g), 4) selain a6_geser_kiri(9, m, g, 4) akhir
    angka64 d = 10
    jika kode == 7 maka d = 31 akhir
    a6_3(0x2B000000 + kurang * 0x40000000, d, 10, 9)
    A6_bendera = 2 - kurang
    jika kode == 7 maka kembali 1 akhir
    a6_geser_kanan(10, 10, g, 4, 0)
    jika a[0] == 2 maka kembali a6_simpan_lagi(10, u) akhir
    kembali a6_sisip(a, 10)
}

tak_aman fungsi a6_mov(penunjuk<angka64> a, penunjuk<angka64> b) -> angka64 {
    angka64 u = a[1]
    jika u == 0 dan b[0] == 1 maka u = b[1] akhir
    jika u == 0 atau a[0] == 3 maka kembali 0 akhir
    jika b[0] != 3 dan b[1] != 0 dan b[1] != u maka kembali 0 akhir
    jika a[0] == 1 maka
        angka64 d = 0
        jika a[3] != 3 maka d = a6_r(a[2]) akhir
        jika b[0] == 3 maka
            jika b[6] != 0 maka
                jika u != 8 maka kembali 0 akhir
                a6_catat_label(d, b[6], b[5])
                rk_catat(b[6], b[5], 6, RK_kode - RK_kode0)
                kembali a6_w(0x91000000 + d * 33)
            akhir
            jika u >= 4 maka kembali a6_konst(d, b[5], u) akhir
            a6_konst(9, b[5], 4)
            kembali a6_sisip(a, 9)
        akhir
        jika b[0] == 2 maka
            jika u >= 4 maka kembali a6_muat(d, b, u) akhir
            a6_muat(9, b, u)
            kembali a6_sisip(a, 9)
        akhir
        kembali a6_sisip(a, a6_isi(b, u, 9))
    akhir
    jika b[0] == 2 atau (b[0] == 3 dan b[6] != 0) maka kembali 0 akhir
    jika b[0] == 1 maka kembali a6_simpan(a6_isi(b, u, 9), a, u) akhir
    jika b[5] == 0 maka kembali a6_simpan(31, a, u) akhir
    a6_konst(9, b[5], u)
    kembali a6_simpan(9, a, u)
}

tak_aman fungsi a6_geser(angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b) -> angka64 {
    // rol ror - - shl shr - sar
    angka64 u = a[1]
    jika u < 4 atau kode == 2 atau kode == 3 atau a[0] == 3 maka kembali 0 akhir
    angka64 sf = a6_sf(u)
    angka64 r = a6_isi(a, u, 10)
    jika b[0] == 1 maka
        jika b[1] != 1 atau b[2] != 1 atau b[3] != 0 maka kembali 0 akhir
        angka64 c = 6
        angka64 k = 0x1AC02000
        jika kode == 5 maka k = 0x1AC02400 akhir
        jika kode == 7 maka k = 0x1AC02800 akhir
        jika kode <= 1 maka k = 0x1AC02C00 akhir
        jika kode == 0 maka
            // rol n = ror -n
            a6_3(0x4B0003E0, 9, 0, 6)
            c = 9
        akhir
        a6_3(k + sf, r, r, c)
    selain
        jika b[0] != 3 atau b[6] != 0 maka kembali 0 akhir
        angka64 g = bitAND(b[5], u * 8 - 1)
        jika g == 0 maka kembali 1 akhir
        jika kode == 4 maka a6_geser_kiri(r, r, g, u) akhir
        jika kode == 5 maka a6_geser_kanan(r, r, g, u, 0) akhir
        jika kode == 7 maka a6_geser_kanan(r, r, g, u, 1) akhir
        jika kode <= 1 maka
            jika kode == 0 maka g = u * 8 - g akhir
            // extr r, r, r, #g
            angka64 k2 = 0x13800000
            jika u == 8 maka k2 = 0x93C00000 akhir
            a6_w(k2 + r * 0x10000 + g * 1024 + r * 33)
        akhir
    akhir
    jika a[0] == 2 maka a6_simpan_lagi(r, u) akhir
    // rol dan ror hanya menyentuh CF dan OF
    jika kode <= 1 maka
        jika A6_bendera != 9 dan A6_bendera != 10 maka A6_bendera = 0 akhir
        kembali 1
    akhir
    kembali a6_uji(r, u, 5)
}

tak_aman fungsi a6_kali(penunjuk<angka64> a, penunjuk<angka64> b, angka64 n) -> angka64 {
    // imul d, s | d, angka | d, s, angka
    penunjuk<angka64> c = b + 8
    angka64 u = a[1]
    jika u < 4 atau a[0] != 1 atau n < 2 maka kembali 0 akhir
    angka64 sf = a6_sf(u)
    angka64 d = a6_r(a[2])
    angka64 x = d
    angka64 y = 9
    jika n == 3 maka
        jika c[0] != 3 atau c[6] != 0 maka kembali 0 akhir
        x = a6_isi(b, u, 10)
        a6_konst(9, c[5], u)
    selain
        jika b[0] == 3 dan b[6] != 0 maka kembali 0 akhir
        y = a6_isi(b, u, 9)
    akhir
    A6_bendera = 0
    jika bitAND(A6_perlu, 0xF) == 0 maka kembali a6_w(0x1B007C00 + sf + y * 0x10000 + x * 32 + d) akhir
    A6_bendera = 6
    jika u == 8 maka
        // luap bila separuh atas bukan perpanjangan tanda separuh bawah
        a6_w(0x9B407C00 + y * 0x10000 + x * 32 + 11)
        a6_w(0x9B007C00 + y * 0x10000 + x * 32 + d)
        // subs xzr, x11, d, asr #63
        kembali a6_w(0xEB800000 + d * 0x10000 + 63 * 1024 + 11 * 32 + 31)
    akhir
    a6_w(0x9B207C00 + y * 0x10000 + x * 32 + 11)
    a6_salin_reg(d, 11, 4)
    // subs xzr, x11, w11, sxtw
    kembali a6_w(0xEB20C000 + 11 * 0x10000 + 11 * 32 + 31)
}

tak_aman fungsi a6_satu(angka64 kode, penunjuk<angka64> a) -> angka64 {
    // not neg mul - div idiv (2..7); rax = x8, rdx = x2
    angka64 u = a[1]
    jika u < 4 atau a[0] == 3 maka kembali 0 akhir
    angka64 sf = a6_sf(u)
    angka64 r = a6_isi(a, u, 10)
    jika kode == 2 maka
        a6_3(0x2A2003E0 + sf, r, 0, r)
        jika a[0] == 2 maka a6_simpan_lagi(r, u) akhir
        kembali 1
    akhir
    jika kode == 3 maka
        angka64 s = 0
        jika A6_perlu != 0 maka s = 0x20000000 akhir
        a6_3(0x4B0003E0 + sf + s, r, 0, r)
        A6_bendera = 0
        jika s != 0 maka A6_bendera = 1 akhir
        jika a[0] == 2 maka a6_simpan_lagi(r, u) akhir
        kembali 1
    akhir
    jika kode == 4 maka
        jika u == 8 maka
            a6_w(0x9BC07C00 + r * 0x10000 + 8 * 32 + 11)
            a6_w(0x9B007C00 + r * 0x10000 + 8 * 32 + 8)
            a6_salin_reg(2, 11, 8)
        selain
            a6_w(0x9BA07C00 + r * 0x10000 + 8 * 32 + 11)
            a6_geser_kanan(2, 11, 32, 8, 0)
            a6_salin_reg(8, 11, 4)
        akhir
        // CF = OF = separuh atas bukan nol
        A6_bendera = 0
        jika A6_perlu == 0 maka kembali 1 akhir
        A6_bendera = 6
        kembali a6_3(0x6A000000 + sf, 31, 2, 2)
    akhir
    A6_bendera = 0
    // pembagi nol: berhenti seperti x86, bukan hasil 0
    a6_w(0x35000040 + sf + r)
    a6_w(0)
    jika kode == 7 maka
        // pembilangnya selalu hasil cqo atau cdq, jadi separuh atas hanya tanda
        a6_w(0x1AC00C00 + sf + r * 0x10000 + 8 * 32 + 11)
    selain
        jika kode != 6 maka kembali 0 akhir
        jika u == 8 maka
            // separuh atas tidak nol: pembagian 128 bit lewat rutin
            a6_w(0xB4000000 + 6 * 32 + 2)
            jika r != 10 maka a6_salin_reg(10, r, 8) akhir
            jika r == 10 maka a6_w(0xD503201F) akhir
            a6_panggil_nama("__a6_bagi")
            a6_w(0x14000000 + 4)
            A6_bendera = 0
        selain
            // edx:eax 64 bit dibagi 32 bit
            a6_salin_reg(11, 8, 4)
            a6_w(0xAA000000 + 2 * 0x10000 + 32 * 1024 + 11 * 32 + 11)
            a6_salin_reg(12, r, 4)
            a6_w(0x9AC00800 + 12 * 0x10000 + 11 * 32 + 13)
            a6_w(0x9B008000 + 12 * 0x10000 + 11 * 1024 + 13 * 32 + 2)
            a6_salin_reg(2, 2, 4)
            kembali a6_salin_reg(8, 13, 4)
        akhir
        a6_w(0x1AC00800 + sf + r * 0x10000 + 8 * 32 + 11)
    akhir
    // sisa = pembilang - hasil * pembagi
    a6_w(0x1B008000 + sf + r * 0x10000 + 8 * 1024 + 11 * 32 + 2)
    kembali a6_salin_reg(8, 11, u)
}

tak_aman fungsi a6_bit(angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b) -> angka64 {
    // bt bts btr btc (4..7) pada register
    angka64 u = a[1]
    jika u < 4 atau a[0] != 1 maka kembali 0 akhir
    angka64 sf = a6_sf(u)
    angka64 r = a6_r(a[2])
    angka64 l = 0
    jika b[0] == 3 maka
        l = a6_logika(bitKiri(1, bitAND(b[5], u * 8 - 1)), u * 8)
        a6_w(0x72000000 + sf + l + r * 32 + 31)
    selain
        // x9 = 1 << indeks
        a6_konst(9, 1, u)
        a6_3(0x1AC02000 + sf, 9, 9, a6_r(b[2]))
        a6_3(0x6A000000 + sf, 31, r, 9)
    akhir
    A6_bendera = 8
    jika kode == 4 maka kembali 1 akhir
    jika b[0] == 3 maka
        jika kode == 5 maka kembali a6_w(0x32000000 + sf + l + r * 33) akhir
        jika kode == 7 maka kembali a6_w(0x52000000 + sf + l + r * 33) akhir
        l = a6_logika(0 - 1 - bitKiri(1, bitAND(b[5], u * 8 - 1)), u * 8)
        kembali a6_w(0x12000000 + sf + l + r * 33)
    akhir
    jika kode == 5 maka kembali a6_3(0x2A000000 + sf, r, r, 9) akhir
    jika kode == 7 maka kembali a6_3(0x4A000000 + sf, r, r, 9) akhir
    kembali a6_3(0x0A200000 + sf, r, r, 9)
}

tak_aman fungsi a6_cari_bit(angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b) -> angka64 {
    angka64 u = a[1]
    jika u < 4 atau a[0] != 1 maka kembali 0 akhir
    angka64 sf = a6_sf(u)
    angka64 d = a6_r(a[2])
    angka64 s = a6_isi(b, u, 9)
    angka64 byte_ = bitAND(kode, 255)
    jika byte_ == 0xB8 maka
        // popcnt lewat register vektor
        jika u == 4 maka a6_salin_reg(9, s, 4) selain a6_salin_reg(9, s, 8) akhir
        a6_w(0x9E670000 + 9 * 32 + 16)
        a6_w(0x0E205800 + 16 * 33)
        a6_w(0x0E31B800 + 16 * 33)
        a6_w(0x1E260000 + 16 * 32 + d)
        kembali a6_uji(d, 4, 3)
    akhir
    jika A6_perlu != 0 dan kode < 0xF3000000 maka a6_3(0x6A000000 + sf, 31, s, s) akhir
    A6_bendera = 9
    jika byte_ == 0xBC maka
        // rbit lalu clz
        a6_w(0x5AC00000 + sf + s * 32 + d)
        s = d
    akhir
    a6_w(0x5AC01000 + sf + s * 32 + d)
    jika kode >= 0xF3000000 maka
        // tzcnt dan lzcnt: ZF = hasilnya nol
        jika A6_perlu != 0 maka a6_3(0x6A000000 + sf, 31, d, d) akhir
        kembali 1
    akhir
    // bsr = 63 - clz
    jika byte_ == 0xBD maka
        jika u == 8 maka kembali a6_w(0xD2401400 + d * 33) akhir
        kembali a6_w(0x52001000 + d * 33)
    akhir
    kembali 1
}

tak_aman fungsi a6_lea(penunjuk<angka64> a, penunjuk<angka64> b) -> angka64 {
    angka64 u = a[1]
    jika u < 4 atau a[0] != 1 atau b[0] != 2 maka kembali 0 akhir
    angka64 d = a6_r(a[2])
    jika b[2] == 0 - 2 maka
        a6_catat_label(d, b[6], b[5])
        rk_catat(b[6], b[5], 6, RK_kode - RK_kode0)
        kembali a6_w(0x91000000 + d * 33)
    akhir
    angka64 x = b[3]
    angka64 r = b[2]
    jika b[7] == 1 maka u = 4 akhir
    jika x < 0 maka kembali a6_tambah(d, a6_r(r), b[5], u, 0) akhir
    angka64 g = 0
    jika b[4] == 2 maka g = 1 akhir
    jika b[4] == 4 maka g = 2 akhir
    jika b[4] == 8 maka g = 3 akhir
    jika r < 0 maka
        a6_geser_kiri(d, a6_r(x), g, u)
    selain
        a6_w(0x0B000000 + a6_sf(u) + a6_r(x) * 0x10000 + g * 1024 + a6_r(r) * 32 + d)
    akhir
    jika b[5] == 0 maka kembali 1 akhir
    kembali a6_tambah(d, d, b[5], u, 0)
}

tak_aman fungsi a6_atom(angka64 kelas, angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b, angka64 dikunci) -> angka64 {
    // xchg, lock xadd, lock add/or/and/sub/xor/inc/dec: ldaxr/stlxr diulang sampai berhasil, lalu dmb ish
    // supaya sekuat awalan lock di x86
    angka64 u = a[1]
    jika u == 0 dan b[0] == 1 maka u = b[1] akhir
    jika kelas == 41 dan a[0] == 1 maka
        jika b[0] != 1 atau u < 4 maka kembali 0 akhir
        a6_salin_reg(9, a6_r(a[2]), u)
        a6_salin_reg(a6_r(a[2]), a6_r(b[2]), u)
        kembali a6_salin_reg(a6_r(b[2]), 9, u)
    akhir
    jika u != 4 dan u != 8 maka kembali 0 akhir
    jika a[0] != 2 atau (dikunci == 0 dan kelas != 41) maka kembali 0 akhir
    angka64 besar = 0
    jika u == 8 maka besar = 0x40000000 akhir
    angka64 m = 12
    jika b[0] == 1 dan kelas != 7 maka
        m = a6_r(b[2])
    selain
        jika kelas == 7 maka
            a6_konst(12, 1, u)
        selain
            jika b[0] != 3 atau b[6] != 0 maka kembali 0 akhir
            a6_konst(12, b[5], u)
        akhir
    akhir
    a6_alamat(a, 3)
    angka64 p = 16
    jika A6_label != 0 maka
        rk_catat(A6_label, A6_jarak, 6, RK_kode - RK_kode0)
        a6_w(0x91000000 + 16 * 33)
    selain
        jika A6_indeks >= 0 maka
            a6_w(0x8B000000 + A6_indeks * 0x10000 + A6_skala * 1024 + A6_dasar * 32 + 16)
        selain
            jika A6_jarak == 0 maka p = A6_dasar selain a6_tambah(16, A6_dasar, A6_jarak, 8, 0) akhir
        akhir
    akhir
    // ulang: ldaxr x9, [p] ; hitung x10 ; stlxr w11, x10, [p] ; cbnz w11, ulang
    a6_w(0x885FFC00 + besar + p * 32 + 9)
    angka64 tulis_ = 10
    angka64 mundur = 3
    jika kelas == 41 maka
        tulis_ = m
        mundur = 2
    selain
        angka64 op = 0x0B000000
        jika kelas == 7 dan kode == 1 maka op = 0x4B000000 akhir
        jika kelas == 1 maka
            jika kode == 2 atau kode == 3 atau kode == 7 maka kembali 0 akhir
            jika kode == 1 maka op = 0x2A000000 akhir
            jika kode == 4 maka op = 0x0A000000 akhir
            jika kode == 5 maka op = 0x4B000000 akhir
            jika kode == 6 maka op = 0x4A000000 akhir
        akhir
        a6_3(op + a6_sf(u), 10, 9, m)
    akhir
    a6_w(0x8800FC00 + besar + 11 * 0x10000 + p * 32 + tulis_)
    a6_w(0x35000000 + bitAND(0 - mundur, 0x7FFFF) * 32 + 11)
    a6_w(0xD5033BBF)
    A6_bendera = 0
    jika kelas == 41 atau kelas == 44 maka kembali a6_salin_reg(m, 9, u) akhir
    kembali a6_uji(10, u, 9)
}

tak_aman fungsi a6_teks(angka64 kode, angka64 berkali) -> angka64 {
    // rep movsb/movsq/stosb/stosq dan yang tanpa rep. rdi = x0, rsi = x1, rcx = x6, rax = x8.
    // Bendera tidak boleh berubah, jadi semua cabangnya cbz/cbnz
    angka64 lebar = 0
    jika kode > 255 maka
        lebar = 3
        kode = bitAND(bitKanan(kode, 8), 255) - 1
    akhir
    angka64 n = bitKiri(1, lebar)
    angka64 z = lebar * 0x40000000
    // bentuk post-index: ldr/str t, [r], #n
    angka64 muat = 0x38400400 + z + n * 0x1000 + 1 * 32 + 9
    angka64 simpan = 0x38000400 + z + n * 0x1000 + 9
    jika kode == 0xAA maka simpan = simpan - 9 + 8 akhir
    jika berkali == 0 maka
        jika kode == 0xAC maka
            a6_w(muat)
            jika lebar == 3 maka kembali a6_salin_reg(8, 9, 8) akhir
            kembali a6_w(0xB3401C00 + 9 * 32 + 8)
        akhir
        jika kode == 0xA4 maka a6_w(muat) akhir
        kembali a6_w(simpan)
    akhir
    jika kode == 0xAC maka kembali 0 akhir
    angka64 pecah = 4 - lebar + 1
    jika kode == 0xAA maka
        // kelompok 32 byte: x9 = isi 8 byte penuh
        angka64 isi_ = 8
        jika lebar == 0 maka
            // byte al diulang 8 kali
            a6_w(0x92401C00 + 8 * 32 + 9)
            a6_konst(10, 0x0101010101010101, 8)
            a6_w(0x9B007C00 + 10 * 0x10000 + 9 * 32 + 9)
            isi_ = 9
        akhir
        a6_geser_kanan(17, 6, pecah, 8, 0)
        a6_w(0xB4000000 + 5 * 32 + 17)
        a6_w(0xA8810000 + isi_ * 1024 + 0 * 32 + isi_)
        a6_w(0xA8810000 + isi_ * 1024 + 0 * 32 + isi_)
        a6_tambah(17, 17, 1, 8, 2)
        a6_w(0xB5000000 + bitAND(0 - 3, 0x7FFFF) * 32 + 17)
    selain
        // kelompok 32 byte, hanya bila tujuan tidak menindih 32 byte di depan asal
        a6_3(0xCB000000, 17, 0, 1)
        a6_geser_kanan(17, 17, 5, 8, 0)
        a6_w(0xB4000000 + 8 * 32 + 17)
        a6_geser_kanan(17, 6, pecah, 8, 0)
        a6_w(0xB4000000 + 6 * 32 + 17)
        // ldp q16, q17, [x1], #32 ; stp q16, q17, [x0], #32
        a6_w(0xACC10000 + 17 * 1024 + 1 * 32 + 16)
        a6_w(0xAC810000 + 17 * 1024 + 0 * 32 + 16)
        a6_tambah(17, 17, 1, 8, 2)
        a6_w(0xB5000000 + bitAND(0 - 3, 0x7FFFF) * 32 + 17)
        // sisa: x6 = x6 mod kelompok
        a6_w(0x92400000 + (pecah - 1) * 1024 + 6 * 33)
    akhir
    jika kode == 0xAA maka a6_w(0x92400000 + (pecah - 1) * 1024 + 6 * 33) akhir
    // sisanya satu per satu
    jika kode == 0xAA maka
        a6_w(0xB4000000 + 4 * 32 + 6)
        a6_w(simpan)
        a6_tambah(6, 6, 1, 8, 2)
        kembali a6_w(0xB5000000 + bitAND(0 - 2, 0x7FFFF) * 32 + 6)
    akhir
    a6_w(0xB4000000 + 5 * 32 + 6)
    a6_w(muat)
    a6_w(simpan)
    a6_tambah(6, 6, 1, 8, 2)
    kembali a6_w(0xB5000000 + bitAND(0 - 3, 0x7FFFF) * 32 + 6)
}

// pecahan dan vektor

tak_aman fungsi a6_vek(penunjuk<angka64> o, angka64 ukuran, angka64 bantu) -> angka64 {
    // register vektor yang memuat operan (ukuran 2^n byte); -1 bila bukan xmm atau memori
    jika o[0] == 1 maka
        jika o[3] != 1 maka kembali 0 - 1 akhir
        kembali o[2]
    akhir
    jika o[0] != 2 maka kembali 0 - 1 akhir
    a6_alamat(o, ukuran)
    a6_ls(ukuran, 17, bantu)
    kembali bantu
}

tak_aman fungsi a6_gabung_atas(angka64 kelas, angka64 kode, angka64 d) -> angka64 {
    // Hitungan skalar x86 tidak menyentuh sisa register, ARM64 menolkannya. Codegen tidak pernah memakai
    // sisa itu; kode di asm { } mungkin. Hasilnya sudah ada di v17, tinggal disisipkan ke bagian bawah d
    jika kelas == 21 dan bitAND(kode, 255) != 0x5A maka kembali a6_w(0x6E040400 + 17 * 32 + d) akhir
    jika kelas == 20 dan bitAND(kode, 255) == 0x5A maka kembali a6_w(0x6E040400 + 17 * 32 + d) akhir
    kembali a6_w(0x6E080400 + 17 * 32 + d)
}

tak_aman fungsi a6_tiga(angka64 a1, angka64 a2, angka64 a3, angka64 d, angka64 m) -> angka64 {
    // tiga instruksi: v17 = a1(d, m), v18 = a2(d, m), d = a3(v17, v18)
    a6_w(a1 + m * 0x10000 + d * 32 + 17)
    a6_w(a2 + m * 0x10000 + d * 32 + 18)
    kembali a6_w(a3 + 18 * 0x10000 + 17 * 32 + d)
}

tak_aman fungsi a6_kemas(angka64 a1, angka64 d, angka64 m) -> angka64 {
    // pack: d ke separuh bawah, m ke separuh atas
    a6_w(a1 + d * 32 + 17)
    a6_w(a1 + 0x40000000 + m * 32 + 17)
    kembali a6_w(0x4EA01C00 + 17 * 0x10000 + 17 * 32 + d)
}

tak_aman fungsi a6_bulat(angka64 byte_, angka64 d, angka64 m) -> angka64 {
    // SSE2 bilangan bulat (66 0F xx), d = d op m
    angka64 nm = m * 0x10000 + d * 33
    // punpckl, punpckh: zip1, zip2
    jika byte_ >= 0x60 dan byte_ <= 0x62 maka kembali a6_w(0x4E003800 + (byte_ - 0x60) * 0x400000 + nm) akhir
    jika byte_ >= 0x68 dan byte_ <= 0x6A maka kembali a6_w(0x4E007800 + (byte_ - 0x68) * 0x400000 + nm) akhir
    jika byte_ >= 0x64 dan byte_ <= 0x66 maka kembali a6_w(0x4E203400 + (byte_ - 0x64) * 0x400000 + nm) akhir
    // packsswb, packuswb, packssdw
    jika byte_ == 0x63 maka kembali a6_kemas(0x0E214800, d, m) akhir
    jika byte_ == 0x67 maka kembali a6_kemas(0x2E212800, d, m) akhir
    jika byte_ == 0x6B maka kembali a6_kemas(0x0E614800, d, m) akhir
    // pmullw, pmulhuw, pmulhw, pmaddwd
    jika byte_ == 0xD5 maka kembali a6_w(0x4E609C00 + nm) akhir
    jika byte_ == 0xE4 maka kembali a6_tiga(0x2E60C000, 0x6E60C000, 0x4E405800, d, m) akhir
    jika byte_ == 0xE5 maka kembali a6_tiga(0x0E60C000, 0x4E60C000, 0x4E405800, d, m) akhir
    jika byte_ == 0xF5 maka kembali a6_tiga(0x0E60C000, 0x4E60C000, 0x4EA0BC00, d, m) akhir
    jika byte_ == 0xF4 maka
        // pmuludq: kata genap dikumpulkan dulu
        a6_w(0x4E801800 + d * 0x10000 + d * 32 + 17)
        a6_w(0x4E801800 + m * 0x10000 + m * 32 + 18)
        kembali a6_w(0x2EA0C000 + 18 * 0x10000 + 17 * 32 + d)
    akhir
    jika byte_ == 0xF6 maka
        // psadbw
        a6_w(0x6E207400 + m * 0x10000 + d * 32 + 17)
        a6_w(0x6E202800 + 17 * 32 + 17)
        a6_w(0x6E602800 + 17 * 32 + 17)
        kembali a6_w(0x6EA02800 + 17 * 32 + d)
    akhir
    // jenuh, terkecil, terbesar, rata-rata
    jika byte_ == 0xD8 atau byte_ == 0xD9 maka kembali a6_w(0x6E202C00 + (byte_ - 0xD8) * 0x400000 + nm) akhir
    jika byte_ == 0xDC atau byte_ == 0xDD maka kembali a6_w(0x6E200C00 + (byte_ - 0xDC) * 0x400000 + nm) akhir
    jika byte_ == 0xE8 atau byte_ == 0xE9 maka kembali a6_w(0x4E202C00 + (byte_ - 0xE8) * 0x400000 + nm) akhir
    jika byte_ == 0xEC atau byte_ == 0xED maka kembali a6_w(0x4E200C00 + (byte_ - 0xEC) * 0x400000 + nm) akhir
    jika byte_ == 0xDA maka kembali a6_w(0x6E206C00 + nm) akhir
    jika byte_ == 0xDE maka kembali a6_w(0x6E206400 + nm) akhir
    jika byte_ == 0xEA maka kembali a6_w(0x4E606C00 + nm) akhir
    jika byte_ == 0xEE maka kembali a6_w(0x4E606400 + nm) akhir
    jika byte_ == 0xE0 maka kembali a6_w(0x6E201400 + nm) akhir
    jika byte_ == 0xE3 maka kembali a6_w(0x6E601400 + nm) akhir
    // pandn: m dan bukan d
    jika byte_ == 0xDF maka kembali a6_w(0x4E601C00 + d * 0x10000 + m * 32 + d) akhir
    // psubb, psubw, psubd, psubq
    jika byte_ >= 0xF8 dan byte_ <= 0xFB maka kembali a6_w(0x6E208400 + (byte_ - 0xF8) * 0x400000 + nm) akhir
    kembali 0
}

tak_aman fungsi a6_aritmetika(angka64 kelas, angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b) -> angka64 {
    // kelas 20 (double), 21 (float), 22 (16 byte)
    jika a[0] != 1 atau a[3] != 1 maka kembali 0 akhir
    angka64 d = a[2]
    angka64 ukuran = 3
    jika kelas == 21 maka ukuran = 2 akhir
    jika kelas == 22 maka ukuran = 4 akhir
    angka64 byte_ = bitAND(kode, 255)
    // xorpd r, r dan pxor r, r: nol
    jika kelas == 22 dan b[0] == 1 dan b[2] == d dan (byte_ == 0x57 atau byte_ == 0xEF) maka kembali a6_w(0x6F00E400 + d) akhir
    angka64 m = a6_vek(b, ukuran, 16)
    jika m < 0 maka kembali 0 akhir
    angka64 nm = m * 0x10000 + d * 33
    jika kelas == 22 maka
        // dua double atau 16 byte sekaligus
        jika kode >= 0x66030000 maka
            jika byte_ == 0 maka
                // pshufb: indeks dengan bit 7 menghasilkan 0; tbl sudah begitu untuk indeks di atas 15
                a6_w(0x4F04E5F1)
                a6_w(0x4E201C00 + m * 0x10000 + 17 * 32 + 17)
                kembali a6_w(0x4E000000 + 17 * 0x10000 + d * 33)
            akhir
            // AES: aese/aesd meng-xor kunci di awal, aesenc/aesdec di akhir, jadi dipakai kunci nol
            jika byte_ == 0xDB maka kembali a6_w(0x4E287800 + m * 32 + d) akhir
            a6_w(0x6F00E411)
            jika m == d maka
                a6_w(0x4EA01C00 + m * 0x10000 + m * 32 + 16)
                m = 16
            akhir
            jika byte_ <= 0xDD maka a6_w(0x4E284800 + 17 * 32 + d) selain a6_w(0x4E285800 + 17 * 32 + d) akhir
            jika byte_ == 0xDC maka a6_w(0x4E286800 + d * 33) akhir
            jika byte_ == 0xDE maka a6_w(0x4E287800 + d * 33) akhir
            kembali a6_w(0x6E201C00 + m * 0x10000 + d * 33)
        akhir
        jika byte_ == 0x54 atau byte_ == 0xDB maka kembali a6_w(0x4E201C00 + nm) akhir
        // andnpd: d = m dan bukan d
        jika byte_ == 0x55 maka kembali a6_w(0x4E601C00 + d * 0x10000 + m * 32 + d) akhir
        jika byte_ == 0x56 atau byte_ == 0xEB maka kembali a6_w(0x4EA01C00 + nm) akhir
        jika byte_ == 0x57 atau byte_ == 0xEF maka kembali a6_w(0x6E201C00 + nm) akhir
        jika byte_ == 0x58 maka kembali a6_w(0x4E60D400 + nm) akhir
        jika byte_ == 0x59 maka kembali a6_w(0x6E60DC00 + nm) akhir
        jika byte_ == 0x5C maka kembali a6_w(0x4EE0D400 + nm) akhir
        jika byte_ == 0x5E maka kembali a6_w(0x6E60FC00 + nm) akhir
        jika byte_ >= 0x74 dan byte_ <= 0x76 maka kembali a6_w(0x6E208C00 + (byte_ - 0x74) * 0x400000 + nm) akhir
        jika byte_ == 0x14 atau byte_ == 0x6C maka kembali a6_w(0x4EC03800 + nm) akhir
        jika byte_ == 0x15 atau byte_ == 0x6D maka kembali a6_w(0x4EC07800 + nm) akhir
        jika byte_ >= 0xFC maka kembali a6_w(0x4E208400 + (byte_ - 0xFC) * 0x400000 + nm) akhir
        jika byte_ == 0xD4 maka kembali a6_w(0x4EE08400 + nm) akhir
        kembali a6_bulat(byte_, d, m)
    akhir
    angka64 t = 0x400000
    jika kelas == 21 maka t = 0 akhir
    jika byte_ == 0x2E atau byte_ == 0x2F maka
        A6_bendera = 7
        kembali a6_w(0x1E202000 + t + m * 0x10000 + d * 32)
    akhir
    jika A6_urut == 1 maka
        a6_skalar(byte_, t, 17, d, m)
        kembali a6_gabung_atas(kelas, kode, d)
    akhir
    kembali a6_skalar(byte_, t, d, d, m)
}

tak_aman fungsi a6_skalar(angka64 byte_, angka64 t, angka64 d, angka64 n, angka64 m) -> angka64 {
    // d = n op m; t = 0x400000 untuk double, 0 untuk float
    angka64 nm = m * 0x10000 + n * 32 + d
    jika byte_ == 0x51 maka kembali a6_w(0x1E21C000 + t + m * 32 + d) akhir
    jika byte_ == 0x58 maka kembali a6_w(0x1E202800 + t + nm) akhir
    jika byte_ == 0x59 maka kembali a6_w(0x1E200800 + t + nm) akhir
    jika byte_ == 0x5C maka kembali a6_w(0x1E203800 + t + nm) akhir
    jika byte_ == 0x5E maka kembali a6_w(0x1E201800 + t + nm) akhir
    // cvtsd2ss dan cvtss2sd
    jika byte_ == 0x5A dan t != 0 maka kembali a6_w(0x1E624000 + m * 32 + d) akhir
    jika byte_ == 0x5A maka kembali a6_w(0x1E22C000 + m * 32 + d) akhir
    jika byte_ == 0x5D atau byte_ == 0x5F maka
        // minsd a, b = a < b ? a : b, juga untuk NaN dan nol bertanda. Tidak menyentuh bendera
        // fcmgt d18, m, n (min) atau n, m (max); lalu bsl
        jika byte_ == 0x5D maka
            a6_w(0x7EA0E400 + t + n * 0x10000 + m * 32 + 18)
        selain
            a6_w(0x7EA0E400 + t + m * 0x10000 + n * 32 + 18)
        akhir
        a6_w(0x2E601C00 + m * 0x10000 + n * 32 + 18)
        kembali a6_w(0x1E604000 + 18 * 32 + d)
    akhir
    kembali 0
}

tak_aman fungsi a6_pindah_vek(angka64 kelas, penunjuk<angka64> a, penunjuk<angka64> b) -> angka64 {
    // movsd movss movapd movdqa movq movd (23..28)
    angka64 ukuran = 4
    jika kelas == 23 atau kelas == 27 maka ukuran = 3 akhir
    jika kelas == 24 atau kelas == 28 maka ukuran = 2 akhir
    jika a[0] == 1 dan a[3] == 1 maka
        jika b[0] == 2 maka
            a6_alamat(b, ukuran)
            kembali a6_ls(ukuran, 17, a[2])
        akhir
        jika b[0] != 1 maka kembali 0 akhir
        jika b[3] == 1 maka
            jika ukuran == 4 maka kembali a6_w(0x4EA01C00 + b[2] * 0x10000 + b[2] * 32 + a[2]) akhir
            jika kelas == 27 maka kembali a6_w(0x1E604000 + b[2] * 32 + a[2]) akhir
            // movsd dan movss antarregister hanya mengganti bagian bawah
            jika kelas == 23 maka kembali a6_w(0x6E080400 + b[2] * 32 + a[2]) akhir
            jika kelas == 24 maka kembali a6_w(0x6E040400 + b[2] * 32 + a[2]) akhir
            kembali 0
        akhir
        jika kelas == 27 maka kembali a6_w(0x9E670000 + a6_r(b[2]) * 32 + a[2]) akhir
        jika kelas == 28 maka kembali a6_w(0x1E270000 + a6_r(b[2]) * 32 + a[2]) akhir
        kembali 0
    akhir
    jika b[0] != 1 atau b[3] != 1 maka kembali 0 akhir
    jika a[0] == 2 maka
        a6_alamat(a, ukuran)
        kembali a6_ls(ukuran, 16, b[2])
    akhir
    jika a[0] != 1 maka kembali 0 akhir
    jika kelas == 27 maka kembali a6_w(0x9E660000 + b[2] * 32 + a6_r(a[2])) akhir
    jika kelas == 28 maka kembali a6_w(0x1E260000 + b[2] * 32 + a6_r(a[2])) akhir
    kembali 0
}

tak_aman fungsi a6_ubah(angka64 kelas, angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b) -> angka64 {
    // cvtsi2sd (29), cvttsd2si dan cvtsd2si (30), pmovmskb (31)
    jika kelas == 29 maka
        jika a[0] != 1 atau a[3] != 1 maka kembali 0 akhir
        angka64 r = a6_isi(b, b[1], 9)
        jika A6_urut == 1 maka
            a6_w(0x1E620000 + a6_sf(b[1]) + r * 32 + 17)
            kembali a6_gabung_atas(29, 0, a[2])
        akhir
        kembali a6_w(0x1E620000 + a6_sf(b[1]) + r * 32 + a[2])
    akhir
    jika a[0] != 1 atau a[3] != 0 maka kembali 0 akhir
    angka64 d = a6_r(a[2])
    jika kelas == 30 maka
        angka64 m = a6_vek(b, 3, 16)
        jika m < 0 maka kembali 0 akhir
        // x86 menghasilkan 0x8000... untuk NaN dan yang tidak muat; ARM64 menjepit ke batasnya.
        // fcmgt d17, d18 (2^63 atau 2^31), m: semua bit 1 bila m kurang dari batas atas dan bukan NaN
        angka64 k = 0x1E780000
        jika bitAND(kode, 1) == 1 maka k = 0x1E600000 akhir
        jika a[1] == 8 maka a6_w(0xD2E87C00 + 9) selain a6_w(0xD2E83C00 + 9) akhir
        a6_w(0x9E670000 + 9 * 32 + 18)
        a6_w(0x7EE0E400 + m * 0x10000 + 18 * 32 + 17)
        // cvtsd2si membulatkan ke genap terdekat, sama dengan fcvtns
        a6_w(k + a6_sf(a[1]) + m * 32 + 9)
        a6_w(0x9E660000 + 17 * 32 + 10)
        angka64 sf = a6_sf(a[1])
        a6_3(0x0A000000 + sf, 9, 9, 10)
        a6_3(0x2A2003E0 + sf, 10, 0, 10)
        // and x10, x10, #0x8000...
        jika a[1] == 8 maka a6_w(0x92410000 + 10 * 33) selain a6_w(0x12010000 + 10 * 33) akhir
        kembali a6_3(0x2A000000 + sf, d, 9, 10)
    akhir
    jika b[0] != 1 atau b[3] != 1 maka kembali 0 akhir
    // bit teratas setiap byte dikumpulkan: and dengan 1, 2, 4 ... 128 lalu dijumlahkan berpasangan
    a6_konst(9, 0x8040201008040201, 8)
    a6_w(0x4E080C00 + 9 * 32 + 16)
    a6_w(0x4E20A800 + b[2] * 32 + 17)
    a6_w(0x4E201C00 + 16 * 0x10000 + 17 * 33)
    a6_w(0x4E20BC00 + 17 * 0x10000 + 17 * 33)
    a6_w(0x4E20BC00 + 17 * 0x10000 + 17 * 33)
    a6_w(0x4E20BC00 + 17 * 0x10000 + 17 * 33)
    kembali a6_w(0x0E023C00 + 17 * 32 + d)
}

tak_aman fungsi a6_acak(angka64 kelas, angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b) -> angka64 {
    // aeskeygenassist pclmulqdq pshufd palignr (47), geseran dengan angka (48)
    penunjuk<angka64> c = b + 8
    jika a[0] != 1 atau a[3] != 1 maka kembali 0 akhir
    angka64 d = a[2]
    angka64 byte_ = bitAND(kode, 255)
    angka64 i = 0
    jika kelas == 48 maka
        jika b[0] != 3 atau b[6] != 0 maka kembali 0 akhir
        angka64 g = b[5]
        angka64 nomor = bitAND(bitKanan(kode, 20), 7)
        jika g < 0 maka kembali 0 akhir
        jika nomor == 3 atau nomor == 7 maka
            // psrldq, pslldq: geser byte lewat ext dengan nol
            jika g > 15 maka kembali a6_w(0x6F00E400 + d) akhir
            jika g == 0 maka kembali 1 akhir
            a6_w(0x6F00E411)
            jika nomor == 3 maka kembali a6_w(0x6E000000 + 17 * 0x10000 + g * 2048 + d * 33) akhir
            kembali a6_w(0x6E000000 + d * 0x10000 + (16 - g) * 2048 + 17 * 32 + d)
        akhir
        angka64 lebar = 64
        jika byte_ == 0x72 maka lebar = 32 akhir
        jika byte_ == 0x71 maka lebar = 16 akhir
        jika g == 0 maka kembali 1 akhir
        jika nomor == 4 maka
            // psraw, psrad: lebih dari lebarnya sama dengan mengulang bit tandanya
            jika g >= lebar maka g = lebar - 1 akhir
            kembali a6_w(0x4F000400 + (lebar * 2 - g) * 0x10000 + d * 33)
        akhir
        jika g >= lebar maka kembali a6_w(0x6F00E400 + d) akhir
        jika nomor == 2 maka kembali a6_w(0x6F000400 + (lebar * 2 - g) * 0x10000 + d * 33) akhir
        kembali a6_w(0x4F005400 + (lebar + g) * 0x10000 + d * 33)
    akhir
    jika c[0] != 3 atau c[6] != 0 maka kembali 0 akhir
    angka64 v = c[5]
    jika byte_ == 0x44 maka
        // pclmulqdq: bit 0 memilih separuh a, bit 4 separuh b
        angka64 m = a6_vek(b, 4, 16)
        jika m < 0 maka kembali 0 akhir
        a6_w(0x5E080400 + bitAND(v, 1) * 0x100000 + d * 32 + 17)
        a6_w(0x5E080400 + bitAND(bitKanan(v, 4), 1) * 0x100000 + m * 32 + 18)
        kembali a6_w(0x0EE0E000 + 18 * 0x10000 + 17 * 32 + d)
    akhir
    angka64 s = a6_vek(b, 4, 16)
    jika s < 0 maka kembali 0 akhir
    jika byte_ == 0x70 maka
        // pshufd: empat ins ke v17
        selama i < 4 {
            a6_w(0x6E040400 + i * 0x80000 + bitAND(bitKanan(v, i * 2), 3) * 0x2000 + s * 32 + 17)
            i += 1
        }
        kembali a6_w(0x4EA01C00 + 17 * 0x10000 + 17 * 32 + d)
    akhir
    jika byte_ == 0x0F maka
        jika v > 15 maka kembali 0 akhir
        kembali a6_w(0x6E000000 + d * 0x10000 + v * 2048 + s * 32 + d)
    akhir
    jika byte_ != 0xDF maka kembali 0 akhir
    // aeskeygenassist: SubWord kata 1 dan 3. aese atas empat kata yang sama tidak terpengaruh ShiftRows
    a6_w(0x6F00E413)
    a6_w(0x4E0C0400 + s * 32 + 17)
    a6_w(0x4E1C0400 + s * 32 + 18)
    a6_w(0x4E284800 + 19 * 32 + 17)
    a6_w(0x4E284800 + 19 * 32 + 18)
    // hasil: [SubWord(k1), RotWord(SubWord(k1)) ^ v, SubWord(k3), RotWord(SubWord(k3)) ^ v]
    a6_w(0x1E260000 + 17 * 32 + 9)
    a6_w(0x1E260000 + 18 * 32 + 10)
    a6_w(0x4E041C00 + 9 * 32 + d)
    a6_w(0x13800000 + 9 * 0x10000 + 8 * 1024 + 9 * 33)
    a6_konst(11, v, 4)
    a6_3(0x4A000000, 9, 9, 11)
    a6_w(0x4E0C1C00 + 9 * 32 + d)
    a6_w(0x4E141C00 + 10 * 32 + d)
    a6_w(0x13800000 + 10 * 0x10000 + 8 * 1024 + 10 * 33)
    a6_3(0x4A000000, 10, 10, 11)
    kembali a6_w(0x4E1C1C00 + 10 * 32 + d)
}

// x87: 80 bit, tidak ada padanannya di ARM64. Dikerjakan rutin __x7_* dengan bilangan bulat (lihat a6_x87)

tak_aman fungsi a6_x7(teks nama, penunjuk<angka64> o) -> angka64 {
    // panggil rutin dengan rax = alamat operan memori; semua register tetap
    jika o[0] == 2 maka
        a6_alamat(o, 0)
        jika A6_label != 0 maka
            rk_catat(A6_label, A6_jarak, 6, RK_kode - RK_kode0)
            a6_w(0x91000000 + 16 * 33)
        selain
            jika A6_indeks >= 0 maka
                a6_w(0x8B000000 + A6_indeks * 0x10000 + A6_skala * 1024 + A6_dasar * 32 + 16)
            selain
                a6_tambah(16, A6_dasar, A6_jarak, 8, 0)
            akhir
        akhir
        // str x8, [x20, #-8]! ; mov x8, x16
        a6_w(0xF81F8E88)
        a6_salin_reg(8, 16, 8)
        a6_panggil_nama(nama)
        a6_w(0xF8408688)
    selain
        a6_panggil_nama(nama)
    akhir
    A6_bendera = 0
    kembali 1
}

tak_aman fungsi a6_x7_kata(teks nama, angka64 opc, angka64 t) -> angka64 {
    // muat (1) atau simpan (0) kata 16 bit milik x87 di label `nama`
    penunjuk<angka8> p = alamat(nama)
    rk_baca_kata(alamat(p))
    angka64 e_ = RK_kata
    a6_catat_label(16, e_, 0)
    rk_catat(e_, 0, 9, RK_kode - RK_kode0)
    kembali a6_w(0x79000000 + opc * 0x400000 + 16 * 32 + t)
}

tak_aman fungsi a6_x87(angka64 kelas, angka64 kode, penunjuk<angka64> a, penunjuk<angka64> b, angka64 n) -> angka64 {
    jika kelas == 35 maka
        jika a[0] == 1 maka
            jika a[3] != 2 maka kembali 0 akhir
            jika kode == 0 dan a[2] == 0 maka kembali a6_x7("__x7_fld0", a) akhir
            jika kode == 0 dan a[2] == 1 maka kembali a6_x7("__x7_fld1st", a) akhir
            jika kode == 1 dan a[2] == 0 maka kembali a6_x7("__x7_buang", a) akhir
            jika kode == 1 dan a[2] == 1 maka kembali a6_x7("__x7_fstp1", a) akhir
            kembali 0
        akhir
        jika kode == 0 dan a[1] == 8 maka kembali a6_x7("__x7_fldq", a) akhir
        jika kode == 0 dan a[1] == 10 maka kembali a6_x7("__x7_fldt", a) akhir
        jika kode == 1 dan a[1] == 8 maka kembali a6_x7("__x7_fstpq", a) akhir
        jika kode == 1 dan a[1] == 10 maka kembali a6_x7("__x7_fstpt", a) akhir
        jika kode == 2 dan a[1] == 8 maka kembali a6_x7("__x7_fildq", a) akhir
        jika kode == 3 dan a[1] == 8 maka kembali a6_x7("__x7_fistpq", a) akhir
        jika kode == 3 dan a[1] == 4 maka kembali a6_x7("__x7_fistpd", a) akhir
        kembali 0
    akhir
    jika kelas == 36 maka
        // fldcw (5), fnstcw (7)
        jika kode == 5 maka
            a6_muat(9, a, 2)
            kembali a6_x7_kata("__x7_cw", 0, 9)
        akhir
        a6_x7_kata("__x7_cw", 1, 9)
        kembali a6_simpan(9, a, 2)
    akhir
    jika kelas == 37 maka
        a6_x7_kata("__x7_sw", 1, 9)
        kembali a6_sisip(a, 9)
    akhir
    jika kelas == 40 dan (n == 0 atau (n == 1 dan a[2] == 1)) maka
        a[0] = 0
        kembali a6_x7("__x7_fxch", a)
    akhir
    jika n != 2 maka kembali 0 akhir
    jika kelas == 38 dan a[2] == 1 maka
        jika kode == 0xC0DE maka kembali a6_x7("__x7_faddp", a) akhir
        jika kode == 0xC8DE maka kembali a6_x7("__x7_fmulp", a) akhir
        jika kode == 0xF8DE maka kembali a6_x7("__x7_fdivp", a) akhir
        jika kode == 0xE8DE maka kembali a6_x7("__x7_fsubp", a) akhir
        kembali 0
    akhir
    jika kelas == 39 dan a[2] == 0 dan b[2] == 1 dan bitAND(kode, 255) == 0xDF maka
        // hasilnya 0, 1, atau 2 di x9: kurang, sama, lebih. Dibandingkan dengan 1 sebagai bilangan tak bertanda
        a6_x7("__x7_fcomip", a)
        a6_x7_kata("__x7_banding", 1, 9)
        A6_bendera = 1
        kembali a6_tambah(31, 9, 1, 8, 3)
    akhir
    jika kelas == 39 dan a[2] == 1 dan b[2] == 0 dan kode == 0xE0D8 maka kembali a6_x7("__x7_fsub1", a) akhir
    kembali 0
}

tak_aman fungsi a6_tanpa_operan(angka64 kode, penunjuk<angka64> o) -> angka64 {
    o[0] = 0
    jika kode == 0xC3 maka
        a6_w(0xF840869E)
        kembali a6_w(0xD65F03C0)
    akhir
    jika kode == 0xC9 maka
        // leave
        a6_salin_reg(20, 29, 8)
        kembali a6_w(0xF840869D)
    akhir
    jika kode == 0x050F maka
        a6_panggil_nama("__a6_sys")
        A6_bendera = 0
        kembali 1
    akhir
    jika kode == 0x0B0F maka kembali a6_w(0) akhir
    jika kode == 0xA20F maka
        a6_panggil_nama("__a6_cpuid")
        A6_bendera = 0
        kembali 1
    akhir
    jika kode == 0x310F maka
        // rdtsc: penghitung waktu virtual, separuh bawah di eax dan separuh atas di edx
        a6_w(0xD53BE040 + 9)
        a6_geser_kanan(2, 9, 32, 8, 0)
        kembali a6_salin_reg(8, 9, 4)
    akhir
    jika kode == 0x90F3 maka kembali a6_w(0xD503203F) akhir
    jika kode == 0x90 maka kembali a6_w(0xD503201F) akhir
    jika kode == 0x9948 maka kembali a6_geser_kanan(2, 8, 63, 8, 1) akhir
    jika kode == 0x99 maka kembali a6_geser_kanan(2, 8, 31, 4, 1) akhir
    // cdqe, cwde
    jika kode == 0x9848 maka kembali a6_w(0x93407C00 + 8 * 33) akhir
    jika kode == 0x98 maka kembali a6_w(0x13003C00 + 8 * 33) akhir
    // cld: arah selalu maju
    jika kode == 0xFC maka kembali 1 akhir
    jika kode == 0xE0D9 maka kembali a6_x7("__x7_fchs", o) akhir
    jika kode == 0xE1D9 maka kembali a6_x7("__x7_fabs", o) akhir
    jika kode == 0xE8D9 maka kembali a6_x7("__x7_satu", o) akhir
    jika kode == 0xECD9 maka kembali a6_x7("__x7_lg2", o) akhir
    jika kode == 0xEDD9 maka kembali a6_x7("__x7_ln2", o) akhir
    jika kode == 0xF0D9 maka kembali a6_x7("__x7_f2xm1", o) akhir
    jika kode == 0xF1D9 maka kembali a6_x7("__x7_fyl2x", o) akhir
    jika kode == 0xF8D9 maka kembali a6_x7("__x7_fprem", o) akhir
    jika kode == 0xFCD9 maka kembali a6_x7("__x7_frndint", o) akhir
    jika kode == 0xFDD9 maka kembali a6_x7("__x7_fscale", o) akhir
    jika kode == 0xFED9 maka kembali a6_x7("__x7_fsin", o) akhir
    jika kode == 0xFFD9 maka kembali a6_x7("__x7_fcos", o) akhir
    jika kode == 0xE2DB maka kembali a6_x7_kata("__x7_sw", 0, 31) akhir
    kembali 0
}

// satu baris

tak_aman fungsi a6_baris(angka64 kelas, angka64 kode, penunjuk<angka64> a, angka64 n, angka64 awalan, angka64 p) -> angka64 {
    // awalan: 0 tanpa, 1 lock, 2 rep. p: akhir baris ini, untuk melihat siapa yang membaca benderanya
    penunjuk<angka64> b = a + 8
    A6_perlu = 0
    jika kelas == 1 atau kelas == 3 atau (kelas >= 4 dan kelas <= 7) atau kelas == 16 atau kelas == 44 maka
        penunjuk<angka8> pp = p
        A6_perlu = a6_intip(pp)
    akhir
    jika kelas == 34 maka kembali 0 akhir
    jika awalan == 2 maka
        jika kelas != 33 maka kembali 0 akhir
        kembali a6_teks(kode, 1)
    akhir
    jika awalan == 1 maka
        jika n < 1 atau a[0] != 2 maka kembali 0 akhir
        kembali a6_atom(kelas, kode, a, b, 1)
    akhir
    jika kelas == 32 maka kembali a6_tanpa_operan(kode, a) akhir
    jika kelas == 33 maka kembali a6_teks(kode, 0) akhir
    jika kelas == 40 maka kembali a6_x87(kelas, kode, a, b, n) akhir
    jika n == 0 maka kembali 0 akhir
    angka64 u = a[1]
    jika kelas == 1 maka
        jika n != 2 maka kembali 0 akhir
        kembali a6_hitung(kode, a, b)
    akhir
    jika kelas == 2 maka
        jika n != 2 atau (a[0] == 1 dan a[3] != 0 dan a[3] != 3) maka kembali 0 akhir
        jika b[0] == 1 dan b[3] != 0 dan b[3] != 3 maka kembali 0 akhir
        kembali a6_mov(a, b)
    akhir
    jika kelas == 3 maka
        jika n != 2 maka kembali 0 akhir
        kembali a6_hitung(8, a, b)
    akhir
    jika kelas == 4 maka
        jika n != 2 maka kembali 0 akhir
        kembali a6_geser(kode, a, b)
    akhir
    jika kelas == 5 maka
        jika n != 1 maka kembali 0 akhir
        kembali a6_satu(kode, a)
    akhir
    jika kelas == 6 maka kembali a6_kali(a, b, n) akhir
    jika kelas == 7 maka
        // inc, dec: CF tidak berubah, jadi syarat yang membaca CF tidak bisa dijawab
        jika n != 1 atau a[0] == 3 maka kembali 0 akhir
        b[0] = 3
        b[1] = 0
        b[5] = 1
        b[6] = 0
        angka64 jadi = a6_hitung(kode * 5, a, b)
        jika A6_bendera != 0 maka A6_bendera = 4 akhir
        kembali jadi
    akhir
    jika kelas == 8 maka
        jika n != 1 atau (a[0] != 3 dan u != 8) maka kembali 0 akhir
        angka64 r = a6_isi(a, 8, 9)
        jika a[0] == 3 dan a[6] != 0 maka kembali 0 akhir
        // str dengan penulisan balik tidak boleh menyimpan register dasarnya sendiri
        jika r == 20 maka
            a6_salin_reg(9, 20, 8)
            r = 9
        akhir
        kembali a6_w(0xF81F8E80 + r)
    akhir
    jika kelas == 9 maka
        jika n != 1 atau u != 8 maka kembali 0 akhir
        jika a[0] == 1 maka
            jika a[2] == 4 maka kembali a6_w(0xF9400294) akhir
            kembali a6_w(0xF8408680 + a6_r(a[2]))
        akhir
        a6_w(0xF8408689)
        kembali a6_simpan(9, a, 8)
    akhir
    jika kelas == 10 maka
        jika n != 1 atau a[0] != 3 atau a[6] == 0 atau a[5] != 0 maka kembali 0 akhir
        angka64 c = a6_syarat(kode)
        jika c < 0 maka kembali 0 akhir
        jika c < 100 maka kembali a6_lompat(a[6], c) akhir
        kembali a6_lompat_gabungan(a[6], c)
    akhir
    jika kelas == 11 atau kelas == 12 maka
        jika n != 1 maka kembali 0 akhir
        jika a[0] == 3 maka
            jika a[6] == 0 atau a[5] != 0 maka kembali 0 akhir
            jika kelas == 12 maka kembali a6_panggil(a[6]) akhir
            A6_bendera = 0
            kembali a6_lompat(a[6], 14)
        akhir
        angka64 t = a6_isi(a, 8, 9)
        jika kelas == 11 maka
            A6_bendera = 0
            kembali a6_w(0xD61F0000 + t * 32)
        akhir
        a6_w(0x1000007E)
        a6_w(0xF81F8E9E)
        A6_bendera = 10
        kembali a6_w(0xD63F0000 + t * 32)
    akhir
    jika kelas == 13 maka
        jika n != 2 atau a[0] != 1 atau u < 4 atau b[0] == 3 maka kembali 0 akhir
        angka64 cc = a6_syarat(kode)
        jika cc < 0 maka kembali 0 akhir
        angka64 s = a6_isi(b, u, 9)
        kembali a6_pilih(a6_r(a[2]), s, a6_r(a[2]), cc, a6_sf(u))
    akhir
    jika kelas == 14 maka
        jika n != 1 atau u != 1 maka kembali 0 akhir
        angka64 cs = a6_syarat(kode)
        jika cs < 0 maka kembali 0 akhir
        a6_konst(9, 1, 4)
        a6_pilih(9, 9, 31, cs, 0)
        jika a[0] == 2 maka kembali a6_simpan(9, a, 1) akhir
        kembali a6_sisip(a, 9)
    akhir
    jika n == 1 maka
        jika kelas == 42 maka
            jika a[0] != 1 atau u < 4 maka kembali 0 akhir
            angka64 rb = a6_r(a[2])
            jika u == 8 maka kembali a6_w(0xDAC00C00 + rb * 33) akhir
            kembali a6_w(0x5AC00800 + rb * 33)
        akhir
        jika kelas == 43 maka
            jika a[0] != 2 maka kembali 0 akhir
            // bendera pecahan: IOC DZC OFC UFC IXC (bit 0..4) = IE ZE OE UE PE (bit 0, 2..5)
            jika kode == 2 maka
                a6_muat(9, a, 4)
                // hanya keadaan bawaan (0x1F80) yang dikenal: bendera saja yang diatur
                a6_w(0x12000000 + 9 * 32 + 10)
                a6_geser_kanan(9, 9, 1, 4, 0)
                a6_w(0x121F0C00 + 9 * 33)
                a6_3(0x2A000000, 9, 9, 10)
                kembali a6_w(0xD51B4420 + 9)
            akhir
            a6_w(0xD53B4420 + 9)
            a6_w(0x12000000 + 9 * 32 + 10)
            a6_w(0x121F0C00 + 9 * 33)
            a6_w(0x2A000000 + 9 * 0x10000 + 1024 + 10 * 32 + 9)
            a6_konst(10, 0x1F80, 4)
            a6_3(0x2A000000, 9, 9, 10)
            kembali a6_simpan(9, a, 4)
        akhir
        // prefetch: petunjuk saja
        jika kelas == 46 maka kembali 1 akhir
        jika kelas == 35 atau kelas == 36 atau kelas == 37 maka kembali a6_x87(kelas, kode, a, b, n) akhir
        kembali 0
    akhir
    jika kelas == 15 maka kembali a6_bit(kode, a, b) akhir
    jika kelas == 16 maka kembali a6_cari_bit(kode, a, b) akhir
    jika kelas == 17 atau kelas == 18 maka
        // movzx movsx movsxd
        jika a[0] != 1 atau u < 4 maka kembali 0 akhir
        angka64 ub = b[1]
        jika kelas == 18 dan ub == 0 maka ub = 4 akhir
        jika ub == 0 atau ub >= u atau b[0] == 3 maka kembali 0 akhir
        angka64 d = a6_r(a[2])
        angka64 bertanda = 0
        jika kelas == 18 atau bitAND(kode, 8) != 0 maka bertanda = 1 akhir
        jika b[0] == 2 maka
            jika bertanda == 0 maka kembali a6_muat(d, b, ub) akhir
            a6_muat(9, b, ub)
        akhir
        angka64 sumber = 9
        jika b[0] == 1 maka sumber = a6_isi(b, ub, 9) akhir
        angka64 imms = (ub * 8 - 1) * 1024 + sumber * 32 + d
        jika bertanda == 0 maka kembali a6_w(0x53000000 + imms) akhir
        jika u == 8 maka kembali a6_w(0x93400000 + imms) akhir
        kembali a6_w(0x13000000 + imms)
    akhir
    jika kelas == 19 maka kembali a6_lea(a, b) akhir
    jika kelas == 41 atau kelas == 44 maka kembali a6_atom(kelas, kode, a, b, 0) akhir
    jika kelas >= 20 dan kelas <= 22 maka kembali a6_aritmetika(kelas, kode, a, b) akhir
    jika kelas >= 23 dan kelas <= 28 maka kembali a6_pindah_vek(kelas, a, b) akhir
    jika kelas >= 29 dan kelas <= 31 maka kembali a6_ubah(kelas, kode, a, b) akhir
    jika kelas == 38 atau kelas == 39 maka kembali a6_x87(kelas, kode, a, b, n) akhir
    jika kelas == 47 atau kelas == 48 maka kembali a6_acak(kelas, kode, a, b) akhir
    // AVX (45) belum ada
    kembali 0
}

// menyusun biner ARM64

tak_aman fungsi a6_ringkas() -> angka64 {
    // seperti rk_ringkas: lompatan bersyarat yang sasarannya lebih dari 1 MB menjadi dua instruksi
    penunjuk<angka64> t = RK_lompat0
    angka64 n = (RK_lompat - RK_lompat0) / 32
    penunjuk<angka64> geser = RK_lompat
    angka64 berubah = 1
    selama berubah == 1 {
        berubah = 0
        angka64 g = 0
        angka64 i = 0
        penunjuk<angka64> r = t
        selama i < n {
            geser[i] = g
            jika r[2] == 32 maka
                g += bitAND(0 - (r[0] + g), r[1] - 1)
            selain
                g += r[3]
            akhir
            r = r + 4
            i += 1
        }
        geser[n] = g
        i = 0
        r = t
        selama i < n {
            jika r[2] != 32 maka
                penunjuk<angka64> e_ = r[1]
                jika e_[4] != 1 maka kembali rk_tak_ada(alamat(e_)) akhir
                jika r[3] == 4 dan r[2] != 78 maka
                    angka64 jauh = e_[5] + geser[e_[6]] - (r[0] + geser[i])
                    jika jauh < 0 - 1048576 atau jauh > 1048568 maka
                        r[3] = 8
                        berubah = 1
                    akhir
                akhir
            akhir
            r = r + 4
            i += 1
        }
    }
    kembali 1
}

tak_aman fungsi a6_susun(penunjuk<angka8> k, angka64 dasar_data, angka64 dasar_bss, angka64 berkas_data) -> angka64 {
    // salin kode sambil menulis lompatan, lalu isi alamat-alamatnya
    penunjuk<angka64> geser = RK_lompat
    penunjuk<angka64> r = RK_lompat0
    angka64 n = (RK_lompat - RK_lompat0) / 32
    angka64 dari_ = RK_kode0
    angka64 ke = alamat(k) + 240
    angka64 awal = ke
    angka64 i = 0
    selama i <= n {
        angka64 sampai = RK_kode
        jika i < n maka sampai = RK_kode0 + r[0] akhir
        rk_salin(ke, dari_, sampai - dari_)
        ke = ke + (sampai - dari_)
        dari_ = sampai
        jika i < n maka
            penunjuk<angka32> w = ke
            jika r[2] == 32 maka
                angka64 ganjal = geser[i + 1] - geser[i]
                angka64 m = 0
                selama m < ganjal / 4 {
                    w[m] = 0xD503201F
                    m += 1
                }
                ke = ke + ganjal
            selain
                penunjuk<angka64> e_ = r[1]
                angka64 jauh = (e_[5] + geser[e_[6]] - (ke - awal)) / 4
                angka64 c = r[2] - 64
                jika c == 14 maka
                    w[0] = angka32(0x14000000 + bitAND(jauh, 0x3FFFFFF))
                selain
                    jika r[3] == 4 maka
                        w[0] = angka32(0x54000000 + bitAND(jauh, 0x7FFFF) * 32 + c)
                    selain
                        // syarat kebalikannya melompati b
                        w[0] = angka32(0x54000040 + bitXOR(c, 1))
                        w[1] = angka32(0x14000000 + bitAND(jauh - 1, 0x3FFFFFF))
                    akhir
                akhir
                ke = ke + r[3]
            akhir
        akhir
        r = r + 4
        i += 1
    }
    // jenis tambalan: 4 alamat 64 bit di data, 5 halaman (adrp), 6 sisa 12 bit (add), 7 bl,
    // 8 sampai 12 sisa 12 bit untuk muat dan simpan 1 sampai 16 byte
    penunjuk<angka64> t = RK_tambal0
    r = RK_lompat0
    i = 0
    selama alamat(t) < RK_tambal {
        angka64 v = rk_alamat_simbol(t[1], dasar_data, dasar_bss)
        jika v == 0 - 1 maka kembali rk_tak_ada(t[1]) akhir
        v += t[2]
        jika t[3] == 4 maka
            penunjuk<angka8> di_ = k + berkas_data + t[0]
            angka64 b = 0
            selama b < 8 {
                di_[b] = angka8(v)
                v = bitKanan(v, 8)
                b += 1
            }
        selain
            selama i < n dan r[0] <= t[0] {
                i += 1
                r = r + 4
            }
            angka64 pos = t[0] + geser[i]
            penunjuk<angka32> ins = awal + pos
            angka64 isi_ = ins[0]
            angka64 pc = 0x4000F0 + pos
            jika t[3] == 5 maka
                angka64 hal = bitKanan(v, 12) - bitKanan(pc, 12)
                isi_ += bitAND(hal, 3) * 0x20000000 + bitAND(bitKanan(hal, 2), 0x7FFFF) * 32
            akhir
            jika t[3] == 6 maka isi_ += bitAND(v, 4095) * 1024 akhir
            jika t[3] == 7 maka isi_ += bitAND((v - pc) / 4, 0x3FFFFFF) akhir
            jika t[3] >= 8 maka
                angka64 s = t[3] - 8
                // data harus rata menurut ukurannya, kalau tidak sisanya tidak muat di instruksi
                jika bitAND(v, bitKiri(1, s) - 1) != 0 maka kembali rk_tak_ada(t[1]) akhir
                isi_ += bitKanan(bitAND(v, 4095), s) * 1024
            akhir
            ins[0] = angka32(isi_)
        akhir
        t = t + 4
    }
    kembali 1
}

// syscall x86-64 -> ARM64. Yang bukan angka dikerjakan rutin __a6_ bernama itu
teks A6_PETA = "0:63 1:64 2:open 3:57 4:stat 5:fstat 6:lstat 7:poll 8:62 9:222 10:226 11:215 12:214 13:sigaction 14:135 16:29 17:67 18:68 19:65 20:66 21:access 22:pipe 24:124 25:216 26:227 27:232 28:233 32:23 33:dup2 35:101 36:102 38:103 39:172 40:71 41:198 42:203 43:accept 44:206 45:207 46:211 47:212 48:210 49:200 50:201 51:204 52:205 53:199 54:208 55:209 56:clone 57:fork 58:fork 59:221 60:93 61:260 62:129 63:160 72:25 73:32 74:82 75:83 76:45 77:46 79:17 80:49 81:50 82:rename 83:mkdir 84:rmdir 85:creat 86:link 87:unlink 88:symlink 89:readlink 90:chmod 91:52 92:chown 93:55 94:lchown 95:166 96:169 97:163 98:165 99:179 100:153 102:174 104:176 105:146 106:144 107:175 108:177 109:154 110:173 111:getpgrp 112:157 115:158 116:159 118:148 120:150 121:155 124:156 125:90 127:136 128:137 130:133 131:132 137:43 138:44 140:141 141:140 143:121 145:120 157:167 160:164 162:81 186:178 187:213 191:8 192:9 193:10 194:11 195:12 196:13 200:130 201:time 202:98 203:122 204:123 217:61 218:96 221:223 222:107 223:110 224:108 225:109 226:111 227:112 228:113 229:114 230:115 231:94 233:21 234:131 247:95 253:inotify 254:27 255:28 257:openat 258:34 259:33 260:54 261:80 262:fstatat 263:35 264:renameat 265:37 266:36 267:78 268:53 269:48 270:72 271:73 273:99 275:76 280:88 281:22 283:85 284:eventfd 285:47 286:86 287:87 288:242 289:74 290:19 291:20 292:24 293:59 294:26 295:69 296:70 299:243 302:261 306:267 307:269 309:168 316:276 317:277 318:278 319:279 322:281 326:285 332:291 334:293"

fungsi a6_nomor(n) {
    // nomor ARM64 untuk saringan seccomp, atau -1. Yang lewat rutin memakai nomor yang dipanggil rutinnya
    jika n >= 424 maka kembali n akhir
    teks cari = "" + n + ":"
    untuk x dalam pisah(A6_PETA, " ") {
        jika mulaiDengan(x, cari) maka
            teks v = potong(x, panjang(cari), panjang(x) - panjang(cari))
            jika kodeKarakter(v) < 58 maka kembali teksAngka(v) akhir
            larik ganti_ = [["open", 56], ["creat", 56], ["openat", 56], ["stat", 79], ["lstat", 79], ["fstatat", 79], ["fstat", 80], ["poll", 73], ["sigaction", 134],
                ["access", 48], ["pipe", 59], ["dup2", 24], ["clone", 220], ["fork", 220], ["rename", 276], ["mkdir", 34], ["rmdir", 35], ["unlink", 35], ["link", 37],
                ["symlink", 36], ["readlink", 78], ["chmod", 53], ["chown", 54], ["lchown", 54], ["getpgrp", 155], ["time", 113], ["accept", 242], ["renameat", 276], ["inotify", 26], ["eventfd", 19]]
            untuk g dalam ganti_ {
                jika g[0] == v maka kembali g[1] akhir
            }
        akhir
    }
    kembali -1
}

fungsi a6_runtime(asm_teks) {
    // rutin yang ditambahkan ke setiap program ARM64
    larik nomor = []
    angka i = 0
    selama i < 424 {
        nomor = _dorong(nomor, 1000)
        i += 1
    }
    larik khusus = ["__a6_tidak_ada"]
    untuk x dalam pisah(A6_PETA, " ") {
        larik p = pisah(x, ":")
        angka n = teksAngka(p[0])
        jika kodeKarakter(p[1]) < 58 maka
            nomor[n] = teksAngka(p[1])
        selain
            nomor[n] = 1000 + panjang(khusus)
            khusus = _dorong(khusus, "__a6_" + p[1])
        akhir
    }
    teks h = "
section .data
    align 8
__a6_khusus: dq " + gabungTeks(khusus, ", ") + "
__a6_nomor: dw " + gabungTeks(nomor, ", ") + "
    align 8
section .bss
    alignb 8
__a6_penangan: resq 65
section .text
" + a6_teks_sys()
    // x87 hanya bila dipakai
    jika cariTeks(asm_teks, "\n    fld") >= 0 atau cariTeks(asm_teks, "\n    fild") >= 0 atau cariTeks(asm_teks, "\n    fn") >= 0 maka
        h = h + a6_teks_x87() + "
section .data
" + a6_data_x87() + "
section .bss
    alignb 16
__x7_st: resb 1024
"
    akhir
    kembali h
}

// syscall, sinyal, dan pembagian 128 bit untuk ARM64, ditulis dalam x86 yang diterjemahkan perakit ini juga.
// a64 N menulis satu instruksi ARM64 apa adanya
fungsi a6_teks_sys() {
    kembali "; syscall: nomor x86-64 di rax -> nomor ARM64. Yang bentuknya berbeda (open, stat, fork, poll, ...)
; dikerjakan lewat padanannya. Argumennya sudah di x0..x5
__a6_sys:
    cmp  rax, 424
    jae  .sy_tetap
    push rcx
    push r11
    lea  r11, [rel __a6_nomor]
    movzx ecx, word [r11 + rax*2]
    cmp  ecx, 1000
    jae  .sy_khusus
    mov  eax, ecx
    pop  r11
    pop  rcx
.sy_tetap:
    jmp  __a6_svc
.sy_khusus:
    sub  ecx, 1000
    lea  r11, [rel __a6_khusus]
    mov  rax, qword [r11 + rcx*8]
    pop  r11
    pop  rcx
    jmp  rax
; rax = nomor ARM64. rdi tidak berubah
__a6_svc:
    a64  0xAA0003F0
    a64  0xD4000001
    a64  0xAA0003E8
    a64  0xAA1003E0
    ret
__a6_tidak_ada:
    mov  rax, -38
    ret
; O_DIRECT, O_LARGEFILE (bit 14, 15) bertukar tempat dengan O_DIRECTORY, O_NOFOLLOW (bit 16, 17)
__a6_flag:
    push rax
    push rcx
    mov  eax, edx
    mov  ecx, edx
    and  edx, 0xFFFC3FFF
    and  eax, 0xC000
    shl  eax, 2
    or   edx, eax
    and  ecx, 0x30000
    shr  ecx, 2
    or   edx, ecx
    pop  rcx
    pop  rax
    ret
; accept dan renameat lama tidak ada di daftar syscall yang diizinkan Android, jadi memakai yang baru dengan flag 0
__a6_accept:
    push r10
    xor  r10d, r10d
    mov  eax, 242
    call __a6_svc
    pop  r10
    ret
__a6_renameat:
    push r8
    xor  r8d, r8d
    mov  eax, 276
    call __a6_svc
    pop  r8
    ret
__a6_creat:
    push rsi
    push rdx
    mov  rdx, rsi
    mov  esi, 577
    call __a6_open
    pop  rdx
    pop  rsi
    ret
__a6_open:
    push rdi
    push rsi
    push rdx
    push r10
    mov  r10, rdx
    mov  rdx, rsi
    mov  rsi, rdi
    mov  rdi, -100
    call __a6_flag
    mov  eax, 56
    jmp  __a6_selesai4
__a6_openat:
    push rdi
    push rsi
    push rdx
    push r10
    call __a6_flag
    mov  eax, 56
__a6_selesai4:
    call __a6_svc
    pop  r10
    pop  rdx
    pop  rsi
    pop  rdi
    ret
; f(path, a, b) -> fat(AT_FDCWD, path, a, b): rax = nomor
__a6_di_sini:
    push rdi
    push rsi
    push rdx
    push r10
    mov  r10, rdx
    mov  rdx, rsi
    mov  rsi, rdi
    mov  rdi, -100
    jmp  __a6_selesai4
__a6_access:
    mov  eax, 48
    jmp  __a6_di_sini
__a6_mkdir:
    mov  eax, 34
    jmp  __a6_di_sini
__a6_chmod:
    mov  eax, 53
    jmp  __a6_di_sini
__a6_readlink:
    mov  eax, 78
    jmp  __a6_di_sini
__a6_chown:
    push r8
    xor  r8d, r8d
    mov  eax, 54
    call __a6_di_sini
    pop  r8
    ret
__a6_lchown:
    push r8
    mov  r8d, 256
    mov  eax, 54
    call __a6_di_sini
    pop  r8
    ret
__a6_unlink:
    push rsi
    xor  esi, esi
    mov  eax, 35
    call __a6_di_sini
    pop  rsi
    ret
__a6_rmdir:
    push rsi
    mov  esi, 512
    mov  eax, 35
    call __a6_di_sini
    pop  rsi
    ret
; rename dan link: (lama, baru) -> (AT_FDCWD, lama, AT_FDCWD, baru, 0)
__a6_rename:
    mov  eax, 276
    jmp  __a6_dua_path
__a6_link:
    mov  eax, 37
__a6_dua_path:
    push r8
    push rdi
    push rsi
    push rdx
    push r10
    mov  r10, rsi
    mov  rsi, rdi
    mov  rdi, -100
    mov  rdx, rdi
    xor  r8d, r8d
    call __a6_svc
    pop  r10
    pop  rdx
    pop  rsi
    pop  rdi
    pop  r8
    ret
; symlink(isi, path) -> symlinkat(isi, AT_FDCWD, path)
__a6_symlink:
    push rsi
    push rdx
    mov  rdx, rsi
    mov  rsi, -100
    mov  eax, 36
    call __a6_svc
    pop  rdx
    pop  rsi
    ret
__a6_stat:
    push rdx
    push r10
    xor  edx, edx
    jmp  __a6_stat2
__a6_lstat:
    push rdx
    push r10
    mov  edx, 256
__a6_stat2:
    push rdi
    push rsi
    mov  r10, rdx
    mov  rdx, rsi
    mov  rsi, rdi
    mov  rdi, -100
    call __a6_fstatat
    pop  rsi
    pop  rdi
    pop  r10
    pop  rdx
    ret
__a6_fstat:
    push rdx
    mov  eax, 80
    call __a6_svc
    mov  rdx, rsi
    call __a6_susun_stat
    pop  rdx
    ret
__a6_fstatat:
    mov  eax, 79
    call __a6_svc
; struct stat ARM64 di rdx -> susunan x86-64, bila rax = 0
__a6_susun_stat:
    test rax, rax
    jnz  .ss_akhir
    push rcx
    push r8
    push r9
    push r11
    mov  ecx, dword [rdx + 16]
    mov  r8d, dword [rdx + 20]
    mov  r9, qword [rdx + 24]
    mov  r11, qword [rdx + 32]
    mov  qword [rdx + 16], r8
    mov  dword [rdx + 24], ecx
    mov  qword [rdx + 28], r9
    mov  dword [rdx + 36], 0
    mov  qword [rdx + 40], r11
    mov  ecx, dword [rdx + 56]
    mov  qword [rdx + 56], rcx
    pop  r11
    pop  r9
    pop  r8
    pop  rcx
.ss_akhir:
    ret
; poll(fds, n, ms) -> ppoll(fds, n, waktu, 0, 8)
__a6_poll:
    push rdx
    push r10
    push r8
    push rcx
    sub  rsp, 16
    movsxd rcx, edx
    xor  edx, edx
    test rcx, rcx
    js   .pl_panggil
    mov  rax, rcx
    mov  ecx, 1000
    div  rcx
    mov  qword [rsp], rax
    imul rdx, rdx, 1000000
    mov  qword [rsp + 8], rdx
    mov  rdx, rsp
.pl_panggil:
    xor  r10d, r10d
    mov  r8d, 8
    mov  eax, 73
    call __a6_svc
    add  rsp, 16
    pop  rcx
    pop  r8
    pop  r10
    pop  rdx
    ret
; fork dan vfork -> clone(SIGCHLD, 0, 0, 0, 0)
__a6_fork:
    push rdi
    push rsi
    push rdx
    push r10
    push r8
    mov  edi, 17
    xor  esi, esi
    xor  edx, edx
    xor  r10d, r10d
    xor  r8d, r8d
    mov  eax, 220
    call __a6_svc
    pop  r8
    pop  r10
    pop  rdx
    pop  rsi
    pop  rdi
    ret
; clone: dua argumen terakhir bertukar. Tumpukan baru (rsi) tidak didukung
__a6_clone:
    test rsi, rsi
    jnz  __a6_tidak_ada
    push r10
    push r8
    xchg r10, r8
    mov  eax, 220
    call __a6_svc
    pop  r8
    pop  r10
    ret
__a6_pipe:
    push rsi
    xor  esi, esi
    mov  eax, 59
    call __a6_svc
    pop  rsi
    ret
__a6_dup2:
    cmp  rdi, rsi
    je   .d2_sama
    push rdx
    xor  edx, edx
    mov  eax, 24
    call __a6_svc
    pop  rdx
    ret
.d2_sama:
    ; dup2(x, x) = x bila x terbuka: fcntl(x, F_GETFD)
    push rsi
    mov  esi, 1
    mov  eax, 25
    call __a6_svc
    pop  rsi
    test rax, rax
    js   .d2_akhir
    mov  rax, rdi
.d2_akhir:
    ret
__a6_eventfd:
    push rsi
    xor  esi, esi
    mov  eax, 19
    call __a6_svc
    pop  rsi
    ret
__a6_inotify:
    push rdi
    xor  edi, edi
    mov  eax, 26
    call __a6_svc
    pop  rdi
    ret
__a6_getpgrp:
    push rdi
    xor  edi, edi
    mov  eax, 155
    call __a6_svc
    pop  rdi
    ret
; time(t): detik dari clock_gettime
__a6_time:
    push rdi
    push rsi
    sub  rsp, 16
    xor  edi, edi
    mov  rsi, rsp
    mov  eax, 113
    call __a6_svc
    mov  rax, qword [rsp]
    add  rsp, 16
    pop  rsi
    pop  rdi
    test rdi, rdi
    jz   .tm_akhir
    mov  qword [rdi], rax
.tm_akhir:
    ret
; sigaction(nomor, baru, lama, 8). Penangannya mengharapkan susunan register x86, jadi kernel diberi
; __a6_sinyal dan alamat aslinya dicatat
__a6_sigaction:
    test rsi, rsi
    jz   .sg_langsung
    push rcx
    mov  rcx, qword [rsi]
    cmp  rcx, 1
    jbe  .sg_biasa
    push r11
    push rsi
    lea  r11, [rel __a6_penangan]
    mov  qword [r11 + rdi*8], rcx
    sub  rsp, 32
    lea  rcx, [rel __a6_sinyal]
    mov  qword [rsp], rcx
    mov  rcx, qword [rsi + 8]
    and  rcx, 0xFFFFFFFFFBFFFFFF
    mov  qword [rsp + 8], rcx
    mov  qword [rsp + 16], 0
    mov  rcx, qword [rsi + 24]
    mov  qword [rsp + 24], rcx
    mov  rsi, rsp
    mov  eax, 134
    call __a6_svc
    add  rsp, 32
    pop  rsi
    pop  r11
    pop  rcx
    ret
.sg_biasa:
    pop  rcx
.sg_langsung:
    mov  eax, 134
    jmp  __a6_svc
; kernel masuk ke sini dengan x0 = nomor, x1 = keterangan, x2 = konteks, sp di tumpukan sinyal.
; Dibuatkan konteks x86 seperlunya: rsp di 160 dan rip di 168
__a6_sinyal:
    a64  0x910003E8
    sub  rax, 1024
    mov  rcx, qword [rdx + 344]
    mov  qword [rax + 160], rcx
    mov  rcx, qword [rdx + 440]
    mov  qword [rax + 168], rcx
    mov  rdx, rax
    mov  rsp, rax
    lea  r11, [rel __a6_penangan]
    mov  r11, qword [r11 + rdi*8]
    call r11
    mov  eax, 139
    a64  0xD4000001
    ud2
__a6_cpuid:
    ; bagian 1: AES, PCLMUL, dan SSSE3 (bit 25, 1, 9) dilaporkan ada bila AT_HWCAP dari kernel memuat
    ; AES dan PMULL (bit 3 dan 4). sp sungguhan masih menunjuk argc, jadi auxv ada sesudah argv dan envp
    push rsi
    push rdi
    xor  ebx, ebx
    xor  ecx, ecx
    xor  edx, edx
    cmp  eax, 1
    jne  .cp_habis
    a64  0x910003E1
    mov  rdi, qword [rsi]
    lea  rsi, [rsi + rdi*8 + 16]
.cp_env:
    mov  rdi, qword [rsi]
    add  rsi, 8
    test rdi, rdi
    jnz  .cp_env
.cp_aux:
    mov  rdi, qword [rsi]
    test rdi, rdi
    jz   .cp_habis
    add  rsi, 16
    cmp  rdi, 16
    jne  .cp_aux
    mov  rdi, qword [rsi - 8]
    and  edi, 24
    cmp  edi, 24
    jne  .cp_habis
    mov  ecx, 33554946
.cp_habis:
    xor  eax, eax
    pop  rdi
    pop  rsi
    ret
; rdx:rax dibagi x10 -> rax, sisa rdx. Dipakai bila rdx bukan nol
__a6_bagi:
    push rcx
    push r11
    a64  0xAA0A03E7
    mov  ecx, 64
.bg_lp:
    add  rax, rax
    adc  rdx, rdx
    jc   .bg_ambil
    cmp  rdx, r11
    jb   .bg_lewat
.bg_ambil:
    sub  rdx, r11
    inc  rax
.bg_lewat:
    dec  rcx
    jnz  .bg_lp
    pop  r11
    pop  rcx
    ret
"
}

// x87 80 bit dengan bilangan bulat, hasilnya sama persis dengan FPU untuk hitungan dasar (diuji tes/arm64/x87_uji.sh)
fungsi a6_teks_x87() {
    kembali "; x87 dengan bilangan bulat. Satu nilai 16 byte: mantisa 64 bit, lalu tanda dan pangkat 16 bit seperti
; tword. __x7_p menunjuk st0; tumbuh ke bawah. Setiap rutin menjaga semua register umum
__x7_fldt:
    push rcx
    push rdx
    mov  rcx, qword [rel __x7_p]
    sub  rcx, 16
    mov  qword [rel __x7_p], rcx
    mov  rdx, qword [rax]
    mov  qword [rcx], rdx
    movzx edx, word [rax + 8]
    mov  qword [rcx + 8], rdx
    pop  rdx
    pop  rcx
    ret
__x7_fstpt:
    push rcx
    push rdx
    mov  rcx, qword [rel __x7_p]
    mov  rdx, qword [rcx]
    mov  qword [rax], rdx
    mov  rdx, qword [rcx + 8]
    mov  word [rax + 8], dx
    add  rcx, 16
    mov  qword [rel __x7_p], rcx
    pop  rdx
    pop  rcx
    ret
__x7_fld0:
    push rax
    mov  rax, qword [rel __x7_p]
    call __x7_fldt
    pop  rax
    ret
__x7_fld1st:
    push rax
    mov  rax, qword [rel __x7_p]
    add  rax, 16
    call __x7_fldt
    pop  rax
    ret
__x7_buang:
    push rax
    mov  rax, qword [rel __x7_p]
    add  rax, 16
    mov  qword [rel __x7_p], rax
    pop  rax
    ret
__x7_fstp1:
    push rax
    mov  rax, qword [rel __x7_p]
    add  rax, 16
    call __x7_fstpt
    pop  rax
    ret
__x7_fxch:
    push rax
    push rcx
    push rdx
    push rsi
    push rdi
    mov  rax, qword [rel __x7_p]
    mov  rcx, qword [rax]
    mov  rdx, qword [rax + 8]
    mov  rsi, qword [rax + 16]
    mov  rdi, qword [rax + 24]
    mov  qword [rax], rsi
    mov  qword [rax + 8], rdi
    mov  qword [rax + 16], rcx
    mov  qword [rax + 24], rdx
    pop  rdi
    pop  rsi
    pop  rdx
    pop  rcx
    pop  rax
    ret
__x7_fchs:
    push rax
    mov  rax, qword [rel __x7_p]
    xor  qword [rax + 8], 0x8000
    pop  rax
    ret
__x7_fabs:
    push rax
    mov  rax, qword [rel __x7_p]
    and  qword [rax + 8], 0x7FFF
    pop  rax
    ret
__x7_satu:
    push rax
    lea  rax, [rel __x7_k1]
    call __x7_fldt
    pop  rax
    ret
__x7_lg2:
    push rax
    lea  rax, [rel __x7_klg2]
    call __x7_fldt
    pop  rax
    ret
__x7_ln2:
    push rax
    lea  rax, [rel __x7_kln2]
    call __x7_fldt
    pop  rax
    ret
; double di [rax] -> st0, selalu tepat
__x7_fldq:
    push rax
    push rcx
    push rdx
    push rbx
    mov  rax, qword [rax]
    mov  rdx, rax
    shr  rdx, 48
    and  edx, 0x8000
    mov  rcx, rax
    shr  rcx, 52
    and  ecx, 0x7FF
    shl  rax, 11
    test ecx, ecx
    jz   .lq_kecil
    bts  rax, 63
    cmp  ecx, 0x7FF
    je   .lq_khusus
    add  ecx, 15360
    jmp  .lq_simpan
.lq_khusus:
    mov  ecx, 0x7FFF
    jmp  .lq_simpan
.lq_kecil:
    ; nol, atau denormal yang dinormalkan
    btr  rax, 63
    test rax, rax
    jz   .lq_simpan
    bsr  rbx, rax
    mov  ecx, 63
    sub  ecx, ebx
    shl  rax, cl
    lea  ecx, [rbx + 15298]
.lq_simpan:
    or   ecx, edx
    call __x7_dorong
    pop  rbx
    pop  rdx
    pop  rcx
    pop  rax
    ret
; dorong rax (mantisa), rcx (tanda dan pangkat)
__x7_dorong:
    push rdx
    mov  rdx, qword [rel __x7_p]
    sub  rdx, 16
    mov  qword [rel __x7_p], rdx
    mov  qword [rdx], rax
    mov  qword [rdx + 8], rcx
    pop  rdx
    ret
; bilangan bulat 64 bit di [rax] -> st0
__x7_fildq:
    push rax
    push rcx
    push rdx
    push rbx
    mov  rax, qword [rax]
    xor  edx, edx
    test rax, rax
    jns  .il_a
    neg  rax
    mov  edx, 0x8000
.il_a:
    xor  ecx, ecx
    test rax, rax
    jz   .il_simpan
    bsr  rbx, rax
    mov  ecx, 63
    sub  ecx, ebx
    shl  rax, cl
    lea  ecx, [rbx + 16383]
    or   ecx, edx
.il_simpan:
    call __x7_dorong
    pop  rbx
    pop  rdx
    pop  rcx
    pop  rax
    ret
; bulatkan rax:rdx (bit teratas rax menyala, rdx = lanjutannya) menurut __x7_cw. rcx = pangkat,
; r8 = tanda (0x8000 atau 0). Hasil di rax dan rcx bertanda, dengan luap menjadi tak hingga
__x7_bulat:
    test rdx, rdx
    jz   .bl_pas
    call __x7_naik
    test rdx, rdx
    jz   .bl_pas
    add  rax, 1
    jnz  .bl_pas
    mov  rax, 1
    ror  rax, 1
    inc  rcx
.bl_pas:
    cmp  rcx, 0x7FFF
    jge  .bl_luap
    test rcx, rcx
    jle  .bl_nol
    or   rcx, r8
    ret
.bl_luap:
    mov  rax, 1
    ror  rax, 1
    mov  ecx, 0x7FFF
    or   rcx, r8
    ret
.bl_nol:
    xor  eax, eax
    mov  rcx, r8
    ret
; rdx = 1 bila rax harus naik satu, 0 bila tidak. Masukan: rax, rdx = sisa bukan nol, r8 = tanda
__x7_naik:
    push rcx
    or   word [rel __x7_sw], 0x20
    movzx ecx, word [rel __x7_cw]
    shr  ecx, 10
    and  ecx, 3
    jz   .nk_dekat
    cmp  ecx, 3
    je   .nk_tidak
    cmp  ecx, 1
    je   .nk_bawah
    test r8, r8
    jz   .nk_ya
    jmp  .nk_tidak
.nk_bawah:
    test r8, r8
    jnz  .nk_ya
    jmp  .nk_tidak
.nk_dekat:
    test rdx, rdx
    jns  .nk_tidak
    add  rdx, rdx
    test rdx, rdx
    jnz  .nk_ya
    test al, 1
    jnz  .nk_ya
.nk_tidak:
    xor  edx, edx
    pop  rcx
    ret
.nk_ya:
    mov  edx, 1
    pop  rcx
    ret
; st0 dan st1 -> rax, r9 (pangkat) = st1; rbx, r10 (pangkat) = st0; r8 = tanda st1, r11 = tanda st0
__x7_ambil2:
    mov  rcx, qword [rel __x7_p]
    mov  rbx, qword [rcx]
    mov  r10, qword [rcx + 8]
    mov  rax, qword [rcx + 16]
    mov  r9, qword [rcx + 24]
    mov  r8, r9
    and  r8, 0x8000
    and  r9, 0x7FFF
    mov  r11, r10
    and  r11, 0x8000
    and  r10, 0x7FFF
    ret
; simpan rax, rcx ke st1 lalu buang st0
__x7_hasil1:
    mov  rdx, qword [rel __x7_p]
    mov  qword [rdx + 16], rax
    mov  qword [rdx + 24], rcx
    add  rdx, 16
    mov  qword [rel __x7_p], rdx
    ret
__x7_nan:
    mov  rax, 3
    ror  rax, 2
    mov  ecx, 0xFFFF
    ret
__x7_fmulp:
    push rax
    push rcx
    push rdx
    push rbx
    push r8
    push r9
    push r10
    push r11
    call __x7_ambil2
    xor  r8, r11
    cmp  r9, 0x7FFF
    je   .mp_khusus
    cmp  r10, 0x7FFF
    je   .mp_khusus
    test rax, rax
    jz   .mp_nol
    test rbx, rbx
    jz   .mp_nol
    mul  rbx
    lea  rcx, [r9 + r10 - 16382]
    xchg rax, rdx
    test rax, rax
    js   .mp_siap
    add  rdx, rdx
    adc  rax, rax
    dec  rcx
.mp_siap:
    call __x7_bulat
    jmp  .mp_akhir
.mp_khusus:
    ; NaN menular; tak hingga kali nol = NaN
    mov  rcx, rax
    or   rcx, r9
    jz   .mp_nan
    mov  rcx, rbx
    or   rcx, r10
    jz   .mp_nan
    lea  rcx, [rax + rax]
    test rcx, rcx
    jz   .mp_k1
    cmp  r9, 0x7FFF
    je   .mp_nan
.mp_k1:
    lea  rcx, [rbx + rbx]
    test rcx, rcx
    jz   .mp_inf
    cmp  r10, 0x7FFF
    je   .mp_nan
.mp_inf:
    mov  rax, 1
    ror  rax, 1
    mov  ecx, 0x7FFF
    or   rcx, r8
    jmp  .mp_akhir
.mp_nan:
    call __x7_nan
    jmp  .mp_akhir
.mp_nol:
    xor  eax, eax
    mov  rcx, r8
.mp_akhir:
    call __x7_hasil1
__x7_pulang:
    pop  r11
    pop  r10
    pop  r9
    pop  r8
    pop  rbx
    pop  rdx
    pop  rcx
    pop  rax
    ret
__x7_fdivp:
    push rax
    push rcx
    push rdx
    push rbx
    push r8
    push r9
    push r10
    push r11
    call __x7_ambil2
    xor  r8, r11
    cmp  r9, 0x7FFF
    je   .dp_ka
    cmp  r10, 0x7FFF
    je   .dp_kb
    test rbx, rbx
    jz   .dp_bagi0
    test rax, rax
    jz   .dp_nol
    lea  rcx, [r9 + 16382]
    sub  rcx, r10
    mov  rdx, rax
    xor  eax, eax
    cmp  rdx, rbx
    jb   .dp_bagi
    ; hasil di [1, 2): pembilang digeser satu supaya hasilnya muat
    mov  rax, rdx
    shl  rax, 63
    shr  rdx, 1
    inc  rcx
.dp_bagi:
    div  rbx
    ; sisa rdx dibandingkan dengan setengah pembagi
    test rdx, rdx
    jz   .dp_siap
    mov  r9, rbx
    sub  r9, rdx
    mov  r10, 1
    ror  r10, 1
    cmp  rdx, r9
    je   .dp_tengah
    ja   .dp_atas
    mov  edx, 1
    jmp  .dp_siap
.dp_atas:
    lea  rdx, [r10 + 1]
    jmp  .dp_siap
.dp_tengah:
    mov  rdx, r10
.dp_siap:
    call __x7_bulat
    jmp  .dp_akhir
.dp_ka:
    ; tak hingga / terhingga = tak hingga; selain itu NaN
    lea  rcx, [rax + rax]
    test rcx, rcx
    jnz  .dp_nan
    cmp  r10, 0x7FFF
    je   .dp_nan
.dp_inf:
    mov  rax, 1
    ror  rax, 1
    mov  ecx, 0x7FFF
    or   rcx, r8
    jmp  .dp_akhir
.dp_kb:
    lea  rcx, [rbx + rbx]
    test rcx, rcx
    jnz  .dp_nan
.dp_nol:
    xor  eax, eax
    mov  rcx, r8
    jmp  .dp_akhir
.dp_bagi0:
    test rax, rax
    jnz  .dp_inf
.dp_nan:
    call __x7_nan
.dp_akhir:
    call __x7_hasil1
    jmp  __x7_pulang
__x7_faddp:
    push rax
    push rcx
    push rdx
    push rbx
    push r8
    push r9
    push r10
    push r11
    call __x7_ambil2
    call __x7_jumlah
    call __x7_hasil1
    jmp  __x7_pulang
__x7_fsubp:
    call __x7_fchs
    jmp  __x7_faddp
; st1 = st1 - st0, st0 tetap
__x7_fsub1:
    push rax
    push rcx
    push rdx
    push rbx
    push r8
    push r9
    push r10
    push r11
    call __x7_ambil2
    xor  r11, 0x8000
    call __x7_jumlah
    mov  rdx, qword [rel __x7_p]
    mov  qword [rdx + 16], rax
    mov  qword [rdx + 24], rcx
    jmp  __x7_pulang
; (rax, r9, tanda r8) + (rbx, r10, tanda r11) -> rax, rcx
__x7_jumlah:
    cmp  r9, 0x7FFF
    je   .jm_ka
    cmp  r10, 0x7FFF
    je   .jm_kb
    test rbx, rbx
    jz   .jm_a
    test rax, rax
    jz   .jm_b
    ; yang besar di rax
    cmp  r9, r10
    ja   .jm_urut
    jb   .jm_tukar
    cmp  rax, rbx
    jae  .jm_urut
.jm_tukar:
    xchg rax, rbx
    mov  rcx, r9
    mov  r9, r10
    mov  r10, rcx
    mov  rcx, r8
    mov  r8, r11
    mov  r11, rcx
.jm_urut:
    ; rbx:rdx = yang kecil digeser ke pangkat yang besar, sisa yang hilang menyalakan bit terbawah
    push rdi
    mov  rcx, r9
    sub  rcx, r10
    xor  edx, edx
    test rcx, rcx
    jz   .jm_geser
    cmp  rcx, 64
    jae  .jm_jauh
    mov  rdi, rcx
    neg  rcx
    mov  rdx, rbx
    shl  rdx, cl
    mov  rcx, rdi
    shr  rbx, cl
    jmp  .jm_geser
.jm_jauh:
    cmp  rcx, 128
    jae  .jm_debu
    sub  rcx, 64
    mov  rdx, rbx
    shr  rdx, cl
    test rcx, rcx
    jz   .jm_jz
    neg  rcx
    shl  rbx, cl
    test rbx, rbx
    jz   .jm_jz
    or   rdx, 1
.jm_jz:
    xor  ebx, ebx
    jmp  .jm_geser
.jm_debu:
    xor  ebx, ebx
    mov  edx, 1
.jm_geser:
    pop  rdi
    mov  rcx, r9
    cmp  r8, r11
    jne  .jm_kurang
    add  rax, rbx
    jc   .jm_bawa
    jmp  __x7_bulat
.jm_bawa:
    ; satu bit luap: geser kanan sambil menjaga sisa
    mov  r9, rdx
    and  r9, 1
    shr  rdx, 1
    or   rdx, r9
    mov  r9, rax
    shl  r9, 63
    or   rdx, r9
    shr  rax, 1
    bts  rax, 63
    inc  rcx
    jmp  __x7_bulat
.jm_kurang:
    neg  rdx
    test rdx, rdx
    jz   .jm_k2
    sub  rax, 1
.jm_k2:
    sub  rax, rbx
    mov  r9, rax
    or   r9, rdx
    jz   .jm_nol
    test rax, rax
    jnz  .jm_norm
    mov  rax, rdx
    xor  edx, edx
    sub  rcx, 64
.jm_norm:
    bsr  r10, rax
    mov  r9, rcx
    mov  ecx, 63
    sub  rcx, r10
    jz   .jm_rata
    mov  r10, rdx
    shl  rax, cl
    shl  rdx, cl
    mov  r11, rcx
    neg  rcx
    shr  r10, cl
    or   rax, r10
    sub  r9, r11
.jm_rata:
    mov  rcx, r9
    jmp  __x7_bulat
.jm_nol:
    ; x - x = +0, atau -0 bila pembulatannya ke bawah
    xor  eax, eax
    xor  ecx, ecx
    movzx edx, word [rel __x7_cw]
    and  edx, 0x0C00
    cmp  edx, 0x0400
    jne  .jm_nolp
    mov  ecx, 0x8000
.jm_nolp:
    ret
.jm_a:
    ; + 0. Nol tambah nol berbeda tanda = +0
    mov  rcx, r9
    or   rcx, r8
    test rax, rax
    jnz  .jm_ap
    cmp  r8, r11
    jne  .jm_nol
.jm_ap:
    ret
.jm_b:
    mov  rax, rbx
    mov  rcx, r10
    or   rcx, r11
    ret
.jm_ka:
    lea  rcx, [rax + rax]
    test rcx, rcx
    jnz  .jm_nan
    cmp  r10, 0x7FFF
    jne  .jm_ap2
    lea  rcx, [rbx + rbx]
    test rcx, rcx
    jnz  .jm_nan
    cmp  r8, r11
    jne  .jm_nan
.jm_ap2:
    mov  ecx, 0x7FFF
    or   rcx, r8
    ret
.jm_kb:
    lea  rcx, [rbx + rbx]
    test rcx, rcx
    jz   .jm_b
.jm_nan:
    jmp  __x7_nan
; bulatkan st0 menjadi bilangan bulat
__x7_frndint:
    push rax
    push rcx
    push rdx
    push rbx
    push r8
    push r9
    push r10
    push r11
    mov  rbx, qword [rel __x7_p]
    mov  rax, qword [rbx]
    mov  r9, qword [rbx + 8]
    mov  r8, r9
    and  r8, 0x8000
    and  r9, 0x7FFF
    test rax, rax
    jz   .ri_akhir
    cmp  r9, 16446
    jae  .ri_akhir
    cmp  r9, 16383
    jb   .ri_kecil
    ; bit di bawah koma: 63 - (pangkat - 16383), 1 sampai 63
    mov  ecx, 16446
    sub  rcx, r9
    mov  r10, rcx
    neg  rcx
    mov  rdx, rax
    shl  rdx, cl
    mov  rcx, r10
    shr  rax, cl
    test rdx, rdx
    jz   .ri_pas
    call __x7_naik
    add  rax, rdx
.ri_pas:
    ; rax bukan nol; normalkan lagi
    bsr  rcx, rax
    lea  r9, [rcx + 16383]
    mov  r10, rcx
    mov  ecx, 63
    sub  rcx, r10
    shl  rax, cl
    jmp  .ri_simpan
.ri_kecil:
    ; |x| < 1: 0 atau 1. Sisa yang dilihat pembulatan: lebih, sama, atau kurang dari setengah
    mov  edx, 1
    cmp  r9, 16382
    jb   .ri_k2
    mov  rdx, rax
.ri_k2:
    xor  eax, eax
    call __x7_naik
    xor  r9, r9
    test rdx, rdx
    jz   .ri_simpan
    mov  rax, 1
    ror  rax, 1
    mov  r9, 16383
.ri_simpan:
    or   r9, r8
    mov  qword [rbx], rax
    mov  qword [rbx + 8], r9
.ri_akhir:
    jmp  __x7_pulang
; st0 dibulatkan -> rax bertanda 64 bit (0x8000... bila tidak muat), lalu dibuang
__x7_ke_bulat:
    push rcx
    push rdx
    push rbx
    call __x7_frndint
    mov  rbx, qword [rel __x7_p]
    mov  rax, qword [rbx]
    mov  rdx, qword [rbx + 8]
    add  rbx, 16
    mov  qword [rel __x7_p], rbx
    test rax, rax
    jz   .kb_akhir
    mov  rcx, rdx
    and  rcx, 0x7FFF
    cmp  rcx, 16446
    jae  .kb_luap
    sub  rcx, 16446
    neg  rcx
    shr  rax, cl
    test edx, 0x8000
    jz   .kb_akhir
    neg  rax
    jmp  .kb_akhir
.kb_luap:
    mov  rax, 1
    ror  rax, 1
.kb_akhir:
    pop  rbx
    pop  rdx
    pop  rcx
    ret
__x7_fistpq:
    push rcx
    mov  rcx, rax
    push rax
    call __x7_ke_bulat
    mov  qword [rcx], rax
    pop  rax
    pop  rcx
    ret
__x7_fistpd:
    push rcx
    push rdx
    mov  rcx, rax
    push rax
    call __x7_ke_bulat
    movsxd rdx, eax
    cmp  rdx, rax
    je   .id_muat
    mov  eax, 0x80000000
.id_muat:
    mov  dword [rcx], eax
    pop  rax
    pop  rdx
    pop  rcx
    ret
; st0 -> double di [rax], dibulatkan menurut __x7_cw, lalu dibuang
__x7_fstpq:
    push rax
    push rcx
    push rdx
    push rbx
    push r8
    push r9
    push r10
    push r11
    mov  r11, rax
    mov  rbx, qword [rel __x7_p]
    mov  rax, qword [rbx]
    mov  r9, qword [rbx + 8]
    add  rbx, 16
    mov  qword [rel __x7_p], rbx
    mov  r8, r9
    and  r8, 0x8000
    and  r9, 0x7FFF
    test rax, rax
    jz   .sq_nol
    cmp  r9, 0x7FFF
    je   .sq_khusus
    sub  r9, 15360
    ; r9 = pangkat double. Bit yang dibuang: 11, ditambah bila hasilnya denormal
    mov  ecx, 11
    cmp  r9, 0x7FF
    jge  .sq_luap
    test r9, r9
    jg   .sq_normal
    sub  rcx, r9
    inc  rcx
    xor  r9, r9
    cmp  rcx, 65
    jb   .sq_normal
    mov  ecx, 65
.sq_normal:
    cmp  rcx, 64
    jae  .sq_debu
    mov  r10, rcx
    neg  rcx
    mov  rdx, rax
    shl  rdx, cl
    mov  rcx, r10
    shr  rax, cl
    jmp  .sq_bulat
.sq_debu:
    mov  rdx, rax
    cmp  rcx, 64
    ja   .sq_debu2
    xor  eax, eax
    jmp  .sq_bulat
.sq_debu2:
    mov  edx, 1
    xor  eax, eax
.sq_bulat:
    test rdx, rdx
    jz   .sq_susun
    call __x7_naik
    add  rax, rdx
.sq_susun:
    ; bit 52 yang menyala (juga karena pembulatan) menambah pangkat satu
    test r9, r9
    jz   .sq_gabung
    dec  r9
.sq_gabung:
    shl  r9, 52
    add  rax, r9
    mov  rcx, rax
    shr  rcx, 52
    cmp  rcx, 0x7FF
    jae  .sq_luap
    jmp  .sq_tanda
.sq_luap:
    ; terlalu besar: tak hingga, atau double terbesar bila pembulatannya menjauhinya
    or   word [rel __x7_sw], 0x20
    movzx ecx, word [rel __x7_cw]
    shr  ecx, 10
    and  ecx, 3
    mov  rax, 0x7FF0000000000000
    jz   .sq_tanda
    cmp  ecx, 3
    je   .sq_maks
    cmp  ecx, 1
    je   .sq_lb
    test r8, r8
    jz   .sq_tanda
    jmp  .sq_maks
.sq_lb:
    test r8, r8
    jnz  .sq_tanda
.sq_maks:
    dec  rax
    jmp  .sq_tanda
.sq_khusus:
    btr  rax, 63
    shr  rax, 11
    mov  rcx, 0x7FF0000000000000
    test rax, rax
    jz   .sq_inf
    bts  rax, 51
.sq_inf:
    or   rax, rcx
.sq_tanda:
    shl  r8, 48
    or   rax, r8
    jmp  .sq_tulis
.sq_nol:
    mov  rax, r8
    shl  rax, 48
.sq_tulis:
    mov  qword [r11], rax
    jmp  __x7_pulang
; bandingkan st0 dengan st1: __x7_banding = 0 kurang (atau NaN), 1 sama, 2 lebih. st0 dibuang
__x7_fcomip:
    push rax
    push rcx
    push rdx
    push rbx
    push r8
    push r9
    push r10
    push r11
    call __x7_ambil2
    mov  edx, 0
    ; NaN
    cmp  r9, 0x7FFF
    jne  .cp_a
    lea  rcx, [rax + rax]
    test rcx, rcx
    jnz  .cp_simpan
.cp_a:
    cmp  r10, 0x7FFF
    jne  .cp_b
    lea  rcx, [rbx + rbx]
    test rcx, rcx
    jnz  .cp_simpan
.cp_b:
    mov  edx, 1
    mov  rcx, rax
    or   rcx, rbx
    jz   .cp_simpan
    ; nol dianggap positif
    test rax, rax
    jnz  .cp_c
    xor  r8, r8
.cp_c:
    test rbx, rbx
    jnz  .cp_d
    xor  r11, r11
.cp_d:
    cmp  r11, r8
    je   .cp_searah
    ; beda tanda: yang positif lebih besar
    mov  edx, 2
    test r11, r11
    jz   .cp_simpan
    xor  edx, edx
    jmp  .cp_simpan
.cp_searah:
    cmp  r10, r9
    ja   .cp_lebih
    jb   .cp_kurang
    cmp  rbx, rax
    je   .cp_simpan
    ja   .cp_lebih
.cp_kurang:
    xor  edx, edx
    jmp  .cp_balik
.cp_lebih:
    mov  edx, 2
.cp_balik:
    test r8, r8
    jz   .cp_simpan
    xor  edx, 2
.cp_simpan:
    mov  word [rel __x7_banding], dx
    call __x7_buang
    jmp  __x7_pulang
; st0 = sisa st0 / st1, tepat, bertanda st0. Selalu selesai sekali jalan, jadi C2 = 0
__x7_fprem:
    push rax
    push rcx
    push rdx
    push rbx
    push r8
    push r9
    push r10
    push r11
    and  word [rel __x7_sw], 0xFBFF
    ; rbx, r10 = st0; rax, r9 = st1
    call __x7_ambil2
    cmp  r10, 0x7FFF
    je   .rm_nan
    test rax, rax
    jz   .rm_nan
    cmp  r9, 0x7FFF
    je   .rm_kb
    test rbx, rbx
    jz   .rm_akhir
    mov  rcx, r10
    sub  rcx, r9
    jl   .rm_akhir
.rm_putar:
    ; rbx = rbx mod rax untuk satu bit hasil bagi
    cmp  rbx, rax
    jb   .rm_k
    sub  rbx, rax
.rm_k:
    test rcx, rcx
    jz   .rm_norm
    dec  rcx
    test rbx, rbx
    js   .rm_luap
    add  rbx, rbx
    jmp  .rm_putar
.rm_luap:
    ; bit ke-65: pasti lebih besar dari pembagi
    add  rbx, rbx
    sub  rbx, rax
    jmp  .rm_k
.rm_norm:
    test rbx, rbx
    jz   .rm_nol
    bsr  rdx, rbx
    mov  ecx, 63
    sub  rcx, rdx
    shl  rbx, cl
    sub  r9, rcx
    mov  r10, r9
    jmp  .rm_akhir
.rm_nol:
    xor  r10, r10
.rm_akhir:
    mov  rdx, qword [rel __x7_p]
    or   r10, r11
    mov  qword [rdx], rbx
    mov  qword [rdx + 8], r10
    jmp  __x7_pulang
.rm_kb:
    lea  rcx, [rax + rax]
    test rcx, rcx
    jz   .rm_akhir
.rm_nan:
    call __x7_nan
    mov  rdx, qword [rel __x7_p]
    mov  qword [rdx], rax
    mov  qword [rdx + 8], rcx
    jmp  __x7_pulang
; st0 = st0 * 2^(st1 dibulatkan ke arah nol)
__x7_fscale:
    push rax
    push rcx
    push rdx
    push rbx
    push r8
    push r9
    push r10
    push r11
    ; rbx, r10 = st0; rax, r9 = st1
    call __x7_ambil2
    cmp  r10, 0x7FFF
    je   .sk_atas
    test rbx, rbx
    jz   .sk_nolk
    cmp  r9, 0x7FFF
    je   .sk_tak
    test rax, rax
    jz   .sk_akhir
    cmp  r9, 16383
    jb   .sk_akhir
    mov  ecx, 32767
    cmp  r9, 16399
    jae  .sk_besar
    mov  ecx, 16446
    sub  rcx, r9
    shr  rax, cl
    mov  rcx, rax
.sk_besar:
    test r8, r8
    jz   .sk_plus
    neg  rcx
.sk_plus:
    add  rcx, r10
    mov  rax, rbx
    xor  edx, edx
    mov  r8, r11
    call __x7_bulat
.sk_simpan:
    mov  rdx, qword [rel __x7_p]
    mov  qword [rdx], rax
    mov  qword [rdx + 8], rcx
.sk_akhir:
    jmp  __x7_pulang
.sk_atas:
    ; tak hingga * 2^(-tak hingga) = NaN
    cmp  r9, 0x7FFF
    jne  .sk_akhir
    xor  r8, 0x8000
.sk_nolk:
    ; 0 * 2^(tak hingga) = NaN
    cmp  r9, 0x7FFF
    jne  .sk_akhir
    lea  rcx, [rax + rax]
    test rcx, rcx
    jnz  .sk_nan
    test r8, r8
    jnz  .sk_akhir
    jmp  .sk_nan
.sk_tak:
    lea  rcx, [rax + rax]
    test rcx, rcx
    jnz  .sk_nan
    test r8, r8
    jnz  .sk_jadi0
    mov  rax, 1
    ror  rax, 1
    mov  ecx, 0x7FFF
    or   rcx, r11
    jmp  .sk_simpan
.sk_jadi0:
    xor  eax, eax
    mov  rcx, r11
    jmp  .sk_simpan
.sk_nan:
    call __x7_nan
    jmp  .sk_simpan
; deret pangkat: st0 = k[0] + st0 * (k[1] + st0 * (...)). rax = tabel tword, rcx = banyaknya
__x7_deret:
    push rax
    push rcx
    push rdx
    lea  rdx, [rcx + rcx*4 - 5]
    lea  rax, [rax + rdx*2]
    call __x7_fldt
.dr_lp:
    dec  rcx
    jz   .dr_akhir
    sub  rax, 10
    call __x7_fld1st
    call __x7_fmulp
    call __x7_fldt
    call __x7_faddp
    jmp  .dr_lp
.dr_akhir:
    call __x7_fstp1
    pop  rdx
    pop  rcx
    pop  rax
    ret
; st1 = st1 * log2(st0), st0 dibuang
__x7_fyl2x:
    push rax
    push rcx
    push rdx
    push rbx
    sub  rsp, 16
    mov  rdx, qword [rel __x7_p]
    mov  rax, qword [rdx]
    mov  rcx, qword [rdx + 8]
    cmp  rcx, 0x7FFF
    je   .yl_atas
    test rax, rax
    jz   .yl_nol
    test ecx, 0x8000
    jnz  .yl_nan
    ; x = m * 2^n dengan m di antara akar 1/2 dan akar 2
    lea  rbx, [rcx - 16383]
    mov  ecx, 16383
    mov  rdx, 0xB504F333F9DE6484
    cmp  rax, rdx
    jbe  .yl_m
    dec  rcx
    inc  rbx
.yl_m:
    mov  rdx, qword [rel __x7_p]
    mov  qword [rdx + 8], rcx
    ; s = (m - 1) / (m + 1); log2 m = 2/ln 2 * (s + s^3/3 + s^5/5 + ...)
    call __x7_fld0
    call __x7_satu
    call __x7_faddp
    call __x7_fxch
    call __x7_satu
    call __x7_fsubp
    call __x7_fxch
    call __x7_fdivp
    call __x7_fld0
    call __x7_fld0
    call __x7_fmulp
    lea  rax, [rel __x7_klog]
    mov  ecx, 14
    call __x7_deret
    call __x7_fmulp
    test rbx, rbx
    jz   .yl_kali
    mov  qword [rsp], rbx
    mov  rax, rsp
    call __x7_fildq
    call __x7_faddp
.yl_kali:
    call __x7_fmulp
    jmp  .yl_akhir
.yl_atas:
    lea  rcx, [rax + rax]
    test rcx, rcx
    jnz  .yl_nan
    call __x7_fmulp
    jmp  .yl_akhir
.yl_nol:
    ; log2(0) = -tak hingga
    mov  rax, 1
    ror  rax, 1
    mov  qword [rdx], rax
    mov  qword [rdx + 8], 0xFFFF
    call __x7_fmulp
    jmp  .yl_akhir
.yl_nan:
    call __x7_nan
    mov  rdx, qword [rel __x7_p]
    mov  qword [rdx], rax
    mov  qword [rdx + 8], rcx
    call __x7_fmulp
.yl_akhir:
    add  rsp, 16
    pop  rbx
    pop  rdx
    pop  rcx
    pop  rax
    ret
; st0 = 2^st0 - 1, untuk |st0| <= 1
__x7_f2xm1:
    push rax
    push rcx
    mov  rax, qword [rel __x7_p]
    mov  rcx, qword [rax + 8]
    and  rcx, 0x7FFF
    cmp  rcx, 0x7FFF
    je   .fx_khusus
    cmp  qword [rax], 0
    je   .fx_akhir
    call __x7_ln2
    call __x7_fmulp
    call __x7_fld0
    lea  rax, [rel __x7_kexp]
    mov  ecx, 20
    call __x7_deret
    call __x7_fmulp
.fx_akhir:
    pop  rcx
    pop  rax
    ret
.fx_khusus:
    ; 2^(-tak hingga) - 1 = -1
    mov  rcx, qword [rax]
    add  rcx, rcx
    test rcx, rcx
    jnz  .fx_akhir
    test qword [rax + 8], 0x8000
    jz   .fx_akhir
    mov  qword [rax + 8], 0xBFFF
    jmp  .fx_akhir
; sisa bagi pi/2 dengan pi 66 bit, sama seperti x87. rax = kuadran, st0 = sisa di antara -pi/4 dan pi/4
__x7_kuadran:
    push rcx
    push rdx
    push rbx
    push r8
    push r9
    push r10
    push r11
    mov  rdx, qword [rel __x7_p]
    mov  rbx, qword [rdx]
    mov  rcx, qword [rdx + 8]
    mov  r8, rcx
    and  r8, 0x8000
    and  rcx, 0x7FFF
    xor  eax, eax
    ; di bawah pi/4 tidak ada yang dikurangi
    cmp  rcx, 16382
    jb   .kd_akhir
    ja   .kd_kurangi
    mov  r9, 0xC90FDAA22168C235
    cmp  rbx, r9
    jb   .kd_akhir
.kd_kurangi:
    ; r11:r10 = mantisa * 16; pi/2 = 0xC:0x90FDAA22168C234C, bobot bit terbawahnya 2^-67
    mov  r10, rbx
    shl  r10, 4
    mov  r11, rbx
    shr  r11, 60
    mov  rbx, r8
    mov  r9, 0x90FDAA22168C234C
    sub  rcx, 16383
    jns  .kd_putar
    ; pangkat -1: nilainya setengah dari r11:r10
    mov  rdx, r11
    shl  rdx, 63
    shr  r10, 1
    or   r10, rdx
    shr  r11, 1
    xor  ecx, ecx
.kd_putar:
    add  rax, rax
    cmp  r11, 12
    jb   .kd_tidak
    ja   .kd_ambil
    cmp  r10, r9
    jb   .kd_tidak
.kd_ambil:
    sub  r10, r9
    sbb  r11, 12
    inc  rax
.kd_tidak:
    test rcx, rcx
    jz   .kd_selesai
    dec  rcx
    add  r10, r10
    adc  r11, r11
    jmp  .kd_putar
.kd_selesai:
    ; lebih dari pi/4: kurangi pi/2 sekali lagi, hasilnya berbalik tanda
    mov  rdx, 0x487ED5110B4611A6
    cmp  r11, 6
    jb   .kd_susun
    ja   .kd_lebih
    cmp  r10, rdx
    jbe  .kd_susun
.kd_lebih:
    inc  rax
    xor  r8, 0x8000
    sub  r9, r10
    mov  edx, 12
    sbb  rdx, r11
    mov  r10, r9
    mov  r11, rdx
.kd_susun:
    ; r11:r10 (paling banyak 68 bit) -> 80 bit
    push rdi
    mov  rdi, rax
    mov  rax, r11
    or   rax, r10
    jz   .kd_nol
    mov  rcx, 16383 + 60
    mov  rax, r11
    mov  rdx, r10
    test rax, rax
    jnz  .kd_norm
    mov  rax, r10
    xor  edx, edx
    sub  rcx, 64
.kd_norm:
    bsr  r9, rax
    mov  r10, rcx
    mov  ecx, 63
    sub  rcx, r9
    jz   .kd_rata
    sub  r10, rcx
    mov  r9, rdx
    shl  rax, cl
    shl  rdx, cl
    neg  rcx
    shr  r9, cl
    or   rax, r9
.kd_rata:
    mov  rcx, r10
    call __x7_bulat
    jmp  .kd_simpan
.kd_nol:
    mov  rcx, r8
.kd_simpan:
    mov  rdx, qword [rel __x7_p]
    mov  qword [rdx], rax
    mov  qword [rdx + 8], rcx
    ; x negatif: -(q * pi/2 + r) = (-q) * pi/2 - r
    mov  rax, rdi
    pop  rdi
    test rbx, rbx
    jz   .kd_akhir
    neg  rax
.kd_akhir:
    pop  r11
    pop  r10
    pop  r9
    pop  r8
    pop  rbx
    pop  rdx
    pop  rcx
    ret
; rcx = 0 untuk sin, 1 untuk cos
__x7_fsin:
    push rcx
    xor  ecx, ecx
    jmp  __x7_lingkar
__x7_fcos:
    push rcx
    mov  ecx, 1
__x7_lingkar:
    push rax
    push rdx
    push rbx
    and  word [rel __x7_sw], 0xFBFF
    mov  rdx, qword [rel __x7_p]
    mov  rax, qword [rdx + 8]
    and  rax, 0x7FFF
    cmp  rax, 0x7FFF
    je   .lk_nan
    ; 2^63 ke atas: x87 menyerah, st0 tidak berubah
    cmp  rax, 16446
    jae  .lk_akhir
    call __x7_kuadran
    lea  rbx, [rax + rcx]
    test ebx, 1
    jnz  .lk_kos
    ; sin r = r * (1 - r^2/3! + ...)
    call __x7_fld0
    call __x7_fld0
    call __x7_fmulp
    lea  rax, [rel __x7_ksin]
    mov  ecx, 11
    call __x7_deret
    call __x7_fmulp
    jmp  .lk_balik
.lk_kos:
    call __x7_fld0
    call __x7_fmulp
    lea  rax, [rel __x7_kcos]
    mov  ecx, 12
    call __x7_deret
.lk_balik:
    test ebx, 2
    jz   .lk_akhir
    call __x7_fchs
    jmp  .lk_akhir
.lk_nan:
    call __x7_nan
    mov  qword [rdx], rax
    mov  qword [rdx + 8], rcx
.lk_akhir:
    pop  rbx
    pop  rdx
    pop  rax
    pop  rcx
    ret
"
}

fungsi a6_data_x87() {
    kembali "    align 8
__x7_p: dq __x7_st + 1024
__x7_cw: dw 0x037F
__x7_sw: dw 0
__x7_banding: dw 0, 0
__x7_k1:
    dq 0x8000000000000000
    dw 0x3FFF
__x7_klg2:
    dq 0x9A209A84FBCFF799
    dw 0x3FFD
__x7_kln2:
    dq 0xB17217F7D1CF79AC
    dw 0x3FFE
__x7_klog:
    dq 0xB8AA3B295C17F0BC
    dw 0x4000
    dq 0xF6384EE1D01FEBA5
    dw 0x3FFE
    dq 0x93BB62877CDFF3C9
    dw 0x3FFE
    dq 0xD30BB153D6F6C9FB
    dw 0x3FFD
    dq 0xA42589EBE01547C3
    dw 0x3FFD
    dq 0x864D424CA0116943
    dw 0x3FFD
    dq 0xE347AB4698BB00E7
    dw 0x3FFC
    dq 0xC4F9D8B4A67FEFB7
    dw 0x3FFC
    dq 0xADCD64DBA1F86A1A
    dw 0x3FFC
    dq 0x9B81E0FA687FF325
    dw 0x3FFC
    dq 0x8CB27637E4A486A7
    dw 0x3FFC
    dq 0x80766BF04010A777
    dw 0x3FFC
    dq 0xEC5F040BFAFFEC75
    dw 0x3FFB
    dq 0xDADCB7E52AC70A5A
    dw 0x3FFB
__x7_kexp:
    dq 0x8000000000000000
    dw 0x3FFF
    dq 0x8000000000000000
    dw 0x3FFE
    dq 0xAAAAAAAAAAAAAAAB
    dw 0x3FFC
    dq 0xAAAAAAAAAAAAAAAB
    dw 0x3FFA
    dq 0x8888888888888889
    dw 0x3FF8
    dq 0xB60B60B60B60B60B
    dw 0x3FF5
    dq 0xD00D00D00D00D00D
    dw 0x3FF2
    dq 0xD00D00D00D00D00D
    dw 0x3FEF
    dq 0xB8EF1D2AB6399C7D
    dw 0x3FEC
    dq 0x93F27DBBC4FAE397
    dw 0x3FE9
    dq 0xD7322B3FAA271C7F
    dw 0x3FE5
    dq 0x8F76C77FC6C4BDAA
    dw 0x3FE2
    dq 0xB092309D43684BE5
    dw 0x3FDE
    dq 0xC9CBA54603E4E906
    dw 0x3FDA
    dq 0xD73F9F399DC0F88F
    dw 0x3FD6
    dq 0xD73F9F399DC0F88F
    dw 0x3FD2
    dq 0xCA963B81856A5359
    dw 0x3FCE
    dq 0xB413C31DCBECBBDE
    dw 0x3FCA
    dq 0x97A4DA340A0AB926
    dw 0x3FC6
    dq 0xF2A15D201011283D
    dw 0x3FC1
__x7_ksin:
    dq 0x8000000000000000
    dw 0x3FFF
    dq 0xAAAAAAAAAAAAAAAB
    dw 0xBFFC
    dq 0x8888888888888889
    dw 0x3FF8
    dq 0xD00D00D00D00D00D
    dw 0xBFF2
    dq 0xB8EF1D2AB6399C7D
    dw 0x3FEC
    dq 0xD7322B3FAA271C7F
    dw 0xBFE5
    dq 0xB092309D43684BE5
    dw 0x3FDE
    dq 0xD73F9F399DC0F88F
    dw 0xBFD6
    dq 0xCA963B81856A5359
    dw 0x3FCE
    dq 0x97A4DA340A0AB926
    dw 0xBFC6
    dq 0xB8DC77B6E7AB8C5F
    dw 0x3FBD
__x7_kcos:
    dq 0x8000000000000000
    dw 0x3FFF
    dq 0x8000000000000000
    dw 0xBFFE
    dq 0xAAAAAAAAAAAAAAAB
    dw 0x3FFA
    dq 0xB60B60B60B60B60B
    dw 0xBFF5
    dq 0xD00D00D00D00D00D
    dw 0x3FEF
    dq 0x93F27DBBC4FAE397
    dw 0xBFE9
    dq 0x8F76C77FC6C4BDAA
    dw 0x3FE2
    dq 0xC9CBA54603E4E906
    dw 0xBFDA
    dq 0xD73F9F399DC0F88F
    dw 0x3FD2
    dq 0xB413C31DCBECBBDE
    dw 0xBFCA
    dq 0xF2A15D201011283D
    dw 0x3FC1
    dq 0x8671CB6DBFC294A3
    dw 0xBFB9
    align 8
"
}

// membuang yang tidak terpakai
//
// Teks assembly dibagi menjadi blok, satu blok per label. Mulai dari _start, setiap nama yang disebut
// blok yang ikut membuat blok nama itu ikut juga. Blok yang tidak berakhir dengan ret atau jmp
// berlanjut ke blok sesudahnya. Sisanya dibuang, jadi program kecil tidak membawa GC, pencetak
// pecahan, dan seterusnya bila tidak memakainya.
//
// Daftar blok (4 angka): 0 awal, 1 akhir, 2 bagian (0 selalu ikut, 1 kode, 2 data, 3 bss), 3 ikut
angka64 PK_blok = 0
angka64 PK_n = 0
angka64 PK_tumpuk = 0        // blok yang ikut tapi isinya belum dibaca
angka64 PK_syarat = 0        // baris bersyarat: 0 alamat, 1 panjang, 2 alamat syarat, 3 ikut
angka64 PK_syarat0 = 0
angka64 PK_mulai = 0         // nomor blok _start; hanya di sana ada baris bersyarat

tak_aman fungsi pk_ikut(angka64 b) -> angka64 {
    penunjuk<angka64> r = PK_blok + b * 32
    jika b >= PK_n atau r[3] == 1 maka kembali 0 akhir
    r[3] = 1
    penunjuk<angka64> t = PK_tumpuk
    t[0] = b
    PK_tumpuk += 8
    kembali 1
}

tak_aman fungsi pk_tutup(angka64 akhir_) -> angka64 {
    jika PK_n > 0 maka
        penunjuk<angka64> r = PK_blok + (PK_n - 1) * 32
        r[1] = akhir_
    akhir
    kembali 0
}

tak_aman fungsi pk_buka(angka64 awal, angka64 bagian) -> angka64 {
    pk_tutup(awal)
    penunjuk<angka64> r = PK_blok + PK_n * 32
    r[0] = awal
    r[2] = bagian
    r[3] = 0
    jika bagian == 0 maka r[3] = 1 akhir
    PK_n += 1
    kembali PK_n - 1
}

tak_aman fungsi pk_kumpul(penunjuk<angka8> p) -> angka64 {
    // catat semua label dan makro
    angka64 bagian = 0
    angka64 ganjal = 0       // awal deretan align/komentar yang milik label sesudahnya
    pk_buka(alamat(p), 0)
    selama p[0] != 0 {
        penunjuk<angka8> q = p
        selama q[0] == 32 { q = q + 1 }
        angka64 c = q[0]
        jika c == 37 dan bagian == 0 maka
            angka64 n = rk_kata_sama(q, "%macro")
            jika n > 0 maka
                rk_baca_kata(alamat(q) + n + 1)
                penunjuk<angka64> m = RK_kata
                m[4] = 7
                m[5] = rk_lewati_baris(q)
            akhir
        akhir
        jika c == 115 dan alamat(p) == alamat(q) maka
            jika rk_kata_sama(q, "section") > 0 maka
                pk_buka(alamat(p), 0)
                bagian = 4
                jika q[9] == 116 maka bagian = 1 akhir
                jika q[9] == 100 maka bagian = 2 akhir
                jika q[9] == 98 maka bagian = 3 akhir
                p = rk_lewati_baris(q)
                ganjal = 0
                lewati
            akhir
        akhir
        jika bagian >= 1 dan bagian <= 3 maka
            jika c == 10 atau c == 59 atau (c == 97 dan q[1] == 108 dan q[2] == 105 dan q[3] == 103 dan q[4] == 110) maka
                jika ganjal == 0 maka ganjal = alamat(p) akhir
            selain
                angka64 label = 0
                jika c != 46 dan c != 37 dan (alamat(p) == alamat(q) atau bagian > 1) maka label = rk_baca_kata(alamat(q)) akhir
                jika label != 0 maka
                    penunjuk<angka8> u = label
                    jika u[0] == 58 maka
                        penunjuk<angka64> e_ = RK_kata
                        jika ganjal == 0 maka ganjal = alamat(p) akhir
                        e_[4] = 1
                        e_[5] = pk_buka(ganjal, bagian)
                    akhir
                akhir
                ganjal = 0
            akhir
        akhir
        p = rk_lewati_baris(q)
    }
    pk_tutup(alamat(p))
    kembali 1
}

tak_aman fungsi pk_nama(angka64 p) -> angka64 {
    // nama di p ikut; alamat sesudahnya
    angka64 q = rk_baca_kata(p)
    jika q == 0 maka kembali p + 1 akhir
    jika RK_kata != 0 maka
        penunjuk<angka64> e_ = RK_kata
        jika e_[4] == 1 maka pk_ikut(e_[5]) akhir
        jika e_[4] == 7 maka
            // isi makro cukup dibaca sekali
            e_[4] = 8
            pk_baca(e_[5], 0, 0)
        akhir
    akhir
    kembali q
}

tak_aman fungsi pk_baca(penunjuk<angka8> p, angka64 akhir_, angka64 syarat) -> angka64 {
    // semua nama di baris p sampai akhir_ (atau %endmacro). 1 bila alirannya bisa berlanjut ke bawah
    angka64 lanjut = 1
    selama p[0] != 0 dan (akhir_ == 0 atau alamat(p) < akhir_) {
        penunjuk<angka8> baris = p
        selama p[0] == 32 { p = p + 1 }
        angka64 c = p[0]
        jika c == 37 maka
            jika akhir_ == 0 maka
                jika rk_kata_sama(p, "%endmacro") > 0 maka kembali 1 akhir
            akhir
        akhir
        jika c != 10 dan c != 59 dan c != 37 maka
            // instruksi terakhir menentukan apakah blok ini berlanjut
            lanjut = 1
            jika c == 114 dan p[1] == 101 dan p[2] == 116 dan p[3] <= 32 maka lanjut = 0 akhir
            jika c == 106 dan p[1] == 109 dan p[2] == 112 maka lanjut = 0 akhir
            jika c == 117 dan p[1] == 100 dan p[2] == 50 maka lanjut = 0 akhir
        akhir
        // baris bersyarat disimpan dulu, namanya belum dihitung
        jika syarat == 1 maka
            penunjuk<angka8> k = p
            selama k[0] != 10 dan k[0] != 59 dan k[0] != 0 { k = k + 1 }
            angka64 bila = 0
            jika k[0] == 59 maka bila = rk_kata_sama(k + 2, "bila") akhir
            jika bila > 0 maka
                penunjuk<angka64> s = PK_syarat
                s[0] = alamat(baris)
                s[1] = alamat(k)
                s[2] = alamat(k) + 6
                s[3] = 0
                PK_syarat += 32
                p = rk_lewati_baris(k)
                lewati
            akhir
        akhir
        // kata pertama yang berhuruf kecil adalah instruksi, bukan nama yang dicari
        jika c >= 97 dan c <= 122 maka
            selama p[0] > 32 { p = p + 1 }
        akhir
        c = p[0]
        selama c != 10 dan c != 59 dan c != 0 {
            jika (c >= 97 dan c <= 122) atau c == 95 atau (c >= 65 dan c <= 90) maka
                // label terpendek adalah f_x; nama lain sampai 3 huruf pasti register
                jika p[1] < 48 atau p[2] < 48 atau (p[3] < 48 dan p[1] != 95) maka
                    p = p + 1
                    selama p[0] >= 48 dan p[0] != 59 { p = p + 1 }
                selain
                    p = pk_nama(alamat(p))
                akhir
            selain
                jika c == 39 atau c == 34 maka
                    p = p + 1
                    selama p[0] != c dan p[0] != 10 dan p[0] != 0 { p = p + 1 }
                    jika p[0] == c maka p = p + 1 akhir
                selain
                    p = p + 1
                    jika c == 46 atau c == 37 atau (c >= 48 dan c <= 57) maka
                        // label lokal, label makro, dan angka
                        selama (p[0] >= 97 dan p[0] <= 122) atau p[0] == 95 atau p[0] == 37 atau p[0] == 46 atau (p[0] >= 48 dan p[0] <= 57) atau (p[0] >= 65 dan p[0] <= 90) { p = p + 1 }
                    akhir
                akhir
            akhir
            c = p[0]
        }
        p = rk_lewati_baris(p)
    }
    kembali lanjut
}

tak_aman fungsi pk_jalan(angka64 dasar) -> angka64 {
    // baca isi semua blok yang ikut, sampai tidak ada tambahan lagi
    selama 1 == 1 {
        selama PK_tumpuk > dasar {
            PK_tumpuk -= 8
            penunjuk<angka64> t = PK_tumpuk
            angka64 b = t[0]
            penunjuk<angka64> r = PK_blok + b * 32
            angka64 syarat = 0
            jika b == PK_mulai maka syarat = 1 akhir
            angka64 lanjut = pk_baca(r[0], r[1], syarat)
            jika lanjut == 1 dan r[2] == 1 maka
                r = r + 4
                jika r[2] == 1 maka pk_ikut(b + 1) akhir
            akhir
        }
        angka64 berubah = 0
        penunjuk<angka64> s = PK_syarat0
        selama alamat(s) < PK_syarat {
            jika s[3] == 0 maka
                penunjuk<angka8> p = s[2]
                selama p[0] != 10 dan p[0] != 0 {
                    p = p + 1
                    angka64 q = rk_baca_kata(alamat(p))
                    jika q != 0 maka
                        jika RK_kata != 0 maka
                            penunjuk<angka64> e_ = RK_kata
                            penunjuk<angka64> r2 = PK_blok + e_[5] * 32
                            jika e_[4] == 1 dan r2[3] == 1 maka s[3] = 1 akhir
                        akhir
                        p = q
                    akhir
                }
                jika s[3] == 1 maka
                    berubah = 1
                    pk_baca(s[0], s[1], 0)
                akhir
            akhir
            s = s + 4
        }
        jika berubah == 0 maka kembali 1 akhir
    }
    kembali 1
}

fungsi rk_pangkas(asm_teks) {
    teks hasil = ""
    mentah {
        angka64 n = panjang(asm_teks)
        angka64 butir = 4096
        selama butir < n / 48 { butir = butir * 2 }
        // tabel nama, daftar blok, tumpukan, baris bersyarat, lalu hasilnya
        angka64 muat = n * 8 + 65536
        angka64 total = butir * 64 + 64 + muat * 4
        angka64 m = syscall(9, 0, total, 3, 0x4022, 0 - 1, 0)
        jika m < 0 maka lempar("memori tidak cukup untuk merakit") akhir
        RK_tab = m
        RK_topeng = butir - 1
        RK_isi = 0
        RK_lingkup = 0
        RK_induk = 0
        PK_n = 0
        PK_blok = m + butir * 64 + 64
        PK_tumpuk = PK_blok + muat
        angka64 dasar = PK_tumpuk
        PK_syarat0 = PK_tumpuk + muat
        PK_syarat = PK_syarat0
        penunjuk<angka8> awal = alamat(asm_teks)
        pk_kumpul(awal)
        RK_lihat = 1
        angka64 penuh = 0
        jika RK_isi * 8 > RK_topeng * 7 maka penuh = 1 akhir
        jika penuh == 0 maka
            penunjuk<angka8> mulai = alamat("_start ")
            rk_baca_kata(alamat(mulai))
            penunjuk<angka64> em = RK_kata
            PK_mulai = em[5]
            penunjuk<angka8> akar = alamat("_start __roots_awal __roots_akhir ")
            selama akar[0] != 0 { akar = pk_nama(alamat(akar)) + 1 }
            pk_jalan(dasar)
            angka64 ke = PK_syarat0 + muat
            angka64 tulis_ = ke
            penunjuk<angka64> r = PK_blok
            penunjuk<angka64> s = PK_syarat0
            angka64 i = 0
            selama i < PK_n {
                jika r[3] == 1 maka
                    angka64 dari_ = r[0]
                    // baris bersyarat hanya ada di _start dan urut menurut letaknya
                    selama alamat(s) < PK_syarat dan s[0] >= r[0] dan s[0] < r[1] {
                        jika s[3] == 0 maka
                            rk_salin(tulis_, dari_, s[0] - dari_)
                            tulis_ += s[0] - dari_
                            penunjuk<angka8> sl = s[0]
                            dari_ = rk_lewati_baris(sl)
                        akhir
                        s = s + 4
                    }
                    rk_salin(tulis_, dari_, r[1] - dari_)
                    tulis_ += r[1] - dari_
                akhir
                r = r + 4
                i += 1
            }
            penunjuk<angka8> h = ke
            hasil = bungkusTeks(h, tulis_ - ke)
        akhir
        RK_lihat = 0
        syscall(11, m, total)
        jika penuh == 1 maka hasil = asm_teks akhir
    }
    kembali hasil
}

fungsi rk_rakit(asm_teks, target, mode) {
    // rakit lalu tulis ke berkas target (mode 1), atau ke memori dan kembalikan nomor berkasnya (mode 2).
    // Hasil 0 berarti ada yang tidak dikenal; RK_baris_gagal berisi barisnya. RK_objek = 1: berkas objek
    angka hasil = 0
    RK_baris_gagal = ""
    jika CG_arm64 == 1 maka asm_teks = asm_teks + a6_runtime(asm_teks) akhir
    mentah {
        A6 = CG_arm64
        angka64 n = panjang(asm_teks)
        angka64 muat = n * 4 + 1048576
        angka64 butir = 4096 * RK_kali
        selama butir < n / 48 * RK_kali { butir = butir * 2 }
        RK_penuh = 0
        RK_nisbi = 0
        RK_luar = 0
        RK_got = 0
        // semuanya satu peta memori; halaman yang tidak dipakai tidak memakan memori
        angka64 total = butir * 64 + 64 + muat * 4
        angka64 m = syscall(9, 0, total, 3, 0x4022, 0 - 1, 0)
        jika m < 0 maka lempar("memori tidak cukup untuk merakit") akhir
        RK_tab = m
        RK_topeng = butir - 1
        RK_isi = 0
        RK_lingkup = 0
        RK_hitung = 0
        RK_induk = 0
        RK_bagian = 1
        RK_kode0 = m + butir * 64 + 64
        penunjuk<angka64> cadangan = m + butir * 64
        cadangan[4] = 99
        RK_kode = RK_kode0
        RK_data0 = RK_kode0 + muat
        RK_data = RK_data0
        RK_tambal0 = RK_data0 + muat
        RK_tambal = RK_tambal0
        RK_lompat0 = RK_tambal0 + muat
        RK_lompat = RK_lompat0
        RK_bss = 0
        penunjuk<angka64> op = alokasi(256)
        RK_op = alamat(op)
        rk_kamus()
        penunjuk<angka8> awal = alamat(asm_teks)
        // kernel ARM64 bisa memakai halaman sampai 64 KB
        angka64 halaman = 4096
        jika A6 == 1 maka
            a6_siapkan()
            halaman = 65536
        akhir
        angka64 g = rk_blok(alamat(awal), 0, 0, 0)
        jika g == 0 maka
            angka64 ringkas = 0
            jika A6 == 1 maka ringkas = a6_ringkas() selain ringkas = rk_ringkas() akhir
            jika ringkas == 1 maka
                penunjuk<angka64> geser = RK_lompat
                angka64 n_kode = RK_kode - RK_kode0 + geser[(RK_lompat - RK_lompat0) / 32]
                angka64 n_data = RK_data - RK_data0
                angka64 f_data = bitAND(240 + n_kode + 15, 0 - 16)
                angka64 a_data = 0x400000 + f_data
                jika bitAND(240 + n_kode, halaman - 1) != 0 maka a_data += halaman akhir
                angka64 a_bss = bitAND(a_data + n_data + 15, 0 - 16)
                angka64 besar = f_data + n_data
                // berkas objek: ditambah relokasi, simbol, nama, dan kepala bagian
                jika RK_objek == 1 maka besar += (RK_tambal - RK_tambal0) / 32 * 24 + RK_luar * 32 + n + 4096 akhir
                angka64 k = syscall(9, 0, besar, 3, 34, 0 - 1, 0)
                jika k < 0 maka lempar("memori tidak cukup untuk merakit") akhir
                rk_salin(k + f_data, RK_data0, n_data)
                penunjuk<angka8> biner = k
                angka64 tersusun = 0
                angka64 rela0 = bitAND(k + f_data + n_data + 15, 0 - 16)
                angka64 rela1 = rela0
                jika RK_objek == 1 maka
                    // relokasi data lebih dulu; banyaknya sudah pasti
                    penunjuk<angka64> t = RK_tambal0
                    selama alamat(t) < RK_tambal {
                        jika t[3] == 4 maka rela1 += 24 akhir
                        t = t + 4
                    }
                    RK_rela_data = rela0
                    RK_rela_kode = rela1
                akhir
                jika A6 == 1 maka tersusun = a6_susun(biner, a_data, a_bss, f_data) selain tersusun = rk_susun(biner, a_data, a_bss, f_data) akhir
                jika tersusun == 1 dan RK_objek == 1 maka
                    angka64 jadi = rk_berkas_objek(biner, n_kode, n_data, f_data, rela0, rela1)
                    hasil = rk_simpan(k, jadi, target, mode)
                    tersusun = 0
                akhir
                jika tersusun == 1 dan rk_kepala(biner, n_kode, n_data, a_data, f_data, a_bss) == 1 maka
                    hasil = rk_simpan(k, besar, target, mode)
                akhir
                syscall(11, k, besar)
            akhir
        selain
            penunjuk<angka8> u = g
            selama u[0] != 10 dan u[0] != 0 { u = u + 1 }
            penunjuk<angka8> aw = g
            RK_baris_gagal = bungkusTeks(aw, alamat(u) - g)
        akhir
        bebas(op)
        syscall(11, m, total)
        // tabel nama penuh: ulangi dengan yang lebih besar
        jika RK_penuh == 1 dan RK_kali < 4096 maka
            RK_kali = RK_kali * 8
            hasil = 0 - 2
        akhir
    }
    jika hasil == 0 - 2 maka kembali rk_rakit(asm_teks, target, mode) akhir
    kembali hasil
}

tak_aman fungsi rk_simpan(angka64 k, angka64 besar, teks target, angka64 mode) {
    // berkas lama dilepas dulu, supaya program yang sedang berjalan tidak ikut berubah
    angka64 fd = 0
    jika mode == 2 maka
        fd = syscall(319, target, 1)
    selain
        // hanya berkas biasa; -o /dev/null jangan sampai menghapus perangkatnya
        penunjuk<angka32> st = alokasi(256)
        angka64 ada = syscall(6, target, st)
        jika ada == 0 dan bitAND(st[6], 0xF000) == 0x8000 maka syscall(87, target) akhir
        bebas(st)
        fd = syscall(2, target, 0x80241, 0x1FF)
    akhir
    jika fd < 0 maka kembali -1 akhir
    selama besar > 0 {
        angka64 w = syscall(1, fd, k, besar)
        jika w <= 0 maka
            jika w == 0 - 4 maka lewati akhir
            syscall(3, fd)
            kembali -1
        akhir
        k += w
        besar -= w
    }
    jika mode == 2 maka kembali fd akhir
    syscall(3, fd)
    kembali 1
}

// pustaka eksternal: "x.o"/"x.a" ditulis lengkap, atau "x" = libx.a/x.a di samping program, selain itu
// pustaka sistem (-lx). x.o tidak ditebak karena sering cuma sisa kompilasi program lain
fungsi rd_pilihan_taut() {
    teks h = ""
    angka i = 0
    selama i < panjang(RD_taut) {
        teks nm = RD_taut[i]
        larik calon = [nm, "lib#{nm}.a", "#{nm}.a"]
        teks ketemu = ""
        angka k = 0
        selama k < 3 {
            jika ketemu == "" dan (k > 0 atau akhiriDengan(nm, ".o") atau akhiriDengan(nm, ".a")) maka
                teks jalur = CG_dir_program + calon[k]
                jika mulaiDengan(calon[k], "/") maka jalur = calon[k] akhir
                jika eksekusi("test -f " + kutip_shell(jalur)) == 0 maka ketemu = kutip_shell(jalur) akhir
            akhir
            k += 1
        }
        jika ketemu == "" dan nm != "c" maka ketemu = kutip_shell("-l#{nm}") akhir
        jika nm == "c" dan ketemu == "" maka ketemu = "-lc" akhir
        h = h + " " + ketemu
        i += 1
    }
    kembali h
}

fungsi tautkan(asm_teks, dir, biner) {
    // program yang memanggil C: berkas objeknya dibuat sendiri, lalu ditautkan ld dengan pustakanya
    mentah { RK_objek = 1 }
    angka rc = rk_rakit(asm_teks, "#{dir}/a.o", 1)
    jika rc != 1 maka
        eksekusi("rm -rf #{dir}")
        asm_gagal()
    akhir
    teks taut = rd_pilihan_taut()
    teks ld = "ld -s #{dir}/a.o" + taut + " -o " + kutip_shell(biner)
    jika taut == "" maka
        rc = eksekusi(ld)
    selain
        // coba tanpa libc dulu supaya binernya tetap statis bila bisa
        ld = ld + " -dynamic-linker /lib64/ld-linux-x86-64.so.2"
        rc = eksekusi(ld + " 2>/dev/null")
        jika rc != 0 maka rc = eksekusi(ld + " --as-needed -lc") akhir
    akhir
    jika rc != 0 maka
        eksekusi("rm -rf #{dir}")
        utama_galat("Error: ld gagal menautkan program dengan pustaka C (kode #{rc})")
    akhir
    kembali 0
}

fungsi asm_gagal() {
    jika RK_baris_gagal == "" maka utama_galat("Error: gagal merakit atau menulis hasilnya") akhir
    teks baris = trim(RK_baris_gagal)
    jika CG_arm64 == 1 maka utama_galat("Error: '" + baris + "' belum didukung untuk ARM64") akhir
    utama_galat("Error: '" + baris + "' di asm { } tidak dikenal. Periksa tulisannya; instruksi yang belum ada di loopc bisa ditulis sebagai byte, mis. db 0x0F, 0x01, 0xF8")
}

// kotak pasir (loopc --kotak)
// Program memasang saringan seccomp sendiri sebelum baris pertamanya jalan. Yang boleh hanya daftar
// panggilan sistem yang dipakai runtime (dan yang dibutuhkan perintah lain bila diizinkan); sisanya gagal. Saringan tidak bisa dilepas lagi,
// juga oleh mentah { } atau asm, dan ikut ke proses anak tugas.
teks  CG_kotak = ""
angka CG_kotak_izin = 0      // 1 perintah, 2 berkas, 4 jaringan

angka CG_arm64 = 0           // 1: hasilnya biner ARM64 (--arm64, atau loopc berjalan di mesin ARM64)

fungsi a6_mesin_ini() {
    // 1 bila mesin ini ARM64 (uname -m = aarch64)
    angka h = 0
    mentah {
        penunjuk<angka8> u = alokasi(400)
        jika syscall(63, u) == 0 dan u[260] == 97 dan u[261] == 97 dan u[262] == 114 maka h = 1 akhir
        bebas(u)
    }
    kembali h
}

fungsi cg_kotak_izin(daftar) {
    angka h = 0
    untuk b dalam pisah(daftar, ",") {
        teks nm = trim(b)
        jika nm == "perintah" maka h = bitOR(h, 1) akhir
        jika nm == "berkas" maka h = bitOR(h, 2) akhir
        jika nm == "jaringan" maka h = bitOR(h, 4) akhir
        jika nm != "perintah" dan nm != "berkas" dan nm != "jaringan" dan nm != "" maka
            utama_galat("Error: izin '#{nm}' tidak dikenal; pilih perintah, berkas, atau jaringan")
        akhir
    }
    kembali h
}

fungsi cg_kotak_saringan(izin) {
    // daftar instruksi BPF [kode, jt, jf, k]; lompatan hanya ke depan
    larik dasar = [0, 1, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28,
        32, 33, 35, 39, 40, 56, 57, 58, 60, 61, 63, 72, 73, 74, 75, 78, 79, 80, 81, 89, 96, 97, 99, 102, 104, 107,
        108, 110, 131, 157, 158, 186, 201, 202, 204, 217, 218, 228, 229, 230, 231, 247, 262, 267, 269, 271, 273,
        284, 290, 292, 293, 302, 318, 332, 334, 435, 439]
    jika bitAND(izin, 1) != 0 maka
        // execve, dan yang biasa dipakai program lain: grup proses, sinyal milik sendiri, timer, epoll, statfs,
        // atribut berkas (baca), dan salin antar berkas terbuka. kill tetap ditolak: bisa kena proses di luar kotak
        untuk p dalam [59, 322, 34, 36, 37, 38, 53, 95, 98, 100, 109, 111, 112, 115, 118, 120, 121, 124, 125, 127, 128, 130, 137, 138, 140, 143, 145,
            191, 192, 193, 194, 195, 196, 203, 213, 221, 222, 223, 224, 225, 226, 232, 233, 270, 275, 281, 283, 286, 287, 289, 291, 309, 324, 326, 434, 436, 441] { dasar = tambah(dasar, p) }
    akhir
    jika bitAND(izin, 4) != 0 maka
        untuk j dalam [41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 288, 299, 307] { jika cg_ud_ada(dasar, j) == 0 maka dasar = tambah(dasar, j) akhir }
    akhir
    jika bitAND(izin, 2) != 0 maka
        untuk f dalam [2, 257, 437, 76, 77, 82, 83, 84, 85, 86, 87, 88, 90, 91, 92, 93, 94, 95, 132, 235, 258, 259, 260, 263, 264, 265, 266, 268, 280, 285, 316] { jika cg_ud_ada(dasar, f) == 0 maka dasar = tambah(dasar, f) akhir }
    akhir
    // simbolik: ["ld", posisi], ["jeq"/"jset"/"jge", k, label benar, label salah], ["ret", k], ["label", nama]
    larik s = [["ld", 4], ["jeq", 3221225534, "", "mati"], ["ld", 0], ["jge", 1073741824, "mati", ""]]
    angka no_ioctl = 16
    angka no_openat = 257
    jika CG_arm64 == 1 maka
        // yang dilihat kernel nomor ARM64, juga dari rutin penggantinya (open menjadi openat)
        s = [["ld", 4], ["jeq", 3221225655, "", "mati"], ["ld", 0]]
        no_ioctl = 29
        no_openat = 56
        larik ubah = []
        untuk n86 dalam dasar {
            angka na = a6_nomor(n86)
            jika na >= 0 dan na != 29 dan (na != 56 atau bitAND(izin, 2) != 0) dan cg_ud_ada(ubah, na) == 0 maka ubah = tambah(ubah, na) akhir
        }
        dasar = ubah
    akhir
    s = tambah(s, ["jeq", no_ioctl, "ioctl", ""])
    jika bitAND(izin, 2) == 0 maka
        jika CG_arm64 == 0 maka s = tambah(s, ["jeq", 2, "buka1", ""]) akhir
        s = tambah(s, ["jeq", no_openat, "buka2", ""])
    akhir
    untuk n dalam dasar { s = tambah(s, ["jeq", n, "boleh", ""]) }
    // panggilan yang lebih baru dari daftar ini dijawab ENOSYS, supaya libc memakai cara lamanya; sisanya EPERM
    s = tambah(s, ["jge", 424, "baru", ""])
    s = tambah(s, ["ret", 327681])
    s = tambah(s, ["label", "baru"])
    s = tambah(s, ["ret", 327718])
    s = tambah(s, ["label", "buka1"])
    s = tambah(s, ["ld", 24])
    s = tambah(s, ["jset", 579, "tolak", "boleh"])
    s = tambah(s, ["label", "buka2"])
    s = tambah(s, ["ld", 32])
    s = tambah(s, ["jset", 579, "tolak", "boleh"])
    // ioctl terminal saja; TIOCSTI (memasukkan ketikan ke terminal) tidak termasuk
    s = tambah(s, ["label", "ioctl"])
    s = tambah(s, ["ld", 24])
    // 21519 TIOCGPGRP hanya membaca grup terminal, dipakai shell
    untuk c dalam [21505, 21506, 21507, 21508, 21519, 21523, 21531, 21537, 21585, 21584] { s = tambah(s, ["jeq", c, "boleh", ""]) }
    s = tambah(s, ["label", "tolak"])
    s = tambah(s, ["ret", 327681])
    s = tambah(s, ["label", "mati"])
    s = tambah(s, ["ret", 2147483648])
    s = tambah(s, ["label", "boleh"])
    s = tambah(s, ["ret", 2147418112])
    // posisi label
    milik pos = petaBaru()
    angka n_ = 0
    untuk e dalam s {
        jika e[0] == "label" maka petaIsi(pos, e[1], n_) selain n_ += 1 akhir
    }
    larik h = []
    angka i = 0
    untuk e2 dalam s {
        jika e2[0] != "label" maka
            jika e2[0] == "ld" maka h = tambah(h, [32, 0, 0, e2[1]]) akhir
            jika e2[0] == "ret" maka h = tambah(h, [6, 0, 0, e2[1]]) akhir
            jika e2[0] == "jeq" atau e2[0] == "jset" atau e2[0] == "jge" maka
                angka kode = 21
                jika e2[0] == "jset" maka kode = 69 akhir
                jika e2[0] == "jge" maka kode = 53 akhir
                angka jt = 0
                angka jf = 0
                jika e2[2] != "" maka jt = petaAmbil(pos, e2[2]) - i - 1 akhir
                jika e2[3] != "" maka jf = petaAmbil(pos, e2[3]) - i - 1 akhir
                jika jt < 0 atau jt > 255 atau jf < 0 atau jf > 255 maka utama_galat("Error: saringan kotak pasir terlalu panjang") akhir
                h = tambah(h, [kode, jt, jf, e2[1]])
            akhir
            i += 1
        akhir
    }
    kembali h
}

fungsi cg_kotak_pasang() {
    larik f = cg_kotak_saringan(CG_kotak_izin)
    teks pesan = "loopc --kotak: kernel menolak seccomp, jadi program tidak dijalankan tanpa kotak pasir"
    larik d = ["    align 8", "__kotak_prog: dw #{panjang(f)}", "    dw 0, 0, 0", "    dq 0", "__kotak_saring:"]
    untuk x dalam f { d = _dorong(d, "    dw #{x[0]}\n    db #{x[1]}, #{x[2]}\n    dd #{angkaTeks(x[3])}") }
    d = _dorong(d, "__kotak_pesan: db '#{pesan}', 10, 0")
    cg_emit_data(gabungTeks(d, "\n"))
    cg_emit("    call __kotak_pasang
    jmp  __kotak_lewat
__kotak_pasang:
    lea  rax, [rel __kotak_saring]
    mov  qword [rel __kotak_prog + 8], rax
    mov  eax, 157
    mov  edi, 38
    mov  esi, 1
    xor  edx, edx
    xor  r10d, r10d
    xor  r8d, r8d
    syscall
    test rax, rax
    jnz  __kotak_gagal
    mov  eax, 317
    mov  edi, 1
    xor  esi, esi
    lea  rdx, [rel __kotak_prog]
    syscall
    test rax, rax
    jnz  __kotak_gagal
    ret
__kotak_gagal:
    mov  eax, 1
    mov  edi, 2
    lea  rsi, [rel __kotak_pesan]
    mov  edx, #{panjang(pesan) + 1}
    syscall
    mov  eax, 231
    mov  edi, 1
    syscall
__kotak_lewat:")
    kembali 0
}

fungsi utama(argv) {
    CG_arm64 = a6_mesin_ini()
    angka mesin = CG_arm64
    // --arm64 dan --x86-64: sasaran, dibaca lebih dulu supaya bisa digabung dengan pilihan lain
    larik argv_bersih = []
    angka iv = 0
    selama iv < panjang(argv) {
        jika iv > 0 dan iv < 4 dan (argv[iv] == "--arm64" atau argv[iv] == "--x86-64") maka
            CG_arm64 = 0
            jika argv[iv] == "--arm64" maka CG_arm64 = 1 akhir
        selain
            argv_bersih = _dorong(argv_bersih, argv[iv])
        akhir
        iv += 1
    }
    argv = argv_bersih
    // --kotak dan --izin=...: dibaca dan dibuang dari argv sebelum yang lain
    selama panjang(argv) > 1 dan (argv[1] == "--kotak" atau mulaiDengan(argv[1], "--izin=")) {
        CG_kotak = "aktif"
        jika argv[1] != "--kotak" maka CG_kotak_izin = cg_kotak_izin(potong(argv[1], 7, panjang(argv[1]) - 7)) akhir
        larik sisa_arg = [argv[0]]
        angka ika = 2
        selama ika < panjang(argv) {
            sisa_arg = _dorong(sisa_arg, argv[ika])
            ika += 1
        }
        argv = sisa_arg
    }
    jika panjang(argv) < 2 maka
        cetak "loopc program.lp [argumen...]     compile lalu jalankan; bila salah, menunggu diperbaiki"
        cetak "loopc program.lp -o program       compile jadi biner"
        cetak "loopc program.lp -o program.nasm  tulis assembly-nya saja; loopc program.nasm merakitnya"
        cetak "loopc --arm64 program.lp -o program   compile untuk Linux ARM64 (Raspberry Pi, Android/Termux)"
        cetak "loopc --cek program.lp           periksa kontrak saja, tanpa membuat biner"
        cetak "loopc --awasi program.lp         periksa ulang setiap kali berkas disimpan"
        cetak "loopc --kontrak program.lp        tampilkan syarat dan janji setiap fungsi"
        cetak "loopc paket ...                   pasang dan kelola paket, lihat loopc paket"
        cetak "loopc --kotak program.lp         jalankan tanpa perintah lain, jaringan, atau menulis berkas"
        cetak "loopc --izin=jaringan,berkas,perintah program.lp   kotak pasir dengan izin itu"
        kembali 1
    akhir
    teks target = argv[1]
    // pengelola paket ditulis dengan Loop: Library/_paket.lp dijalankan seperti program biasa
    jika target == "paket" maka
        target = "#{cg_cari_pustaka()}_paket.lp"
        larik argv_paket = [argv[0], "paket", cg_cari_pustaka()]
        angka ia = 2
        selama ia < panjang(argv) {
            argv_paket = _dorong(argv_paket, argv[ia])
            ia += 1
        }
        argv = argv_paket
    akhir
    jika target == "--kontrak" dan panjang(argv) > 2 maka
        CG_tampil_kontrak = 1
        target = argv[2]
    akhir
    jika (target == "--cek" atau target == "--awasi") dan panjang(argv) > 2 maka
        jika bacaFileTeks(argv[2]) == "" maka utama_galat("Error: file kosong atau tidak ditemukan: #{argv[2]}") akhir
        CG_dir_program = cg_induk(argv[2])
        jika target == "--cek" maka kembali kc_cek(argv[2]) akhir
        kembali kc_awasi(argv[2])
    akhir
    jika target == "--tunggu" dan panjang(argv) > 2 maka
        CG_dir_program = cg_induk(argv[2])
        kembali kc_tunggu(argv)
    akhir
    jika target == "--uji-awasi" dan panjang(argv) > 2 maka
        CG_dir_program = cg_induk(argv[2])
        kembali kc_uji(irisLarik(argv, 2, panjang(argv) - 1))
    akhir
    G_src = bacaFileTeks(target)
    jika G_src == "" maka
        utama_galat("Error: file kosong atau tidak ditemukan: #{target}")
    akhir
    CG_dir_program = cg_induk(target)
    angka hanya_jalan = 1
    jika CG_tampil_kontrak == 1 maka hanya_jalan = 0 akhir
    jika panjang(argv) >= 4 maka
        jika argv[2] == "-o" maka hanya_jalan = 0 akhir
    akhir
    // LOOPC terisi berarti dipanggil program Loop lain lewat bacaFile()
    jika hanya_jalan == 1 dan _sistemEnvGet("LOOPC") == "" dan _sistemEnvGet("LOOP_TUNGGU") != "mati" maka
        // mode menunggu menjalankan ulang loopc tanpa --kotak, jadi tidak dipakai di kotak pasir
        jika kc_di_terminal() == 1 dan CG_kotak == "" maka CG_tunggu = argv akhir
    akhir
    // loopc program.nasm: rakit hasil -o program.nasm, tanpa kompilasi
    teks nasm = G_src
    jika tidak akhiriDengan(target, ".nasm") maka nasm = generate_nasm(parse_program(tokenisasi(G_src))) akhir
    jika CG_tampil_kontrak == 1 maka kembali 0 akhir

    teks keluaran = ""
    jika panjang(argv) >= 4 maka
        jika argv[2] == "-o" maka
            keluaran = argv[3]
        akhir
    akhir
    jika akhiriDengan(keluaran, ".nasm") maka
        jika tulisFileTeks(keluaran, nasm) == salah maka
            utama_galat("Error: tidak bisa menulis #{keluaran}")
        akhir
        kembali 0
    akhir

    jika CG_arm64 == 1 dan panjang(RD_luar) > 0 maka utama_galat("Error: program yang memanggil C belum bisa dibuat untuk ARM64") akhir
    jika CG_arm64 != mesin dan keluaran == "" maka utama_galat("Error: hasilnya untuk mesin lain, jadi tidak bisa langsung dijalankan di sini. Pakai -o program lalu pindahkan binernya") akhir
    jika panjang(RD_luar) == 0 maka
        jika keluaran != "" maka
            angka jadi = rk_rakit(nasm, keluaran, 1)
            jika jadi < 0 maka utama_galat("Error: tidak bisa menulis #{keluaran}") akhir
            jika jadi == 0 maka asm_gagal() akhir
            jika jadi == 1 maka kembali 0 akhir
        selain
            jadi = rk_rakit(nasm, "loop", 2)
            // bila berhasil, program ini diganti program hasilnya dan tidak pernah kembali ke sini
            jika jadi > 0 maka jalankan_langsung(jadi, argv) akhir
        akhir
    akhir

    // sampai di sini bila memanggil C, ada yang tidak dikenal, atau sistem menolak berkas memori
    jika RK_baris_gagal != "" maka asm_gagal() akhir
    jika panjang(RD_luar) > 0 maka
        jika eksekusi("command -v ld >/dev/null") != 0 maka utama_galat("Error: program yang memanggil C butuh ld (binutils)") akhir
    akhir
    teks dir = "#{folder_sementara()}/loop-#{_sistemPID()}-#{waktumilisdetik()}"
    jika eksekusi("mkdir -m 700 #{dir}") != 0 maka
        utama_galat("Error: tidak bisa membuat folder sementara #{dir}")
    akhir
    jika keluaran != "" maka
        tautkan(nasm, dir, keluaran)
        eksekusi("rm -rf #{dir}")
        kembali 0
    akhir
    jika panjang(RD_luar) > 0 maka
        tautkan(nasm, dir, "#{dir}/a")
    selain
        jika rk_rakit(nasm, "#{dir}/a", 1) != 1 maka
            eksekusi("rm -rf #{dir}")
            asm_gagal()
        akhir
    akhir
    // bacaFile() di program butuh tahu letak compiler
    teks perintah = "LOOPC=" + kutip_shell(CG_biner) + " #{dir}/a"
    angka i = 2
    selama i < panjang(argv) {
        perintah = perintah + " " + kutip_shell(argv[i])
        i += 1
    }
    angka rc = eksekusi(perintah)
    eksekusi("rm -rf #{dir}")
    kembali rc
}

// ganti proses ini dengan biner di berkas memori nomor fd. Kembali hanya bila sistem menolaknya
fungsi jalankan_langsung(fd, argv) {
    teks jalur = "/proc/self/fd/#{fd}"
    teks loopc = "LOOPC=" + CG_biner
    mentah {
        angka64 n = panjang(argv)
        penunjuk<angka64> a = alokasi((n + 1) * 8)
        angka64 i = 1
        selama i < n {
            teks s = argv[i]
            a[i - 1] = alamat(s)
            i += 1
        }
        angka64 lama = 0
        asm {
            "mov rax, qword [rel __envp]"
            "mov #{lama}, rax"
        }
        penunjuk<angka64> e_ = lama
        i = 0
        selama e_[i] != 0 { i += 1 }
        penunjuk<angka64> baru = alokasi((i + 2) * 8)
        // LOOPC lama dibuang: bacaFile() harus memakai compiler ini
        baru[0] = alamat(loopc)
        angka64 k = 1
        i = 0
        selama e_[i] != 0 {
            penunjuk<angka8> t = e_[i]
            jika t[0] != 76 atau t[1] != 79 atau t[2] != 79 atau t[3] != 80 atau t[4] != 67 atau t[5] != 61 maka
                baru[k] = e_[i]
                k += 1
            akhir
            i += 1
        }
        syscall(59, jalur, a, baru)
        bebas(a)
        bebas(baru)
        syscall(3, angka64(fd))
    }
    kembali 0
}

_sistemKeluar(utama(argumen))
