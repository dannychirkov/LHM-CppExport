# LHM-CppExport

> **About this fork: LibreHardwareMonitor 0.9.6 (PawnIO instead of WinRing0)**
>
> The upstream DLLs are built against LibreHardwareMonitorLib 0.9.4. That version drops the WinRing0 kernel driver (CVE-2020-14979) next to the executable, and Microsoft Defender blocks it as `VulnerableDriver:WinNT/Winring0`. This fork updates to **LibreHardwareMonitorLib 0.9.6**, which uses the signed [PawnIO](https://pawnio.eu) driver instead.
>
> * Install PawnIO for CPU temperature, clock and motherboard sensors (they need admin rights). GPU sensors work without PawnIO and without admin rights.
> * `build.ps1` builds everything (tested): `powershell -ExecutionPolicy Bypass -File build.ps1`. It needs only Visual Studio 2022 or Build Tools with C++ and **C++/CLI support**. No .NET SDK, nuget.exe or .NET Framework developer pack is needed: the script downloads the NuGet packages and reference assemblies itself and generates `mscoree.lib` from the system `mscoree.dll`. The result is `build\external\`, a drop-in `external` folder for btop4win.
> * The Visual Studio solution has been updated to the new packages too, but only `build.ps1` was tested.
> * Used by the multi-GPU btop4win fork: https://github.com/dannychirkov/btop4win


* Exporter - C# Library that exposes functions that returns information as C# string's from [LibreHardwareMonitor](https://github.com/LibreHardwareMonitor/LibreHardwareMonitor)

* CPPdll - Managed C++ Library that exposes functions from Exporter and returns information as std::string's

* CppTest - Unmanaged C++ program that prints the returned strings from the functions in CPPdll to console

## To Create release DLL's and .lib

* LibreHardwareMonitor and other dependencies should be automatically installed with NuGet

1. Open solution with Visual Studio 2022

2. Set Release - x64

3. Build CPPdll

* For building btop4win LHM version, copy all ".dll" and ".lib" from "x64\Release" to "external" folder in top-level of [btop4win](https://github.com/aristocratos/btop4win).