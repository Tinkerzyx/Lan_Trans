$ErrorActionPreference='Stop'
$root=Split-Path $PSScriptRoot
$version=[IO.File]::ReadAllText("$root\VERSION.txt").Trim()
$app=Join-Path $root "dist\LanTrans-Win7-$version.exe"; $setup=Join-Path $root "dist\LanTrans-Win7-Setup-$version.exe"; $engine=Join-Path $root 'build\native\LanTrans.Engine.dll'
Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class Win7ResourceReader {
 [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern IntPtr LoadLibraryEx(string path,IntPtr file,uint flags);
 [DllImport("kernel32.dll")] static extern bool FreeLibrary(IntPtr module);
 [DllImport("kernel32.dll")] static extern IntPtr FindResource(IntPtr module,IntPtr name,IntPtr type);
 [DllImport("kernel32.dll")] static extern IntPtr LoadResource(IntPtr module,IntPtr resource);
 [DllImport("kernel32.dll")] static extern IntPtr LockResource(IntPtr resource);
 [DllImport("kernel32.dll")] static extern uint SizeofResource(IntPtr module,IntPtr resource);
 public static byte[] Read(string path,int id) {
  var module=LoadLibraryEx(path,IntPtr.Zero,0x22); if(module==IntPtr.Zero) throw new Exception("LoadLibraryEx failed");
  try { var resource=FindResource(module,new IntPtr(id),new IntPtr(10)); if(resource==IntPtr.Zero) throw new Exception("Resource missing"); int size=checked((int)SizeofResource(module,resource)); var bytes=new byte[size]; Marshal.Copy(LockResource(LoadResource(module,resource)),bytes,0,size); return bytes; }
  finally { FreeLibrary(module); }
 }
}
'@
function HashBytes([byte[]]$bytes){$sha=[Security.Cryptography.SHA256]::Create();try{[BitConverter]::ToString($sha.ComputeHash($bytes))}finally{$sha.Dispose()}}
foreach($entry in @(@($app,$engine),@($setup,$app))) {
    $embedded=[Win7ResourceReader]::Read($entry[0],101); $expected=[IO.File]::ReadAllBytes($entry[1]); if((HashBytes $embedded) -ne (HashBytes $expected)){throw "Embedded binary does not match: $($entry[0])"}
}
$rsa=[Security.Cryptography.RSACryptoServiceProvider]::new(); $rsa.PersistKeyInCsp=$false
try { $rsa.FromXmlString([IO.File]::ReadAllText((Join-Path $root 'assets\update-public-key.xml'))); if((HashBytes ([Win7ResourceReader]::Read($app,102))) -ne (HashBytes $rsa.ExportCspBlob($false))){throw 'Embedded update key differs from trusted publisher key.'} }
finally { $rsa.Dispose() }
foreach($path in @($app,$setup)) {
    $stream=[IO.File]::OpenRead($path); try {
        $reader=[IO.BinaryReader]::new($stream); $stream.Position=0x3c; $pe=$reader.ReadInt32(); $stream.Position=$pe
        if($reader.ReadUInt32() -ne 0x4550 -or $reader.ReadUInt16() -ne 0x8664){throw "Not an x64 PE: $path"}
        $stream.Position=$pe+24+48; if($reader.ReadUInt16() -ne 6 -or $reader.ReadUInt16() -ne 1){throw "Incorrect minimum subsystem version: $path"}
        $stream.Position=$pe+24+112+14*8; if($reader.ReadUInt32() -ne 0 -or $reader.ReadUInt32() -ne 0){throw "Unexpected CLR dependency: $path"}
    } finally { $stream.Dispose() }
    if([Diagnostics.FileVersionInfo]::GetVersionInfo($path).ProductVersion -ne $version){throw "Wrong version: $path"}
}
$p=Start-Process -FilePath $setup -ArgumentList '--verify-bundle' -WindowStyle Hidden -Wait -PassThru
if($p.ExitCode){throw 'Win7 setup self verification failed.'}
Write-Host 'PASS native x64 package, Win7 subsystem, no CLR, exact embedded engine/client and installer resource check'
