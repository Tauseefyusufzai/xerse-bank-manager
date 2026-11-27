Add-Type -AssemblyName System.Drawing

function Resize-Image($srcPath, $destPath, $width, $height) {
    $src = [System.Drawing.Image]::FromFile($srcPath)
    $bmp = New-Object System.Drawing.Bitmap($width, $height)
    $g = [System.Drawing.Graphics]::FromImage($bmp)
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $g.SmoothingMode = [System.Drawing.Drawing2D.SmoothingMode]::HighQuality
    $g.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
    $g.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
    $g.DrawImage($src, 0, 0, $width, $height)
    $g.Dispose()
    $src.Dispose()
    $bmp.Save($destPath, [System.Drawing.Imaging.ImageFormat]::Png)
    $bmp.Dispose()
    Write-Host "Generated: $destPath ($width x $height)"
}

$src = "c:\Users\Tauseef Yusufzai\Downloads\Bank Tracker\bank_tracker\assets\images\xerse_icon.png"
$resBase = "c:\Users\Tauseef Yusufzai\Downloads\Bank Tracker\bank_tracker\android\app\src\main\res"

Resize-Image $src "$resBase\mipmap-mdpi\ic_launcher.png" 48 48
Resize-Image $src "$resBase\mipmap-hdpi\ic_launcher.png" 72 72
Resize-Image $src "$resBase\mipmap-xhdpi\ic_launcher.png" 96 96
Resize-Image $src "$resBase\mipmap-xxhdpi\ic_launcher.png" 144 144
Resize-Image $src "$resBase\mipmap-xxxhdpi\ic_launcher.png" 192 192
Write-Host "All launcher icons successfully updated with Xerse branding!"
