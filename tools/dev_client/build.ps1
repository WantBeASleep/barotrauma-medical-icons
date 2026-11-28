param([Parameter(Mandatory=$true)][string]$GameRoot, [Parameter(Mandatory=$true)][string]$Output)
$ErrorActionPreference='Stop'
# Компиляция net8 по установленным игровым Roslyn и reference assemblies; SDK не устанавливается.
Add-Type -Path (Join-Path $GameRoot 'Microsoft.CodeAnalysis.dll')
Add-Type -Path (Join-Path $GameRoot 'Microsoft.CodeAnalysis.CSharp.dll')
Add-Type -Path (Join-Path $GameRoot 'Basic.Reference.Assemblies.Net80.dll')
$trees=[System.Collections.Generic.List[Microsoft.CodeAnalysis.SyntaxTree]]::new()
$source=Join-Path $PSScriptRoot 'CSharp/DevStartupHook.cs'
$trees.Add([Microsoft.CodeAnalysis.CSharp.CSharpSyntaxTree]::ParseText([IO.File]::ReadAllText($source)))
$refs=[System.Collections.Generic.List[Microsoft.CodeAnalysis.MetadataReference]]::new()
foreach ($reference in [Basic.Reference.Assemblies.Net80+References]::All) { $refs.Add($reference) }
foreach ($filename in '0Harmony.dll','MonoGame.Framework.Windows.NetStandard.dll','XNATypes.dll') { $refs.Add([Microsoft.CodeAnalysis.MetadataReference]::CreateFromFile((Join-Path $GameRoot $filename))) }
$options=[Microsoft.CodeAnalysis.CSharp.CSharpCompilationOptions]::new([Microsoft.CodeAnalysis.OutputKind]::DynamicallyLinkedLibrary)
$compilation=[Microsoft.CodeAnalysis.CSharp.CSharpCompilation]::Create('MedicalIconsDevHook',$trees.ToArray(),$refs.ToArray(),$options)
$stream=[IO.File]::Create($Output+'.tmp')
try { $result=$compilation.Emit($stream,$null,$null,$null,$null,$null,[Threading.CancellationToken]::None) } finally { $stream.Dispose() }
$errors=@($result.Diagnostics | Where-Object Severity -eq Error)
if (!$result.Success) { $errors | ForEach-Object { Write-Output $_.ToString() }; exit 1 }
[IO.File]::Move($Output+'.tmp',$Output,$true)
Write-Output "Собран startup hook net8: $Output"
