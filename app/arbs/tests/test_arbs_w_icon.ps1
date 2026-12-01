# ARBS-W H032: icon checks. Read-only on the source tree. With -Exe the exe is only loaded as a data file
# (LoadLibraryEx LOAD_LIBRARY_AS_DATAFILE), it is never started. With -CaptureDir it writes PNG captures there.
# Usage: powershell -NoProfile -ExecutionPolicy Bypass -File test_arbs_w_icon.ps1 [-Exe <ARBS-W.exe>]
#        [-Branding <arbs\branding>] [-CaptureDir <folder>]
param([string]$Exe = '', [string]$Branding = '', [string]$CaptureDir = '')
$ErrorActionPreference = 'Stop'
$app = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$script:ok = 0; $script:fail = 0
function Check([string]$name, [bool]$cond) {
    if ($cond) { $script:ok++; Write-Output "ok   $name" } else { $script:fail++; Write-Output "FAIL $name" }
}
function Sha([string]$p) { (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLower() }
function Text([string]$rel) { [IO.File]::ReadAllText((Join-Path $app $rel)) }

# Copies of arbs/branding (SHA-256 = arbs/branding/SHA256SUMS at arbs 0c5507b).
$copies = [ordered]@{
    'arbs.ico'         = @('ico/arbs.ico',      '1dca164b07bc134b18638c66b64c6c03441aeadfb35825b6b093578bf33244cb')
    'res/arbs-16.png'  = @('png/arbs-16.png',   '55d3170e781d1b78010a1669316cec43f5d71fadc5c6d93f772b0e523066acc5')
    'res/arbs-20.png'  = @('png/arbs-20.png',   'd8983a60a1660157b50908cf042a4687a21fbcfc464e73068a06e68260aaa198')
    'res/arbs-24.png'  = @('png/arbs-24.png',   '91d7bbadf7c4b5b5d2faa155c8d788b8f9631da2b925ca42da151cb510584851')
    'res/arbs-32.png'  = @('png/arbs-32.png',   '4e1a9b67b663a42054ced2fabac751b9ba4ec2f89d5664b3dc6ce42481de771f')
    'res/arbs-48.png'  = @('png/arbs-48.png',   '6e11514451d8198956e5d0f78233523d6a92ac1fbc88d56969c5a8c960a4bc16')
    'res/arbs-64.png'  = @('png/arbs-64.png',   'c516d2e7feb0ca6b0b9bc7ca6993c5c9a4fbec1bf2790f66b3e1fb93fcdbcbe9')
    'res/arbs-128.png' = @('png/arbs-128.png',  '7beb121f4d5823fc3d4eb4cfc9a8ede39a779977de452d7104ac86bfdd25e972')
    'res/arbs-256.png' = @('png/arbs-256.png',  '839caa523059e8c0d5bf4a06ddb4b2305ee065a86f0d3c43397faa4c0578f398')
}
$sums = @{}
if ($Branding -ne '') {
    foreach ($line in [IO.File]::ReadAllLines((Join-Path $Branding 'SHA256SUMS'))) {
        $p = $line -split '\s+', 2; if ($p.Count -eq 2) { $sums[$p[1].Trim()] = $p[0] }
    }
}
foreach ($k in $copies.Keys) {
    $f = Join-Path $app $k
    Check "copy $k exists" (Test-Path -LiteralPath $f)
    if (Test-Path -LiteralPath $f) {
        Check "copy $k sha256 = branding $($copies[$k][0])" ((Sha $f) -eq $copies[$k][1])
        if ($Branding -ne '') { Check "copy $k sha256 = SHA256SUMS line" ($sums[$copies[$k][0]] -eq $copies[$k][1]) }
    }
}

# Old Moonlight files stay; only the Windows references changed.
Check 'moonlight.ico kept' (Test-Path -LiteralPath (Join-Path $app 'moonlight.ico'))
Check 'res/moonlight.svg kept' (Test-Path -LiteralPath (Join-Path $app 'res\moonlight.svg'))
$pro = Text 'app.pro'
Check 'app.pro RC_ICONS = arbs.ico' ($pro -match '(?m)^\s*RC_ICONS = arbs\.ico\s*$')
Check 'app.pro no RC_ICONS = moonlight.ico' (-not ($pro -match '(?m)^\s*RC_ICONS = moonlight\.ico'))
$qrc = Text 'resources.qrc'
Check 'qrc keeps res/moonlight.svg' ($qrc.Contains('<file>res/moonlight.svg</file>'))
foreach ($s in 16, 20, 24, 32, 48, 64, 128, 256) { Check "qrc res/arbs-$s.png" ($qrc.Contains("<file>res/arbs-$s.png</file>")) }
$main = Text 'main.cpp'
Check 'main.cpp ARBS_W window icon from res/arbs-<size>.png' ($main -match '#ifdef ARBS_W\s+// ARBS-W H032[\s\S]*?":/res/arbs-%1\.png"[\s\S]*?app\.setWindowIcon\(arbsIcon\);[\s\S]*?#else\s+app\.setWindowIcon\(QIcon\(":/res/moonlight\.svg"\)\);\s+#endif')
Check 'main.cpp all 8 sizes' ($main.Contains('{16, 20, 24, 32, 48, 64, 128, 256}'))
$ses = Text 'streaming\session.cpp'
Check 'session.cpp ARBS_W streaming window icon res/arbs-<ICON_SIZE>.png' ($ses -match '#ifdef ARBS_W\s+// ARBS-W H032[^\n]*\n\s+QImage svgImage = QImage\(QString\(":/res/arbs-%1\.png"\)\.arg\(ICON_SIZE\)\)\.convertToFormat\(QImage::Format_RGBA8888\);\s+#else')
Check 'session.cpp ICON_SIZE 32 on Windows (png exists)' (($ses -match '#define ICON_SIZE 32') -and ($qrc.Contains('<file>res/arbs-32.png</file>')) -and ($qrc.Contains('<file>res/arbs-64.png</file>')))
Check 'version 0.1.3 (UI2)' ((Text 'arbs\arbs_w_version.txt').Trim() -eq '0.1.3')
Check 'Moonlight base version unchanged 6.2.0' ((Text 'version.txt').Trim() -eq '6.2.0')

if ($Exe -ne '' -or $CaptureDir -ne '') {
    Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
public static class ArbsIconRes {
    [DllImport("kernel32.dll", SetLastError=true, CharSet=CharSet.Unicode)] static extern IntPtr LoadLibraryExW(string f, IntPtr h, uint flags);
    [DllImport("kernel32.dll")] static extern bool FreeLibrary(IntPtr h);
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode)] static extern IntPtr FindResourceW(IntPtr h, IntPtr name, IntPtr type);
    [DllImport("kernel32.dll")] static extern IntPtr LoadResource(IntPtr h, IntPtr r);
    [DllImport("kernel32.dll")] static extern IntPtr LockResource(IntPtr r);
    [DllImport("kernel32.dll")] static extern uint SizeofResource(IntPtr h, IntPtr r);
    delegate bool EnumNameProc(IntPtr h, IntPtr type, IntPtr name, IntPtr p);
    [DllImport("kernel32.dll", CharSet=CharSet.Unicode)] static extern bool EnumResourceNamesW(IntPtr h, IntPtr type, EnumNameProc cb, IntPtr p);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern uint PrivateExtractIconsW(string f, int idx, int cx, int cy, IntPtr[] icons, uint[] ids, uint n, uint flags);
    [DllImport("user32.dll")] public static extern bool DestroyIcon(IntPtr h);
    [DllImport("user32.dll")] public static extern bool DrawIconEx(IntPtr hdc, int x, int y, IntPtr icon, int cx, int cy, uint step, IntPtr brush, uint flags);
    static byte[] Read(IntPtr h, IntPtr name, int type) {
        IntPtr r = FindResourceW(h, name, (IntPtr)type); if (r == IntPtr.Zero) return null;
        uint n = SizeofResource(h, r); IntPtr p = LockResource(LoadResource(h, r));
        byte[] b = new byte[n]; Marshal.Copy(p, b, 0, (int)n); return b;
    }
    // Returns, for the first RT_GROUP_ICON: list of (width, height, bitcount, bytes).
    public static List<object[]> FirstGroup(string exe, out int groups) {
        IntPtr h = LoadLibraryExW(exe, IntPtr.Zero, 0x2 /* LOAD_LIBRARY_AS_DATAFILE */);
        if (h == IntPtr.Zero) throw new Exception("LoadLibraryEx failed " + Marshal.GetLastWin32Error());
        // The name pointer is only valid inside the callback (string names), so the first group is read there.
        int found = 0; byte[] g = null;
        EnumResourceNamesW(h, (IntPtr)14, (a, t, n, p) => { if (found++ == 0) g = Read(a, n, 14); return true; }, IntPtr.Zero);
        groups = found;
        var list = new List<object[]>();
        if (g != null) {
            int count = BitConverter.ToUInt16(g, 4);
            for (int i = 0; i < count; i++) {
                int o = 6 + 14 * i;
                int w = g[o] == 0 ? 256 : g[o], hh = g[o + 1] == 0 ? 256 : g[o + 1];
                int bits = BitConverter.ToUInt16(g, o + 6);
                int id = BitConverter.ToUInt16(g, o + 12);
                list.Add(new object[] { w, hh, bits, Read(h, (IntPtr)id, 3) });
            }
        }
        FreeLibrary(h);
        return list;
    }
}
'@
}

if ($Exe -ne '') {
    $ico = [IO.File]::ReadAllBytes((Join-Path $app 'arbs.ico'))
    $n = [BitConverter]::ToUInt16($ico, 4)
    $want = @{}
    for ($i = 0; $i -lt $n; $i++) {
        $o = 6 + 16 * $i
        $w = if ($ico[$o] -eq 0) { 256 } else { [int]$ico[$o] }
        $len = [BitConverter]::ToUInt32($ico, $o + 8); $off = [BitConverter]::ToUInt32($ico, $o + 12)
        $bytes = New-Object byte[] $len; [Array]::Copy($ico, $off, $bytes, 0, $len)
        $want[$w] = $bytes
    }
    $groups = 0
    $got = [ArbsIconRes]::FirstGroup((Resolve-Path $Exe).Path, [ref]$groups)
    Check "exe has 1 icon group (found $groups)" ($groups -eq 1)
    $sizes = ($got | ForEach-Object { $_[0] }) -join ','
    Check "exe icon sizes = arbs.ico 16,20,24,32,48,64,256 (exe: $sizes)" ($sizes -eq '16,20,24,32,48,64,256')
    foreach ($e in $got) {
        $w = $e[0]; $b = [byte[]]$e[3]
        $same = $want.ContainsKey($w) -and ($want[$w].Length -eq $b.Length) -and ([Convert]::ToBase64String($want[$w]) -eq [Convert]::ToBase64String($b))
        Check "exe icon $w px bytes = arbs.ico entry ($($b.Length) B, $($e[2]) bit)" $same
    }
}

if ($CaptureDir -ne '') {
    Add-Type -AssemblyName System.Drawing
    New-Item -ItemType Directory -Force -Path $CaptureDir | Out-Null
    $src = if ($Exe -ne '') { (Resolve-Path $Exe).Path } else { Join-Path $app 'arbs.ico' }
    $scale = 8; $pad = 8; $sizes = 16, 20, 24, 32
    $sheetW = [int](($sizes | Measure-Object -Sum).Sum) * $scale + $pad * ($sizes.Count + 1)
    $sheetH = 32 * $scale + $pad * 2
    foreach ($bgName in 'light', 'dark') {
        $bg = if ($bgName -eq 'light') { [Drawing.Color]::FromArgb(255, 243, 243, 243) } else { [Drawing.Color]::FromArgb(255, 32, 32, 32) }
        $sheet = New-Object Drawing.Bitmap ([int]$sheetW), ([int]$sheetH)
        $gs = [Drawing.Graphics]::FromImage($sheet); $gs.Clear($bg)
        $gs.InterpolationMode = [Drawing.Drawing2D.InterpolationMode]::NearestNeighbor
        $gs.PixelOffsetMode = [Drawing.Drawing2D.PixelOffsetMode]::Half
        $x = $pad
        foreach ($s in $sizes) {
            # The icon Windows itself picks for this size (title bar / taskbar / Explorer use the same API family).
            $hs = New-Object IntPtr[] 1; $ids = New-Object uint32[] 1
            $c = [ArbsIconRes]::PrivateExtractIconsW($src, 0, $s, $s, $hs, $ids, 1, 0)
            Check "capture $bgName $s px icon extracted" ($c -eq 1 -and $hs[0] -ne [IntPtr]::Zero)
            $one = New-Object Drawing.Bitmap ([int]$s), ([int]$s)
            $g1 = [Drawing.Graphics]::FromImage($one); $g1.Clear($bg)
            # Icon.ToBitmap keeps the 32-bit alpha; GDI DrawIconEx on a GDI+ bitmap darkens the soft corner pixels.
            $ic = [Drawing.Icon]::FromHandle($hs[0]); $bm = $ic.ToBitmap()
            $g1.DrawImageUnscaled($bm, 0, 0)
            $bm.Dispose(); $ic.Dispose(); $g1.Dispose(); [void][ArbsIconRes]::DestroyIcon($hs[0])
            $one.Save((Join-Path $CaptureDir "exe-icon-$s-$bgName-x1.png"), [Drawing.Imaging.ImageFormat]::Png)
            $gs.DrawImage($one, (New-Object Drawing.Rectangle $x, $pad, ($s * $scale), ($s * $scale)))
            $one.Dispose()
            $x += $s * $scale + $pad
        }
        $gs.Dispose()
        $out = Join-Path $CaptureDir "exe-icon-16-20-24-32-$bgName-x8.png"
        $sheet.Save($out, [Drawing.Imaging.ImageFormat]::Png); $sheet.Dispose()
        Write-Output "capture $out"
    }
}

Write-Output "icon checks ok=$($script:ok) fail=$($script:fail)"
if ($script:fail -ne 0) { exit 1 }
exit 0
