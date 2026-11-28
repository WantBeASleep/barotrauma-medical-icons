param(
    [Parameter(Mandatory=$true)][string]$GameRoot,
    [Parameter(Mandatory=$true)][string]$CurrentRefs,
    [Parameter(Mandatory=$true)][string]$ScratchPath
)
$ErrorActionPreference = 'Stop'
# Сборка проверяется на явно указанных текущих DLL, без изменения игры.
Add-Type -Path (Join-Path $GameRoot 'Microsoft.CodeAnalysis.dll')
Add-Type -Path (Join-Path $GameRoot 'Microsoft.CodeAnalysis.CSharp.dll')
Add-Type -Path (Join-Path $GameRoot 'Basic.Reference.Assemblies.Net80.dll')
$references = [System.Collections.Generic.List[Microsoft.CodeAnalysis.MetadataReference]]::new()
foreach ($reference in [Basic.Reference.Assemblies.Net80+References]::All) { $references.Add($reference) }
foreach ($file in @((Join-Path $CurrentRefs 'Barotrauma.dll'), (Join-Path $CurrentRefs 'BarotraumaCore.dll'), (Join-Path $GameRoot 'MonoGame.Framework.Windows.NetStandard.dll'), (Join-Path $GameRoot 'XNATypes.dll'))) {
    $references.Add([Microsoft.CodeAnalysis.MetadataReference]::CreateFromFile($file))
}
$source = Join-Path $PSScriptRoot '../ImageBackend.cs'
$tree = [Microsoft.CodeAnalysis.CSharp.CSharpSyntaxTree]::ParseText([IO.File]::ReadAllText($source))
$options = [Microsoft.CodeAnalysis.CSharp.CSharpCompilationOptions]::new([Microsoft.CodeAnalysis.OutputKind]::DynamicallyLinkedLibrary)
$compilation = [Microsoft.CodeAnalysis.CSharp.CSharpCompilation]::Create('MedicalIcons.Images.Tests', [Microsoft.CodeAnalysis.SyntaxTree[]]@($tree), $references, $options)
New-Item -ItemType Directory -Force -Path $ScratchPath | Out-Null
$assemblyPath = Join-Path $ScratchPath ('images-' + [Guid]::NewGuid().ToString('N') + '.dll')
$stream = [IO.File]::Create($assemblyPath)
try { $result = $compilation.Emit($stream) } finally { $stream.Dispose() }
if (-not $result.Success) { throw (($result.Diagnostics | ForEach-Object ToString | Select-Object -First 10) -join "`n") }
[void][Reflection.Assembly]::LoadFrom((Join-Path $GameRoot 'XNATypes.dll'))
[void][Reflection.Assembly]::LoadFrom((Join-Path $GameRoot 'MonoGame.Framework.Windows.NetStandard.dll'))
$assembly = [Reflection.Assembly]::LoadFrom($assemblyPath)
$type = $assembly.GetType('MedicalIcons.V21.Images.ImageBackend', $true)
$flags = [Reflection.BindingFlags]'NonPublic,Static'
$plan = Get-Content -Raw (Join-Path $PSScriptRoot 'plan.json') | ConvertFrom-Json
$plan.base_path = Join-Path $PSScriptRoot $plan.base_path
foreach ($operation in $plan.operations) { $operation.atlas_path = Join-Path $PSScriptRoot $operation.atlas_path }
$json = $plan | ConvertTo-Json -Depth 12 -Compress
$parsed = $type.GetMethod('Parse', $flags).Invoke($null, [object[]]@([string]$json))
$pixelType = $type.GetNestedType('Pixels', [Reflection.BindingFlags]::NonPublic)
$fixtures = Get-Content -Raw (Join-Path $PSScriptRoot 'pixels.json') | ConvertFrom-Json
function New-Pixels([int]$Width, [int]$Height, $Values) {
    $pixels = [Activator]::CreateInstance($pixelType, $true)
    $colors = [Microsoft.Xna.Framework.Color[]]::new($Values.Count)
    for ($index = 0; $index -lt $Values.Count; $index++) {
        $rgba = $Values[$index]
        $colors[$index] = [Microsoft.Xna.Framework.Color]::new([byte]$rgba[0], [byte]$rgba[1], [byte]$rgba[2], [byte]$rgba[3])
    }
    $pixelType.GetField('Width').SetValue($pixels, $Width)
    $pixelType.GetField('Height').SetValue($pixels, $Height)
    $pixelType.GetField('Data').SetValue($pixels, $colors)
    return $pixels
}
$destination = New-Pixels 4 2 $fixtures.base
$overlay = New-Pixels 3 2 $fixtures.overlay
$operations = $parsed.GetType().GetField('Operations').GetValue($parsed)
foreach ($operation in $operations) { [void]$type.GetMethod('Blend', $flags).Invoke($null, @($destination, $overlay, $operation)) }
$actual = $pixelType.GetField('Data').GetValue($destination)
for ($index = 0; $index -lt $actual.Length; $index++) {
    $rgba = @([int]$actual[$index].R, [int]$actual[$index].G, [int]$actual[$index].B, [int]$actual[$index].A)
    if (($rgba -join ',') -ne ($fixtures.expected[$index] -join ',')) { throw "Пиксель ${index}: $rgba" }
}
# Увеличение 4x2 до 12x6 должно копировать каждый RGBA пиксель блоком 3x3,
# установленный MonoGame GUI использует NonPremultiplied, поэтому сохраняем straight RGBA.
$resize = $type.GetMethod('ResizePreview', $flags)
if ($null -eq $resize) { throw 'Нет NN/straight RGBA kernel предпросмотра' }
$preview = $resize.Invoke($null, @($destination, [int]12, [int]6))
$previewPixels = $pixelType.GetField('Data').GetValue($preview)
for ($y = 0; $y -lt 6; $y++) {
    for ($x = 0; $x -lt 12; $x++) {
        $expectedPixel = $fixtures.expected[([int][Math]::Floor($y / 3) * 4 + [int][Math]::Floor($x / 3))]
        $alpha = [int]$expectedPixel[3]
        $expectedGpu = @([int]$expectedPixel[0], [int]$expectedPixel[1], [int]$expectedPixel[2], $alpha)
        $pixel = $previewPixels[$y * 12 + $x]
        $rgba = @([int]$pixel.R, [int]$pixel.G, [int]$pixel.B, [int]$pixel.A)
        if (($rgba -join ',') -ne ($expectedGpu -join ',')) { throw "NN/straight RGBA ${x},${y}: $rgba" }
    }
}
$fractional = $resize.Invoke($null, @($destination, [int]7, [int]3))
$fractionalPixels = $pixelType.GetField('Data').GetValue($fractional)
for ($y = 0; $y -lt 3; $y++) {
    for ($x = 0; $x -lt 7; $x++) {
        $expectedPixel = $fixtures.expected[([int][Math]::Floor($y * 2 / 3) * 4 + [int][Math]::Floor($x * 4 / 7))]
        $pixel = $fractionalPixels[$y * 7 + $x]
        if ((@([int]$pixel.R, [int]$pixel.G, [int]$pixel.B, [int]$pixel.A) -join ',') -ne ($expectedPixel -join ',')) { throw "Fractional NN ${x},${y}" }
    }
}
$fingerprint = $type.GetMethod('Fingerprint')
$first = $fingerprint.Invoke($null, [object[]]@([string]$json))
$equivalent = '{"operations":' + ($plan.operations | ConvertTo-Json -Depth 12 -Compress) + ',"base_path":' + ($plan.base_path | ConvertTo-Json -Compress) + '}'
if ($fingerprint.Invoke($null, [object[]]@([string]$equivalent)) -ne $first) { throw 'Порядок полей JSON меняет fingerprint' }
$emptyArray = '{"base_path":' + ($plan.base_path | ConvertTo-Json -Compress) + ',"operations":[]}'
$emptyObject = '{"base_path":' + ($plan.base_path | ConvertTo-Json -Compress) + ',"operations":{}}'
if ($fingerprint.Invoke($null, [object[]]@([string]$emptyArray)) -ne $fingerprint.Invoke($null, [object[]]@([string]$emptyObject))) { throw 'Пустые [] и {} различаются' }
# Изменяем байты по тому же пути: смена имени файла не участвует в этой проверке.
$changed = Join-Path $ScratchPath 'changed.png'
[IO.File]::WriteAllBytes($changed, [IO.File]::ReadAllBytes($plan.operations[0].atlas_path))
$plan.operations[0].atlas_path = $changed
$changedJson = $plan | ConvertTo-Json -Depth 12 -Compress
$beforeBytes = $fingerprint.Invoke($null, [object[]]@([string]$changedJson))
[IO.File]::WriteAllBytes($changed, [IO.File]::ReadAllBytes($changed) + [byte[]]@(0))
if ($fingerprint.Invoke($null, [object[]]@([string]$changedJson)) -eq $beforeBytes) { throw 'Изменение PNG не инвалидирует кэш' }
Write-Output 'PASS: current-ref compile; 8 RGBA pixels; source-over/order/negative/NN/clip; canonical hash; []/{}; PNG bytes invalidate; preview 72+21 NN/straight RGBA pixels.'
Write-Output "Сборка теста: $assemblyPath"
