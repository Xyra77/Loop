// Library/kamera.lp: kamera Linux (V4L2) lewat syscall, YUYV atau MJPEG. Pakai dengan: pakai kamera
//
// YUYV atau MJPEG dipilih otomatis: yang ukurannya paling dekat, lalu yang fps-nya paling tinggi. Hasil jepretan
// adalah gambar dari pakai gambar, jadi bisa langsung diolah, dideteksi, atau disimpan.
//   milik kam = kameraBuka("/dev/video0", 640, 480)   // atau ..., 640, 480, 120 untuk 120 fps
//   milik g = kameraJepret(kam, 3)          // 3 = RGB, 1 = abu-abu
//   gambarSimpan(g, "foto.ppm")
//   kameraRekam(kam, "klip.y4m", 5)         // video 5 detik
//   kameraUtamakan(kam, "fps")              // fps tetap tinggi walau ruangan gelap
//   kameraTutup(kam)
// Kamera meminta fps setinggi mungkin (bawaan 240; driver menurunkannya ke yang didukung) dan menyesuaikan
// jumlah bufer dengan fps itu, 2 sampai 8. kameraJepret() selalu mengambil frame paling baru.
pakai gambar

// kamera yang terbuka: [fd, lebar, tinggi, byte per baris, bufer, generasi, fps, format, pengaturan cahaya asal atau -1]
larik _kmDaftar = []
angka _kmGen = 0
angka _kmPanjang = 0

fungsi _kmBufer(n) {
    // tensor angka8 sebagai bufer struktur kernel: [tensor, alamat]
    milik t = tensorBuat8([n])
    kembali [t, _tsInfo(t, "kamera")[0]]
}

fungsi _kmBaca32(a, o) {
    mentah {
        angka64 aa = a
        angka64 oo = o
        penunjuk<angka32> p = aa + oo
        angka64 v = p[0]
        angka h = v
        kembali h
    }
}

fungsi _kmTulis32(a, o, v) {
    mentah {
        angka64 aa = a
        angka64 oo = o
        angka64 vv = v
        penunjuk<angka32> p = aa + oo
        p[0] = vv
    }
}

fungsi _kmIoctl(fd, kode, a) {
    // hasil ioctl: 0 atau kode galat negatif
    mentah {
        angka64 f = fd
        angka64 k = kode
        angka64 aa = a
        angka64 r = syscall(16, f, k, aa)
        angka h = r
        kembali h
    }
}

fungsi _kmWajib(fd, kode, a, apa) {
    angka r = _kmIoctl(fd, kode, a)
    jika r < 0 maka lempar("kamera: " + apa + " gagal (errno " + (0 - r) + ")") akhir
}

fungsi _kmTutupFd(fd) {
    mentah {
        angka64 f = fd
        syscall(3, f)
    }
}

// struct v4l2_capability (104 byte): card di 16, capabilities di 84, device_caps di 88
fungsi _kmKemampuan(a) {
    angka semua = _kmBaca32(a, 84)
    jika bitAND(semua, 2147483648) != 0 maka kembali _kmBaca32(a, 88) akhir
    kembali semua
}

// struct v4l2_buffer (88 byte): index 0, type 4, bytesused 8, memory 60, m.offset 64, length 72
fungsi _kmStrukBufer(index) {
    larik b = _kmBufer(88)
    _kmTulis32(b[1], 0, index)
    _kmTulis32(b[1], 4, 1)
    _kmTulis32(b[1], 60, 1)
    kembali b
}

fungsi _kmBukaFd(jalur) {
    mentah {
        // O_RDWR | O_NONBLOCK | O_CLOEXEC
        angka64 fd = syscall(2, jalur, 526338, 0)
        angka h = fd
        kembali h
    }
}

fungsi kameraDaftar() {
    // [[jalur, nama], ...] perangkat /dev/video0 sampai /dev/video31 yang bisa menangkap gambar
    larik h = []
    angka n = 0
    selama n < 32 {
        teks jalur = "/dev/video" + n
        angka fd = _kmBukaFd(jalur)
        jika fd >= 0 maka
            larik cap = _kmBufer(104)
            jika _kmIoctl(fd, 2154321408, cap[1]) >= 0 dan bitAND(_kmKemampuan(cap[1]), 1) != 0 maka
                teks nama = ""
                angka a = cap[1] + 16
                mentah {
                    angka64 aa = a
                    penunjuk<angka8> p = aa
                    nama = bungkusTeks(p, 32)
                }
                h = _dorong(h, [jalur, nama])
            akhir
            tensorBebas(cap[0])
            _kmTutupFd(fd)
        akhir
        n += 1
    }
    kembali h
}

fungsi _kmSetel(fd, lebar, tinggi, fps, piksel) {
    // VIDIOC_S_FMT lalu VIDIOC_S_PARM: [lebar, tinggi, byte per baris, fps], fps 0 bila driver tidak memberi tahu,
    // atau [] bila kamera tidak punya format piksel ini
    larik f = _kmBufer(208)
    _kmTulis32(f[1], 0, 1)
    _kmTulis32(f[1], 8, lebar)
    _kmTulis32(f[1], 12, tinggi)
    _kmTulis32(f[1], 16, piksel)
    _kmTulis32(f[1], 20, 1)
    angka r = _kmIoctl(fd, 3234878981, f[1])
    larik h = [_kmBaca32(f[1], 8), _kmBaca32(f[1], 12), _kmBaca32(f[1], 24), 0]
    angka jadi = _kmBaca32(f[1], 16)
    tensorBebas(f[0])
    jika r == -16 maka lempar("kameraBuka(): kamera sedang dipakai program lain") akhir
    jika r < 0 atau jadi != piksel atau h[0] < 1 atau h[1] < 1 atau h[0] > 16384 atau h[1] > 16384 maka kembali [] akhir
    // timeperframe: pembilang di 12, penyebut di 16
    larik sp = _kmBufer(204)
    _kmTulis32(sp[1], 0, 1)
    _kmTulis32(sp[1], 12, 1)
    _kmTulis32(sp[1], 16, fps)
    jika _kmIoctl(fd, 3234616854, sp[1]) >= 0 maka
        angka num = _kmBaca32(sp[1], 12)
        angka den = _kmBaca32(sp[1], 16)
        jika num > 0 dan den > 0 maka h[3] = lantai(den / num + 0.5) akhir
    akhir
    tensorBebas(sp[0])
    kembali h
}

fungsi _kmLebihBaik(a, b, luas) {
    // benar bila mode b layak menggantikan a: ukurannya lebih dekat, atau sama dekat tapi lebih cepat
    jika panjang(b) == 0 maka kembali salah akhir
    jika panjang(a) == 0 maka kembali benar akhir
    angka da = absolut(a[0] * a[1] - luas)
    angka db = absolut(b[0] * b[1] - luas)
    jika da != db maka kembali db < da akhir
    kembali b[3] > a[3]
}

fungsi kameraBuka(jalur, lebar, tinggi, fps) {
    // buka kamera dan mulai menangkap; ukuran sebenarnya bisa berbeda, lihat kameraUkuran()
    jika lebar == kosong maka lebar = 640 akhir
    jika tinggi == kosong maka tinggi = 480 akhir
    jika fps == kosong maka fps = 240 akhir
    jika tipe(fps) != "angka" atau fps != lantai(fps) atau fps < 1 atau fps > 1000 maka lempar("kameraBuka(): fps harus bilangan bulat 1 sampai 1000") akhir
    jika lebar != lantai(lebar) atau tinggi != lantai(tinggi) atau lebar < 16 atau tinggi < 16 atau lebar > 8192 atau tinggi > 8192 maka lempar("kameraBuka(): ukuran harus 16 sampai 8192") akhir
    angka fd = _kmBukaFd(jalur)
    jika fd < 0 maka
        teks sebab = "errno " + (0 - fd)
        jika fd == -2 maka sebab = "perangkat tidak ada" akhir
        jika fd == -13 maka sebab = "tidak ada izin; masukkan pengguna ke grup video" akhir
        jika fd == -16 maka sebab = "sedang dipakai program lain" akhir
        lempar("kameraBuka(): tidak bisa membuka " + jalur + " (" + sebab + ")")
    akhir
    larik bufer = []
    coba {
        larik cap = _kmBufer(104)
        _kmWajib(fd, 2154321408, cap[1], "VIDIOC_QUERYCAP")
        angka k = _kmKemampuan(cap[1])
        tensorBebas(cap[0])
        jika bitAND(k, 1) == 0 atau bitAND(k, 67108864) == 0 maka lempar("kameraBuka(): " + jalur + " bukan kamera yang bisa streaming") akhir

        // YUYV lebih murah dibaca, tapi banyak webcam hanya cepat di MJPEG: dipakai kalau memang lebih baik
        angka format = 0
        larik mode = _kmSetel(fd, lebar, tinggi, fps, 1448695129)
        jika panjang(mode) == 0 atau mode[0] != lebar atau mode[1] != tinggi atau mode[3] < fps maka
            larik mj = _kmSetel(fd, lebar, tinggi, fps, 1196444237)
            jika _kmLebihBaik(mode, mj, lebar * tinggi) maka
                mode = mj
                format = 1
            selain
                jika panjang(mode) > 0 maka mode = _kmSetel(fd, lebar, tinggi, fps, 1448695129) akhir
            akhir
        akhir
        jika panjang(mode) == 0 maka lempar("kameraBuka(): kamera tidak mendukung YUYV maupun MJPEG") akhir
        angka l = mode[0]
        angka t = mode[1]
        angka bpl = mode[2]
        jika format == 0 dan bpl < l * 2 maka bpl = l * 2 akhir
        // driver yang tidak memberi tahu fps dianggap 30
        angka fpsNyata = mode[3]
        jika fpsNyata == 0 maka fpsNyata = 30 akhir

        // jumlah bufer menyesuaikan fps: makin cepat makin banyak, antara 2 dan 8
        angka minta = lantai(fpsNyata / 30) + 2
        jika minta < 2 maka minta = 2 akhir
        jika minta > 8 maka minta = 8 akhir

        // VIDIOC_REQBUFS: minta sejumlah bufer mmap; driver memberi tahu berapa yang benar-benar dialokasikan
        larik r = _kmBufer(20)
        _kmTulis32(r[1], 0, minta)
        _kmTulis32(r[1], 4, 1)
        _kmTulis32(r[1], 8, 1)
        _kmWajib(fd, 3222558216, r[1], "VIDIOC_REQBUFS")
        angka banyak = _kmBaca32(r[1], 0)
        tensorBebas(r[0])
        jika banyak < 1 maka lempar("kameraBuka(): kamera tidak memberi bufer") akhir
        jika banyak > 8 maka banyak = 8 akhir

        angka i = 0
        selama i < banyak {
            larik q = _kmStrukBufer(i)
            _kmWajib(fd, 3227014665, q[1], "VIDIOC_QUERYBUF")
            angka panjangB = _kmBaca32(q[1], 72)
            angka geser = _kmBaca32(q[1], 64)
            tensorBebas(q[0])
            jika panjangB < bpl * t maka lempar("kameraBuka(): bufer kamera lebih kecil dari gambar") akhir
            angka al = 0
            mentah {
                angka64 pb = panjangB
                angka64 f2 = fd
                angka64 gs = geser
                angka64 m = syscall(9, 0, pb, 1, 1, f2, gs)
                angka hm = m
                al = hm
            }
            jika al < 0 maka lempar("kameraBuka(): mmap gagal (errno " + (0 - al) + ")") akhir
            bufer = _dorong(bufer, [al, panjangB])
            _kmAntre(fd, i)
            i += 1
        }
        larik jenis = _kmBufer(4)
        _kmTulis32(jenis[1], 0, 1)
        _kmWajib(fd, 1074026002, jenis[1], "VIDIOC_STREAMON")
        tensorBebas(jenis[0])
        _kmGen += 1
        _kmDaftar = _dorong(_kmDaftar, [fd, l, t, bpl, bufer, _kmGen, fpsNyata, format, -1])
        milik kam = [_tandaObjek(), "kamera", "[Kamera " + jalur + " " + l + "x" + t + "]", panjang(_kmDaftar) - 1, _kmGen]
        // buang beberapa frame awal supaya eksposur otomatis stabil
        ulang 5 { tensorBebas(kameraJepret(kam, 1)) }
        kembali kam
    } tangkap {
        untuk b dalam bufer { _kmLepas(b) }
        _kmTutupFd(fd)
        lempar(e)
    }
}

fungsi _kmLepas(b) {
    mentah {
        angka64 al = b[0]
        angka64 pb = b[1]
        syscall(11, al, pb)
    }
}

fungsi _kmAntre(fd, index) {
    larik b = _kmStrukBufer(index)
    angka r = _kmIoctl(fd, 3227014671, b[1])
    tensorBebas(b[0])
    jika r < 0 maka lempar("kamera: VIDIOC_QBUF gagal (errno " + (0 - r) + ")") akhir
}

fungsi _kmAmbilSiap(fd) {
    // keluarkan satu frame yang sudah siap: indeks bufer, atau -1 bila belum ada. Panjang isinya di _kmPanjang
    larik b = _kmStrukBufer(0)
    angka r = _kmIoctl(fd, 3227014673, b[1])
    angka idx = _kmBaca32(b[1], 0)
    // panggilan yang gagal tidak boleh menimpa panjang frame sebelumnya
    jika r >= 0 maka _kmPanjang = _kmBaca32(b[1], 8) akhir
    tensorBebas(b[0])
    jika r == -11 maka kembali -1 akhir
    jika r < 0 maka lempar("kamera: VIDIOC_DQBUF gagal (errno " + (0 - r) + ")") akhir
    kembali idx
}

fungsi _kmTunggu(fd, md) {
    // tunggu fd siap dibaca, paling lama md milidetik; benar bila siap
    angka h = 0
    mentah {
        penunjuk<angka32> p = alokasi(16)
        angka64 f = fd
        angka64 w = md
        p[0] = f
        p[1] = 1
        angka64 r = syscall(7, alamat(p), 1, w)
        bebas(p)
        angka hr = r
        h = hr
    }
    kembali h > 0
}

fungsi _kmData(kam, nama) {
    jika tipe(kam) != "kamera" maka lempar(nama + ": butuh hasil kameraBuka()") akhir
    milik id = kam[3]
    jika tipe(id) != "angka" atau id != lantai(id) atau id < 0 atau id >= panjang(_kmDaftar) maka lempar(nama + ": kamera rusak") akhir
    larik d = _kmDaftar[id]
    jika d[0] < 0 atau d[5] != kam[4] maka lempar(nama + ": kamera sudah ditutup") akhir
    kembali d
}

fungsi kameraUkuran(kam) {
    // [lebar, tinggi] yang benar-benar dipakai kamera
    larik d = _kmData(kam, "kameraUkuran()")
    kembali [d[1], d[2]]
}

fungsi kameraFps(kam) {
    // fps yang disetujui driver; di ruangan gelap kamera bisa mengirim lebih sedikit, lihat kameraUtamakan()
    kembali _kmData(kam, "kameraFps()")[6]
}

fungsi kameraFormat(kam) {
    // "YUYV" atau "MJPEG", format yang dipilih otomatis sesuai hardware
    jika _kmData(kam, "kameraFormat()")[7] == 1 maka kembali "MJPEG" akhir
    kembali "YUYV"
}

fungsi kameraJepret(kam, kanal) {
    // frame paling baru sebagai gambar; kanal 3 (RGB, bawaan) atau 1 (abu-abu, lebih cepat)
    jika kanal == kosong maka kanal = 3 akhir
    jika kanal != 1 dan kanal != 3 maka lempar("kameraJepret(): kanal harus 1 atau 3") akhir
    larik d = _kmData(kam, "kameraJepret()")
    // webcam MJPEG kadang mengirim frame yang terpotong, terutama saat baru menyala: dilewati, paling banyak 10
    angka rusak = 0
    selama rusak < 10 {
        milik g = _kmSatu(d, kanal)
        jika g != kosong maka kembali g akhir
        rusak += 1
    }
    lempar("kameraJepret(): 10 frame berturut-turut dari kamera rusak")
}

fungsi _kmSatu(d, kanal) {
    // frame paling baru, atau kosong bila isinya rusak
    angka fd = d[0]
    jika tidak _kmTunggu(fd, 3000) maka lempar("kameraJepret(): tidak ada frame dalam 3 detik") akhir
    // ambil semua frame yang menumpuk, pakai yang terakhir
    angka terakhir = -1
    selama benar {
        angka idx = _kmAmbilSiap(fd)
        jika idx < 0 maka hentikan akhir
        jika terakhir >= 0 maka _kmAntre(fd, terakhir) akhir
        jika idx >= panjang(d[4]) maka lempar("kameraJepret(): nomor bufer dari kamera tidak sah") akhir
        terakhir = idx
    }
    jika terakhir < 0 maka kembali kosong akhir
    larik b = d[4][terakhir]
    milik g = kosong
    jika d[7] == 1 maka
        // MJPEG: tiap bufer adalah satu JPEG
        angka n = _kmPanjang
        jika n > b[1] maka n = b[1] akhir
        coba {
            g = _gbDekodeJpeg(b[0], n, "kamera MJPEG", kanal % 3)
        } tangkap {
            g = kosong
        }
    selain
        g = gambarBuat(d[1], d[2], kanal)
        _kmYuyvKeGambar(b[0], d[3], g)
    akhir
    _kmAntre(fd, terakhir)
    kembali g
}

// YUYV (dua piksel berbagi U dan V) ke gambar; BT.601 rentang terbatas seperti COLOR_YUV2RGB_YUYV milik OpenCV
fungsi _kmYuyvKeGambar(alamat_, bpl, g) {
    larik i = _gbInfo(g, "kamera")
    angka b = i[0]
    mentah {
        angka64 aa = alamat_
        angka64 bb = b
        angka64 bp = bpl
        angka64 t = i[1]
        angka64 l = i[2]
        angka64 k = i[3]
        penunjuk<angka8> q = bb
        angka64 y = 0
        selama y < t {
            penunjuk<angka8> p = aa + y * bp
            angka64 x = 0
            selama x < l {
                angka64 yy = p[x * 2]
                jika k == 1 maka
                    q[y * l + x] = yy
                selain
                    angka64 pasang = x - bitAND(x, 1)
                    angka64 u = p[pasang * 2 + 1] - 128
                    angka64 v = p[pasang * 2 + 3] - 128
                    angka64 c = (yy - 16) * 298
                    jika c < 0 maka c = 0 akhir
                    angka64 r = bitKanan(c + 409 * v + 128, 8)
                    angka64 g2 = bitKanan(c - 100 * u - 208 * v + 128, 8)
                    angka64 b2 = bitKanan(c + 516 * u + 128, 8)
                    jika r < 0 maka r = 0 akhir
                    jika r > 255 maka r = 255 akhir
                    jika g2 < 0 maka g2 = 0 akhir
                    jika g2 > 255 maka g2 = 255 akhir
                    jika b2 < 0 maka b2 = 0 akhir
                    jika b2 > 255 maka b2 = 255 akhir
                    q[(y * l + x) * 3] = r
                    q[(y * l + x) * 3 + 1] = g2
                    q[(y * l + x) * 3 + 2] = b2
                akhir
                x += 1
            }
            y += 1
        }
    }
}

fungsi _kmKontrol(fd, kode, nilai) {
    // baca (VIDIOC_G_CTRL) atau setel (VIDIOC_S_CTRL) "fps boleh turun saat gelap": nilainya, atau galat negatif
    larik c = _kmBufer(8)
    _kmTulis32(c[1], 0, 10094851)
    _kmTulis32(c[1], 4, nilai)
    angka r = _kmIoctl(fd, kode, c[1])
    jika r >= 0 maka r = _kmBaca32(c[1], 4) akhir
    tensorBebas(c[0])
    kembali r
}

fungsi kameraUtamakan(kam, apa) {
    // "fps": fps tetap, gambar lebih gelap; "terang": fps boleh turun. Benar bila kamera mendukung
    jika apa != "fps" dan apa != "terang" maka lempar("kameraUtamakan(): isi \"fps\" atau \"terang\"") akhir
    larik d = _kmData(kam, "kameraUtamakan()")
    angka asal = _kmKontrol(d[0], 3221771803, 0)
    jika asal < 0 maka kembali salah akhir
    angka mau = 0
    jika apa == "terang" maka mau = 1 akhir
    jika _kmKontrol(d[0], 3221771804, mau) < 0 maka kembali salah akhir
    // kamera mengingat pengaturan ini sesudah program selesai, jadi nilai asalnya dikembalikan oleh kameraTutup()
    jika d[8] < 0 maka _kmDaftar[kam[3]][8] = asal akhir
    kembali benar
}

fungsi kameraRekam(kam, jalur, detik, fps) {
    // rekam video .y4m selama sekian detik (ubah ke mp4 dengan: ffmpeg -i klip.y4m klip.mp4)
    larik d = _kmData(kam, "kameraRekam()")
    // bawaan paling tinggi 60 fps, karena y4m tidak dikompresi; isi fps untuk lebih
    jika fps == kosong maka
        fps = d[6]
        jika fps > 60 maka fps = 60 akhir
    akhir
    milik w = videoTulisBuka(jalur, d[1], d[2], fps)
    angka n = lantai(detik * fps)
    // mengikuti jam: kamera yang lebih cepat ditunggu, yang lebih lambat framenya diulang, jadi durasinya tetap benar
    angka mulai = waktumilisdetik()
    angka i = 0
    selama i < n {
        angka sisa = mulai + i * 1000 / fps - waktumilisdetik()
        jika sisa > 0 maka tidur(sisa) akhir
        milik g = kameraJepret(kam, 3)
        videoTulisFrame(w, g)
        i += 1
        selama i < n dan waktumilisdetik() - mulai > (i + 1) * 1000 / fps {
            videoTulisFrame(w, g)
            i += 1
        }
        tensorBebas(g)
    }
    videoTulisTutup(w)
    kembali n
}

fungsi kameraTutup(kam) {
    // hentikan streaming, lepaskan bufer, dan tutup perangkat
    larik d = _kmData(kam, "kameraTutup()")
    jika d[8] >= 0 maka _kmKontrol(d[0], 3221771804, d[8]) akhir
    larik jenis = _kmBufer(4)
    _kmTulis32(jenis[1], 0, 1)
    _kmIoctl(d[0], 1074026003, jenis[1])
    tensorBebas(jenis[0])
    untuk b dalam d[4] { _kmLepas(b) }
    _kmTutupFd(d[0])
    _kmDaftar[kam[3]][0] = -1
}
