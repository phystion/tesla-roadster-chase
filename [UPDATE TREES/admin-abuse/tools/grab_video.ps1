# grab_video.ps1: PrintWindow of the Studio window as fast as it goes, from Base + FromS to Base + ToS (unix ms base); saves crops named by film ms.
param([string]$Title = "Admin abuse", [string]$OutDir, [double]$Base, [double]$FromS = -2, [double]$ToS = 54, [int]$X0 = 308, [int]$Y0 = 230, [int]$X1 = 1614, [int]$Y1 = 964)
Add-Type -AssemblyName System.Drawing
$id = "AAGrabV" + (Get-Random)
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class $id {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, IntPtr l);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, int flags);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  public static IntPtr Find(string part) {
    IntPtr found = IntPtr.Zero;
    EnumWindows((h, l) => {
      if (!IsWindowVisible(h)) return true;
      var s = new StringBuilder(300);
      GetWindowText(h, s, 300);
      if (s.ToString().Contains(part)) { found = h; return false; }
      return true;
    }, IntPtr.Zero);
    return found;
  }
}
"@
$t = [type]$id
$h = $t::Find($Title)
if ($h -eq [IntPtr]::Zero) { Write-Output "no window with '$Title'"; exit 1 }
New-Item -ItemType Directory -Force $OutDir | Out-Null
$rect = New-Object "$id+RECT"
[void]$t::GetWindowRect($h, [ref]$rect)
$w = $rect.R - $rect.L; $hh = $rect.B - $rect.T
$epoch = [DateTime]::new(1970, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)
$bmp = New-Object System.Drawing.Bitmap $w, $hh
$g = [System.Drawing.Graphics]::FromImage($bmp)
$cw = $X1 - $X0; $ch = $Y1 - $Y0
$codec = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq "image/jpeg" }
$ep = New-Object System.Drawing.Imaging.EncoderParameters 1
$ep.Param[0] = New-Object System.Drawing.Imaging.EncoderParameter([System.Drawing.Imaging.Encoder]::Quality, [long]78)
$n = 0
while ($true) {
  $now = ([DateTime]::UtcNow - $epoch).TotalMilliseconds
  $film = ($now - $Base) / 1000
  if ($film -lt $FromS) { Start-Sleep -Milliseconds 20; continue }
  if ($film -gt $ToS) { break }
  $dc = $g.GetHdc()
  [void]$t::PrintWindow($h, $dc, 2)
  $g.ReleaseHdc($dc)
  $at = (([DateTime]::UtcNow - $epoch).TotalMilliseconds - $Base)
  $crop = $bmp.Clone([System.Drawing.Rectangle]::new($X0, $Y0, $cw, $ch), $bmp.PixelFormat)
  $name = Join-Path $OutDir ("f{0:D6}.jpg" -f [int]($at + 5000))
  $crop.Save($name, $codec, $ep)
  $crop.Dispose()
  $n++
}
$g.Dispose(); $bmp.Dispose()
Write-Output "frames $n window $w x $hh"
