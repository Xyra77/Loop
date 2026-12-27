// Library/bridge.lp: proses, sistem operasi, dan variabel lingkungan. Pakai dengan: pakai bridge

// 1. SISTEM & PROSES
fungsi sistem(perintah) {
    // Jalankan perintah shell, kembalikan kode keluar
    kembali _sistemJalankan(perintah)
}

fungsi pid() {
    // ID proses saat ini
    kembali _sistemPID()
}

fungsi keluar(kode) {
    // Hentikan proses dengan kode keluar
    _sistemKeluar(kode)
}

fungsi argumen() {
    // Larik argumen baris perintah (tanpa nama program)
    kembali _sistemArgumen()
}

fungsi dirKerja() {
    // Direktori kerja saat ini
    kembali _sistemDirKerja()
}

fungsi pindahDir(path) {
    // Pindah direktori kerja
    kembali _sistemPindahDir(path)
}

// 2. LINGKUNGAN

fungsi ambilEnv(kunci) {
    // Ambil nilai variabel lingkungan, kosong jika tidak ada
    kembali _sistemEnvGet(kunci)
}

fungsi aturEnv(kunci, nilai) {
    // Set variabel lingkungan, kembalikan benar jika berhasil
    kembali _sistemEnvSet(kunci, nilai)
}

fungsi hapusEnv(kunci) {
    // Hapus variabel lingkungan
    kembali _sistemEnvHapus(kunci)
}

fungsi envSemua() {
    // Dapatkan semua variabel lingkungan sebagai larik string "KEY=value"
    kembali _sistemEnvSemua()
}

// 3. WAKTU

fungsi waktuUnix() {
    // Detik sejak 1970-01-01 UTC
    kembali waktuSekarang()
}

fungsi waktuMilis() {
    // Milidetik sejak epoch
    kembali waktumilisdetik()
}

fungsi waktuISO() {
    // Waktu saat ini dalam format ISO 8601 UTC
    kembali waktuISO()
}

fungsi tidur(milidetik) {
    // Jeda selama milidetik
    kembali tidur(milidetik)
}

// 4. INFORMASI SISTEM

fungsi namaOS() {
    // Nama sistem operasi (selalu "linux" untuk saat ini)
    kembali _sistemNamaOS()
}

fungsi arsitektur() {
    // Arsitektur CPU (misal "x86_64")
    kembali _sistemArsitektur()
}

fungsi jumlahCPU() {
    // Jumlah core CPU yang tersedia
    kembali _sistemJumlahCPU()
}

// 5. BITWISE (integer 64-bit)

fungsi bitDan(a, b) {
    kembali bitAND(a, b)
}

fungsi bitAtau(a, b) {
    kembali bitOR(a, b)
}

fungsi bitXor(a, b) {
    kembali bitXOR(a, b)
}

fungsi bitGeserKiri(a, b) {
    kembali bitKiri(a, b)
}

fungsi bitGeserKanan(a, b) {
    kembali bitKanan(a, b)
}

fungsi bitBukan(a) {
    kembali bitNOT(a)
}

// 6. KONVERSI TIPE

fungsi keAngka(nilai) {
    // Konversi ke angka (built-in)
    kembali keAngka(nilai)
}

fungsi keTeks(nilai) {
    // Konversi ke teks (built-in)
    kembali keTeks(nilai)
}

fungsi keBoolean(nilai) {
    // Konversi ke boolean (built-in)
    kembali keBoolean(nilai)
}

fungsi tipeData(nilai) {
    // Dapatkan tipe data (built-in)
    kembali tipe(nilai)
}

// 7. UTILITAS MATEMATIKA

fungsi absolut(x) {
    // Nilai absolut
    kembali absolut(x)
}

fungsi lantai(x) {
    // Pembulatan ke bawah
    kembali lantai(x)
}

fungsi langit(x) {
    // Pembulatan ke atas
    kembali langit(x)
}

fungsi bulatkan(x) {
    // Pembulatan ke integer terdekat
    kembali bulatkan(x)
}

fungsi akarKuadrat(x) {
    // Akar kuadrat
    kembali akarKuadrat(x)
}

fungsi pangkat(alas, eksponen) {
    // Alas pangkat eksponen
    kembali pangkat(alas, eksponen)
}

fungsi logNatural(x) {
    // Logaritma natural (basis e)
    kembali log(x)
}

fungsi sinus(x) {
    // Sinus (radian)
    kembali sinus(x)
}

fungsi kosinus(x) {
    // Kosinus (radian)
    kembali kosinus(x)
}

fungsi PI() {
    // Konstanta π
    kembali PI()
}

fungsi acakAngka(min, maks) {
    // Angka acak antara min dan maks
    // Jika tanpa argumen, return 0..1
    jika maks != kosong maka
        kembali acakAngka(min, maks)
    akhir
    kembali acakAngka()
}

// 8. EKSEKUSI AMAN

fungsi jalankanAman(f) {
    // Jalankan fungsi dan tangkap error
    coba {
        f()
        kembali [benar, null]
    } tangkap {
        kembali [salah, e]
    }
}

// 9. EKSPOR

