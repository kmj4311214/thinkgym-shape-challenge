Add-Type -AssemblyName System.Drawing
$projectPath = (Get-Location).Path
$manifest = Get-Content -LiteralPath (Join-Path $projectPath 'badges/source-manifest.local.json') -Raw | ConvertFrom-Json
$sheet = [System.Drawing.Bitmap]::new(960, 840)
$sheetGraphics = [System.Drawing.Graphics]::FromImage($sheet)
$sheetGraphics.Clear([System.Drawing.Color]::FromArgb(15,21,15))
$font = [System.Drawing.Font]::new('Arial',11)
$index = 0
foreach ($item in $manifest) {
 $source = [System.Drawing.Image]::FromFile($item.path)
 $bitmap = [System.Drawing.Bitmap]::new(512,512,[System.Drawing.Imaging.PixelFormat]::Format32bppArgb)
 $graphics = [System.Drawing.Graphics]::FromImage($bitmap)
 $graphics.CompositingMode = [System.Drawing.Drawing2D.CompositingMode]::SourceCopy
 $graphics.CompositingQuality = [System.Drawing.Drawing2D.CompositingQuality]::HighQuality
 $graphics.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
 $graphics.PixelOffsetMode = [System.Drawing.Drawing2D.PixelOffsetMode]::HighQuality
 $graphics.Clear([System.Drawing.Color]::Transparent)
 $graphics.DrawImage($source,0,0,512,512)
 $target = Join-Path $projectPath ('badges/v2/'+$item.id+'.png')
 $bitmap.Save($target,[System.Drawing.Imaging.ImageFormat]::Png)
 $web = [System.Drawing.Bitmap]::new(512,512)
 $webGraphics = [System.Drawing.Graphics]::FromImage($web)
 $webGraphics.Clear([System.Drawing.Color]::FromArgb(18,24,16))
 $webGraphics.DrawImage($bitmap,0,0,512,512)
 $encoder = [System.Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object MimeType -eq 'image/jpeg'
 $parameters = [System.Drawing.Imaging.EncoderParameters]::new(1)
 $parameters.Param[0] = [System.Drawing.Imaging.EncoderParameter]::new([System.Drawing.Imaging.Encoder]::Quality,[long]92)
 $web.Save((Join-Path $projectPath ('badges/v2/'+$item.id+'.jpg')),$encoder,$parameters)
 $parameters.Dispose(); $webGraphics.Dispose(); $web.Dispose()
 $x = ($index % 4)*240
 $y = [math]::Floor($index/4)*280
 $sheetGraphics.DrawImage($bitmap,[int]$x,[int]$y,240,240)
 $sheetGraphics.DrawString($item.id,$font,[System.Drawing.Brushes]::Wheat,[single]($x+15),[single]($y+248))
 $graphics.Dispose(); $bitmap.Dispose(); $source.Dispose()
 $index++
}
$sheet.Save((Join-Path $projectPath 'badges/review.local.png'),[System.Drawing.Imaging.ImageFormat]::Png)
$sheetGraphics.Dispose(); $sheet.Dispose(); $font.Dispose()
Write-Output ('Prepared '+$index+' transparent 512px badge assets')
