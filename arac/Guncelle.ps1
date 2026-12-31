# Kaç Lira? güncelleyicisi. Oyna.cmd her açılışta çalıştırır (Windows PowerShell 5.1 ve üstü).
# Oyunun parçalarını kac-lira-oyun deposundaki listeyle karşılaştırır, yalnız eksik olanları indirir.
param([string]$Klasor = '', [string]$Kaynak = 'https://raw.githubusercontent.com/siiplasplas/kac-lira-oyun/main', [switch]$Yinele)
$ErrorActionPreference = 'Stop'
if (-not $Klasor) { $Klasor = Split-Path -Parent $MyInvocation.MyCommand.Path }
try { [Console]::OutputEncoding = New-Object Text.UTF8Encoding $false } catch {}
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor 3072
$ara = Join-Path $Klasor 'indirilen'
$script:inen = 0L; $script:toplam = 0L

function Istek([string]$yol, [long]$bas = -1, [long]$son = -1, [int]$sure = 20000) {
    $q = [Net.HttpWebRequest]::Create("$Kaynak/$yol")
    $q.Timeout = $sure; $q.ReadWriteTimeout = 30000; $q.UserAgent = 'KacLira'
    if ($bas -ge 0) { $q.AddRange($bas, $son) }
    return $q.GetResponse()
}
function Oku([string]$yol, [int]$sure = 20000) {
    $c = Istek $yol -1 -1 $sure
    try { $m = New-Object IO.MemoryStream; $c.GetResponseStream().CopyTo($m); return , $m.ToArray() } finally { $c.Close() }
}
function Onalti([byte[]]$b) { return [BitConverter]::ToString($b).Replace('-', '').ToLower() }
function Ozet([string]$dosya) {
    $h = [Security.Cryptography.SHA256]::Create(); $f = [IO.File]::OpenRead($dosya)
    try { return Onalti $h.ComputeHash($f) } finally { $f.Close(); $h.Dispose() }
}
# Bir dosyanın parça listesi: boy, özet, paket, paketteki yer, sıkışık boy
function Liste([string]$ozet) {
    $m = New-Object IO.MemoryStream(, (Oku "liste/$ozet.gz"))
    $g = New-Object IO.Compression.GZipStream($m, [IO.Compression.CompressionMode]::Decompress)
    $r = New-Object IO.StreamReader $g
    $l = New-Object 'Collections.Generic.List[object]'
    while ($null -ne ($s = $r.ReadLine())) { if ($s) { $a = $s.Split(' '); $l.Add(@([long]$a[0], $a[1], $a[2], [long]$a[3], [long]$a[4])) } }
    return , $l
}
function Goster {
    if ($script:toplam -gt 0) {
        $y = [int](100 * $script:inen / $script:toplam)
        Write-Host -NoNewline ("`r  %{0,-3} {1:0} / {2:0} MB   " -f $y, ($script:inen / 1MB), ($script:toplam / 1MB))
    }
}
# Paketin bir aralığını diske alır. Yarıda kalan indirme bir sonraki açılışta kaldığı aralıktan sürer.
function Aralik([string]$paket, [long]$bas, [long]$boy) {
    $h = Join-Path $ara "$paket.$bas.$boy"
    if ((Test-Path -LiteralPath $h) -and (Get-Item -LiteralPath $h).Length -eq $boy) { $script:inen += $boy; Goster; return $h }
    for ($deneme = 1; ; $deneme++) {
        $onceki = $script:inen
        try {
            $c = Istek "paket/$paket" $bas ($bas + $boy - 1)
            try {
                $g = $c.GetResponseStream(); $f = [IO.File]::Create("$h.yarim")
                try {
                    # Sunucu aralık vermeyip dosyanın bütününü yollarsa baştaki fazlalık atlanır.
                    $atla = if ([int]$c.StatusCode -eq 206) { 0L } else { $bas }
                    $t = New-Object byte[] 262144; $kalan = $boy; $an = [Environment]::TickCount
                    while ($kalan -gt 0) {
                        $n = $g.Read($t, 0, $t.Length); if ($n -le 0) { throw 'bağlantı kesildi' }
                        $i = 0; if ($atla -gt 0) { $i = [int][Math]::Min($atla, $n); $atla -= $i }
                        $k = [int][Math]::Min($n - $i, $kalan)
                        if ($k -gt 0) { $f.Write($t, $i, $k); $kalan -= $k; $script:inen += $k }
                        if ([Environment]::TickCount - $an -gt 200) { Goster; $an = [Environment]::TickCount }
                    }
                } finally { $f.Close() }
            } finally { $c.Close() }
            Move-Item -LiteralPath "$h.yarim" -Destination $h -Force
            Goster; return $h
        } catch { $script:inen = $onceki; if ($deneme -ge 4) { throw }; Start-Sleep -Seconds (2 * $deneme) }
    }
}
function Aralikla($yeni, $elde) {
    $al = @{}
    foreach ($p in $yeni) { if (-not $elde.ContainsKey($p[1])) { if (-not $al.ContainsKey($p[2])) { $al[$p[2]] = @{} }; $al[$p[2]][$p[3]] = $p[4] } }
    $sonuc = New-Object 'Collections.Generic.List[object]'
    foreach ($paket in ($al.Keys | Sort-Object)) {
        $bas = -1L; $uc = -1L
        foreach ($y in ($al[$paket].Keys | Sort-Object)) {
            $b = $al[$paket][$y]
            if ($bas -ge 0 -and $y - $uc -le 262144) { $uc = $y + $b } else { if ($bas -ge 0) { $sonuc.Add(@($paket, $bas, ($uc - $bas))) }; $bas = $y; $uc = $y + $b }
        }
        if ($bas -ge 0) { $sonuc.Add(@($paket, $bas, ($uc - $bas))) }
    }
    return , $sonuc
}
function Kur([string]$ad, $yeni, $elde, $araliklar, [string]$ozet) {
    $hedef = Join-Path $Klasor $ad; $gecici = "$hedef.yeni"
    $eski = $null; $acik = @{}; $h = [Security.Cryptography.SHA256]::Create(); $t = New-Object byte[] 1048576
    if ($elde.Count) { $eski = [IO.File]::OpenRead($hedef) }
    $f = [IO.File]::Create($gecici)
    try {
        foreach ($p in $yeni) {
            $kalan = [long]$p[0]; $acan = $null
            if ($elde.ContainsKey($p[1])) { [void]$eski.Seek($elde[$p[1]], [IO.SeekOrigin]::Begin); $g = $eski }
            else {
                foreach ($a in $araliklar) { if ($a[0] -eq $p[2] -and $p[3] -ge $a[1] -and $p[3] -lt $a[1] + $a[2]) { break } }
                if (-not $acik.ContainsKey($a[3])) { $acik[$a[3]] = [IO.File]::OpenRead($a[3]) }
                [void]$acik[$a[3]].Seek($p[3] - $a[1], [IO.SeekOrigin]::Begin)
                $acan = New-Object IO.Compression.DeflateStream($acik[$a[3]], [IO.Compression.CompressionMode]::Decompress, $true); $g = $acan
            }
            while ($kalan -gt 0) {
                $n = $g.Read($t, 0, [int][Math]::Min($t.Length, $kalan)); if ($n -le 0) { throw 'parça eksik' }
                $f.Write($t, 0, $n); [void]$h.TransformBlock($t, 0, $n, $null, 0); $kalan -= $n
            }
            if ($acan) { $acan.Dispose() }
        }
        [void]$h.TransformFinalBlock($t, 0, 0)
    } finally { $f.Close(); if ($eski) { $eski.Close() }; foreach ($x in $acik.Values) { $x.Close() } }
    if ((Onalti $h.Hash) -ne $ozet) { throw 'indirilen dosya bozuk' }
}
# Eski sürümler ayarları kendi numaralı klasöründe tutardı; ilk açılışta en yenisi bir kez taşınır.
function Ayarlar {
    if (-not $env:APPDATA) { return }
    $kok = Join-Path $env:APPDATA 'Godot\app_userdata'; $hedef = Join-Path $kok 'Kac Lira'
    if ((Test-Path -LiteralPath $hedef) -or -not (Test-Path -LiteralPath $kok)) { return }
    $eski = Get-ChildItem -LiteralPath $kok | Where-Object { $_.PSIsContainer -and $_.Name -match '^Kac Lira \d+$' } | Sort-Object { [int]($_.Name -replace '\D', '') } | Select-Object -Last 1
    if (-not $eski) { return }
    [void](New-Item -ItemType Directory -Path $hedef)
    Get-ChildItem -LiteralPath $eski.FullName -Filter '*.cfg' | ForEach-Object { Copy-Item -LiteralPath $_.FullName -Destination $hedef }
}

# Masaüstüne bir kez kısayol koyar; oyuncu silerse geri gelmez (surum.txt'deki kisayol satırı).
function Kisayol {
    $masa = [Environment]::GetFolderPath('Desktop')
    if (-not $masa -or -not (Test-Path -LiteralPath $masa)) { throw 'masaüstü klasörü bulunamadı' }
    $oyna = Join-Path $Klasor 'Oyna.cmd'; $simge = Join-Path $Klasor 'KacLira.ico'
    try {
        $gecici = Join-Path $masa 'KacLira.lnk'
        $k = (New-Object -ComObject WScript.Shell).CreateShortcut($gecici)
        $k.TargetPath = $oyna
        $k.WorkingDirectory = $Klasor
        $k.IconLocation = $simge + ',0'
        $k.Save()
        # CreateShortcut Türkçe harfli adı her Windows'ta yazamaz, ad sonradan verilir.
        $son = Join-Path $masa 'Kaç Lira.lnk'
        Move-Item -LiteralPath $gecici -Destination $son -Force
    } catch {
        # İkinci yol: Windows'un düz metin kısayolu.
        $son = Join-Path $masa 'Kaç Lira.url'
        [IO.File]::WriteAllLines($son, [string[]]@('[InternetShortcut]', "URL=$(([Uri]$oyna).AbsoluteUri)", 'IconIndex=0', "IconFile=$simge"), [Text.Encoding]::Default)
    }
    if (-not (Test-Path -LiteralPath $son)) { throw 'dosya masaüstünde oluşmadı' }
    return $son
}

$oyun = @('KacLira.exe', 'KacLira.pck')
$var = -not ($oyun | Where-Object { -not (Test-Path -LiteralPath (Join-Path $Klasor $_)) })
try { Ayarlar } catch {}
try {
    if ($var) { Write-Host 'Yeni sürüm var mı bakılıyor...' } else { Write-Host 'Oyun ilk kez indiriliyor. Bu bir kez olur, sonra yalnız değişen kısım iner.' }
    # GitHub "main" adresinde beş dakikaya kadar eski dosyayı verir. Son yüklemenin kimliğiyle istenen dosya hep günceldir.
    if ($Kaynak -match '^https://raw\.githubusercontent\.com/([^/]+/[^/]+)/main$') {
        $depo = $Matches[1]
        try {
            $q = [Net.HttpWebRequest]::Create("https://github.com/$depo/info/refs?service=git-upload-pack")
            $q.Timeout = 6000; $q.UserAgent = 'KacLira'; $c = $q.GetResponse()
            try { $metin = (New-Object IO.StreamReader ($c.GetResponseStream())).ReadToEnd() } finally { $c.Close() }
            if ($metin -match '([0-9a-f]{40}) refs/heads/main') { $Kaynak = "https://raw.githubusercontent.com/$depo/$($Matches[1])" }
        } catch {}
    }
    $bilgi = @{}; $arac = @()
    foreach ($s in ([Text.Encoding]::UTF8.GetString((Oku 'son.txt' $(if ($var) { 6000 } else { 30000 }))) -split "`r?`n")) {
        $a = $s.Split(' '); if ($a[0] -eq 'arac') { $arac += , $a } elseif ($a.Length -ge 2) { $bilgi[$a[0]] = $a }
    }
    $durum = Join-Path $Klasor 'surum.txt'; $yerel = @{}
    if (Test-Path -LiteralPath $durum) { foreach ($s in [IO.File]::ReadAllLines($durum)) { $a = $s.Split(' '); if ($a.Length -ge 2) { $yerel[$a[0]] = $a } } }
    $isler = @()
    foreach ($ad in $oyun) {
        $yol = Join-Path $Klasor $ad; $istenen = $bilgi[$ad]; $simdi = ''
        if (Test-Path -LiteralPath $yol) {
            $boy = (Get-Item -LiteralPath $yol).Length
            if ($yerel[$ad] -and $yerel[$ad].Length -ge 3 -and [long]$yerel[$ad][2] -eq $boy) { $simdi = $yerel[$ad][1] } else { $simdi = Ozet $yol }
        }
        if ($simdi -eq $istenen[1]) { continue }
        $yeni = Liste $istenen[1]; $elde = @{}
        if ($simdi) { try { $y = 0L; foreach ($p in (Liste $simdi)) { $elde[$p[1]] = $y; $y += $p[0] } } catch { $elde = @{} } }
        $isler += , @($ad, $yeni, $elde, (Aralikla $yeni $elde), $istenen[1])
    }
    if ($isler.Count) {
        foreach ($i in $isler) { foreach ($a in $i[3]) { $script:toplam += $a[2] } }
        Write-Host ('V{0} indiriliyor ({1:0.#} MB)' -f $bilgi['surum'][1], ($script:toplam / 1MB))
        $gerek = 50MB + $script:toplam; foreach ($i in $isler) { $gerek += [long]$bilgi[$i[0]][2] }
        try { $bos = (New-Object IO.DriveInfo ([IO.Path]::GetPathRoot($Klasor))).AvailableFreeSpace } catch { $bos = [long]::MaxValue }
        if ($bos -lt $gerek) { throw ('diskte {0:0} MB boş yer gerekiyor' -f ($gerek / 1MB)) }
        [void](New-Item -ItemType Directory -Force -Path $ara)
        foreach ($i in $isler) { for ($k = 0; $k -lt $i[3].Count; $k++) { $a = $i[3][$k]; $i[3][$k] = @($a[0], $a[1], $a[2], (Aralik $a[0] $a[1] $a[2])) } }
        Write-Host "`n  Yerine konuyor..."
        # Kurulamayan indirme saklanmaz, yoksa her açılış aynı bozuk parçaya takılır.
        try { foreach ($i in $isler) { Kur $i[0] $i[1] $i[2] $i[3] $i[4] } }
        catch { Remove-Item -LiteralPath $ara -Recurse -Force -ErrorAction SilentlyContinue; throw }
        # İki dosya da hazır ve doğru olmadan eskisine dokunulmaz.
        if (Test-Path -LiteralPath $durum) { Remove-Item -LiteralPath $durum }
        foreach ($i in $isler) { $h = Join-Path $Klasor $i[0]; Move-Item -LiteralPath "$h.yeni" -Destination $h -Force }
        Remove-Item -LiteralPath $ara -Recurse -Force
        Write-Host ('Hazır, V{0} açılıyor.' -f $bilgi['surum'][1])
    }
    $satir = @(($bilgi['surum'] -join ' ')) + @($oyun | ForEach-Object { $bilgi[$_] -join ' ' })
    if ($yerel['kisayol']) { $satir += 'kisayol var' }
    [IO.File]::WriteAllLines($durum, [string[]]$satir)
    $kendim = $false
    foreach ($a in $arac) {
        $yol = Join-Path $Klasor $a[1]
        if ((Test-Path -LiteralPath $yol) -and (Ozet $yol) -eq $a[2]) { continue }
        $b = Oku "arac/$($a[1])"; $h = [Security.Cryptography.SHA256]::Create()
        if ((Onalti $h.ComputeHash($b)) -eq $a[2]) { [IO.File]::WriteAllBytes("$yol.yeni", $b); Move-Item -LiteralPath "$yol.yeni" -Destination $yol -Force; if ($a[1] -eq 'Guncelle.ps1') { $kendim = $true } }
    }
    # Güncelleyicinin kendisi yenilendiyse yeni hâli hemen çalışır, ikinci açılış beklenmez.
    if ($kendim -and -not $Yinele) { & (Join-Path $Klasor 'Guncelle.ps1') -Klasor $Klasor -Kaynak $Kaynak -Yinele; exit $LASTEXITCODE }
    if (-not $yerel['kisayol']) {
        try { $son = Kisayol; [IO.File]::WriteAllLines($durum, [string[]]($satir + 'kisayol var')); Write-Host "Masaüstüne kısayol kondu: $son" }
        catch { Write-Host "Kısayol konamadı: $($_.Exception.GetBaseException().Message)"; Start-Sleep -Seconds 6 }
    }
    exit 0
} catch {
    $neden = $_.Exception.GetBaseException().Message
    Write-Host ''
    foreach ($ad in $oyun) { Remove-Item -LiteralPath (Join-Path $Klasor "$ad.yeni") -Force -ErrorAction SilentlyContinue }
    $var = -not ($oyun | Where-Object { -not (Test-Path -LiteralPath (Join-Path $Klasor $_)) })
    if ($var) { Write-Host "Güncellenemedi ($neden). Elindeki sürüm açılıyor."; Start-Sleep -Seconds 2; exit 0 }
    Write-Host "İndirilemedi: $neden"
    Write-Host 'İnternetini kontrol edip Oyna.cmd dosyasını yeniden aç, kaldığı yerden sürer.'
    exit 1
}
