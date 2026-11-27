$srcBase = "C:\src\flutter\packages\flutter_tools\templates\app\android.tmpl\app\src\main\res"
$dstBase = "c:\Users\Tauseef Yusufzai\Downloads\Bank Tracker\bank_tracker\android\app\src\main\res"

$densities = @('mipmap-mdpi', 'mipmap-hdpi', 'mipmap-xhdpi', 'mipmap-xxhdpi', 'mipmap-xxxhdpi')
foreach ($d in $densities) {
    $src = Join-Path $srcBase "$d\ic_launcher.png"
    $dst = Join-Path $dstBase "$d\ic_launcher.png"
    Copy-Item $src $dst -Force
    Write-Host "Restored: $dst from $src"
}
