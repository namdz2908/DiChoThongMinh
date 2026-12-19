[CmdletBinding()]
param(
    [string]$FlutterRoot,
    [string]$ChromeExecutable,
    [string[]]$TestPaths = @('test/features/fridge'),
    [string[]]$ExtraArgs = @()
)

$ErrorActionPreference = 'Stop'
$projectDirectory = Get-Item -LiteralPath (Split-Path -Parent $PSScriptRoot)
$projectPath = $projectDirectory.FullName
if ($projectDirectory.LinkType -eq 'Junction') {
    $projectPath = [string]$projectDirectory.Target
}

if (-not $FlutterRoot) { $FlutterRoot = $env:FLUTTER_ROOT }
if (-not $FlutterRoot) {
    $flutterCommand = Get-Command flutter -ErrorAction SilentlyContinue
    if ($flutterCommand) { $FlutterRoot = Split-Path -Parent (Split-Path -Parent $flutterCommand.Source) }
}
if (-not $FlutterRoot) {
    $userFlutter = Join-Path $env:USERPROFILE 'flutter'
    if (Test-Path -LiteralPath (Join-Path $userFlutter 'bin\flutter.bat')) { $FlutterRoot = $userFlutter }
}
if (-not $FlutterRoot) { throw 'Pass -FlutterRoot or add flutter to PATH.' }
$FlutterRoot = (Resolve-Path -LiteralPath $FlutterRoot).Path
$dart = Join-Path $FlutterRoot 'bin\cache\dart-sdk\bin\dart.exe'
$toolsRoot = Join-Path $FlutterRoot 'packages\flutter_tools'
$toolsConfig = Join-Path $toolsRoot '.dart_tool\package_config.json'
$platformSource = Join-Path $toolsRoot 'lib\src\test\flutter_web_platform.dart'
foreach ($requiredFile in @($dart, $toolsConfig, $platformSource)) {
    if (-not (Test-Path -LiteralPath $requiredFile)) { throw "Missing SDK file: $requiredFile" }
}
$projectConfigPath = Join-Path $projectPath '.dart_tool\package_config.json'
if (-not (Test-Path -LiteralPath $projectConfigPath)) { throw 'Run flutter pub get first.' }
$projectConfig = Get-Content -LiteralPath $projectConfigPath -Raw | ConvertFrom-Json
if (-not ($projectConfig.packages.name -contains 'test')) { throw 'Run flutter pub get: package:test is required for Chrome.' }

# Flutter 3.47.6 converts Shelf URL paths to Windows paths in two handlers.
# Use a project-local copy of flutter_tools; never mutate the installed SDK.
$source = [IO.File]::ReadAllText($platformSource)
$oldUrlPath = '_fileSystem.path.fromUri(request.url)'
$occurrences = [regex]::Matches($source, [regex]::Escape($oldUrlPath)).Count
if ($occurrences -ne 2) {
    throw 'SDK runner source has changed. Review this compatibility wrapper before using it with another Flutter version.'
}
$fixedSource = $source.Replace($oldUrlPath, 'request.url.path')
$oldSelector = 'window.testSelector = "$test";'
if (-not $fixedSource.Contains($oldSelector)) { throw 'Unexpected SDK test-selector template.' }
$fixedSource = $fixedSource.Replace($oldSelector, 'window.testSelector = ${json.encode(test)};')

$hashAlgorithm = [Security.Cryptography.SHA256]::Create()
try {
    $projectKey = ([BitConverter]::ToString($hashAlgorithm.ComputeHash([Text.Encoding]::UTF8.GetBytes($projectPath)))).Replace('-', '').Substring(0, 12).ToLowerInvariant()
    $sdkRevision = [IO.File]::ReadAllText((Join-Path $FlutterRoot 'bin\cache\flutter.version.json'))
    $patchKey = ([BitConverter]::ToString($hashAlgorithm.ComputeHash([Text.Encoding]::UTF8.GetBytes($fixedSource + $sdkRevision)))).Replace('-', '').Substring(0, 16).ToLowerInvariant()
} finally { $hashAlgorithm.Dispose() }

$workPath = Join-Path ([IO.Path]::GetTempPath()) "smart-grocery-chrome-$projectKey"
if ($workPath -match '[^\x00-\x7F]') { throw 'Use an ASCII TEMP directory for this Windows SDK.' }
if (Test-Path -LiteralPath $workPath) {
    $existing = Get-Item -LiteralPath $workPath
    if ($existing.LinkType -ne 'Junction' -or [string]$existing.Target -ne $projectPath) {
        throw "Refusing to use an existing path that is not the expected junction: $workPath"
    }
} else {
    New-Item -ItemType Junction -Path $workPath -Target $projectPath | Out-Null
}

$oldFlutterRoot = $env:FLUTTER_ROOT
$oldChrome = $env:CHROME_EXECUTABLE
$chromeExitCode = 1
Push-Location -LiteralPath $workPath
try {
    $env:FLUTTER_ROOT = $FlutterRoot
    if ($ChromeExecutable) { $env:CHROME_EXECUTABLE = $ChromeExecutable }
    $cache = Join-Path $workPath ".dart_tool\chrome_runner\$patchKey"
    $shadowTools = Join-Path $cache 'flutter_tools'
    $shadowConfig = Join-Path $cache 'package_config.json'
    $kernel = Join-Path $cache 'flutter_tools.dill'
    if (-not (Test-Path -LiteralPath $kernel)) {
        Write-Host 'Preparing the Windows Chrome test runner...'
        New-Item -ItemType Directory -Path $shadowTools -Force | Out-Null
        Copy-Item -LiteralPath (Join-Path $toolsRoot 'lib') -Destination $shadowTools -Recurse -Force
        $utf8 = New-Object Text.UTF8Encoding($false)
        [IO.File]::WriteAllText((Join-Path $shadowTools 'lib\src\test\flutter_web_platform.dart'), $fixedSource, $utf8)
        $config = Get-Content -LiteralPath $toolsConfig -Raw | ConvertFrom-Json
        $configUri = [Uri]::new($toolsConfig)
        foreach ($package in $config.packages) {
            $package.rootUri = [Uri]::new($configUri, [string]$package.rootUri).AbsoluteUri
            if ($package.name -eq 'flutter_tools') {
                $package.rootUri = [Uri]::new($shadowTools + [IO.Path]::DirectorySeparatorChar).AbsoluteUri
            }
        }
        [IO.File]::WriteAllText($shadowConfig, ($config | ConvertTo-Json -Depth 20), $utf8)
        & $dart compile kernel "--packages=$shadowConfig" "--output=$kernel" (Join-Path $toolsRoot 'bin\flutter_tools.dart')
        if ($LASTEXITCODE -ne 0) { throw 'Compiling the local Flutter test runner failed.' }
    }
    & $dart "--packages=$shadowConfig" $kernel test --platform chrome --no-pub --reporter expanded @ExtraArgs @TestPaths
    $chromeExitCode = $LASTEXITCODE
} finally {
    Pop-Location
    $env:FLUTTER_ROOT = $oldFlutterRoot
    $env:CHROME_EXECUTABLE = $oldChrome
    # Keep the verified cache junction: native-asset hooks can write to it after
    # the runner exits. Removing it early can leave an ordinary directory that
    # blocks the next run. This alias is reused only for this checkout.
}
exit $chromeExitCode
