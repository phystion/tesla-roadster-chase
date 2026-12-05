# ui agent: PrintWindow (flag 2: covered windows too, play-test GUI included) of the Studio window whose title contains $Title,
# saved as PNG at $Out. -List prints the visible window titles. Crop and zoom: ui_crop.py.
param([string]$Title = "races", [string]$Out = "", [switch]$List)
Add-Type -AssemblyName System.Drawing
$id = "RaceGrab" + (Get-Random)
Add-Type -TypeDefinition @"
using System;
using System.Runtime.InteropServices;
using System.Text;
using System.Collections.Generic;
public static class $id {
  public delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc f, IntPtr l);
  [DllImport("user32.dll")] public static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool PrintWindow(IntPtr h, IntPtr dc, int flags);
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L, T, R, B; }
  public static List<string> titles = new List<string>();
  public static IntPtr Find(string part) {
    IntPtr found = IntPtr.Zero;
    EnumWindows((h, l) => {
      if (!IsWindowVisible(h)) return true;
      var s = new StringBuilder(300);
      GetWindowText(h, s, 300);
      var t = s.ToString();
      if (t.Length > 0) titles.Add(t);
      if (found == IntPtr.Zero && t.Contains(part) && t.Contains("Roblox Studio")) { found = h; }
      return true;
    }, IntPtr.Zero);
    return found;
  }
}
"@
$t = [type]$id
$h = $t::Find($Title)
if ($List) { $t::titles | Where-Object { $_ -like "*Studio*" } | ForEach-Object { Write-Output $_ }; exit 0 }
if ($h -eq [IntPtr]::Zero) { Write-Output "no window with '$Title'"; exit 1 }
$rect = New-Object "$id+RECT"
[void]$t::GetWindowRect($h, [ref]$rect)
$w0 = $rect.R - $rect.L; $h0 = $rect.B - $rect.T
$bmp = New-Object System.Drawing.Bitmap $w0, $h0
$g = [System.Drawing.Graphics]::FromImage($bmp)
$dc = $g.GetHdc()
[void]$t::PrintWindow($h, $dc, 2)
$g.ReleaseHdc($dc)
$g.Dispose()
$bmp.Save($Out, [System.Drawing.Imaging.ImageFormat]::Png)
Write-Output "saved $Out ($($bmp.Width) x $($bmp.Height)) from window $w0 x $h0"
$bmp.Dispose()
