param([Parameter(Mandatory)][string]$SourcePath, [Parameter(Mandatory)][string]$OutputPath)
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
$source = [Drawing.Bitmap]::new([IO.Path]::GetFullPath($SourcePath))
try {
    $columns = [int[]]::new($source.Width)
    $rows = [int[]]::new($source.Height)
    for ($vertical = 0; $vertical -lt $source.Height; $vertical++) {
        for ($horizontal = 0; $horizontal -lt $source.Width; $horizontal++) {
            if ($source.GetPixel($horizontal, $vertical).A -ge 128) { $columns[$horizontal]++; $rows[$vertical]++ }
        }
    }
    $left = 0; $right = $source.Width - 1; $top = 0; $bottom = $source.Height - 1
    $columnMinimum = [Math]::Max(1, [int]($source.Height * 0.02))
    $rowMinimum = [Math]::Max(1, [int]($source.Width * 0.02))
    while ($left -lt $right -and $columns[$left] -lt $columnMinimum) { $left++ }
    while ($right -gt $left -and $columns[$right] -lt $columnMinimum) { $right-- }
    while ($top -lt $bottom -and $rows[$top] -lt $rowMinimum) { $top++ }
    while ($bottom -gt $top -and $rows[$bottom] -lt $rowMinimum) { $bottom-- }
    $side = [Math]::Max($right - $left + 1, $bottom - $top + 1)
    $originX = [Math]::Max(0, [Math]::Min($source.Width - $side, [int][Math]::Floor(($left + $right + 1 - $side) / 2)))
    $originY = [Math]::Max(0, [Math]::Min($source.Height - $side, [int][Math]::Floor(($top + $bottom + 1 - $side) / 2)))
    $rectangle = [Drawing.Rectangle]::new($originX, $originY, $side, $side)
    $cropped = $source.Clone($rectangle, [Drawing.Imaging.PixelFormat]::Format32bppArgb)
    try {
        for ($vertical = 0; $vertical -lt $side; $vertical++) {
            for ($horizontal = 0; $horizontal -lt $side; $horizontal++) {
                if ($cropped.GetPixel($horizontal, $vertical).ToArgb() -ne $source.GetPixel($originX + $horizontal, $originY + $vertical).ToArgb()) { throw 'Crop changed original pixel data.' }
            }
        }
        $cropped.Save([IO.Path]::GetFullPath($OutputPath), [Drawing.Imaging.ImageFormat]::Png)
    } finally { $cropped.Dispose() }
    Write-Host "PASS crop-only, original pixels preserved: x=$originX y=$originY side=$side; visible size=$($right-$left+1)x$($bottom-$top+1)"
} finally { $source.Dispose() }
