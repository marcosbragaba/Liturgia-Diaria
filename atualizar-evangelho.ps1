Set-Location "C:\Projetos\Versiculo-do-Dia"

$url = "https://liturgia.cancaonova.com/pb/"
$resposta = Invoke-WebRequest -Uri $url -UseBasicParsing
$htmlBruto = $resposta.Content

$textoLimpo = [System.Net.WebUtility]::HtmlDecode($htmlBruto)
$textoLimpo = $textoLimpo -replace '<script[\s\S]*?</script>', '' `
                  -replace '<style[\s\S]*?</style>', '' `
                  -replace '<br\s*/?>', "`n" `
                  -replace '</(p|div|h1|h2|h3|h4|li|tr)>', "`n" `
                  -replace '<[^>]+>', ' '

$linhas = ($textoLimpo -split "`r?`n") | ForEach-Object { ($_ -replace '\s+', ' ').Trim() } | Where-Object { $_ -ne '' }
$textoCompleto = $linhas -join "`n"

$padraoInicio = '(Anúncio do Evangelho|Evangelho)\s*\([^\)]*\)'
$matchInicio = [regex]::Match($textoCompleto, $padraoInicio)

if ($matchInicio.Success) {
    $subtexto = $textoCompleto.Substring($matchInicio.Index)

    $marcadoresFim = @(
        'Aplicativo Liturgia Diária',
        'Reflexão',
        'Pedido de Oração',
        'Conferência Nacional dos Bispos do Brasil',
        'Ajude a Canção Nova',
        'Todos cancaonova\.com'
    )
    $regexFim = [string]::Join('|', $marcadoresFim)
    $matchFim = [regex]::Match($subtexto, $regexFim)

    $evangelhoTexto = if ($matchFim.Success) {
        $subtexto.Substring(0, $matchFim.Index).Trim()
    } else {
        $subtexto.Trim()
    }
} else {
    $evangelhoTexto = "Evangelho não encontrado automaticamente hoje."
}

$dataHoje = Get-Date -Format "yyyy-MM-dd"
$payload = @{
    data = $dataHoje
    atualizadoEm = (Get-Date -Format "dd/MM/yyyy HH:mm")
    evangelho = $evangelhoTexto
} | ConvertTo-Json -Depth 3

$utf8SemBom = [System.Text.UTF8Encoding]::new($false)
[System.IO.File]::WriteAllText("$PWD\evangelho.json", $payload, $utf8SemBom)

$pastaDatados = Join-Path $PWD "evangelhos"
if (-not (Test-Path $pastaDatados)) {
    New-Item -ItemType Directory -Path $pastaDatados | Out-Null
}
[System.IO.File]::WriteAllText((Join-Path $pastaDatados "$dataHoje.json"), $payload, $utf8SemBom)

git pull origin main --no-edit
git add atualizar-evangelho.ps1 evangelho.json evangelhos
$status = git status --porcelain
if ($status) {
    git commit -m "Adiciona atualizar-evangelho.ps1 e salva evangelho do dia"
    git push origin main
}