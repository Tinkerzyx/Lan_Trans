param([string]$AppDirectory, [string]$Executable, [switch]$Native)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
if (!$Executable) {
    $number = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
    $Executable = if ($AppDirectory) { Join-Path $AppDirectory "LanTrans-$number.exe" } else { Join-Path $root "dist\LanTrans-$number.exe" }
    if ($AppDirectory -and !(Test-Path -LiteralPath $Executable)) { $Executable = Join-Path $AppDirectory 'LanTrans.exe' }
}
Add-Type @'
using System;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
public static class BrandResources {
    private delegate bool ResourceName(IntPtr module, IntPtr type, IntPtr name, IntPtr parameter);
    private delegate bool ResourceLanguage(IntPtr module, IntPtr type, IntPtr name, ushort language, IntPtr parameter);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern IntPtr LoadLibraryEx(string path, IntPtr file, uint flags);
    [DllImport("kernel32.dll")] private static extern bool FreeLibrary(IntPtr module);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern bool EnumResourceNames(IntPtr module, IntPtr type, ResourceName callback, IntPtr parameter);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    private static extern bool EnumResourceLanguages(IntPtr module, IntPtr type, IntPtr name, ResourceLanguage callback, IntPtr parameter);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
    private static extern IntPtr FindResourceEx(IntPtr module, IntPtr type, IntPtr name, ushort language);
    [DllImport("kernel32.dll")] private static extern IntPtr LoadResource(IntPtr module, IntPtr resource);
    [DllImport("kernel32.dll")] private static extern IntPtr LockResource(IntPtr resource);
    [DllImport("kernel32.dll")] private static extern uint SizeofResource(IntPtr module, IntPtr resource);
    public static int Check(string path, byte[] icon) {
        IntPtr module = LoadLibraryEx(path, IntPtr.Zero, 0x22);
        if (module == IntPtr.Zero) throw new InvalidOperationException("Cannot inspect resources: " + path);
        int count = 0;
        string failure = null;
        try {
            ResourceName names = (owner, type, name, parameter) => {
                ResourceLanguage languages = (instance, resourceType, resourceName, language, context) => {
                    IntPtr resource = FindResourceEx(instance, resourceType, resourceName, language);
                    byte[] group = new byte[SizeofResource(instance, resource)];
                    Marshal.Copy(LockResource(LoadResource(instance, resource)), group, 0, group.Length);
                    int frames = BitConverter.ToUInt16(icon, 4);
                    if (group.Length != 6 + frames * 14 || BitConverter.ToUInt16(group, 4) != frames) {
                        failure = "Unexpected legacy icon group: " + path; return false;
                    }
                    for (int frame = 0; frame < frames; frame++) {
                        int groupEntry = 6 + frame * 14, iconEntry = 6 + frame * 16;
                        ushort expectedPlanes = BitConverter.ToUInt16(icon, iconEntry + 4);
                        ushort actualPlanes = BitConverter.ToUInt16(group, groupEntry + 4);
                        bool planesMatch = actualPlanes == expectedPlanes || expectedPlanes == 0 && actualPlanes == 1;
                        if (!planesMatch || !group.Skip(groupEntry).Take(4).SequenceEqual(icon.Skip(iconEntry).Take(4)) || !group.Skip(groupEntry + 6).Take(6).SequenceEqual(icon.Skip(iconEntry + 6).Take(6))) {
                            failure = "Legacy icon size or format: " + path; return false;
                        }
                        ushort identifier = BitConverter.ToUInt16(group, groupEntry + 12);
                        IntPtr imageResource = FindResourceEx(instance, new IntPtr(3), new IntPtr(identifier), language);
                        byte[] image = new byte[SizeofResource(instance, imageResource)];
                        Marshal.Copy(LockResource(LoadResource(instance, imageResource)), image, 0, image.Length);
                        int offset = BitConverter.ToInt32(icon, iconEntry + 12);
                        int length = BitConverter.ToInt32(icon, iconEntry + 8);
                        if (!image.SequenceEqual(icon.Skip(offset).Take(length))) {
                            failure = "Legacy icon pixels: " + path; return false;
                        }
                    }
                    count++; return true;
                };
                bool success = EnumResourceLanguages(owner, type, name, languages, IntPtr.Zero);
                if (!success && failure == null) failure = "Cannot enumerate icon languages.";
                GC.KeepAlive(languages);
                return success;
            };
            bool complete = EnumResourceNames(module, new IntPtr(14), names, IntPtr.Zero);
            GC.KeepAlive(names);
            if (!complete || failure != null || count == 0) throw new InvalidOperationException(failure ?? "Missing icon groups.");
            return count;
        } finally { FreeLibrary(module); }
    }
}
'@
$icon = [IO.File]::ReadAllBytes((Join-Path $root 'build\LanTrans.ico'))
$officialIcon = [IO.File]::ReadAllBytes((Join-Path $root 'assets\LanTrans.ico'))
if ([BitConverter]::ToUInt16($icon, 4) -ne 7 -or [Convert]::ToBase64String($icon) -ne [Convert]::ToBase64String($officialIcon)) { throw 'Build icon must preserve the official seven-frame ICO byte for byte.' }
if (!$Native) {
    $assembly = [Reflection.Assembly]::Load([IO.File]::ReadAllBytes([IO.Path]::GetFullPath($Executable)))
    $iconResource = $assembly.GetManifestResourceStream('LanTrans.Icon.ico')
    try {
        $memory = [IO.MemoryStream]::new()
        try { $iconResource.CopyTo($memory); if ([Convert]::ToBase64String($memory.ToArray()) -ne [Convert]::ToBase64String($officialIcon)) { throw 'WPF/tray icon differs from the official application icon.' } }
        finally { $memory.Dispose() }
    } finally { $iconResource.Dispose() }
}
$number = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
$distributionPaths = @((Join-Path $root 'build\distribution\LanTrans.exe'), (Join-Path $root "dist\LanTrans-Setup-$number.exe"), (Join-Path $root "dist\LanTrans-Setup-Offline-$number.exe")) | Where-Object { Test-Path -LiteralPath $_ }
$brandedPaths = @($Executable, (Join-Path $root 'build\native\LanTrans.Engine.dll')) + @($distributionPaths)
foreach ($path in $brandedPaths) {
    $count = [BrandResources]::Check($path, $icon)
    Write-Host "PASS $count icon groups (all languages and pixel data): $path"
}
$version = [Diagnostics.FileVersionInfo]::GetVersionInfo((Join-Path $root 'build\native\LanTrans.Engine.dll'))
$expectedVersion = [IO.File]::ReadAllText((Join-Path $root 'VERSION.txt')).Trim()
foreach ($path in $brandedPaths) {
    $information = [Diagnostics.FileVersionInfo]::GetVersionInfo($path)
    if ($information.FileVersion -ne "$expectedVersion.0" -or $information.ProductVersion -ne $expectedVersion) { throw "File or product version mismatch: $path" }
}
if ($version.ProductName -ne 'LanTrans' -or $version.OriginalFilename -ne 'LanTrans.Engine.dll' -or !$version.LegalCopyright.Contains('Shirouzu')) { throw 'Engine branding or upstream copyright was not preserved correctly.' }
$program = [IO.File]::ReadAllText((Join-Path $root 'app\Program.cs'))
if ($program.Contains('chooser.ShowDialog()') -or $program.Contains('ExtractAssociatedIcon')) { throw 'An unowned folder dialog or filename-dependent icon remains.' }
Write-Host 'PASS engine metadata, legal attribution and explicit folder-dialog ownership'
