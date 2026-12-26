param([switch]$NoPause, [string]$GamePath = "")
# Schedule I 폰트 교체 (숫자판/시스템/일본어·중국어 전용 폰트를 제외한 전체를 을지로체로)
$ErrorActionPreference = "Stop"
$here = Split-Path -Parent $MyInvocation.MyCommand.Path

. (Join-Path $here "common.ps1")

$gameRoot = Resolve-GamePath $GamePath
if (-not $gameRoot) {
    if (-not $NoPause) { pause }
    exit 1
}
if (Get-Process -Name "Schedule I" -ErrorAction SilentlyContinue) {
    Write-Host "게임을 먼저 종료하세요." -ForegroundColor Red
    if (-not $NoPause) { pause }
    exit 1
}

$ttf = [System.IO.File]::ReadAllBytes((Join-Path $here "payload\S1KR_Hangul.ttf"))
# 예전 패치가 넣었던 폰트(원본 을지로체)의 크기. 글자 번호가 게임과 겹쳐 E가 C로, 7이 5로 보였으므로 새 폰트로 바꾼다
$oldPatchLen = 2133416
# 숫자판(fs-sevegment)과 시스템 폰트, 그리고 게임 0.4.8부터 들어간 일본어/중국어 전용 폰트는 건드리지 않는다
$exclude = @("fs-sevegment", "LegacyRuntime", "NotoSansJP", "NotoSansSC", "ResourceHanRounded")
Write-Host ("폰트: 을지로체 (" + [math]::Round($ttf.Length/1KB,0) + " KB)")

# 인터넷에서 받은 ZIP의 파일 차단 해제 (Mark of the Web으로 DLL 로드가 거부되는 것 방지)
try { Get-ChildItem $here -Recurse -File | Unblock-File -ErrorAction SilentlyContinue } catch {}
$atDll = Join-Path $here "payload\tools\AssetsTools.NET.dll"
try { Add-Type -Path $atDll } catch { [void][System.Reflection.Assembly]::UnsafeLoadFrom($atDll) }
$tpk = Join-Path $here "payload\tools\classdata.tpk"

function Test-Excluded([string]$name) {
    foreach ($ex in $exclude) { if ($name -like ("*" + $ex + "*")) { return $true } }
    return $false
}

# Font 에셋의 이름만 원시 바이트에서 읽는다 (수십 MB짜리 폰트 전체를 해석하지 않으려고)
function Get-RawFontName([System.IO.FileStream]$fs, [long]$start) {
    $b = New-Object byte[] 4
    $fs.Position = $start; [void]$fs.Read($b, 0, 4)
    $n = [BitConverter]::ToInt32($b, 0)
    if ($n -le 0 -or $n -gt 200) { return "" }
    $s = New-Object byte[] $n
    [void]$fs.Read($s, 0, $n)
    return [System.Text.Encoding]::UTF8.GetString($s)
}

# 폰트가 정상적으로 바뀌었는지 확인: 제외 대상이 아닌 폰트가 모두 을지로체 크기인지 검사
function Test-PatchedFile([string]$path) {
    $am2 = New-Object AssetsTools.NET.Extra.AssetsManager
    $am2.LoadClassPackage($tpk) | Out-Null
    $inst2 = $am2.LoadAssetsFile($path, $false)
    $am2.LoadClassDatabaseFromPackage($inst2.file.Metadata.UnityVersion) | Out-Null
    $ok = $true
    $fs = [System.IO.File]::Open($path, 'Open', 'Read', 'ReadWrite')
    try {
        foreach ($info in $inst2.file.GetAssetsOfType(128)) {
            if (Test-Excluded (Get-RawFontName $fs ($inst2.file.Header.DataOffset + $info.ByteOffset))) { continue }
            $len = $am2.GetBaseField($inst2, $info)["m_FontData"]["Array"].Children.Count
            if ($len -gt 0 -and $len -ne $ttf.Length) { $ok = $false }
        }
    } finally { $fs.Close(); $am2.UnloadAll() | Out-Null }
    return $ok
}

# 파일 하나의 폰트를 교체한다. 결과: Patched / Skipped / Failed 개수
function Update-FontFile([string]$game) {
    $res = [pscustomobject]@{ Patched = 0; Skipped = 0; Failed = 0 }
    $fresh = $true   # 손대지 않은 게임 원본 파일인지
    $am = New-Object AssetsTools.NET.Extra.AssetsManager
    $am.LoadClassPackage($tpk) | Out-Null
    $inst = $am.LoadAssetsFile($game, $false)
    $am.LoadClassDatabaseFromPackage($inst.file.Metadata.UnityVersion) | Out-Null
    $dataOff = $inst.file.Header.DataOffset
    $fs = [System.IO.File]::Open($game, 'Open', 'Read', 'ReadWrite')
    try {
        foreach ($info in $inst.file.GetAssetsOfType(128)) {
            $start = $dataOff + $info.ByteOffset
            $name = Get-RawFontName $fs $start
            if (Test-Excluded $name) { Write-Host ("  [제외] " + $name) -ForegroundColor DarkGray; continue }
            $oldLen = $am.GetBaseField($inst, $info)["m_FontData"]["Array"].Children.Count
            if ($oldLen -eq $ttf.Length) { Write-Host ("  [이미 적용됨] " + $name); $res.Skipped++; $fresh = $false; continue }
            if ($oldLen -eq $oldPatchLen) { $fresh = $false }
            if ($oldLen -le 0) { Write-Host ("  [데이터 없음] " + $name) -ForegroundColor DarkGray; continue }
            $size = [int]$info.ByteSize
            $raw = New-Object byte[] $size
            $fs.Position = $start
            $got = 0
            while ($got -lt $size) { $n = $fs.Read($raw, $got, $size - $got); if ($n -le 0) { break }; $got += $n }
            $pos = -1
            for ($i = 0; $i -lt $size - 8; $i++) {
                if ([BitConverter]::ToInt32($raw, $i) -eq $oldLen) {
                    $sig = ($raw[$i+4] -eq 0 -and $raw[$i+5] -eq 1) -or ($raw[$i+4] -eq 0x4F -and $raw[$i+5] -eq 0x54)
                    if ($sig) { $pos = $i; break }
                }
            }
            if ($pos -lt 0) { Write-Host ("  [건너뜀-위치실패] " + $name) -ForegroundColor Yellow; $res.Failed++; continue }
            $arrEndAligned = [int](($pos + 4 + $oldLen + 3) -band (-bnot 3))
            $newArrEndAligned = [int](($pos + 4 + $ttf.Length + 3) -band (-bnot 3))
            $sufLen = $size - $arrEndAligned
            $newRaw = New-Object byte[] ($newArrEndAligned + $sufLen)
            [Array]::Copy($raw, 0, $newRaw, 0, $pos)
            [Array]::Copy([BitConverter]::GetBytes($ttf.Length), 0, $newRaw, $pos, 4)
            [Array]::Copy($ttf, 0, $newRaw, $pos + 4, $ttf.Length)
            [Array]::Copy($raw, $arrEndAligned, $newRaw, $newArrEndAligned, $sufLen)
            $info.SetNewData($newRaw)
            Write-Host ("  [교체] " + $name)
            $res.Patched++
        }
    } finally { $fs.Close() }

    if ($res.Patched -gt 0) {
        $tmp = $game + ".new"
        $writer = New-Object AssetsTools.NET.AssetsFileWriter($tmp)
        $inst.file.Write($writer, -1)
        $writer.Close()
        $am.UnloadAll() | Out-Null
        if (Test-PatchedFile $tmp) {
            # 원본 백업. 손대지 않은 새 원본이면(게임 업데이트 직후) 예전 버전의 백업을 새 것으로 바꾼다
            $bakDir = Join-Path $gameRoot "BepInEx\Translation\_backup"
            if (-not (Test-Path $bakDir)) { $bakDir = Join-Path $gameRoot "KoreanPatch_backup" }
            New-Item -ItemType Directory -Force $bakDir | Out-Null
            $bak = Join-Path $bakDir ((Split-Path $game -Leaf) + ".original")
            # 이미 패치된 파일은 원본이 아니므로 백업하지 않는다
            if ($fresh) { Copy-Item $game $bak -Force; Write-Host "  원본 백업 완료" -ForegroundColor DarkGray }
            Move-Item $tmp $game -Force
        } else {
            [System.IO.File]::Delete($tmp)
            Write-Host "  검증 실패 - 원본 유지" -ForegroundColor Red
            $res.Failed += $res.Patched; $res.Patched = 0
        }
    } else { $am.UnloadAll() | Out-Null }
    return $res
}

# 폰트가 든 파일은 게임 버전마다 다르다 (0.4.7까지 sharedassets0, 0.4.8부터 globalgamemanagers)
$patched = 0; $skipped = 0; $failed = 0
foreach ($rel in @("globalgamemanagers.assets", "sharedassets0.assets")) {
    $file = Join-Path $gameRoot ("Schedule I_Data\" + $rel)
    if (-not (Test-Path $file)) { continue }
    Write-Host ("대상: " + $file)
    $r = Update-FontFile $file
    $patched += $r.Patched; $skipped += $r.Skipped; $failed += $r.Failed
}

$code = 0
if ($failed -gt 0) {
    Write-Host ("일부 폰트를 바꾸지 못했습니다 (성공 " + $patched + "개, 실패 " + $failed + "개)") -ForegroundColor Red; $code = 1
} elseif ($patched -gt 0) {
    Write-Host ("완료: " + $patched + "개 교체") -ForegroundColor Green
} elseif ($skipped -gt 0) {
    Write-Host ("이미 적용되어 있습니다 (" + $skipped + "개)") -ForegroundColor Green
} else {
    Write-Host "바꿀 폰트를 찾지 못했습니다. 게임이 업데이트되어 구조가 바뀐 것 같습니다. 최신 한글패치를 받아주세요." -ForegroundColor Red; $code = 1
}
if (-not $NoPause) { pause }
exit $code
