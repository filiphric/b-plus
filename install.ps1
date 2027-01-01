<#
Install b-plus on Windows: browser automation and end-to-end tests over WebDriver BiDi.

  irm https://raw.githubusercontent.com/filiphric/b-plus/main/install.ps1 | iex

In a checkout, .\install.ps1 builds and installs that source.

  B_PLUS_HOME            where to install (default: ~\.b-plus)
  B_PLUS_VERSION         a release such as 0.1.0 (default: the latest)
  B_PLUS_ARCHIVE         a release archive to install, a file or a URL
  B_PLUS_NO_MODIFY_PATH  set to 1 to leave the PATH of your account alone
#>

# Everything is in functions, so a download cut short runs nothing. They throw and
# never exit, which would close the terminal of whoever pipes this into iex.
function Install-BPlus {
    param([string]$Checkout)
    Set-StrictMode -Version Latest
    $ErrorActionPreference = 'Stop'
    # The progress bar of Windows PowerShell makes downloads many times slower.
    $ProgressPreference = 'SilentlyContinue'
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    $bloodRelease = '0.0.30'
    $repo = if ($env:B_PLUS_REPO) { $env:B_PLUS_REPO } else { 'filiphric/b-plus' }
    $github = if ($env:B_PLUS_GITHUB) { $env:B_PLUS_GITHUB } else { 'https://github.com' }
    $root = if ($env:B_PLUS_HOME) { $env:B_PLUS_HOME } else { Join-Path $env:USERPROFILE '.b-plus' }
    $root = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($root)

    function Done([string]$step, [string]$detail) {
        Write-Host '  + ' -ForegroundColor Red -NoNewline
        Write-Host "$step  " -NoNewline
        Write-Host $detail -ForegroundColor DarkGray
    }
    function Missing([string]$what) {
        Write-Host '  - ' -ForegroundColor Red -NoNewline
        Write-Host $what
    }
    # A program that fails does not throw in PowerShell, and in 5.1 one that only
    # writes to stderr does.
    function Invoke-Tool([string]$failure, [string]$program, [string[]]$arguments) {
        $ErrorActionPreference = 'Continue'
        $output = & $program @arguments 2>&1 | ForEach-Object { "$_" }
        if ($LASTEXITCODE -ne 0) { throw "$failure`n`n$(($output | Select-Object -Last 20) -join "`n")" }
    }
    function Find-Program([string]$name, [string[]]$places) {
        $found = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if ($found) { return $found.Source }
        $places | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
    }

    if (-not [Environment]::Is64BitOperatingSystem -or $env:PROCESSOR_ARCHITECTURE -eq 'ARM64') {
        throw 'b-plus runs on x64 Windows. Blood, the language it is built in, has no other Windows compiler yet.'
    }
    Write-Host "`nInstalling b-plus`n"
    New-Item -ItemType Directory -Force $root | Out-Null
    # On the same drive as its destination, so that moving it is a rename.
    $stage = Join-Path $root ('.stage-' + [Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory $stage | Out-Null
    try {
        # Tests are Blood programs, so b-plus needs its compiler. On Windows Blood does
        # not fetch the release a project asks for, so b-plus keeps the one it needs.
        $blood = Join-Path $root 'blood\bin\blood.exe'
        $has = if (Test-Path $blood) { (& $blood --version) -join ' ' } else { '' }
        if ($has -match "\b$([regex]::Escape($bloodRelease))\b") {
            Done 'Blood compiler' 'already installed'
        } else {
            Write-Host '  Installing Blood...'
            $installer = Join-Path $stage 'blood-install.ps1'
            Invoke-WebRequest -UseBasicParsing https://blood-lang.org/install.ps1 -OutFile $installer
            Invoke-Tool 'Blood, which compiles your tests, did not install' 'powershell.exe' @(
                '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $installer,
                '-Version', $bloodRelease, '-InstallRoot', (Join-Path $root 'blood'), '-NoPathUpdate', '-SkipDoctor')
            Done 'Blood compiler' $bloodRelease
        }

        $clang = Find-Program 'clang.exe' @("$env:ProgramFiles\LLVM\bin\clang.exe")
        $git = Find-Program 'git.exe' @("$env:ProgramFiles\Git\cmd\git.exe")
        $vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
        $msvc = if (Test-Path $vswhere) {
            & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
        }

        $kits = "${env:ProgramFiles(x86)}\Windows Kits\10\Lib\*"
        $sdk = (Test-Path "$kits\um\x64\kernel32.lib") -and (Test-Path "$kits\ucrt\x64\ucrt.lib")
        $libraries = @(if (-not $msvc) { 'the MSVC tools' }; if (-not $sdk) { 'the Windows SDK' }) -join ' and '
        $needs = @(
            if (-not $clang) { 'LLVM: winget install LLVM.LLVM' }
            if ($libraries) { "${libraries}: winget install --exact --id Microsoft.VisualStudio.2022.BuildTools --source winget --override `"--wait --passive --norestart --nocache --add Microsoft.VisualStudio.Component.VC.Tools.x86.x64 --add Microsoft.VisualStudio.Component.Windows11SDK.26100`"" }
            if (-not $git) { 'git: winget install Git.Git' })

        # Lay out an installable tree in $tree from the source in $source.
        function Build-From([string]$source, [string]$tree) {
            if ($needs) { throw "Building b-plus from source needs`n  $($needs -join "`n  ")" }
            $sh = Join-Path (Split-Path (Split-Path $git)) 'bin\sh.exe'
            if (-not (Test-Path $sh)) { throw 'Building b-plus from source needs Git for Windows, for its sh' }
            Push-Location $source
            try {
                Write-Host '  Building b-plus...'
                Invoke-Tool 'the packages of b-plus did not download' $blood @('pkg', 'fetch')
                Invoke-Tool 'b-plus did not build' $blood @('build', 'bpcli.main', '-o', 'bin/b-plus.exe')
                Write-Host '  Building the test window...'
                Invoke-Tool 'the test runner window did not build' $blood @('build', 'viewer.main', '-o', 'bin/b-plus-ui.exe')
                Invoke-Tool 'b-plus could not be packaged' $sh @('scripts/package.sh', $tree.Replace('\', '/'))
            } finally { Pop-Location }
        }
        # Archives hold one directory. tar.exe is part of Windows since 2018.
        function Expand-Into([string]$archive, [string]$to) {
            New-Item -ItemType Directory -Force $to | Out-Null
            Invoke-Tool "cannot unpack $archive" "$env:SystemRoot\System32\tar.exe" @('-xf', $archive, '-C', $to, '--strip-components', '1')
        }

        $tree = Join-Path $stage 'tree'
        $archive = Join-Path $stage 'b-plus.zip'
        if ($env:B_PLUS_ARCHIVE) {
            if ($env:B_PLUS_ARCHIVE -match '^https?://') {
                Write-Host '  Downloading b-plus...'
                Invoke-WebRequest -UseBasicParsing $env:B_PLUS_ARCHIVE -OutFile $archive
            } else { Copy-Item $env:B_PLUS_ARCHIVE $archive }
            Expand-Into $archive $tree
        } elseif ($Checkout) {
            Build-From $Checkout $tree
        } else {
            $path = if ($env:B_PLUS_VERSION) { "download/v$env:B_PLUS_VERSION" } else { 'latest/download' }
            Write-Host '  Downloading b-plus...'
            $released = $true
            try { Invoke-WebRequest -UseBasicParsing "$github/$repo/releases/$path/b-plus-windows-x64.zip" -OutFile $archive } catch {
                $response = if ($_.Exception.PSObject.Properties['Response']) { $_.Exception.Response }
                if (-not $response -or [int]$response.StatusCode -ne 404) { throw }
                $released = $false
            }
            if ($released) { Expand-Into $archive $tree } else {
                if ($env:B_PLUS_VERSION) { throw "there is no b-plus $env:B_PLUS_VERSION for Windows" }
                # There is no release for Windows yet, so build it.
                Invoke-WebRequest -UseBasicParsing "$github/$repo/archive/refs/heads/main.zip" -OutFile $archive
                $source = Join-Path $stage 'source'
                Expand-Into $archive $source
                Build-From $source $tree
            }
        }
        if (-not (Test-Path "$tree\bin\b-plus.exe") -or -not (Test-Path "$tree\VERSION")) { throw 'this is not a b-plus release' }

        # Windows moves the folder of a program that runs, which would leave an old window
        # with new files. Such a program cannot be written to, and nothing has changed yet.
        foreach ($program in Get-ChildItem "$root\bin\*.exe" -ErrorAction SilentlyContinue) {
            try { [IO.File]::Open($program.FullName, 'Open', 'ReadWrite').Close() } catch { throw "b-plus is running. Close it, then install again. ($($_.Exception.Message))" }
        }
        # Move the old one aside first: when that fails, nothing has changed.
        $old = Join-Path $stage 'old'
        New-Item -ItemType Directory $old | Out-Null
        if (Test-Path "$root\bin") {
            try { Move-Item "$root\bin" $old } catch { throw "b-plus is running. Close it, then install again. ($($_.Exception.Message))" }
        }
        foreach ($entry in Get-ChildItem $tree) {
            $target = Join-Path $root $entry.Name
            if (Test-Path $target) { Move-Item $target $old }
            Move-Item $entry.FullName $target
        }
        $version = (Get-Content "$root\VERSION" -TotalCount 1).Trim()
        Done 'b-plus' $version
    } finally {
        Remove-Item -Recurse -Force $stage -ErrorAction SilentlyContinue
    }

    # The short name, unless another program has it already.
    $bin = Join-Path $root 'bin'
    $other = Get-Command bp -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
    $short = -not $other -or (Split-Path $other.Source) -eq $bin
    if ($short) {
        Set-Content -Encoding Ascii "$bin\bp.cmd" '@"%~dp0b-plus.exe" %*'
        # Git Bash does not look for .cmd files.
        [IO.File]::WriteAllText("$bin\bp", "#!/bin/sh`nexec `"`${0%/*}/b-plus.exe`" `"`$@`"`n")
    }

    if (($env:Path -split ';') -notcontains $bin) {
        $env:Path = "$bin;$env:Path"
        if ($env:B_PLUS_NO_MODIFY_PATH -eq '1') { Missing "Add $bin to your PATH" } else {
            # Through the registry, because SetEnvironmentVariable would write out
            # entries such as %USERPROFILE%.
            $key = [Microsoft.Win32.Registry]::CurrentUser.CreateSubKey('Environment')
            try {
                $path = [string]$key.GetValue('Path', '', 'DoNotExpandEnvironmentNames')
                if (($path -split ';') -notcontains $bin) {
                    $key.SetValue('Path', (@($bin, $path) | Where-Object { $_ }) -join ';', 'ExpandString')
                    # Setting any variable tells open programs that the environment changed.
                    [Environment]::SetEnvironmentVariable('B_PLUS_INSTALLED', $null, 'User')
                    Done 'Added to your PATH' $bin
                }
            } finally { $key.Close() }
        }
    }

    foreach ($need in $needs) { Missing "Tests need $need" }

    Write-Host "`n  In your project:`n"
    foreach ($hint in @(
            @('b-plus init', 'set up end-to-end tests'),
            @('b-plus test', 'run them (downloads Chrome the first time)'),
            @('b-plus test --ui', 'watch them step by step'),
            @('b-plus install --skills', 'teach your coding agent b-plus'))) {
        Write-Host ('    {0,-25} ' -f $hint[0]) -NoNewline
        Write-Host $hint[1] -ForegroundColor DarkGray
    }
    if ($short) { Write-Host "`n  bp is short for b-plus.`n" } else {
        Write-Host "`n  The short name bp is taken by $($other.Source), so only b-plus was added.`n"
    }
}

Install-BPlus -Checkout $(if ($PSScriptRoot -and (Test-Path "$PSScriptRoot\cli\main.blood")) { $PSScriptRoot } else { '' })
