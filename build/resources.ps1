param([string]$EnginePath)
$ErrorActionPreference = 'Stop'
$root = Split-Path $PSScriptRoot
& (Join-Path $PSScriptRoot 'version.ps1')
if (!$EnginePath) { $EnginePath = Join-Path $root 'build\native\LanTrans.Engine.dll' }
$compressedPath = Join-Path $root 'build\embedded-engine.gz'
$source = [IO.File]::OpenRead($EnginePath)
$output = [IO.File]::Create($compressedPath)
try {
    $compressed = [IO.Compression.GZipStream]::new($output, [IO.Compression.CompressionMode]::Compress, $true)
    try { $source.CopyTo($compressed) } finally { $compressed.Dispose() }
} finally { $source.Dispose(); $output.Dispose() }
@(
    "/resource:$root\assets\update-public-key.xml,LanTrans.UpdatePublicKey.xml"
    "/resource:$root\build\LanTrans.ico,LanTrans.Icon.ico"
    "/resource:$root\assets\Print.png,LanTrans.Print.png"
    "/resource:$root\assets\Folder.xaml,LanTrans.Folder.xaml"
    "/resource:$root\assets\File.xaml,LanTrans.File.xaml"
    "/resource:$root\assets\Image.xaml,LanTrans.Image.xaml"
    "/resource:$root\assets\FolderAdd.xaml,LanTrans.FolderAdd.xaml"
    "/resource:$root\assets\FileAdd.xaml,LanTrans.FileAdd.xaml"
    "/resource:$root\assets\ImageAdd.xaml,LanTrans.ImageAdd.xaml"
    "/resource:$root\assets\Settings.xaml,LanTrans.Settings.xaml"
    "/resource:$root\assets\Refresh.xaml,LanTrans.Refresh.xaml"
    "/resource:$root\assets\AddContact.xaml,LanTrans.AddContact.xaml"
    "/resource:$root\app\MainWindow.xaml,LanTrans.MainWindow.xaml"
    "/resource:$compressedPath,LanTrans.Engine.dll.gz"
    "/resource:$root\README.md,LanTrans.Documents.README.zh-CN.md"
    "/resource:$root\THIRD-PARTY-NOTICES.txt,LanTrans.Documents.THIRD-PARTY-NOTICES.txt"
    "/resource:$root\upstream\ipmsg-master\readme.txt,LanTrans.Documents.IPMSG-LICENSE.txt"
    "/resource:$root\docs\architecture.md,LanTrans.Documents.architecture.md"
)
