# rk3326-handheld

A [Claude Code](https://claude.com/claude-code) skill for working with RK3326-based
retro handheld consoles — R36S, R40XX, RG351 and the wider clone family — running
ArkOS, dArkOS, ArkOS4Clone or ROCKNIX.

*Polska wersja poniżej / Polish version below.*

---

## What this is

Undocumented Chinese clone handhelds are a guessing game: the product name does not
identify the SoC, the shipped firmware is built for a different device, and the
factory image may contain outright bugs. This skill encodes what one full diagnostic
and reflashing session established — with measurements rather than assumptions.

It covers:

- **Hardware identification** — reading the real panel resolution out of the device
  tree binary instead of trusting model names or store listings
- **Diagnostics** — thermal trip points, CPU throttling, missing swap, runaway
  processes, memory pressure
- **Configuration** — RetroArch, EmulationStation and per-emulator settings that
  measurably change frames or memory, and the two config files that silently
  overwrite your edits
- **Firmware** — which project actually supports clone panels, and how to flash on
  Windows when the obvious approach fails
- **SD card layout** — including the assumption that can destroy an entire ROM
  collection if left unchecked

## Findings worth knowing even without the skill

Some of what this session turned up is useful on its own:

**A factory image shipped an infinite loop.** `imageshift.sh` picks a random boot
logo from `/boot/BMPs/`, but that directory does not exist in the image. With an
empty candidate and an empty "last used" value, the `while` loop comparing them
never terminates. The result: constant CPU burn from the first second after boot,
idle temperature climbing past 89 °C, and permanent thermal throttling. Disabling
one script dropped idle temperature by 15 °C.

**Panel resolution can be read, not guessed.** `hactive`/`vactive` live in the device
tree binary and can be parsed directly. Cross-checking against
`/sys/class/graphics/fb0/virtual_size` on the running device confirms which `.dtb` is
actually loaded — which matters, because clone BOOT partitions ship several `.dtb`
files for entirely different hardware.

**PowerShell cannot write a disk image on modern Windows.** Access is denied even
after clearing the partition table, taking the disk offline and requesting exclusive
access. Use a proper imaging tool; do not burn time on variants.

## Installation

```bash
git clone https://github.com/<user>/rk3326-handheld ~/.claude/skills/rk3326-handheld
```

Claude Code picks it up automatically. Invoke with `/rk3326-handheld`, or simply ask
about a handheld, ArkOS or `.dtb` files and it triggers on its own.

## Contents

| File | Purpose |
|---|---|
| `SKILL.md` | The skill itself (English) |
| `SKILL.pl.md` | Polish version |
| `references/dtb-parser.ps1` | Device tree parser — reads panel resolution from `.dtb` |
| `references/k36-clones.md` | R36S-branded K36 clone specifics — flashing, non-standard inputs, hotspot networking, framebuffer apps, dead USB device mode |

## Scope and limits

This documents **two devices examined thoroughly**, not the entire RK3326 family:
an R40XX running ArkOS (thermal trip points, file paths, remote-service behaviour)
and an R36S-branded K36 clone running ArkOS4Clone (flashing, input codes,
networking, framebuffer details). On an Anbernic RG351 or a Powkiddy RGB20S some
specifics will differ — the structure and method carry over, the exact numbers
need rechecking.

The skill does not help obtain ROMs or console BIOS files. Those are copyrighted;
supply your own dumps.

---

# rk3326-handheld (PL)

Skill dla [Claude Code](https://claude.com/claude-code) do obsługi przenośnych konsol
retro na układzie Rockchip RK3326 — R36S, R40XX, RG351 i szerokiej rodziny klonów —
z systemami ArkOS, dArkOS, ArkOS4Clone lub ROCKNIX.

## Czym to jest

Nieudokumentowane klony to zgadywanka: nazwa handlowa nie mówi nic o układzie,
fabryczne oprogramowanie bywa zbudowane pod inne urządzenie, a obraz od producenta
potrafi zawierać zwyczajne błędy. Ten skill zapisuje to, co ustaliła jedna pełna
sesja diagnostyczno-naprawcza — pomiarami, nie założeniami.

Obejmuje:

- **Rozpoznawanie sprzętu** — odczyt faktycznej rozdzielczości panelu z pliku device
  tree, zamiast ufania nazwom modeli i opisom sklepowym
- **Diagnostykę** — progi termiczne, dławienie procesora, brakujący swap, zapętlone
  procesy, ciasnota pamięciowa
- **Konfigurację** — ustawienia RetroArch, EmulationStation i poszczególnych
  emulatorów, które mierzalnie zmieniają klatki albo pamięć, oraz dwa pliki
  konfiguracyjne po cichu nadpisujące Twoje zmiany
- **Firmware** — który projekt naprawdę obsługuje panele klonów i jak wgrać obraz na
  Windows, gdy oczywiste podejście zawodzi
- **Układ karty SD** — łącznie z założeniem, które niesprawdzone potrafi zniszczyć
  całą kolekcję gier

## Znaleziska przydatne nawet bez skilla

Część ustaleń broni się samodzielnie:

**Fabryczny obraz zawierał pętlę nieskończoną.** Skrypt `imageshift.sh` losuje
obrazek startowy z katalogu `/boot/BMPs/`, którego w obrazie nie ma. Przy pustym
kandydacie i pustej wartości „ostatnio użyty" pętla `while` porównująca je nie ma
warunku wyjścia. Skutek: mielenie procesora od pierwszej sekundy po starcie,
temperatura na jałowym biegu pełznąca powyżej 89 °C i trwałe dławienie termiczne.
Wyłączenie jednego skryptu obniżyło temperaturę spoczynkową o 15 °C.

**Rozdzielczość panelu można odczytać, a nie zgadywać.** Wartości `hactive`/`vactive`
siedzą w binarnym device tree i dają się sparsować wprost. Porównanie z
`/sys/class/graphics/fb0/virtual_size` na działającym urządzeniu potwierdza, który
`.dtb` jest faktycznie załadowany — a to istotne, bo partycje BOOT klonów zawierają
po kilka plików `.dtb` dla zupełnie różnego sprzętu.

**PowerShell nie zapisze obrazu na dysk na współczesnym Windows.** Odmowa dostępu
występuje nawet po wyczyszczeniu tablicy partycji, przełączeniu dysku w tryb offline
i zażądaniu wyłącznego dostępu. Użyj właściwego narzędzia; nie trać czasu na warianty.

## Instalacja

```bash
git clone https://github.com/<user>/rk3326-handheld ~/.claude/skills/rk3326-handheld
```

Claude Code wykryje go automatycznie. Wywołanie przez `/rk3326-handheld`, albo po
prostu zapytaj o konsolę, ArkOS czy pliki `.dtb` — uruchomi się sam.

## Zawartość

| Plik | Przeznaczenie |
|---|---|
| `SKILL.md` | Sam skill (angielski) |
| `SKILL.pl.md` | Wersja polska |
| `references/dtb-parser.ps1` | Parser device tree — odczyt rozdzielczości z `.dtb` |
| `references/k36-clones.md` | Specyfika klonów K36 sprzedawanych jako R36S — wgrywanie, niestandardowe kody przycisków, hotspot, aplikacje framebuffer, martwy tryb USB device (EN) |

## Zakres i granice

Opisuje **dwa urządzenia przebadane dogłębnie**, nie całą rodzinę RK3326: R40XX
z ArkOS (progi termiczne, ścieżki plików, zachowanie usług zdalnych) oraz klona
K36 sprzedawanego jako R36S, z ArkOS4Clone (wgrywanie obrazu, kody wejścia,
sieć, szczegóły framebuffera). Na Anbernic RG351 czy Powkiddy RGB20S część
szczegółów będzie inna — struktura i metoda zostają, konkretne liczby wymagają
sprawdzenia.

Skill nie pomaga w zdobywaniu ROM-ów ani BIOS-ów konsol. Są objęte prawem autorskim;
dostarcz własne zrzuty.

## Licencja

MIT
