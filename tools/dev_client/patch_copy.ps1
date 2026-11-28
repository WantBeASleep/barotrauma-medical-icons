param([Parameter(Mandatory=$true)][string]$GameRoot, [Parameter(Mandatory=$true)][string]$Runtime)
$ErrorActionPreference='Stop'
$source=Join-Path $GameRoot 'Barotrauma.dll'
$destination=Join-Path $Runtime 'Barotrauma.dll'
$runtimeFull=[IO.Path]::GetFullPath($Runtime).TrimEnd('\')+'\'
if (![IO.Path]::GetFullPath($destination).StartsWith($runtimeFull,[StringComparison]::OrdinalIgnoreCase) -or $source -eq $destination) { throw 'Разрешена только копия DLL внутри runtime.' }
if (!(Test-Path -LiteralPath (Join-Path $Runtime '.medical-icons-dev-runtime.json'))) { throw 'Отсутствует маркер среды.' }
if ((Get-FileHash -LiteralPath $source).Hash -ne (Get-FileHash -LiteralPath $destination).Hash) { throw 'Перед патчем копия DLL должна совпадать с оригиналом.' }
$before=(Get-FileHash -LiteralPath $source).Hash
Add-Type -Path (Join-Path $GameRoot 'Mono.Cecil.dll')
$resolver=[Mono.Cecil.DefaultAssemblyResolver]::new()
$resolver.AddSearchDirectory($GameRoot)
$resolver.AddSearchDirectory($Runtime)
$reader=[Mono.Cecil.ReaderParameters]::new()
$reader.AssemblyResolver=$resolver
$assembly=[Mono.Cecil.AssemblyDefinition]::ReadAssembly($destination,$reader)
try {
    $type=$assembly.MainModule.Types | Where-Object FullName -eq 'Barotrauma.SaveUtil'
    if (!$type.IsBeforeFieldInit) { throw 'Изменился контракт SaveUtil.beforefieldinit.' }
    $ctor=$type.Methods | Where-Object Name -eq '.cctor'
    $matches=@($ctor.Body.Instructions | Where-Object { $_.OpCode.Code -eq 'Call' -and $_.Operand.FullName -eq 'System.String System.Environment::GetFolderPath(System.Environment/SpecialFolder)' })
    if ($matches.Count -ne 1 -or $matches[0].Previous.OpCode.Code -ne 'Ldc_I4_S' -or $matches[0].Previous.Operand -ne 28) { throw 'Изменился уникальный IL-шаблон SaveUtil LocalApplicationData; патч отменён.' }
    $matches[0].Previous.OpCode=[Mono.Cecil.Cil.OpCodes]::Ldstr
    $matches[0].Previous.Operand=(Join-Path $Runtime 'Profile')
    $matches[0].OpCode=[Mono.Cecil.Cil.OpCodes]::Nop
    $matches[0].Operand=$null
    $assembly.Write($destination+'.patched')
} finally { $assembly.Dispose() }
[IO.File]::Move($destination+'.patched',$destination,$true)
if ((Get-FileHash -LiteralPath $source).Hash -ne $before) { throw 'Изменился исходный DLL.' }
@{originalSha256=$before;patchedSha256=(Get-FileHash -LiteralPath $destination).Hash;profile=(Join-Path $Runtime 'Profile');pattern='SaveUtil::.cctor Environment.GetFolderPath(LocalApplicationData)';count=1} | ConvertTo-Json | Set-Content -LiteralPath (Join-Path $Runtime 'save-isolation.json') -Encoding utf8
Write-Output 'Изоляция DefaultSaveFolder применена только к проверенной копии DLL.'
