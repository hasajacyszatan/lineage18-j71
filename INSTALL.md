# Instrukcja instalacji — LineageOS 18.1 na iPad Air 1. gen (`j71` / `j72` / `j73`)

> [!WARNING]
> To jest eksperymentalny port **tethered** (uruchamiany z komputera przez USB za pomocą `orchard` / `checkra1n`).
> Przed zmianą partycji **zrób pełną kopię zapasową** danych z iPada. Nieprawidłowe użycie `gdisk` lub `dd` może usunąć partycję iPadOS.

---

## 1. Wymagania

- **Urządzenie:** iPad Air 1. gen (`iPad4,1` / `j71`, `iPad4,2` / `j72` lub `iPad4,3` / `j73`) z iOS 12.
- **Komputer (Linux x86_64):**
  - `orchard` (w `PATH` lub `~/.local/bin/orchard`)
  - `adb` (`android-tools-adb` / `platform-tools`)
  - `python3`, `sudo`, `curl`, `cpio`, `gzip`
  - reguły udev dla USB (`orchard setup usb`)
- **Obrazy wyjściowe w `out/`:**
  - `Image.gz` (kernel `OrchardLinux/linux` 7.4+ z Rust Binder)
  - `s5l8960x-j71.dtb` (lub `j72` / `j73`)
  - `ramdisk-j71.img`
  - `ramdisk-recovery-j71.img`
  - `system.img` (`2048 MiB`, `ext4`)
  - `vendor.img` (`256 MiB`, `ext4`)

---

## 2. Pobranie i przygotowanie firmware Apple A7

Repozytorium **nie zawiera** własnościowego firmware Apple. Pobierz je i rozpakuj lokalnie ze swojej maszyny przy użyciu [`scripts/fetch_and_apply_firmware.sh`](scripts/fetch_and_apply_firmware.sh) (korzysta z `orchard fw build --type peripheral` + `wireless-regdb`):

```bash
# Dla iPad Air Wi-Fi (j71); dla Cellular użyj MODEL=j72 lub MODEL=j73
./scripts/fetch_and_apply_firmware.sh
```

Skrypt zapisze pliki do `firmware-j71/` (w `.gitignore`) i zweryfikuje sumy SHA-256:
- `apple/j72-fwstart.z2fw` (dotyk — wymagany)
- `apple/s5l8960x-smartio.bin` (SmartIO — wymagany)
- `apple/gfx-s5l8960x.bin`, `apple/gfx-s5l8960x-border.bin` (GPU)
- `apple/s5l8960x-oscar.bin` (koprocesor ruchu M7)
- `apple/isp-s5l8960x.bin` (ISP / aparat)
- `brcm/*` (`BCM.apple,j71*.hcd`, `brcmfmac43241-j71-usb*.bin` — Wi-Fi / Bluetooth)
- `regulatory.db`, `regulatory.db.p7s` (reguły kanałów Wi-Fi)

### Zastosowanie firmware

Skrypt może od razu wstrzyknąć firmware w wybrane miejsce:

```bash
# Do istniejącego ramdisku (zachowuje węzły /dev/* i robi kopię .bak):
./scripts/fetch_and_apply_firmware.sh --skip-fetch --apply-ramdisk out/ramdisk-j71.img

# Do obrazu vendor.img (loop-mount, robi kopię .bak):
./scripts/fetch_and_apply_firmware.sh --skip-fetch --apply-vendor-img out/vendor.img

# Na żywy, uruchomiony system przez ADB:
./scripts/fetch_and_apply_firmware.sh --skip-fetch --apply-adb
```

*(Możesz też łączyć flagi w jednym uruchomieniu.)*

> [!NOTE]
> Przy pierwszym uruchomieniu `orchard fw build` ewentualny błąd dla opcjonalnego `isp-s8000-set-*` (cache dyld > 1 GiB) jest niegroźny dla iPada Air (A7 / `s5l8960x`).

---

## 3. Przygotowanie partycji na iPadzie (dual-boot obok iPadOS 12)

1. Zwolnij co najmniej **~6,6 GiB** wolnego miejsca w iPadOS 12.
2. Zmniejsz kontener APFS narzędziem **ResizeAPFS** (`--ios 12`, ścieżka `checkra1n`).
3. Wprowadź iPada w **DFU** (przytrzymaj `Home + Power` ~10 s, puść `Power`, trzymaj `Home` ~10 s) i uruchom recovery z ADB:
   ```bash
   RAMDISK_OVERRIDE="$PWD/out/ramdisk-recovery-j71.img" ./scripts/boot-checkra1n.sh
   ```
4. **Zrób kopię zapasową GPT** przed jakimikolwiek zmianami (`sgdisk` / `dd` pierwszych i ostatnich sektorów `/dev/block/asp0n1`).
5. Utwórz 4 nowe partycje GPT za nietkniętym kontenerem APFS (`asp0n1p1`):

   | Partycja | Nazwa GPT | Rozmiar | System plików |
   | :--- | :--- | ---: | :--- |
   | `asp0n1p1` | `Container` | *(bez zmian)* | APFS (iPadOS 12) |
   | `asp0n1p2` | `metadata` | `64 MiB` | `ext4` (`metadata_csum`) |
   | `asp0n1p3` | `system` | `2048 MiB` | `ext4` |
   | `asp0n1p4` | `vendor` | `256 MiB` | `ext4` |
   | `asp0n1p5` | `userdata` | reszta (~4+ GiB) | `ext4` |

6. Sformatuj `metadata` (`asp0n1p2`) i `userdata` (`asp0n1p5`).

---

## 4. Wgranie obrazów `system.img` i `vendor.img`

> [!IMPORTANT]
> W recovery **nie używaj `adb exec-in`**, ponieważ na tym buildzie potrafi cicho zapisywać zera. Zamiast tego wyślij skompresowane pliki `.gz` na `userdata`, rozpakuj przez `gzip -dc | dd ... conv=notrunc,fsync` i zweryfikuj montowaniem `ro`.

```bash
# Spakuj lokalnie (szybszy transfer przez USB)
gzip -k out/system.img out/vendor.img

# Zamontuj tymczasowo userdata w recovery i wyślij obrazy
adb shell "mkdir -p /tmp/ud && mount -t ext4 /dev/block/asp0n1p5 /tmp/ud"
adb push out/system.img.gz /tmp/ud/
adb push out/vendor.img.gz /tmp/ud/

# Wgraj na docelowe partycje
adb shell "gzip -dc /tmp/ud/system.img.gz | dd of=/dev/block/asp0n1p3 bs=4M conv=notrunc,fsync"
adb shell "gzip -dc /tmp/ud/vendor.img.gz | dd of=/dev/block/asp0n1p4 bs=4M conv=notrunc,fsync"

# Zweryfikuj montowanie tylko do odczytu i posprzątaj
adb shell "mkdir -p /tmp/chk_sys /tmp/chk_ven && mount -t ext4 -o ro /dev/block/asp0n1p3 /tmp/chk_sys && mount -t ext4 -o ro /dev/block/asp0n1p4 /tmp/chk_ven && ls /tmp/chk_ven/etc/fstab.normal && umount /tmp/chk_sys /tmp/chk_ven"
adb shell "rm -f /tmp/ud/system.img.gz /tmp/ud/vendor.img.gz && sync"
```

---

## 5. Pierwsze uruchomienie (tethered boot)

Wprowadź iPada w **DFU** i uruchom:

```bash
# Zalecana ścieżka (pinned checkra1n 0.12.4 -> pongo -> m1n1 -> Linux 7.4+)
./scripts/boot-checkra1n.sh

# Alternatywnie ścieżka ibss:
./scripts/boot-system.sh

# Dla wariantów Cellular ustaw MODEL:
MODEL=j72 ./scripts/boot-checkra1n.sh
MODEL=j73 ./scripts/boot-checkra1n.sh
```

Po uruchomieniu sprawdź `adb devices -l` i `adb shell getprop sys.boot_completed` (oczekiwane `1`). Jeśli jeszcze nie wstrzyknąłeś firmware do `vendor.img`, zrób to teraz:

```bash
./scripts/fetch_and_apply_firmware.sh --skip-fetch --apply-adb
```

---

## 6. Budowanie ze źródeł (opcjonalnie)

Na maszynie budującej (pełny build wymaga dużo RAM/dysku; szczegóły w [`AGENTS.md`](AGENTS.md)):

```bash
./scripts/build_kernel_j71.sh   # kernel OrchardLinux 7.4+ (Rust Binder) + moduły + DTB j71/j72/j73
./scripts/sync_lineage18.sh     # synchronizacja źródeł LineageOS 18.1
./scripts/pack_ramdisk_j71.sh   # spakowanie ramdisk-j71.img z modułami A7 i firmware
```

---

## 7. Rozwiązywanie problemów

- **Brak `orchard` / problemy z uprawnieniami USB:** uruchom `orchard setup usb` i przełącz kabel lub wejdź ponownie w DFU.
- **Zawieszony `checkra1n` po nieudanym starcie:** zakończ wiszące procesy `checkra1n`, odłącz i podłącz kabel USB oraz ponownie wejdź w tryb DFU.
- **Czarny ekran / brak dotyku:** upewnij się, że `s5l8960x-${MODEL}.dtb` odpowiada modelowi (`apple,j71`/`j72`/`j73`), a `apple/j72-fwstart.z2fw` znajduje się w ramdisku **oraz** w `/vendor/firmware/apple/`.
- **Brak Wi-Fi lub Bluetooth:** sprawdź obecność `/vendor/firmware/brcm/*` i `regulatory.db*` oraz wpisów z `device-apple-j71/configs/init/init.j71.rc`.
