# grab_sync.ps1: PrintWindow of the Studio window at exact wall-clock moments: Base (unix ms) + k * StepMs + DelayMs, k = 0..Count-1
param([string]$Title = "Admin abuse", [string]$OutDir, [int]$Count = 40, [double]$Base, [int]$StepMs = 900, [int]$DelayMs = 620, [string]$Times = "")
Add-Type -AssemblyName System.Drawing
$id = "AAGrabS" + (Get-Random)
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
$epoch = [DateTime]::new(1970, 1, 1, 0, 0, 0, [DateTimeKind]::Utc)
$late = 0
$list = @()
if ($Times -ne "") { $list = $Times.Split(",") | ForEach-Object { [double]$_ }; $Count = $list.Count }
for ($k = 0; $k -lt $Count; $k++) {
  if ($list.Count -gt 0) { $at = $Base + $list[$k] * 1000 } else { $at = $Base + $k * $StepMs + $DelayMs }
  while ($true) {
    $now = ([DateTime]::UtcNow - $epoch).TotalMilliseconds
    $wait = $at - $now
    if ($wait -le 0) { break }
    if ($wait -gt 20) { Start-Sleep -Milliseconds ([int]($wait - 10)) }
  }
  if ($wait -lt -200) { $late++ }
  [void]$t::GetWindowRect($h, [ref]$rect)
  $w = $rect.R - $rect.L; $hh = $rect.B - $rect.T
  $bmp = New-Object System.Drawing.Bitmap $w, $hh
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $dc = $g.GetHdc()
  [void]$t::PrintWindow($h, $dc, 2)
  $g.ReleaseHdc($dc)
  $g.Dispose()
  $name = Join-Path $OutDir ("s{0:D2}.jpg" -f ($k + 1))
  $bmp.Save($name, [System.Drawing.Imaging.ImageFormat]::Jpeg)
  $bmp.Dispose()
}
Write-Output "done $Count, late $late, window $h size $w x $hh"
