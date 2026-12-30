# Compiler Loop. nasm dan ld hanya dipakai sekali untuk membangun ./loopc dari compiler.nasm;
# sesudah itu loopc merakit sendiri. Di ARM64 keduanya tidak perlu: ./loopc disalin dari loopc-arm64. gcc dan OpenSSL hanya untuk interpreter lama.
#
#   make            siapkan ./loopc: dari compiler.nasm di x86-64, dari loopc-arm64 di ARM64
#   make check      loopc meng-compile compiler.lp lagi; compiler.nasm dan loopc-arm64 harus sama persis dengan hasilnya
#   make test       tes bahasa dan pustaka (../tes/native, ../tes/pustaka)
#   make test-gc    tes yang sama dengan GC dipaksa jalan terus
#   make test-c     tes yang memanggil C dan membandingkan dengan C (butuh gcc dan python3)
#   make test-py    basisdata dan terminal (butuh python3)
#   make test-net   tes jaringan ke server lokal (butuh python3 dan openssl)
#   make test-perakit  perakit bawaan diadu dengan nasm byte per byte (butuh python3)
#   make test (termasuk kontrak.sh: kesalahan data yang harus ketahuan saat kompilasi)
#   make test-jalur  program hitungan acak, jalur cepat diadu dengan jalur biasa (butuh python3)
#   make test-cek     suntingan acak: loopc --awasi harus sama dengan pemeriksaan dari awal (butuh python3)
#   make test-memori  nilai ngawur ke semua operator dan fungsi pustaka: tidak boleh ada yang crash ; tensor dan gambar sungguhan juga (butuh python3)
#   make test-visi    gambar, kamera, video, tensor, dan deteksi wajah dibandingkan dengan OpenCV, ffmpeg, dan numpy
#   make test-arm64   program ARM64 dijalankan emulator, tanpa perangkat ARM; PENUH=penuh untuk semua tes (butuh gcc, nasm, python3)
#   make test-skala   codebase buatan 3,6 juta baris: waktu cek sesudah satu baris berubah (butuh python3, 1 GB memori)
#   make bench       kecepatan lawan program Rust yang sama (butuh rustc dan python3)
#   make test-setara  bandingkan native dengan interpreter
#   make seed       tulis ulang compiler.nasm dan loopc-arm64 setelah compiler.lp atau Library/_bawaan.lp diubah
#   make install    pasang ke $(PREFIX) (bawaan /usr/local)
#   make loop       bangun interpreter dan REPL dari loop.c

NASM   ?= nasm
LD     ?= ld
PREFIX ?= /usr/local
MESIN  ?= $(shell uname -m)
B      := build

.PHONY: all check test test-gc test-c test-py test-net test-perakit test-jalur test-cek test-memori test-skala test-setara bench seed install loop clean test-mlkem test-visi test-arm64
all: loopc

# compiler.nasm disimpan tanpa indentasi dan komentar supaya kecil
RAPAT = sed -i -e 's/^  *//' -e '/^;/d' -e '/^$$/d'

$(B):
	@mkdir -p $(B)

ifeq ($(MESIN),aarch64)
loopc: loopc-arm64
	@cp loopc-arm64 loopc && chmod +x loopc
	@echo "loopc siap: ./loopc program.lp"
else
loopc: compiler.nasm | $(B)
	$(NASM) -O1 -f elf64 compiler.nasm -o $(B)/compiler.o
	$(LD) -s $(B)/compiler.o -o loopc
	@echo "loopc siap: ./loopc program.lp"
endif

check: loopc | $(B)
	@./loopc --x86-64 compiler.lp -o $(B)/ulang.nasm && $(RAPAT) $(B)/ulang.nasm
	@./loopc --arm64 compiler.lp -o $(B)/ulang-arm64
	@cmp compiler.nasm $(B)/ulang.nasm && cmp loopc-arm64 $(B)/ulang-arm64 && echo "FIXPOINT OK: loopc meng-compile dirinya dengan hasil sama persis"

test: loopc
	@../tes/alat/jalankan.sh
	@../tes/alat/tolak.sh
	@../tes/alat/kotak_uji.sh
	@../tes/alat/kontrak.sh

test-c: loopc
	@../tes/alat/c.sh

test-gc: loopc
	@../tes/alat/jalankan.sh --gc

test-py: loopc
	@../tes/alat/py.sh

test-net: loopc
	@../tes/alat/jaringan.sh

test-perakit: loopc
	@python3 ../tes/alat/perakit.py program
	@python3 ../tes/alat/perakit.py acak

test-jalur: loopc
	@python3 ../tes/alat/fuzz_jalur.py 1 300
	@python3 ../tes/alat/fuzz_jalur.py 1 300 --besar

test-cek: loopc
	@LOOP_PUSTAKA=../Library python3 ../tes/alat/fuzz_cek.py loopc 200 1

test-memori: loopc
	@python3 ../tes/alat/fuzz_memori.py loopc 300 1
	@python3 ../tes/alat/fuzz_tensor.py 300 1

test-visi: loopc
	@python3 ../tes/alat/visi_uji.py
	@python3 ../tes/alat/jpeg_uji.py ./loopc

test-arm64: loopc
	@../tes/arm64/semua.sh ./loopc $(PENUH)

test-mlkem: loopc
	@../tes/alat/mlkem.sh

test-contoh: loopc
	@../tes/alat/contoh.sh
	@python3 ../tes/alat/llm_uji.py

test-skala: loopc
	@LOOP_PUSTAKA=../Library python3 ../tes/alat/skala_uji.py loopc

bench: loopc
	@python3 ../tes/bench/bench.py

test-setara: loopc loop
	@../tes/alat/banding.sh ../tes/native/t_regex.lp ../tes/native/t_builtin_setara.lp ../tes/native/t_parser_prima.lp ../tes/string.lp ../tes/larik.lp ../tes/matematika.lp

seed: loopc | $(B)
	@./loopc compiler.lp -o $(B)/gen1
	@LOOP_PUSTAKA=../Library ./$(B)/gen1 --x86-64 compiler.lp -o $(B)/gen2.nasm
	@LOOP_PUSTAKA=../Library ./$(B)/gen1 compiler.lp -o $(B)/gen2
	@LOOP_PUSTAKA=../Library ./$(B)/gen2 --x86-64 compiler.lp -o $(B)/gen3.nasm
	@cmp $(B)/gen2.nasm $(B)/gen3.nasm
	@$(RAPAT) $(B)/gen2.nasm && cp $(B)/gen2.nasm compiler.nasm && cp $(B)/gen2 loopc
	@./loopc --arm64 compiler.lp -o loopc-arm64
	@echo "compiler.nasm dan loopc-arm64 diperbarui (fixpoint OK)"

install: loopc
	install -D loopc $(DESTDIR)$(PREFIX)/bin/loopc
	mkdir -p $(DESTDIR)$(PREFIX)/lib/loop/Library
	cp ../Library/*.lp $(DESTDIR)$(PREFIX)/lib/loop/Library/

loop: loop.c
	gcc -O2 -w -o loop loop.c -lssl -lcrypto -lm

clean:
	rm -rf $(B) loopc
