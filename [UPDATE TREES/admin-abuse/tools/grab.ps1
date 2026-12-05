# grab.ps1: PrintWindow of this Studio's window, N frames, Interval ms apart, into OutDir (covered windows too: flag 2).
param([string]$Title = "Admin abuse", [string]$OutDir, [int]$Count = 40, [int]$Interval = 400, [int]$Width = 640)
Add-Type -AssemblyName System.Drawing
$id = "AAGrab" + (Get-Random)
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
for ($i = 0; $i -lt $Count; $i++) {
  [void]$t::GetWindowRect($h, [ref]$rect)
  $w = $rect.R - $rect.L; $hh = $rect.B - $rect.T
  $bmp = New-Object System.Drawing.Bitmap $w, $hh
  $g = [System.Drawing.Graphics]::FromImage($bmp)
  $dc = $g.GetHdc()
  [void]$t::PrintWindow($h, $dc, 2)
  $g.ReleaseHdc($dc)
  $g.Dispose()
  $name = Join-Path $OutDir ("f{0:D3}.jpg" -f $i)
  $bmp.Save($name, [System.Drawing.Imaging.ImageFormat]::Jpeg)
  $bmp.Dispose()
  Start-Sleep -Milliseconds $Interval
}
Write-Output "done $Count from window $h size $w x $hh"
