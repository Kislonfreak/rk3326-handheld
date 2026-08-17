---
name: rk3326-handheld
description: Obsługa przenośnych konsol retro na układzie Rockchip RK3326 (R36S, R40XX, RG351 i klony) z systemami ArkOS / dArkOS / ArkOS4Clone / ROCKNIX. Rozpoznawanie sprzętu, dobór i wgrywanie firmware'u, diagnostyka termiczna i pamięciowa, ustawienia emulatorów, struktura kart SD. Użyj, gdy zadanie dotyczy konsoli retro handheld, ArkOS, plików .dtb, kart z ROM-ami albo emulatorów na takim urządzeniu.
---

# Konsole retro na RK3326

Wiedza wyprowadzona z realnej sesji naprawczej na urządzeniu R40XX. Wszystkie
liczby i pułapki poniżej są zweryfikowane pomiarem, nie założone.

## Zasada nadrzędna: rozpoznaj, zanim zmienisz

Te urządzenia to klony bez dokumentacji. Nazwa handlowa nie mówi nic o zawartości —
R40XX i Anbernic RG40XX H mają zupełnie różne układy (RK3326 vs Allwinner H700),
a oprogramowanie jednego zabije drugie. **Nigdy nie opieraj się na nazwie modelu.**

Kolejność rozpoznania:

1. `/sys/class/graphics/fb0/virtual_size` — faktyczna rozdzielczość framebuffera
2. `K:\boot.ini` na partycji BOOT — który `.dtb` jest ładowany
3. Parsowanie tego `.dtb` — patrz `references/dtb-parser.ps1`
4. `uname -a`, `/etc/os-release`, `hostname`

Hostname bywa mylący: obrazy dla klonów są budowane na bazie RG351MP i zostawiają
`hostname rg351mp` mimo zupełnie innego sprzętu.

## Pułapka numer jeden: BOM i CRLF

Przesyłanie skryptów z Windows do konsoli przez `Get-Content | ssh` **dokleja BOM**,
który zjada pierwszą linię skryptu. Objaw: `bash: line 1: ﻿: command not found`,
a pierwsze polecenie nigdy się nie wykonuje — po cichu, bez błędu logicznego.

Obejście: zapisuj skrypt z `[System.Text.UTF8Encoding]::new($false)` **i** zaczynaj
treść od pustej linii albo komentarza, żeby BOM wylądował na nieszkodliwej linii:

```powershell
[System.IO.File]::WriteAllText($f, "`n" + $body + "`n", [System.Text.UTF8Encoding]::new($false))
Get-Content $f -Raw | ssh -i $key ark@$ip "bash -s"
```

Końcówki CRLF dają `bash: line N: $'\r': command not found` — uciążliwe, ale
zwykle nieszkodliwe, bo trafiają na końce linii.

Nie wklejaj poleceń zawierających `<`, `>` ani `|` bezpośrednio w argumencie `ssh` —
PowerShell interpretuje je po swojemu. Zawsze przez stdin.

## Dostęp przez SSH

- Użytkownik `ark`, hasło domyślne `ark`. **Nie operuj hasłem** — wgraj klucz.
- ArkOS **nie zachowuje włączonych usług zdalnych po restarcie**. Po każdym
  ponownym uruchomieniu: Options → Enable Remote Services.
- Usługi potrafią też zniknąć przy starcie gry (system zwalnia pamięć).
- `sudo` działa bez hasła.

Wgranie klucza — poleceniem, które **uruchamia użytkownik**, nie agent:

```
Get-Content klucz.pub | ssh ark@IP "mkdir -p ~/.ssh && cat >> ~/.ssh/authorized_keys && chmod 700 ~/.ssh && chmod 600 ~/.ssh/authorized_keys"
```

## Urządzenie jest kruche — dobieraj wagę poleceń

897 MB RAM, cztery rdzenie Cortex-A35. Sesja SSH przegrywa walkę o pamięć
i zrywa się bez ostrzeżenia. **Nie uruchamiaj:**

- `find /` po całym systemie plików
- `grep -r` po katalogach rzędu dziesiątek MB
- niczego, co przetwarza dziesiątki tysięcy plików

Zamiast tego: konkretne ścieżki, `head`, liczniki. Gdy potrzebny jest dłuższy
pomiar — zostaw na konsoli odłączony rejestrator (`setsid nohup`) zapisujący do
pliku i odczytaj wynik później. Mierzenie przez łącze, które badany proces sam
zrywa, nie zadziała.

## Diagnostyka: czego szukać

### Termika

```
cat /sys/class/thermal/thermal_zone0/temp              # miliStopnie
cat /sys/class/thermal/thermal_zone0/trip_point_*_temp # progi
cat /sys/devices/system/cpu/cpu0/cpufreq/scaling_cur_freq
```

Typowe progi: **70 / 85 / 115 °C**. Powyżej pierwszego układ ścina zegar
z 1296 na 1008 MHz. Temperatura w bezczynnym menu powinna być **poniżej 70 °C**.
Rosnąca monotonicznie krzywa w menu to awaria, nie cecha sprzętu.

### Znany błąd: zapętlony `imageshift.sh`

Fabryczne obrazy niektórych klonów zawierają `/home/ark/.config/imageshift.sh`,
który losuje obrazek startowy z `/boot/BMPs/`. Jeśli **katalog nie istnieje albo
ma jeden plik**, pętla `while [ "$image" = "$lastimage" ]` nie ma warunku wyjścia
i mieli procesor bez końca. Objawy: stałe ~7,5% CPU, `load average` około 2 na
jałowym biegu, temperatura pełznąca do 90 °C, dziesiątki procesów zombie.

Naprawa odwracalna: `chmod -x` na skrypcie (zrób najpierw kopię). Powrót: `chmod +x`.

### Pamięć

```
free -m; cat /proc/swaps; cat /sys/block/zram0/disksize
```

Część obrazów ma moduł zram, ale z `disksize = 0` — czyli **zero swapu**.
Włączenie na stałe: usługa systemd wykonująca `echo 536870912 > /sys/block/zram0/disksize`,
`mkswap /dev/zram0`, `swapon -p 100 /dev/zram0`.

### Procesy

```
ps -eo pcpu,pmem,time,comm --sort=-pcpu | head
ps -eo stat | grep -c "^Z"
```

EmulationStation potrafi zajmować 40%+ pamięci przy ciężkim motywie i gubić
procesy potomne (zombie). Zombie nie kosztują CPU ani RAM — nie panikuj.

## Ustawienia dające realny zysk

RetroArch, `/home/ark/.config/retroarch/retroarch.cfg`:

| Klucz | Ma być | Dlaczego |
|---|---|---|
| `video_shader_enable` | `false` | Shaderów nie widać na tym ekranie, kosztują klatki |
| `video_scale_integer` | `true` | Ostrzejszy obraz, tańsze skalowanie |
| `video_smooth` | `false` | Bez filtrowania dwuliniowego |
| `video_threaded` | `true` | Zwykle już ustawione |

**Sprawdź `config_save_on_exit`.** Jeśli `true`, RetroArch nadpisze plik przy
wyjściu i zmiana przepadnie.

EmulationStation, `/home/ark/.emulationstation/es_settings.cfg`:

- `ScreenSaverBehavior` → `dim` zamiast `random video`
- `ThemeSet` — motyw 5 MB potrafi oszczędzić ~245 MB RAM względem 89 MB, ale
  motyw bez katalogów systemowych wygląda źle. Sprawdź `ls -d /roms/themes/X/*/ | wc -l`
  przed poleceniem zmiany.

**ES zapisuje `es_settings.cfg` przy wyjściu.** Edycję pliku przy działającym
frontendzie trzeba domknąć restartem ES, inaczej zostanie cofnięta.

PPSSPP (`~/.config/ppsspp/PSP/SYSTEM/ppsspp.ini`): `InternalResolution = 1`.
Często już poprawne — sprawdź, zanim zaproponujesz zmianę.

Governor: przy temperaturze powyżej pierwszego progu **nie ustawiaj `performance`** —
to pogłębi dławienie zamiast pomóc. Najpierw usuń przyczynę ciepła.

## Firmware

| Projekt | Repozytorium | Uwagi |
|---|---|---|
| ArkOS | `christianhaitian/arkos` | Baza, Ubuntu 19.10 (EOL) |
| dArkOS | `christianhaitian/dArkOS` | Debian, `apt`, cięższy |
| **ArkOS4Clone** | `lcdyk0517/arkos4clone` | **Gotowe obrazy + `dtb_selector` dla klonów** |
| dArkOS4Clone | `xunicatt/darkos4clone` | Wymaga samodzielnego zbudowania pod Linuksem |
| ROCKNIX | `ROCKNIX/distribution` | Nowsze jądro, obrazy celują w panele 640×480 |

**Dla klonów zaczynaj od `lcdyk0517/arkos4clone`** — ma prebuildy jako
`.img.xz.7z.00N` (wieloczęściowe) i narzędzie `dtb_selector` z listą ponad stu
urządzeń. Obrazy ROCKNIX i zwykłego ArkOS zakładają 640×480; na panelu 1024×768
dadzą czarny ekran bez przeszczepienia właściwego `.dtb`.

Po wgraniu obrazu: uruchom `dtb_selector`, wybierz markę i model, odrzuć
podkręcanie. Potem **zweryfikuj**, że `boot.ini` w korzeniu BOOT ładuje właściwy
`.dtb`, i sparsuj ten plik, żeby potwierdzić rozdzielczość.

## Klony K36 sprzedawane jako "R36S" — drugi punkt odniesienia

Urządzenie sprzedawane jako „R36S" może być **klonem K36**: panel 640×480,
fabryczny DTB identyfikujący się tylko jako generyczny
`rockchip,rk3326-evb-lp3-v12`, poprawnie działający pod ArkOS4Clone z device tree
`k36`. Zweryfikowane szczegóły w `references/k36-clones.md` (EN); te, które bolą
najbardziej:

- **balenaEtcher odrzuca obrazy ArkOS4Clone** jako uszkodzone — są w porządku,
  użyj Rufusa w trybie DD
- SELECT/START zgłaszają się jako **kody 704/705** (`BTN_TRIGGER_HAPPY1/2`),
  nie 314/315 — kombinacji wyjścia zaszytej na standardowe kody nie da się
  wywołać
- ES trzyma **wyłączny grab na evdev** w menu — diagnostyka wejścia nie widzi
  nic, dopóki nie działa z wnętrza uruchomionego narzędzia
- Nowa karta SD potrafi **po cichu przekłamywać dane** (ten sam rozmiar, inny
  hash, zero błędów) — każdą kartę raz zweryfikuj zapisem i odczytem
- **Tryb USB device jest martwy sprzętowo** (pin ID OTG związany z rolą hosta) —
  gadżet się binduje, ale PC nigdy niczego nie wykrywa; używaj Wi-Fi, nie trać
  na to czasu
- Brak RTC, brak podwójnego buforowania na panelu, a klonowe dongle wymagają
  sieci 2,4 GHz — przepis na hotspot i notatki o aplikacjach framebuffer
  w pliku referencyjnym

## Wgrywanie obrazu na Windows

**Surowy zapis na dysk z PowerShella nie działa** — `UnauthorizedAccessException`
nawet po `Clear-Disk`, przełączeniu w offline i otwarciu strumienia z wyłącznym
dostępem. Nie próbuj kolejnych wariantów; Windows blokuje to na poziomie,
do którego PowerShell nie sięga.

Użyj **Rufusa** (`pbatard/rufus`, wersja przenośna ~2 MB, tryb DD Image),
Raspberry Pi Imagera albo balenaEtchera. Sprawdź podpis cyfrowy pobranego pliku.

Przed zapisem **potwierdź numer dysku z użytkownikiem**. Kontrole warte wpisania
w skrypt: `BusType -eq 'USB'`, rozmiar w oczekiwanym przedziale, `-not IsSystem`,
obecność etykiet `BOOT` i `EASYROMS`.

## Układ karty — sprawdź, zanim skasujesz

Niektóre urządzenia mają **jedną kartę** z trzema partycjami:

```
part1  ~110 MB  BOOT      FAT32     ← boot.ini, Image, uInitrd, *.dtb
part2  ~10 GB   (system)  ext4      ← Windows tego nie widzi
part3  reszta   EASYROMS  exFAT     ← /roms
```

Inne mają dwie osobne karty. **Zawsze zweryfikuj `Get-Partition -DiskNumber N`
przed jakąkolwiek operacją niszczącą** — założenie, że system i gry są na
osobnych nośnikach, bywa fałszywe i kosztuje całą kolekcję.

Partycja `/roms` po świeżej instalacji bywa mała; pierwszy start uruchamia
`expandtoexfat.sh` i rozszerza ją na pozostałą przestrzeń. Nie przerywaj.

## Struktura ROM-ów

Katalogi w `/roms` (exFAT, widoczne z Windows). Skróty formatów:

- Arcade (`mame2003`, `cps1/2/3`, `neogeo`) — `.zip` **romsetów, nie rozpakowywać**;
  wersja romsetu musi pasować do rdzenia (MAME 2003-Plus → 0.78)
- N64 — `.n64`/`.z64`/`.v64` **bez archiwów**, `mupen64plus` standalone nie czyta zip
- Płyty (PS1, Dreamcast, Saturn, Sega CD) — `.chd` najlepiej; `.cue` wymaga
  wszystkich `.bin` obok
- Reszta — natywne rozszerzenie albo `.zip`

Pliki `.hi`, `.nv`, `.fs` w katalogach arcade to zapisy hiscore i NVRAM, **nie gry** —
odfiltruj je przy liczeniu, inaczej zawyżysz statystyki o tysiące pozycji.

Konwersja `.cdi` (Dreamcast) na CHD: **`chdman` tego formatu nie obsługuje**,
zawiesza się na 0%. Wymagana droga `.cdi` → `.gdi` → `.chd` osobnymi narzędziami.
Nie obiecuj oszczędności miejsca, zanim nie sprawdzisz faktycznych rozszerzeń plików.

## Granice

**Nie pobieraj ROM-ów ani BIOS-ów.** To materiał chroniony prawem autorskim.
Firmware dostarcza wyłącznie wolne komponenty (EmuTOS, freej2me, ScummVM).
Użytkownik dostarcza własne zrzuty — wtedy pomóż je umieścić i zweryfikować
nazwy oraz rozmiary, bo emulatory bywają wybredne.

Co **nie** wymaga BIOS-u: NES, SNES, Mega Drive, GBA, GB/GBC, N64, CPS.
PS1 działa na HLE w PCSX ReARMed. Bezwzględnie wymagają: Dreamcast, Saturn,
Neo Geo, PSP, Amiga, NDS.

## Wydajność w kontekście

Cortex-A35 to rdzeń energooszczędny, słabszy od A53. Sufit możliwości:
Dreamcast i PSP w kratkę, N64 z przycięciami, wszystko do PS1 włącznie płynnie.
**PS2, GameCube i nowsze są fizycznie poza zasięgiem** — nie ma folderu `ps2`
i nie da się go dodać. Obecność BIOS-u PS2 w paczce `bios` niczego nie zmienia.

Panel 1024×768 to 2,5× więcej pikseli niż typowe 640×480. Dla gier 2D bez
znaczenia — to jedna operacja kopiowania. Dla emulatorów 3D dobierających
wewnętrzną rozdzielczość pod wyjście (PPSSPP, N64) różnica jest realna
i tam leży właściwe pokrętło, nie w `.dtb`.

**Rozdzielczości w `.dtb` nie wolno zmieniać** — to opis fizycznego panelu
przekazywany sterownikowi MIPI-DSI, a nie ustawienie jakości. Wpisanie mniejszej
wartości daje rozjechany obraz, nie wyższe klatki.
