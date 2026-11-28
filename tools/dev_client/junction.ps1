param([Parameter(Mandatory=$true)][string]$Source, [Parameter(Mandatory=$true)][string]$Destination)
$ErrorActionPreference='Stop'
# Пути передаются параметрами; имена каталогов не интерпретируются командной оболочкой.
New-Item -ItemType Junction -Path $Destination -Target $Source | Out-Null
