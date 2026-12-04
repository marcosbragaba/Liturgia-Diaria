Add-Type -AssemblyName System.Drawing

$candidatos = Get-ChildItem -Path $PWD, "$env:USERPROFILE\Downloads" -Filter "*logo*.*" -ErrorAction SilentlyContinue |
    Where-Object { $_.Extension -match '\.(jpg|jpeg|png|webp)$' -and $_.Name -ne 'logo-paroquia-branca.png' }

$origem = $candidatos | Select-Object -First 1 -ExpandProperty FullName

if (-not $origem) {
    Write-Host "ERRO: Nao encontrei a imagem da logo na pasta do projeto nem em Downloads." -ForegroundColor Red
    Write-Host "Salve a imagem como Logo.jpg em C:\Projetos\Versiculo-do-Dia e rode novamente." -ForegroundColor Yellow
    exit 1
}

Write-Host "A usar imagem: $origem" -ForegroundColor Cyan

$bmp = New-Object System.Drawing.Bitmap($origem)
$saida = Join-Path $PWD "logo-paroquia-branca.png"
$outBmp = New-Object System.Drawing.Bitmap($bmp.Width, $bmp.Height, [System.Drawing.Imaging.PixelFormat]::Format32bppArgb)

for ($y = 0; $y -lt $bmp.Height; $y++) {
    for ($x = 0; $x -lt $bmp.Width; $x++) {
        $c = $bmp.GetPixel($x, $y)
        $lum = ($c.R + $c.G + $c.B) / 3.0
        if ($lum -lt 125) {
            $alpha = [int][Math]::Min(255, [Math]::Max(0, ((125.0 - $lum) / 95.0) * 255.0))
            $outBmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb($alpha, 255, 255, 255))
        } else {
            $outBmp.SetPixel($x, $y, [System.Drawing.Color]::FromArgb(0, 255, 255, 255))
        }
    }
}

$outBmp.Save($saida, [System.Drawing.Imaging.ImageFormat]::Png)
$bmp.Dispose()
$outBmp.Dispose()

$caminhoIndex = Join-Path $PWD "index.html"
$html = [System.IO.File]::ReadAllText($caminhoIndex, [System.Text.Encoding]::UTF8)

$html = [regex]::Replace($html, '<style id="ajuste-logo-data">[\s\S]*?</style>\s*', '')
$html = [regex]::Replace($html, '<div class="rodape-paroquia">[\s\S]*?</div>\s*', '')
$html = [regex]::Replace($html, '<img[^>]*src=["''][^"''"]*logo[^"''"]*["''][^>]*>', '<img class="logo-paroquia-rodape" src="logo-paroquia-branca.png" alt="Paroquia Sao Sebastiao - Seabra - BA" />')

$blocoRodape = '<div class="rodape-paroquia"><img class="logo-paroquia-rodape" src="logo-paroquia-branca.png" alt="Paroquia Sao Sebastiao - Seabra - BA" /></div>'
if ($html -notmatch 'logo-paroquia-branca\.png') {
    if ($html -match '</div>\s*</body>') {
        $html = [regex]::Replace($html, '</div>\s*</body>', "$blocoRodape`n</div>`n</body>", 1)
    } else {
        $html = $html -replace '</body>', "$blocoRodape`n</body>"
    }
}

$estiloExtra = @"
<style id="ajuste-logo-data">
  .rodape-paroquia {
    display: flex;
    justify-content: center;
    align-items: center;
    padding: 6px 0 2px;
  }
  .logo-paroquia-rodape {
    max-height: 44px;
    max-width: 180px;
    width: auto;
    height: auto;
    object-fit: contain;
    filter: drop-shadow(0 1px 4px rgba(0, 0, 0, 0.45));
  }
  [class*="data"], [id*="data"], .data-atual, .barra-data {
    transition: all 0.1s ease-out !important;
    animation-duration: 0.1s !important;
  }
</style>
"@

$html = $html -replace '</head>', ($estiloExtra + "`n</head>")
[System.IO.File]::WriteAllText($caminhoIndex, $html, [System.Text.UTF8Encoding]::new($false))
Write-Host "index.html e logo-paroquia-branca.png atualizados com sucesso." -ForegroundColor Green