param([switch]$SelfTest, [string]$Snapshot = '')
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

$script:Root = Split-Path -Parent $MyInvocation.MyCommand.Path
. (Join-Path $script:Root 'core.ps1')

trap {
  $msg = [string]$_.Exception.Message
  $logDir = if (Test-Path 'D:\') { 'D:\AI\logs' } else { Join-Path $env:ProgramData 'AI\logs' }
  try {
    if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Force -Path $logDir | Out-Null }
    Add-Content -LiteralPath (Join-Path $logDir 'gui-crash.log') -Value (('[' + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + '] ' + $msg)) -Encoding UTF8
  } catch {}
  try { [Windows.MessageBox]::Show(('启动失败: ' + $msg + [Environment]::NewLine + '日志: ' + $logDir), '本地 AI 一键部署') | Out-Null } catch {}
  exit 1
}

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="本地 AI 一键部署" Height="750" Width="1000" MinHeight="620" MinWidth="880"
        WindowStartupLocation="CenterScreen" Background="#0B0E13" FontFamily="Microsoft YaHei UI"
        TextOptions.TextFormattingMode="Display">
  <Window.Resources>
    <Style x:Key="PrimaryBtn" TargetType="Button">
      <Setter Property="Background" Value="#12B2E7"/>
      <Setter Property="Foreground" Value="#04121A"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Padding" Value="20,10"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="9" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Opacity" Value="0.85"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="bd" Property="Opacity" Value="0.35"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="GhostBtn" TargetType="Button">
      <Setter Property="Background" Value="#1A222C"/>
      <Setter Property="Foreground" Value="#C9D4E0"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Padding" Value="18,10"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="9" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="bd" Property="Background" Value="#232D3A"/>
              </Trigger>
              <Trigger Property="IsEnabled" Value="False">
                <Setter TargetName="bd" Property="Opacity" Value="0.35"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="8"/>
      <Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Grid Background="Transparent">
              <Track x:Name="PART_Track" IsDirectionReversed="True">
                <Track.Thumb>
                  <Thumb>
                    <Thumb.Template>
                      <ControlTemplate TargetType="Thumb">
                        <Border Background="#2E3A48" CornerRadius="4" Margin="1,0"/>
                      </ControlTemplate>
                    </Thumb.Template>
                  </Thumb>
                </Track.Thumb>
                <Track.IncreaseRepeatButton>
                  <RepeatButton Command="ScrollBar.PageDownCommand" Opacity="0" Focusable="False"/>
                </Track.IncreaseRepeatButton>
                <Track.DecreaseRepeatButton>
                  <RepeatButton Command="ScrollBar.PageUpCommand" Opacity="0" Focusable="False"/>
                </Track.DecreaseRepeatButton>
              </Track>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="CheckBox">
      <Setter Property="Foreground" Value="#C9D4E0"/>
      <Setter Property="FontSize" Value="12"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="VerticalAlignment" Value="Center"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="CheckBox">
            <Grid Background="Transparent">
              <Grid.ColumnDefinitions>
                <ColumnDefinition Width="Auto"/>
                <ColumnDefinition Width="*"/>
              </Grid.ColumnDefinitions>
              <Border x:Name="box" Width="16" Height="16" CornerRadius="4" Background="#0C1117"
                      BorderBrush="#33404F" BorderThickness="1" VerticalAlignment="Center">
                <Path x:Name="tick" Data="M 3,8 L 6.5,11.5 L 12,4.5" Stroke="#04121A" StrokeThickness="2"
                      Visibility="Collapsed" StrokeStartLineCap="Round" StrokeEndLineCap="Round"/>
              </Border>
              <ContentPresenter Grid.Column="1" Margin="7,0,0,0" VerticalAlignment="Center"/>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsChecked" Value="True">
                <Setter TargetName="box" Property="Background" Value="#12B2E7"/>
                <Setter TargetName="box" Property="BorderBrush" Value="#12B2E7"/>
                <Setter TargetName="tick" Property="Visibility" Value="Visible"/>
              </Trigger>
              <Trigger Property="IsMouseOver" Value="True">
                <Setter TargetName="box" Property="BorderBrush" Value="#12B2E7"/>
              </Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="PasswordBox">
      <Setter Property="Foreground" Value="#DDE5EE"/>
      <Setter Property="CaretBrush" Value="#12B2E7"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="PasswordBox">
            <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="1" CornerRadius="7">
              <ScrollViewer x:Name="PART_ContentHost" Margin="9,0" VerticalAlignment="Center"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Grid Margin="26,22,26,22">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
    </Grid.RowDefinitions>

    <Grid Grid.Row="0" Margin="0,0,0,18">
      <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
        <Border Width="42" Height="42" CornerRadius="11" Background="#12B2E7" VerticalAlignment="Center">
          <TextBlock Text="AI" Foreground="#04121A" FontSize="17" FontWeight="Bold" HorizontalAlignment="Center" VerticalAlignment="Center"/>
        </Border>
        <StackPanel Margin="13,0,0,0" VerticalAlignment="Center">
          <TextBlock Text="本地 AI 一键部署" Foreground="#F2F6FA" FontSize="20" FontWeight="SemiBold"/>
          <TextBlock Text="检查优先 · 已装的不会重装 · 缺什么才问你要不要下载" Foreground="#7D8B9C" FontSize="12" Margin="0,3,0,0"/>
        </StackPanel>
      </StackPanel>
      <Border HorizontalAlignment="Right" VerticalAlignment="Center" Background="#151B24" CornerRadius="14" Padding="14,7">
        <StackPanel Orientation="Horizontal">
          <Ellipse x:Name="dotStatus" Width="8" Height="8" Fill="#D29922" VerticalAlignment="Center"/>
          <TextBlock x:Name="txtStatus" Text="待检查" Foreground="#C9D4E0" FontSize="12" Margin="8,0,0,0" VerticalAlignment="Center"/>
        </StackPanel>
      </Border>
    </Grid>

    <Grid Grid.Row="1">
      <Grid.ColumnDefinitions>
        <ColumnDefinition Width="430"/>
        <ColumnDefinition Width="18"/>
        <ColumnDefinition Width="*"/>
      </Grid.ColumnDefinitions>

      <Border Grid.Column="0" Background="#10151D" CornerRadius="12" Padding="16,14">
        <Grid>
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
          </Grid.RowDefinitions>
          <Grid Margin="2,0,2,10">
            <TextBlock Text="环境状态" Foreground="#8B98A9" FontSize="12" FontWeight="SemiBold"/>
            <TextBlock x:Name="txtSummary" Text="" Foreground="#5E6C7C" FontSize="11" HorizontalAlignment="Right"/>
          </Grid>
          <ListBox x:Name="lstStatus" Grid.Row="1" Background="Transparent" BorderThickness="0"
                   ScrollViewer.HorizontalScrollBarVisibility="Disabled">
            <ListBox.ItemContainerStyle>
              <Style TargetType="ListBoxItem">
                <Setter Property="Padding" Value="0"/>
                <Setter Property="Margin" Value="0"/>
                <Setter Property="Focusable" Value="False"/>
                <Setter Property="Template">
                  <Setter.Value>
                    <ControlTemplate TargetType="ListBoxItem">
                      <ContentPresenter/>
                    </ControlTemplate>
                  </Setter.Value>
                </Setter>
              </Style>
            </ListBox.ItemContainerStyle>
            <ListBox.ItemTemplate>
              <DataTemplate>
                <Border Background="#161C25" CornerRadius="8" Padding="12,9" Margin="0,0,0,6">
                  <Grid>
                    <Grid.ColumnDefinitions>
                      <ColumnDefinition Width="Auto"/>
                      <ColumnDefinition Width="*"/>
                      <ColumnDefinition Width="Auto"/>
                    </Grid.ColumnDefinitions>
                    <Ellipse Width="9" Height="9" Fill="{Binding Brush}" VerticalAlignment="Center"/>
                    <TextBlock Grid.Column="1" Text="{Binding Name}" Foreground="#DDE5EE" FontSize="13"
                               Margin="9,0,8,0" VerticalAlignment="Center" TextTrimming="CharacterEllipsis"/>
                    <TextBlock Grid.Column="2" Text="{Binding Detail}" Foreground="#7D8B9C" FontSize="12" VerticalAlignment="Center"/>
                  </Grid>
                </Border>
              </DataTemplate>
            </ListBox.ItemTemplate>
          </ListBox>
        </Grid>
      </Border>

      <Border Grid.Column="2" Background="#10151D" CornerRadius="12" Padding="16,14">
        <Grid>
          <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
          </Grid.RowDefinitions>
          <TextBlock Text="运行日志" Foreground="#8B98A9" FontSize="12" FontWeight="SemiBold" Margin="2,0,0,10"/>
          <RichTextBox x:Name="rtbLog" Grid.Row="1" Background="#0C1117" BorderThickness="0"
                       Foreground="#C9D4E0" FontFamily="Consolas" FontSize="12" IsReadOnly="True"
                       VerticalScrollBarVisibility="Auto" Padding="10"/>
        </Grid>
      </Border>
    </Grid>

    <Border Grid.Row="2" Background="#10151D" CornerRadius="12" Padding="16,12" Margin="0,16,0,0">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <WrapPanel VerticalAlignment="Center">
          <CheckBox x:Name="chkModel" Content="下载缺失模型" Margin="0,0,20,0"/>
          <CheckBox x:Name="chkImage" Content="拉取缺失镜像" Margin="0,0,20,0"/>
          <CheckBox x:Name="chkWeChat" Content="安装微信插件" IsChecked="True" Margin="0,0,20,0"/>
          <CheckBox x:Name="chkForce" Content="覆盖已有配置" Margin="0,0,20,0"/>
        </WrapPanel>
        <StackPanel Grid.Column="1" Orientation="Horizontal" VerticalAlignment="Center">
          <TextBlock Text="DeepSeek Key" Foreground="#7D8B9C" FontSize="12" VerticalAlignment="Center" Margin="0,0,8,0"/>
          <PasswordBox x:Name="txtKey" Width="230" Height="30" Padding="8,4" Background="#0C1117"
                       Foreground="#DDE5EE" BorderBrush="#243040"
                       ToolTip="去 platform.deepseek.com 申请；留空则只用本地 Ollama"/>
        </StackPanel>
      </Grid>
    </Border>

    <StackPanel Grid.Row="3" Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,16,0,0">
      <Button x:Name="btnCheck" Content="检查环境" Style="{StaticResource GhostBtn}" Margin="0,0,10,0"/>
      <Button x:Name="btnDeploy" Content="开始部署" Style="{StaticResource PrimaryBtn}" Margin="0,0,10,0"/>
      <Button x:Name="btnOpen" Content="打开 Open WebUI" Style="{StaticResource GhostBtn}" Margin="0,0,10,0"/>
      <Button x:Name="btnLog" Content="日志目录" Style="{StaticResource GhostBtn}" Margin="0,0,10,0"/>
      <Button x:Name="btnExit" Content="退出" Style="{StaticResource GhostBtn}"/>
    </StackPanel>
  </Grid>
</Window>
'@

$reader = New-Object System.Xml.XmlNodeReader ([xml]$xaml)
$win = [Windows.Markup.XamlReader]::Load($reader)

$w = @{}
foreach ($n in @('lstStatus','rtbLog','txtStatus','dotStatus','txtSummary','chkModel','chkImage','chkWeChat','chkForce','txtKey','btnCheck','btnDeploy','btnOpen','btnLog','btnExit')) {
  $w[$n] = $win.FindName($n)
}

if ($SelfTest) {
  $rows = Get-EnvReport
  Write-Output ('selftest window=' + $win.Title + ' rows=' + $rows.Count)
  foreach ($r in $rows) { Write-Output ('  ' + $r.State + ' ' + $r.Name + ' ' + $r.Detail) }
  exit 0
}

$script:Busy = $false
$script:Q = New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]'
if (-not $script:LogDir) { $script:LogDir = Join-Path $env:ProgramData 'AI\logs' }

function Get-Brush([string]$Hex) {
  return (New-Object Windows.Media.BrushConverter).ConvertFromString($Hex)
}
function Set-State([string]$Text, [string]$Color) {
  $w.txtStatus.Text = $Text
  $w.dotStatus.Fill = Get-Brush $Color
}
function Add-Log([string]$Text, [string]$Level) {
  if (-not $Level) { $Level = 'info' }
  $color = '#C9D4E0'
  if ($Level -eq 'ok') { $color = '#3FB950' }
  elseif ($Level -eq 'warn') { $color = '#D29922' }
  elseif ($Level -eq 'err') { $color = '#F85149' }
  elseif ($Level -eq 'head') { $color = '#4FC8F0' }
  elseif ($Level -eq 'muted') { $color = '#7D8B9C' }
  $p = New-Object Windows.Documents.Paragraph
  $p.Margin = New-Object Windows.Thickness(0, 0, 0, 4)
  $run = New-Object Windows.Documents.Run ([string]$Text)
  $run.Foreground = Get-Brush $color
  $p.Inlines.Add($run) | Out-Null
  $w.rtbLog.Document.Blocks.Add($p) | Out-Null
  $w.rtbLog.ScrollToEnd()
  try {
    if (-not (Test-Path $script:LogDir)) { New-Item -ItemType Directory -Force -Path $script:LogDir | Out-Null }
    $f = Join-Path $script:LogDir ('gui-' + (Get-Date -Format 'yyyyMMdd') + '.log')
    Add-Content -LiteralPath $f -Value (('[' + (Get-Date -Format 'HH:mm:ss') + '][' + $Level + '] ' + $Text)) -Encoding UTF8
  } catch {}
}
function Update-Report($Items) {
  $list = @()
  foreach ($i in $Items) {
    $color = '#F85149'
    if ($i.State -eq 'ok') { $color = '#3FB950' } elseif ($i.State -eq 'warn') { $color = '#D29922' }
    $list += [pscustomobject]@{ Name = $i.Name; Detail = $i.Detail; Brush = $color }
  }
  $w.lstStatus.ItemsSource = $null
  $w.lstStatus.ItemsSource = $list
  $okCount = 0
  foreach ($i in $Items) { if ($i.State -eq 'ok') { $okCount++ } }
  $w.txtSummary.Text = ($okCount.ToString() + ' / ' + $Items.Count.ToString() + ' 就绪')
}
function Finish-Task([bool]$Ok) {
  $script:Busy = $false
  $w.btnCheck.IsEnabled = $true
  $w.btnDeploy.IsEnabled = $true
  if ($Ok) { Set-State '完成' '#3FB950' } else { Set-State '有问题（看日志）' '#F85149' }
}
function Start-Task([string]$Kind) {
  if ($script:Busy) { return }
  $script:Busy = $true
  $w.btnCheck.IsEnabled = $false
  $w.btnDeploy.IsEnabled = $false
  $script:Q = New-Object 'System.Collections.Concurrent.ConcurrentQueue[object]'
  $q = $script:Q
  $opts = [pscustomobject]@{
    Kind = $Kind
    AllowModel = [bool]$w.chkModel.IsChecked
    AllowImage = [bool]$w.chkImage.IsChecked
    ForceCfg = [bool]$w.chkForce.IsChecked
    WeChat = [bool]$w.chkWeChat.IsChecked
    Key = [string]$w.txtKey.Password
  }
  $body = {
    param($root, $opts, $q)
    $ErrorActionPreference = 'Stop'
    try {
      . (Join-Path $root 'core.ps1')
      $qq = $q
      Set-LogSink ({ param($m, $lvl) $qq.Enqueue([pscustomobject]@{ Type = 'log'; Text = $m; Level = $lvl }) }.GetNewClosure())
      $items = Get-EnvReport
      $qq.Enqueue([pscustomobject]@{ Type = 'report'; Items = $items })
      if ($opts.Kind -eq 'deploy') {
        $ok = Invoke-Deploy -AllowModelPull:$opts.AllowModel -AllowImagePull:$opts.AllowImage -ForceConfig:$opts.ForceCfg -InstallWeChat:$opts.WeChat -DeepSeekKey $opts.Key
        $items2 = Get-EnvReport
        $qq.Enqueue([pscustomobject]@{ Type = 'report'; Items = $items2 })
        $qq.Enqueue([pscustomobject]@{ Type = 'done'; Ok = [bool]$ok })
      } else {
        $qq.Enqueue([pscustomobject]@{ Type = 'done'; Ok = $true })
      }
    } catch {
      $qq.Enqueue([pscustomobject]@{ Type = 'log'; Text = ('发生错误: ' + $_.Exception.Message); Level = 'err' })
      $qq.Enqueue([pscustomobject]@{ Type = 'done'; Ok = $false })
    }
  }
  $ps = [PowerShell]::Create()
  $null = $ps.AddScript($body).AddArgument($script:Root).AddArgument($opts).AddArgument($q)
  $script:PS = $ps
  $null = $ps.BeginInvoke()
}

$timer = New-Object Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(120)
$timer.Add_Tick({
  $item = $null
  while ($script:Q.TryDequeue([ref]$item)) {
    if ($null -eq $item) { break }
    if ($item.Type -eq 'log') { Add-Log $item.Text $item.Level }
    elseif ($item.Type -eq 'report') { Update-Report $item.Items }
    elseif ($item.Type -eq 'done') { Finish-Task ([bool]$item.Ok) }
    $item = $null
  }
})
$timer.Start()

$w.btnCheck.Add_Click({
  $w.rtbLog.Document.Blocks.Clear()
  Set-State '检查中...' '#12B2E7'
  Add-Log ('开始检查 · ' + (Get-Date -Format 'HH:mm:ss')) 'head'
  Start-Task 'report'
})
$w.btnDeploy.Add_Click({
  $w.rtbLog.Document.Blocks.Clear()
  Set-State '部署中...' '#12B2E7'
  Add-Log ('开始部署 · ' + (Get-Date -Format 'HH:mm:ss')) 'head'
  if (-not $w.chkModel.IsChecked) { Add-Log '提示：未勾选「下载缺失模型」，缺失的模型不会下载' 'muted' }
  if (-not $w.chkImage.IsChecked) { Add-Log '提示：未勾选「拉取缺失镜像」，缺镜像时不会启动容器' 'muted' }
  Start-Task 'deploy'
})
$w.btnOpen.Add_Click({ try { Start-Process 'http://localhost:3000' } catch { Add-Log ('无法打开浏览器: ' + $_.Exception.Message) 'err' } })
$w.btnLog.Add_Click({
  if (-not (Test-Path $script:LogDir)) { New-Item -ItemType Directory -Force -Path $script:LogDir | Out-Null }
  Start-Process explorer.exe $script:LogDir
})
$w.btnExit.Add_Click({ $win.Close() })

if (-not $Snapshot) {
  $win.Add_Loaded({
    Set-State '检查中...' '#12B2E7'
    Add-Log '欢迎使用。先检查环境，再决定要不要部署。' 'muted'
    Start-Task 'report'
  })
}

if ($Snapshot) {
  $rows = Get-EnvReport
  Update-Report $rows
  Set-State '完成' '#3FB950'
  Add-Log ('开始检查 · ' + (Get-Date -Format 'HH:mm:ss')) 'head'
  Add-Log 'Docker 引擎：运行中，跳过' 'ok'
  Add-Log '网络 ai-net：已存在，跳过' 'ok'
  Add-Log 'Ollama：容器模式，模型目录 D:\AI\ollama' 'ok'
  Add-Log '缺少模型: deepseek-r1:7b, qwen3.5:7b（未勾选下载，已跳过）' 'warn'
  Add-Log '镜像 searxng、open-terminal 已存在；open-webui 缺失（未勾选拉取）' 'warn'
  Add-Log 'OpenClaw 配置完整，无需改动' 'muted'
  Add-Log '微信插件已安装，跳过' 'ok'
  Add-Log '检查完成，未做任何修改' 'head'
  $win.Left = -4000
  $win.Top = -4000
  $win.ShowInTaskbar = $false
  $win.Show()
  $win.UpdateLayout()
  Start-Sleep -Milliseconds 700
  $bmp = New-Object Windows.Media.Imaging.RenderTargetBitmap ([int]$win.ActualWidth), ([int]$win.ActualHeight), 96, 96, ([Windows.Media.PixelFormats]::Pbgra32)
  $bmp.Render($win)
  $enc = New-Object Windows.Media.Imaging.PngBitmapEncoder
  $enc.Frames.Add([Windows.Media.Imaging.BitmapFrame]::Create($bmp)) | Out-Null
  $fs = [IO.File]::Create($Snapshot)
  try { $enc.Save($fs) } finally { $fs.Close() }
  $win.Close()
  Write-Output ('snapshot=' + $Snapshot)
  exit 0
}

$null = $win.ShowDialog()
