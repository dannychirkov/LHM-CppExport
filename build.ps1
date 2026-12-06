# Builds CPPdll (x64) against LibreHardwareMonitorLib 0.9.6 (PawnIO driver instead of WinRing0)
# without needing the .NET SDK, nuget.exe or the .NET Framework 4.7.2 developer pack:
#   * NuGet packages are downloaded directly from nuget.org
#   * .NET Framework 4.7.2 reference assemblies come from the Microsoft.NETFramework.ReferenceAssemblies package
#   * mscoree.lib (normally from the .NET Framework SDK) is generated from the system mscoree.dll
# Requires Visual Studio 2022 (or Build Tools) with "Desktop development with C++" and "C++/CLI support".
# Output: build\external\ - drop-in "external" folder for btop4win (CPPdll.dll/.lib, Exporter.dll and all dependencies).
# Windows PowerShell 5.1:  powershell -ExecutionPolicy Bypass -File build.ps1

$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$build = Join-Path $root 'build'
$pkgDir = Join-Path $build 'pkgs'
$outDir = Join-Path $build 'external'
$libDir = Join-Path $build 'lib'
foreach ($d in $pkgDir, $outDir, $libDir) { New-Item -ItemType Directory -Force $d | Out-Null }

# id, version, path of the .dll inside the package ('' = reference assemblies / nothing to copy)
$packages = @(
	@('LibreHardwareMonitorLib', '0.9.6', 'runtimes\win-x64\lib\net472\LibreHardwareMonitorLib.dll'),
	@('BlackSharp.Core', '1.0.7', 'lib\net472\BlackSharp.Core.dll'),
	@('DiskInfoToolkit', '1.1.2', 'lib\net472\DiskInfoToolkit.dll'),
	@('HidSharp', '2.6.4', 'lib\net35\HidSharp.dll'),
	@('RAMSPDToolkit-NDD', '1.4.2', 'lib\net472\RAMSPDToolkit-NDD.dll'),
	@('System.Buffers', '4.6.1', 'lib\net462\System.Buffers.dll'),
	@('System.CodeDom', '10.0.0', 'lib\net462\System.CodeDom.dll'),
	@('System.Memory', '4.6.3', 'lib\net462\System.Memory.dll'),
	@('System.Numerics.Vectors', '4.6.1', 'lib\net462\System.Numerics.Vectors.dll'),
	@('System.Runtime.CompilerServices.Unsafe', '6.1.2', 'lib\net462\System.Runtime.CompilerServices.Unsafe.dll'),
	@('System.Security.AccessControl', '6.0.0', 'lib\net461\System.Security.AccessControl.dll'),
	@('System.Security.Principal.Windows', '5.0.0', 'lib\net461\System.Security.Principal.Windows.dll'),
	@('System.Threading.AccessControl', '10.0.3', 'lib\net462\System.Threading.AccessControl.dll'),
	@('Microsoft.NETFramework.ReferenceAssemblies.net472', '1.0.3', '')
)

[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
Add-Type -AssemblyName System.IO.Compression.FileSystem
foreach ($p in $packages) {
	$id = $p[0].ToLower(); $ver = $p[1]
	$dest = Join-Path $pkgDir "$id.$ver"
	if (-not (Test-Path $dest)) {
		$nupkg = Join-Path $pkgDir "$id.$ver.nupkg"
		Write-Host "Downloading $($p[0]) $ver"
		Invoke-WebRequest -UseBasicParsing "https://api.nuget.org/v3-flatcontainer/$id/$ver/$id.$ver.nupkg" -OutFile $nupkg
		[IO.Compression.ZipFile]::ExtractToDirectory($nupkg, $dest)
		Remove-Item $nupkg
	}
	if ($p[2]) { Copy-Item (Join-Path $dest $p[2]) $outDir -Force }
}
$refDir = Join-Path $pkgDir 'microsoft.netframework.referenceassemblies.net472.1.0.3\build\.NETFramework\v4.7.2'
$tfRoot = Join-Path $pkgDir 'microsoft.netframework.referenceassemblies.net472.1.0.3\build'

# Visual Studio tools
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
$vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $vs) { throw 'Visual Studio with C++ tools not found' }
$msbuild = Join-Path $vs 'MSBuild\Current\Bin\MSBuild.exe'
$csc = Join-Path $vs 'MSBuild\Current\Bin\Roslyn\csc.exe'
$vcTools = Get-ChildItem (Join-Path $vs 'VC\Tools\MSVC') | Sort-Object Name | Select-Object -Last 1
$bin = Join-Path $vcTools.FullName 'bin\Hostx64\x64'

# Exporter.dll (C#, .NET Framework 4.7.2)
Write-Host 'Compiling Exporter.dll'
& $csc -nologo -noconfig -nostdlib -target:library -optimize -platform:anycpu "-out:$outDir\Exporter.dll" `
	"-r:$refDir\mscorlib.dll" "-r:$refDir\System.dll" "-r:$refDir\System.Core.dll" "-r:$refDir\Facades\netstandard.dll" `
	"-r:$outDir\LibreHardwareMonitorLib.dll" (Join-Path $root 'Exporter\Exporter.cs') (Join-Path $root 'Exporter\Properties\AssemblyInfo.cs')
if ($LASTEXITCODE) { throw 'csc failed' }

# mscoree.lib import library, generated from the system mscoree.dll
if (-not (Test-Path "$libDir\mscoree.lib")) {
	Write-Host 'Generating mscoree.lib'
	$exports = & "$bin\dumpbin.exe" -nologo -exports "$env:SystemRoot\System32\mscoree.dll"
	$names = @(); $inTable = $false
	foreach ($line in $exports) {
		if ($line -match 'ordinal\s+hint') { $inTable = $true; continue }
		if ($inTable -and $line -match 'Summary') { break }
		if ($inTable -and $line -match '^\s+\d+\s+[0-9A-Fa-f]+\s+[0-9A-Fa-f]+\s+(\S+)') { $names += $Matches[1] }
	}
	(@('LIBRARY mscoree.dll', 'EXPORTS') + ($names | ForEach-Object { "    $_" })) | Set-Content "$libDir\mscoree.def" -Encoding ASCII
	& "$bin\lib.exe" -nologo "-def:$libDir\mscoree.def" -machine:x64 "-out:$libDir\mscoree.lib" | Out-Null
	if ($LASTEXITCODE) { throw 'lib.exe failed' }
}

# CPPdll.dll (C++/CLI)
Write-Host 'Building CPPdll.dll'
& $msbuild (Join-Path $root 'CPPdll\CPPdll.vcxproj') /nologo /v:minimal /p:Configuration=Release /p:Platform=x64 `
	/p:TargetFrameworkVersion=v4.7.2 "/p:TargetFrameworkRootPath=$tfRoot" "/p:ExporterPath=$outDir\Exporter.dll" `
	"/p:ExtraLibDir=$libDir" "/p:OutDir=$build\x64\" "/p:IntDir=$build\obj\"
if ($LASTEXITCODE) { throw 'msbuild failed' }
Copy-Item "$build\x64\CPPdll.dll", "$build\x64\CPPdll.lib" $outDir -Force
Write-Host "Done: $outDir"
Get-ChildItem $outDir | Select-Object Name, Length | Format-Table -AutoSize
