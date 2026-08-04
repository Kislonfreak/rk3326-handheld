# Parser DTB — odczyt rozdzielczości panelu z pliku .dtb
#
# Po co: nazwa modelu i opis sklepowy kłamią. Jedyne wiarygodne źródło
# rozdzielczości to timing panelu zapisany binarnie w device tree.
#
# Użycie:
#   . .\dtb-parser.ps1
#   Get-DtbPanel 'H:\consoles\r40xx\rk3326-r40xx-linux.dtb'
#
# Weryfikacja krzyżowa na działającym urządzeniu:
#   cat /sys/class/graphics/fb0/virtual_size
# Obie wartości muszą się zgadzać. Jeśli nie — załadowany jest inny .dtb,
# niż myślisz. Sprawdź, który plik ładuje boot.ini.

function Get-BE([byte[]]$b, [int]$o) {
  return ([int]$b[$o] -shl 24) -bor ([int]$b[$o+1] -shl 16) -bor ([int]$b[$o+2] -shl 8) -bor [int]$b[$o+3]
}

function Get-DtbPanel {
  param([Parameter(Mandatory)][string]$Path)

  $b = [System.IO.File]::ReadAllBytes($Path)
  if ((Get-BE $b 0) -ne 0xd00dfeed) { throw "$Path nie jest plikiem DTB (zly magic)" }

  $offStruct  = Get-BE $b 8
  $offStrings = Get-BE $b 12
  $p = $offStruct
  $node = @()
  $out = @{}

  while ($p -lt $b.Length - 4) {
    $tok = Get-BE $b $p; $p += 4
    switch ($tok) {
      1 {  # FDT_BEGIN_NODE
        $s = $p; while ($b[$p] -ne 0) { $p++ }
        $node += [Text.Encoding]::ASCII.GetString($b, $s, $p - $s)
        $p++; $p = [math]::Ceiling($p / 4) * 4
      }
      2 {  # FDT_END_NODE
        if ($node.Count -gt 1) { $node = @($node[0..($node.Count - 2)]) } else { $node = @() }
      }
      3 {  # FDT_PROP
        $len = Get-BE $b $p; $nameOff = Get-BE $b ($p + 4); $p += 8
        $s = $offStrings + $nameOff; $e = $s
        while ($b[$e] -ne 0) { $e++ }
        $pn = [Text.Encoding]::ASCII.GetString($b, $s, $e - $s)
        if ($pn -in @('hactive','vactive','clock-frequency') -and $len -eq 4) {
          $out[(($node -join '/') + '::' + $pn)] = Get-BE $b $p
        }
        $p += $len; $p = [math]::Ceiling($p / 4) * 4
      }
      4 { }        # FDT_NOP
      9 { break }  # FDT_END
      default { break }
    }
  }

  $out.GetEnumerator() |
    Where-Object { $_.Name -match 'panel' } |
    Sort-Object Name |
    ForEach-Object { [PSCustomObject]@{ Wlasciwosc = $_.Name; Wartosc = $_.Value } }
}

# Porównanie wszystkich wariantów leżących na partycji BOOT.
# Klony zostawiają w komplecie .dtb dla obcych urządzeń — łatwo wybrać zły.
function Compare-DtbVariants {
  param([string]$BootPath = 'H:\')

  Get-ChildItem $BootPath -File | Where-Object { $_.Name -match '\.dtb' } | ForEach-Object {
    Write-Host "=== $($_.Name) ===" -ForegroundColor Cyan
    try { Get-DtbPanel $_.FullName | Format-Table -AutoSize }
    catch { Write-Host "   $_" -ForegroundColor Red }
  }
}
