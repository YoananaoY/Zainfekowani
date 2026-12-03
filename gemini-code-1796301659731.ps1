param(
    [string]$InputFile = "zainfekowani_homepage.html",
    [string]$OutputFile = ""
)

if (-not (Test-Path -LiteralPath $InputFile)) {
    Write-Error "Nie znaleziono pliku: $InputFile"
    exit 1
}

if ([string]::IsNullOrWhiteSpace($OutputFile)) {
    $OutputFile = $InputFile
}

# Kopia zapasowa przed zmianą
$BackupFile = "$InputFile.bak"
Copy-Item -LiteralPath $InputFile -Destination $BackupFile -Force

$content = Get-Content -LiteralPath $InputFile -Raw -Encoding UTF8

# Wzorzec 1: obecny układ z dwukolumnowym .grid-two (01 po lewej, 02 po prawej) oraz osobną sekcją 03 pod spodem
$gridTwoPattern = '(?s)(<div class="grid-two">\s*)(<section class="panel"[^>]*aria-labelledby="aboutHeading">.*?</section>\s*)(<section class="panel"[^>]*aria-labelledby="listenHeading">.*?</section>\s*)(</div>\s*)(<section class="panel"[^>]*aria-labelledby="episodesHeading">.*?</section>)'

if ($content -match $gridTwoPattern) {
    $gridStart = $matches[1]
    $aboutSec  = $matches[2].TrimEnd()
    $listenSec = $matches[3].TrimEnd()
    $gridEnd   = $matches[4]
    $epSec     = $matches[5].TrimEnd()

    # Odcinki idą wyżej (nad .grid-two), a w .grid-two po prawej zostaje sekcja linków (02)
    $replacement = "$epSec`n`n      $gridStart$aboutSec`n`n        $listenSec`n      $gridEnd"
    $updated = [regex]::Replace($content, $gridTwoPattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $replacement }, 1)

    Set-Content -LiteralPath $OutputFile -Value $updated -Encoding UTF8
    Write-Host "Zamieniono sekcje miejscami: odcinki są teraz wyżej, a linki niżej."
    Write-Host "Kopia zapasowa zapisana jako: $BackupFile"
    exit 0
}

# Wzorzec awaryjny: jeśli sekcja linków (02) i odcinków (03) leżą bezpośrednio jedna po drugiej jako <section>
$sec02Pattern = '(?s)<section\b[^>]*>.*?02\s*//\s*GDZIE\s+SŁUCHAĆ.*?</section>'
$sec03Pattern = '(?s)<section\b[^>]*>.*?03\s*//\s*OSTATNIE\s+TRANSMISJE.*?</section>'

$m02 = [regex]::Match($content, $sec02Pattern)
$m03 = [regex]::Match($content, $sec03Pattern)

if ($m02.Success -and $m03.Success) {
    if ($m02.Index -lt $m03.Index) {
        $between = $content.Substring($m02.Index + $m02.Length, $m03.Index - ($m02.Index + $m02.Length))
        $updated = $content.Substring(0, $m02.Index) + $m03.Value + $between + $m02.Value + $content.Substring($m03.Index + $m03.Length)

        Set-Content -LiteralPath $OutputFile -Value $updated -Encoding UTF8
        Write-Host "Zamieniono sekcje 02 i 03 miejscami."
        Write-Host "Kopia zapasowa zapisana jako: $BackupFile"
        exit 0
    } else {
        Write-Host "Sekcja odcinków już jest wyżej niż sekcja linków."
        exit 0
    }
}

Write-Warning "Nie udało się automatycznie dopasować obu sekcji. Przywracam kopię zapasową."
Copy-Item -LiteralPath $BackupFile -Destination $InputFile -Force
exit 1