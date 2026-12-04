# core.ps1 - 本地 AI 环境检查/部署核心（无交互，供 GUI 与命令行调用）
$ErrorActionPreference = 'Stop'
$script:NL = [Environment]::NewLine
# 所有 AI 数据都放 D 盘，绝不落 C 盘
$script:BaseDir = 'D:\AI'
if (-not (Test-Path 'D:\')) {
  if (Test-Path 'E:\') { $script:BaseDir = 'E:\AI' } else { $script:BaseDir = (Join-Path $env:ProgramData 'AI') }
}
$script:ModelsDir = Join-Path $script:BaseDir 'models'
$script:OllamaDir = Join-Path $script:BaseDir 'ollama'
$script:WorkDir = Join-Path $script:BaseDir 'workplace'
$script:StackDir = Join-Path $script:BaseDir 'ai-oneclick'
$script:LogDir = Join-Path $script:BaseDir 'logs'
$script:Net = 'ai-net'
$script:LogSink = $null
$script:CoreRoot = if ($PSScriptRoot) { $PSScriptRoot } else { (Get-Location).Path }
$script:TargetModels = @('deepseek-r1:7b', 'qwen3.5:7b')
$script:TargetImages = @('ollama/ollama:latest', 'searxng/searxng:latest', 'ghcr.io/open-webui/open-webui:main', 'ghcr.io/open-webui/open-terminal:latest')

function Set-LogSink { param($Sink) $script:LogSink = $Sink }
function Log {
  param([string]$Message, [string]$Level = 'info')
  if ($script:LogSink) { & $script:LogSink $Message $Level } else { Write-Host $Message }
}
function Has($c) { return [bool](Get-Command $c -ErrorAction SilentlyContinue) }

function Exec-Code {
  param([string]$File, [string[]]$ArgList)
  $old = $ErrorActionPreference
  $ErrorActionPreference = 'SilentlyContinue'
  & $File @ArgList *> $null
  $code = $LASTEXITCODE
  $ErrorActionPreference = $old
  return $code
}

function DockerEngineUp {
  if (-not (Has 'docker')) { return $false }
  return ((Exec-Code 'docker' @('info')) -eq 0)
}
function Have-Image {
  param([string]$Name)
  if (-not (Has 'docker')) { return $false }
  return ((Exec-Code 'docker' @('image','inspect',$Name)) -eq 0)
}
function Get-OllamaExe {
  $cands = @(
    (Join-Path $env:LOCALAPPDATA 'Programs\Ollama\ollama.exe'),
    'C:\Program Files\Ollama\ollama.exe'
  )
  foreach ($p in $cands) { if (Test-Path $p) { return $p } }
  if (Has 'ollama') { return (Get-Command ollama).Source }
  return $null
}
function Get-OllamaModels {
  param([string]$Exe)
  if (-not $Exe) { return @() }
  $old = $ErrorActionPreference
  $ErrorActionPreference = 'SilentlyContinue'
  $out = & $Exe list 2>$null | Out-String
  $ErrorActionPreference = $old
  $names = @()
  foreach ($line in ($out -split $script:NL)) {
    if ($line -match '^(\S+)\s{2,}') { $names += $Matches[1] }
  }
  return $names
}
function Ensure-AiDirs {
  foreach ($d in @($script:BaseDir, $script:WorkDir, $script:StackDir, $script:LogDir, $script:OllamaDir)) {
    if (-not (Test-Path $d)) { New-Item -ItemType Directory -Force -Path $d | Out-Null }
  }
}
function Move-LegacyStack {
  $legacy = Join-Path $env:ProgramData 'ai-oneclick'
  $target = Join-Path $script:StackDir 'docker-compose.yml'
  if ((Test-Path $legacy) -and -not (Test-Path $target) -and ((Resolve-Path $legacy).Path -ne (Resolve-Path $script:StackDir).Path)) {
    New-Item -ItemType Directory -Force -Path $script:StackDir | Out-Null
    Copy-Item (Join-Path $legacy '*') $script:StackDir -Recurse -Force -ErrorAction SilentlyContinue
    Remove-Item $legacy -Recurse -Force -ErrorAction SilentlyContinue
    Log ('  已把旧的 C 盘配置迁移到 ' + $script:StackDir) 'ok'
  }
}
function Get-AiContainers {
  if (-not (DockerEngineUp)) { return @() }
  $old = $ErrorActionPreference
  $ErrorActionPreference = 'SilentlyContinue'
  $raw = (& docker ps -a --format '{{.Names}}' 2>$null | Out-String)
  $ErrorActionPreference = $old
  $found = @()
  foreach ($line in ($raw -split $script:NL)) {
    $n = $line.Trim()
    if ($n -in @('ollama','searxng','open-webui','open-terminal')) { $found += $n }
  }
  return $found
}
function New-Row {
  param($Name, $Detail, $State)
  return [pscustomobject]@{ Name = $Name; Detail = $Detail; State = $State }
}

function Get-EnvReport {
  $rows = @()
  $engineUp = DockerEngineUp
  $rows += (New-Row 'AI 根目录' $script:BaseDir $(if (Test-Path $script:BaseDir) { 'ok' } else { 'warn' }))
  $rows += (New-Row '模型目录' $script:OllamaDir $(if (Test-Path $script:OllamaDir) { 'ok' } else { 'warn' }))
  $rows += (New-Row '工作目录' $script:WorkDir $(if (Test-Path $script:WorkDir) { 'ok' } else { 'warn' }))
  if ($engineUp) { $rows += (New-Row 'Docker 引擎' '运行中' 'ok') }
  elseif (Has 'docker') { $rows += (New-Row 'Docker 引擎' '已安装未运行' 'warn') }
  else { $rows += (New-Row 'Docker Desktop' '未安装' 'miss') }

  $netOk = $false
  if ($engineUp) { $netOk = ((Exec-Code 'docker' @('network','inspect',$script:Net)) -eq 0) }
  if ($netOk) { $rows += (New-Row ('网络 ' + $script:Net) '已存在' 'ok') }
  else { $rows += (New-Row ('网络 ' + $script:Net) '将自动创建' 'warn') }

  $liveContainers = Get-AiContainers
  $ollamaUp = ($liveContainers -contains 'ollama')
  if ($ollamaUp) { $rows += (New-Row 'Ollama 容器' '运行中' 'ok') }
  else { $rows += (New-Row 'Ollama 容器' '未运行' 'warn') }
  if (Get-Process ollama -ErrorAction SilentlyContinue) { $rows += (New-Row '宿主机 Ollama' '仍在跑（会占用 11434）' 'warn') }
  $models = @()
  if ($ollamaUp) {
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'SilentlyContinue'
    $rawList = (& docker exec ollama ollama list 2>$null | Out-String)
    $ErrorActionPreference = $old
    foreach ($line in ($rawList -split $script:NL)) { if ($line -match '^(\S+)\s{2,}') { $models += $Matches[1] } }
  }
  foreach ($m in $script:TargetModels) {
    if ($models -contains $m) { $rows += (New-Row ('模型 ' + $m) '已存在' 'ok') }
    else { $rows += (New-Row ('模型 ' + $m) '缺失' 'warn') }
  }

  foreach ($i in $script:TargetImages) {
    if ($engineUp -and (Have-Image $i)) { $rows += (New-Row ('镜像 ' + $i) '已存在' 'ok') }
    else { $rows += (New-Row ('镜像 ' + $i) '缺失' 'warn') }
  }

  $aiContainers = Get-AiContainers
  if ($aiContainers.Count -gt 0) { $rows += (New-Row '已有容器' ($aiContainers -join ', ') 'ok') }

  $composePath = Join-Path $script:StackDir 'docker-compose.yml'
  if (Test-Path $composePath) { $rows += (New-Row '容器配置' '已生成' 'ok') }
  else { $rows += (New-Row '容器配置' '将自动生成' 'warn') }

  $ocCfg = Join-Path $env:USERPROFILE '.openclaw\openclaw.json'
  if (Test-Path $ocCfg) {
    $rows += (New-Row 'OpenClaw' '已安装' 'ok')
    $oc = $null
    try { $oc = Get-Content $ocCfg -Raw -Encoding UTF8 | ConvertFrom-Json } catch {}
    $ds = $null; $ol = $null; $mode = $null
    if ($oc) {
      if ($oc.models -and $oc.models.providers) { $ds = $oc.models.providers.deepseek; $ol = $oc.models.providers.ollama }
      if ($oc.tools -and $oc.tools.exec) { $mode = $oc.tools.exec.mode }
    }
    if ($ds -and $ds.apiKey) { $rows += (New-Row '  DeepSeek' '已配置' 'ok') } else { $rows += (New-Row '  DeepSeek' '未配置' 'warn') }
    if ($ol -and $ol.baseUrl) { $rows += (New-Row '  本地 Ollama' '已接入' 'ok') } else { $rows += (New-Row '  本地 Ollama' '未接入' 'warn') }
    if ($mode) { $rows += (New-Row '  执行权限' ([string]$mode) 'ok') } else { $rows += (New-Row '  执行权限' '未设置' 'warn') }
  } else {
    $rows += (New-Row 'OpenClaw' '未初始化' 'warn')
  }

  $pluginTxt = ''
  if (Has 'openclaw') {
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'SilentlyContinue'
    $pluginTxt = (& openclaw plugins list 2>&1 | Out-String)
    $ErrorActionPreference = $old
  }
  if ($pluginTxt -match 'openclaw-weixin') { $rows += (New-Row '  微信插件' '已安装' 'ok') }
  else { $rows += (New-Row '  微信插件' '未安装' 'warn') }

  return $rows
}

function Install-DockerDesktop {
  Log '未检测到 Docker，开始安装（只需一次，约 500MB）' 'warn'
  if (Has 'winget') {
    & winget install -e --id Docker.DockerDesktop --accept-package-agreements --accept-source-agreements --silent | Out-Host
  } else {
    $url = 'https://desktop.docker.com/win/main/amd64/Docker%20Desktop%20Installer.exe'
    $out = Join-Path $env:TEMP 'DockerDesktopInstaller.exe'
    Invoke-WebRequest -Uri $url -OutFile $out -TimeoutSec 1800
    Start-Process -FilePath $out -ArgumentList 'install','--quiet','--accept-license' -Wait
    Remove-Item $out -Force -ErrorAction SilentlyContinue
  }
}

function Start-DockerDesktop {
  $dd = 'C:\Program Files\Docker\Docker\Docker Desktop.exe'
  if (Test-Path $dd) {
    if (-not (Get-Process 'Docker Desktop' -ErrorAction SilentlyContinue)) { Start-Process $dd }
    return $true
  }
  return $false
}

function Wait-DockerEngine {
  param([int]$Seconds = 180)
  $waited = 0
  while ($waited -lt $Seconds) {
    if (DockerEngineUp) { return $true }
    Start-Sleep -Seconds 5
    $waited += 5
    if ($waited % 30 -eq 0) { Log ('  等待 Docker 引擎启动... ' + $waited + 's') 'muted' }
  }
  return (DockerEngineUp)
}

function Install-Ollama {
  Log '未检测到 Ollama，开始安装（只需一次）' 'warn'
  $url = 'https://ollama.com/download/OllamaSetup.exe'
  $out = Join-Path $env:TEMP 'OllamaSetup.exe'
  Invoke-WebRequest -Uri $url -OutFile $out -TimeoutSec 1800
  Start-Process -FilePath $out -ArgumentList '/VERYSILENT','/NORESTART' -Wait
  if (-not (Get-OllamaExe)) { Start-Process -FilePath $out -ArgumentList '/S' -Wait }
  Remove-Item $out -Force -ErrorAction SilentlyContinue
}

function Set-OllamaAutoStart {
  param([string]$Exe)
  $user = "$env:USERDOMAIN\$env:USERNAME"
  New-Item -ItemType Directory -Force -Path $script:StackDir | Out-Null
  $vbs = Join-Path $script:StackDir 'ollama-hidden.vbs'
  $q = [char]34
  # 每次都用正确语法重写：老版本曾写出 sh.Run "exe" serve,... 导致 800A0401
  $lines = @(
    "' 隐藏窗口启动 ollama serve",
    'Set sh = CreateObject("WScript.Shell")',
    ('sh.Run Chr(34) & "' + $Exe + '" & Chr(34) & " serve", 0, False')
  )
  Set-Content -LiteralPath $vbs -Value ($lines -join $script:NL) -Encoding ASCII

  $existing = Get-ScheduledTask -TaskName 'Ollama Hidden' -ErrorAction SilentlyContinue
  if ($existing) {
    $arg = ($existing.Actions | Select-Object -First 1).Arguments
    if ($arg -and $arg -notlike ('*' + $vbs + '*')) {
      $act = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument ($q + $vbs + $q) -WorkingDirectory $script:StackDir
      try {
        Set-ScheduledTask -TaskName 'Ollama Hidden' -Action $act -ErrorAction Stop | Out-Null
        Log '  开机自启任务原先指向旧路径，已改到 D 盘' 'ok'
      } catch {
        Log '  开机自启任务还指着旧路径，但当前权限改不了（请以管理员运行一次）' 'warn'
      }
    } else {
      Log '  开机自启任务已存在，VBS 已校正' 'muted'
    }
    return
  }

  $action = New-ScheduledTaskAction -Execute 'wscript.exe' -Argument ($q + $vbs + $q) -WorkingDirectory $script:StackDir
  $trigger = New-ScheduledTaskTrigger -AtLogOn -User $user
  $settings = New-ScheduledTaskSettingsSet -AllowStartIfOnBatteries -DontStopIfGoingOnBatteries -ExecutionTimeLimit ([TimeSpan]::Zero) -MultipleInstances IgnoreNew
  $pr = New-ScheduledTaskPrincipal -UserId $user -LogonType Interactive -RunLevel Highest
  Register-ScheduledTask -TaskName 'Ollama Hidden' -Action $action -Trigger $trigger -Settings $settings -Principal $pr -Force | Out-Null
  Log '  已创建隐藏式开机自启（Ollama Hidden）' 'ok'
}

function Update-OpenClawConfig {
  param([string]$DeepSeekKey = '', [switch]$ForceConfig)
  $cfgPath = Join-Path $env:USERPROFILE '.openclaw\openclaw.json'
  if (-not (Test-Path $cfgPath)) {
    Log '  未找到 openclaw.json，请先运行一次 openclaw 完成初始化' 'warn'
    return
  }
  $cfg = $null
  try { $cfg = Get-Content $cfgPath -Raw -Encoding UTF8 | ConvertFrom-Json } catch { Log ('  openclaw.json 解析失败: ' + $_.Exception.Message) 'err'; return }
  if (-not $cfg.models) { $cfg | Add-Member -NotePropertyName models -NotePropertyValue ([pscustomobject]@{}) -Force }
  if (-not $cfg.models.providers) { $cfg.models | Add-Member -NotePropertyName providers -NotePropertyValue ([pscustomobject]@{}) -Force }

  $changed = $false

  if (-not $cfg.agents) { $cfg | Add-Member -NotePropertyName agents -NotePropertyValue ([pscustomobject]@{}) -Force }
  if (-not $cfg.agents.defaults) { $cfg.agents | Add-Member -NotePropertyName defaults -NotePropertyValue ([pscustomobject]@{}) -Force }
  $ws = $cfg.agents.defaults.workspace
  if (-not $ws -or $ForceConfig) {
    $cfg.agents.defaults | Add-Member -NotePropertyName workspace -NotePropertyValue $script:WorkDir -Force
    Log ('  AI 工作目录设为 ' + $script:WorkDir) 'ok'
    $changed = $true
  } elseif ($ws -ne $script:WorkDir) {
    Log ('  工作目录当前是 ' + $ws + '（未改动）') 'muted'
  } else { Log ('  工作目录已是 ' + $script:WorkDir + '，跳过') 'muted' }

  $ds = $cfg.models.providers.deepseek
  $keyToUse = $DeepSeekKey
  if ((-not $ds -or -not $ds.apiKey -or $ForceConfig) -and $keyToUse) {
    $obj = [pscustomobject]@{ baseUrl = 'https://api.deepseek.com/'; api = 'openai-completions'; apiKey = $keyToUse }
    $cfg.models.providers | Add-Member -NotePropertyName deepseek -NotePropertyValue $obj -Force
    Log '  已写入你填写的 DeepSeek Key' 'ok'
    $changed = $true
  } elseif ($ds -and $ds.apiKey) { Log '  DeepSeek 已配置，跳过' 'muted' }
  else { Log '  没填 DeepSeek Key，跳过 DeepSeek（只用本地 Ollama 也能用）' 'warn' }

  $ol = $cfg.models.providers.ollama
  if (-not $ol -or -not $ol.baseUrl -or $ForceConfig) {
    $obj = [pscustomobject]@{ baseUrl = 'http://127.0.0.1:11434'; api = 'ollama'; apiKey = 'ollama-local' }
    $cfg.models.providers | Add-Member -NotePropertyName ollama -NotePropertyValue $obj -Force
    Log '  已接入本地 Ollama（127.0.0.1:11434）' 'ok'
    $changed = $true
  } else { Log '  本地 Ollama 已接入，跳过' 'muted' }

  $mode = $null
  if ($cfg.tools -and $cfg.tools.exec) { $mode = $cfg.tools.exec.mode }
  if (-not $mode -or $ForceConfig) {
    if (-not $cfg.tools) { $cfg | Add-Member -NotePropertyName tools -NotePropertyValue ([pscustomobject]@{}) -Force }
    if (-not $cfg.tools.exec) { $cfg.tools | Add-Member -NotePropertyName exec -NotePropertyValue ([pscustomobject]@{}) -Force }
    $cfg.tools.exec | Add-Member -NotePropertyName mode -NotePropertyValue 'ask' -Force
    Log '  执行权限设为 ask（每次执行前询问）' 'ok'
    $changed = $true
  } else { Log ('  执行权限已是 ' + $mode + '，跳过') 'muted' }

  if ($changed) {
    Copy-Item $cfgPath ($cfgPath + '.ai-oneclick.bak') -Force
    $cfg | ConvertTo-Json -Depth 100 | Set-Content -LiteralPath $cfgPath -Encoding UTF8
    Log '  openclaw.json 已更新（旧配置已备份）' 'ok'
  } else { Log '  OpenClaw 配置完整，无需改动' 'muted' }
}

function Clear-TempArtifacts {
  foreach ($n in @('OllamaSetup.exe', 'DockerDesktopInstaller.exe')) {
    $p = Join-Path $env:TEMP $n
    if (Test-Path $p) { Remove-Item $p -Force -ErrorAction SilentlyContinue; Log ('  已清理安装包缓存: ' + $n) 'muted' }
  }
  if (Test-Path $script:LogDir) {
    $cut = (Get-Date).AddDays(-14)
    Get-ChildItem $script:LogDir -File -ErrorAction SilentlyContinue | Where-Object { $_.LastWriteTime -lt $cut } | Remove-Item -Force -ErrorAction SilentlyContinue
  }
}

function Invoke-Deploy {
  param(
    [switch]$AllowModelPull,
    [switch]$AllowImagePull,
    [switch]$ForceConfig,
    [switch]$InstallWeChat,
    [string]$DeepSeekKey = ''
  )
  $principal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
  if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Log '当前不是管理员权限，安装类步骤可能失败（请用「以管理员身份运行」）' 'warn'
  }

  Log '开始：已安装的一律跳过，不做任何未确认的下载' 'head'
  Ensure-AiDirs
  Move-LegacyStack
  Log ('数据目录：' + $script:BaseDir + '（模型 ' + $script:ModelsDir + '，工作区 ' + $script:WorkDir + '）') 'ok'

  # 1 Docker
  if (DockerEngineUp) { Log '[1/6] Docker 引擎：运行中，跳过' 'ok' }
  else {
    if (-not (Has 'docker')) { Install-DockerDesktop }
    else { Log '[1/6] Docker 已安装但未运行，尝试启动' 'warn' }
    if (-not (Start-DockerDesktop)) { Log '[1/6] 未找到 Docker Desktop 可执行文件' 'warn' }
    $wslOk = $false
    if (Has 'wsl') { $wslOk = ((Exec-Code 'wsl' @('--status')) -eq 0) }
    if (-not $wslOk) { Log '  提示：WSL 可能没装好，Docker 起不来就先运行 wsl --install 再重启' 'muted' }
    if (-not (Wait-DockerEngine -Seconds 180)) { Log 'Docker 引擎未就绪，安装中止（启动 Docker Desktop 或重启后重试）' 'err'; return $false }
    Log '[1/6] Docker 引擎就绪' 'ok'
  }

  # 2 网络
  if ((Exec-Code 'docker' @('network','inspect',$script:Net)) -ne 0) {
    & docker network create $script:Net | Out-Host
    Log ('[2/6] 已创建网络 ' + $script:Net) 'ok'
  } else { Log ('[2/6] 网络 ' + $script:Net + ' 已存在，跳过') 'ok' }

  # 3 Ollama（容器化）
  Log '[3/6] Ollama 容器模式' 'head'
  $hostOllama = Get-Process ollama -ErrorAction SilentlyContinue
  if ($hostOllama) {
    $hostOllama | Stop-Process -Force -ErrorAction SilentlyContinue
    Log '  已停止宿主机上的 Ollama（把 11434 让给容器）' 'ok'
  } else { Log '  宿主机没有 Ollama 进程，跳过' 'muted' }
  foreach ($taskName in @('Ollama Hidden','Ollama Serve')) {
    $tk = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue
    if ($tk -and $tk.State -ne 'Disabled') {
      try { Disable-ScheduledTask -TaskName $taskName -ErrorAction Stop | Out-Null; Log ('  已禁用宿主机自启任务：' + $taskName) 'ok' }
      catch { Log ('  自启任务 ' + $taskName + ' 禁用失败（权限不足）') 'warn' }
    }
  }
  if ([Environment]::GetEnvironmentVariable('OLLAMA_MODELS','User')) {
    [Environment]::SetEnvironmentVariable('OLLAMA_MODELS',$null,'User')
    Log '  已清除宿主机 OLLAMA_MODELS（容器改用挂载目录）' 'muted'
  }
  if (-not (Test-Path $script:OllamaDir)) { New-Item -ItemType Directory -Force -Path $script:OllamaDir | Out-Null }
  Log ('  模型目录：' + $script:OllamaDir + ' → 容器内 /root/.ollama') 'ok'

  # 4 容器
  $existingContainers = Get-AiContainers
  $skipContainerWork = ($existingContainers.Count -gt 0)
  $missingImages = @()
  if ($skipContainerWork) {
    Log ('[4/6] 已有容器在跑（' + ($existingContainers -join ', ') + '），跳过容器部分，避免冲突') 'ok'
  }
  if (-not $skipContainerWork) {
  $composePath = Join-Path $script:StackDir 'docker-compose.yml'
  if (-not (Test-Path $composePath)) {
    Log '[4/6] 首次生成容器配置' 'warn'
    New-Item -ItemType Directory -Force -Path $script:StackDir | Out-Null
    New-Item -ItemType Directory -Force -Path (Join-Path $script:StackDir 'searxng') | Out-Null
    $secret = [guid]::NewGuid().ToString('N')
    $termKey = [guid]::NewGuid().ToString('N')
    $webKey = [guid]::NewGuid().ToString('N')
    $tpl = Join-Path $script:CoreRoot 'stack'
    $compose = Get-Content (Join-Path $tpl 'docker-compose.yml') -Raw -Encoding UTF8
    $ollamaMount = $script:OllamaDir.Replace('\','/')
    $compose = $compose.Replace('__SECRET__', $secret).Replace('__TERM_KEY__', $termKey).Replace('__WEB_KEY__', $webKey).Replace('__NET__', $script:Net).Replace('__OLLAMA_DIR__', $ollamaMount)
    Set-Content -LiteralPath $composePath -Value $compose -Encoding UTF8
    $sx = Get-Content (Join-Path $tpl 'searxng\settings.yml') -Raw -Encoding UTF8
    $sx = $sx.Replace('__SECRET__', $secret)
    Set-Content -LiteralPath (Join-Path $script:StackDir 'searxng\settings.yml') -Value $sx -Encoding UTF8
    $keys = 'OPEN_TERMINAL_API_KEY=' + $termKey + $script:NL + 'WEBUI_SECRET_KEY=' + $webKey
    Set-Content -LiteralPath (Join-Path $script:StackDir 'keys.txt') -Value $keys -Encoding UTF8
    Log ('  容器配置与密钥已生成（' + $script:StackDir + '）') 'ok'
  } else { Log '[4/6] 容器配置已存在，保持原样（密钥不变）' 'ok' }

  $missingImages = @()
  foreach ($i in $script:TargetImages) { if (-not (Have-Image $i)) { $missingImages += $i } }
  if ($missingImages.Count -eq 0) { Log '  镜像齐全，跳过拉取' 'ok' }
  elseif (-not $AllowImagePull) {
    Log ('  缺少镜像: ' + ($missingImages -join ', ') + '（未勾选拉取，不启动，避免自动下载）') 'warn'
  } else {
    Push-Location $script:StackDir
    try { & docker compose pull | Out-Host } finally { Pop-Location }
  }

  if ($missingImages.Count -eq 0 -or $AllowImagePull) {
    Push-Location $script:StackDir
    try {
      & docker compose up -d --pull never | Out-Host
      if ($LASTEXITCODE -ne 0) { Log '  容器启动失败（可能仍缺镜像），已禁止自动拉取' 'err' }
      else {
        Log '  四个容器已启动：Ollama / Open WebUI / SearXNG / OpenTerminal' 'ok'
        $ready = $false
        for ($k = 0; $k -lt 60; $k++) {
          try { $null = Invoke-RestMethod -Uri 'http://127.0.0.1:11434/api/tags' -TimeoutSec 3; $ready = $true; break } catch { Start-Sleep -Seconds 2 }
        }
        if (-not $ready) { Log '  Ollama 容器还没就绪，稍后重试拉模型' 'warn' }
        else {
          Log '  Ollama 已就绪（127.0.0.1:11434 → 容器）' 'ok'
          $models = @()
          $rawList = (& docker exec ollama ollama list 2>$null | Out-String)
          foreach ($line in ($rawList -split $script:NL)) { if ($line -match '^(\S+)\s{2,}') { $models += $Matches[1] } }
          $missingModels = @()
          foreach ($m in $script:TargetModels) { if (-not ($models -contains $m)) { $missingModels += $m } }
          if ($missingModels.Count -eq 0) { Log '  模型齐全，跳过下载' 'ok' }
          elseif (-not $AllowModelPull) { Log ('  缺少模型: ' + ($missingModels -join ', ') + '（未勾选下载，已跳过）') 'warn' }
          else {
            foreach ($m in $missingModels) { Log ('  正在下载模型 ' + $m + '（容器内）...') 'warn'; & docker exec ollama ollama pull $m | Out-Host }
          }
        }
      }
    } finally { Pop-Location }
  } else {
    Log '  已跳过启动：先勾选「拉取缺失镜像」再部署，或手动 docker compose up -d' 'warn'
  }

  }

  # 5 OpenClaw 配置
  Log '[5/6] OpenClaw（宿主机）' 'head'
  if (-not (Has 'openclaw')) {
    if (Has 'npm') { & npm install -g openclaw 2>&1 | Out-Host; Log '  已安装 openclaw' 'ok' }
    else { Log '  未检测到 npm / Node.js，跳过 OpenClaw 安装' 'warn' }
  } else { Log '  OpenClaw 已安装，跳过' 'muted' }
  Update-OpenClawConfig -DeepSeekKey $DeepSeekKey -ForceConfig:$ForceConfig

  # 6 微信
  Log '[6/6] 微信接入' 'head'
  $pluginTxt = ''
  if (Has 'openclaw') {
    $old = $ErrorActionPreference
    $ErrorActionPreference = 'SilentlyContinue'
    $pluginTxt = (& openclaw plugins list 2>&1 | Out-String)
    $ErrorActionPreference = $old
  }
  if ($pluginTxt -match 'openclaw-weixin') { Log '  微信插件已安装，跳过' 'ok' }
  elseif ($InstallWeChat -and (Has 'openclaw')) {
    & openclaw plugins install '@tencent-weixin/openclaw-weixin' 2>&1 | Out-Host
    & openclaw plugins enable openclaw-weixin 2>&1 | Out-Host
    Log '  微信插件已安装（登录请运行：openclaw channels login --channel openclaw-weixin）' 'ok'
  } elseif ($InstallWeChat) { Log '  未安装 openclaw，无法装微信插件' 'warn' }
  else { Log '  未勾选安装微信插件，跳过' 'muted' }

  if ($missingImages.Count -gt 0 -and -not $AllowImagePull) {
    Log '完成，但容器没启动：还缺镜像。勾选「拉取缺失镜像」后重新点开始部署即可。' 'warn'
  } else {
    Log '全部完成。Open WebUI http://localhost:3000 · SearXNG :8080 · OpenTerminal :8000/docs' 'head'
  }
  Clear-TempArtifacts
  return $true
}
