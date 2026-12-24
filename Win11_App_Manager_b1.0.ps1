# Win11 App Manager b1.0 | Windows PowerShell 5.1 | Windows Forms
# Current-user Appx operations only. No execution policy changes.
if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') {
    Write-Host 'STA モードの Windows PowerShell 5.1 で起動してください。'; return
}
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
[Windows.Forms.Application]::EnableVisualStyles()
$script:Catalog = @(
 @('Clipchamp','Clipchamp.Clipchamp','一般'),
 @('天気','Microsoft.BingWeather','一般'),
 @('Microsoft To Do','Microsoft.Todos','一般'),
 @('Solitaire','Microsoft.MicrosoftSolitaireCollection','一般'),
 @('フィードバック Hub','Microsoft.WindowsFeedbackHub','一般'),
 @('Microsoft 365 Hub','Microsoft.MicrosoftOfficeHub','一般'),
 @('カメラ','Microsoft.WindowsCamera','一般'),
 @('クロック','Microsoft.WindowsAlarms','一般'),
 @('マップ（旧）','Microsoft.WindowsMaps','一般'),
 @('ヒント（旧）','Microsoft.Getstarted','一般'),
 @('フォト','Microsoft.Windows.Photos','注意'),
 @('メディア プレーヤー','Microsoft.ZuneMusic','注意'),
 @('サウンド レコーダー','Microsoft.WindowsSoundRecorder','注意'),
 @('付箋','Microsoft.MicrosoftStickyNotes','注意'),
 @('スマートフォン連携','Microsoft.YourPhone','注意'),
 @('Outlook（新）','Microsoft.OutlookForWindows','注意'),
 @('Teams（新）','MSTeams','注意'),
 @('映画＆テレビ','Microsoft.ZuneVideo','注意'),
 @('Xboxアプリ','Microsoft.GamingApp','Xbox'),
 @('Xbox Game Bar','Microsoft.XboxGamingOverlay','Xbox'),
 @('Xbox TCUI','Microsoft.Xbox.TCUI','Xbox'),
 @('Xbox Game Overlay','Microsoft.XboxGameOverlay','Xbox'),
 @('Xbox Identity Provider','Microsoft.XboxIdentityProvider','Xbox'),
 @('Xbox Speech To Text','Microsoft.XboxSpeechToTextOverlay','Xbox'),
 @('Cortana（旧）','Microsoft.549981C3F5F10','旧アプリ'),
 @('Teams（旧）','MicrosoftTeams','旧アプリ'),
 @('メール・カレンダー（旧）','microsoft.windowscommunicationsapps','旧アプリ'),
 @('Spotify（追加アプリ）','SpotifyAB.SpotifyMusic','追加'),
 @('Disney+（追加アプリ）','Disney.37853FC22B2CE','追加')
)
$script:DataDir = Join-Path $env:LOCALAPPDATA 'Win11AppManager'
New-Item -Path $script:DataDir -ItemType Directory -Force | Out-Null
# Log next to the PS1 script, not in AppData.
$script:LogFile = Join-Path $PSScriptRoot 'Win11_App_Manager_b1.0_log.txt'
$script:LogWarningShown = $false
$script:SnapshotFile = Join-Path $script:DataDir 'last-snapshot.json'
$script:Rows = @{}
$script:Busy = $false
function Write-Log([string]$text) {
 $line = (Get-Date -Format 'yyyy/MM/dd HH:mm:ss') + ' ' + $text
 try { Add-Content -LiteralPath $script:LogFile -Value $line -Encoding UTF8 -ErrorAction Stop }
 catch {
  if (-not $script:LogWarningShown) {
   $script:LogWarningShown=$true
   [Windows.Forms.MessageBox]::Show(('ログを保存できません。PS1の保存先フォルダーの書き込み権限を確認してください。' + [Environment]::NewLine + $_.Exception.Message),'ログ保存エラー') | Out-Null
  }
  $line += ' [注意：ファイルへのログ保存に失敗]'
 }
 if ($script:txtLog) {
  $script:txtLog.AppendText($line + [Environment]::NewLine)
  $script:txtLog.SelectionStart=$script:txtLog.TextLength
  $script:txtLog.ScrollToCaret()
 }
}
function Get-ExactPackage([string]$name) {
 @(Get-AppxPackage -Name $name -ErrorAction Stop | Where-Object { $_.Name -eq $name -and -not $_.IsFramework })
}
function Test-Installed([string]$name) { return (@(Get-ExactPackage $name).Count -gt 0) }
function Refresh-Apps {
 foreach ($entry in $script:Catalog) {
  $name=[string]$entry[1]; $row=$script:Rows[$name]
  try {
   $packages=@(Get-ExactPackage $name)
   if ($packages.Count -gt 0) {
    $row.SubItems[2].Text='インストール済み'
    $row.SubItems[3].Text=$packages[0].Version.ToString()
    $row.ForeColor=[Drawing.Color]::DarkGreen
   } else {
    $row.SubItems[2].Text='未検出'; $row.SubItems[3].Text=''
    $row.ForeColor=[Drawing.Color]::Gray
   }
  } catch {
   $row.SubItems[2].Text='確認失敗'; $row.SubItems[3].Text=''
   $row.ForeColor=[Drawing.Color]::DarkRed
   Write-Log ('状態確認失敗：'+$name+' / '+$_.Exception.Message)
  }
 }
 Update-Count
}
function Update-Count {
 $n=@($script:list.Items | Where-Object { $_.Checked }).Count
 $script:lblCount.Text=('選択：{0} / {1}' -f $n,$script:Catalog.Count)
}
function Selected-Rows { return @($script:list.Items | Where-Object { $_.Checked }) }
function Confirm-Action([string]$title,[string]$text) {
 return ([Windows.Forms.MessageBox]::Show($text,$title,'YesNo','Warning','Button2') -eq [Windows.Forms.DialogResult]::Yes)
}
function Set-Busy([bool]$state) {
 $script:Busy=$state
 foreach ($control in @($script:btnRemove,$script:btnRestore,$script:btnReset,$script:btnRefresh,$script:btnAll,$script:btnNone,$script:btnXbox,$script:btnXboxNone,$script:btnPoint,$script:list,$script:rbTest,$script:rbRun,$script:rbPoint,$script:rbNoPoint)) { $control.Enabled=(-not $state) }
 [Windows.Forms.Application]::DoEvents()
}
function Save-Snapshot {
 $items=@()
 foreach ($entry in $script:Catalog) {
  try {
   foreach ($pkg in @(Get-ExactPackage ([string]$entry[1]))) {
    $items += [pscustomobject]@{ Name=$pkg.Name; FullName=$pkg.PackageFullName; Version=$pkg.Version.ToString(); InstallLocation=$pkg.InstallLocation }
   }
  } catch { throw ('構成保存前の確認失敗：'+$entry[1]+' / '+$_.Exception.Message) }
 }
 $obj=[pscustomobject]@{Captured=(Get-Date).ToString('o');Packages=$items}
 $json=ConvertTo-Json -InputObject $obj -Depth 5
 $path=Join-Path $script:DataDir ('snapshot-'+(Get-Date -Format 'yyyyMMdd-HHmmss-fff')+'.json')
 $json | Set-Content -LiteralPath $path -Encoding UTF8 -ErrorAction Stop
 $json | Set-Content -LiteralPath $script:SnapshotFile -Encoding UTF8 -ErrorAction Stop
 Write-Log ('削除前の構成を保存：'+$path)
}
function Test-Admin {
 $identity=[Security.Principal.WindowsIdentity]::GetCurrent()
 $principal=New-Object Security.Principal.WindowsPrincipal($identity)
 return $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Create-Point {
 Write-Log 'システム復元ポイントの作成開始'
 if (Test-Admin) {
  try {
   Checkpoint-Computer -Description 'Win11 App Manager b1.0' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
   Write-Log '復元ポイント作成：成功（管理者権限）'
   return $true
  } catch { Write-Log ('復元ポイント作成：失敗 / '+$_.Exception.Message); return $false }
 }
 if (-not (Confirm-Action '管理者権限が必要です' '復元ポイントの作成には管理者権限が必要です。復元ポイント作成処理だけを管理者権限で起動しますか？ Windowsの確認画面が表示されます。')) {
  Write-Log '復元ポイント作成：キャンセル（管理者権限なし）'
  return $false
 }
 # Elevate only the checkpoint operation, never the entire app or removal operation.
 $helper = "try { Checkpoint-Computer -Description 'Win11 App Manager b1.0' -RestorePointType MODIFY_SETTINGS -ErrorAction Stop; exit 0 } catch { exit 1 }"
 $encoded=[Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($helper))
 try {
  $process=Start-Process -FilePath "$env:SystemRoot\System32\WindowsPowerShell\v1.0\powershell.exe" -ArgumentList @('-NoProfile','-EncodedCommand',$encoded) -Verb RunAs -PassThru -Wait -ErrorAction Stop
  if ($process.ExitCode -eq 0) { Write-Log '復元ポイント作成：成功（管理者権限の別プロセス）'; return $true }
  Write-Log ('復元ポイント作成：失敗（終了コード '+$process.ExitCode+'）。システムの保護や作成間隔も確認してください。')
  return $false
 } catch { Write-Log ('復元ポイント作成：失敗 / '+$_.Exception.Message); return $false }
}
function Restore-Local([string]$name) {
 if (Test-Installed $name) { Write-Log ('すでにインストール済み：'+$name); return $true }
 $locations=@()
 if (Test-Path -LiteralPath $script:SnapshotFile) {
  try {
   $old=Get-Content -LiteralPath $script:SnapshotFile -Raw -ErrorAction Stop | ConvertFrom-Json
   $locations+=@($old.Packages | Where-Object { $_.Name -eq $name } | ForEach-Object { $_.InstallLocation })
  } catch { Write-Log ('保存構成の読み込み失敗：'+$_.Exception.Message) }
 }
 try { $locations+=@(Get-AppxPackage -AllUsers -Name $name -ErrorAction Stop | Where-Object { $_.Name -eq $name } | ForEach-Object { $_.InstallLocation }) } catch {}
 foreach ($loc in @($locations | Where-Object { $_ } | Select-Object -Unique)) {
  $manifest=Join-Path $loc 'AppxManifest.xml'
  if (-not (Test-Path -LiteralPath $manifest)) { continue }
  try {
   Add-AppxPackage -Register $manifest -DisableDevelopmentMode -ErrorAction Stop
   if (Test-Installed $name) { return $true }
  } catch { Write-Log ('再登録時のエラー：'+$name+' / '+$_.Exception.Message) }
 }
 return $false
}
function Open-StoreSearch([string]$name) {
 $url='https://apps.microsoft.com/search?query='+[uri]::EscapeDataString($name)
 try { Start-Process -FilePath $url -ErrorAction Stop; Write-Log ('Microsoft Store検索をブラウザで表示：'+$name+' / '+$url) }
 catch { Write-Log ('Microsoft Storeの表示に失敗：'+$name+' / '+$_.Exception.Message) }
}
function Show-StoreGuide([string[]]$names) {
 if ($names.Count -eq 0) { return }
 $guide=New-Object Windows.Forms.Form
 $guide.Text='復元できなかったアプリ - Microsoft Storeの案内'
 $guide.StartPosition='CenterParent'; $guide.Size=New-Object Drawing.Size(650,400)
 $guide.MinimumSize=New-Object Drawing.Size(500,320)
 $guide.Font=New-Object Drawing.Font('Yu Gothic UI',9)
 $note=New-Object Windows.Forms.Label
 $note.Dock='Top'; $note.Height=80
 $note.Padding=New-Object Windows.Forms.Padding(10)
 $note.Text='復元後も未検出のアプリがあります。Microsoft Storeで手動インストールしてください。' + [Environment]::NewLine + '提供が終了している可能性もあります。検索結果がない場合は再入手できないことがあります。'
 $guide.Controls.Add($note)
 $list=New-Object Windows.Forms.ListBox
 $list.Dock='Fill'
 foreach ($name in $names) { [void]$list.Items.Add($name) }
 if ($list.Items.Count -gt 0) { $list.SelectedIndex=0 }
 $bar=New-Object Windows.Forms.FlowLayoutPanel
 $bar.Dock='Bottom'; $bar.Height=48; $bar.Padding=New-Object Windows.Forms.Padding(8)
 $open=New-Object Windows.Forms.Button
 $open.Text='選択したアプリをStoreで検索'; $open.Width=225; $open.Height=30
 $close=New-Object Windows.Forms.Button
 $close.Text='閉じる'; $close.Width=90; $close.Height=30
 [void]$bar.Controls.Add($open); [void]$bar.Controls.Add($close)
 $guide.Controls.Add($bar); $guide.Controls.Add($list)
 $open.Add_Click({ if ($list.SelectedItem) { Open-StoreSearch ([string]$list.SelectedItem) } })
 $close.Add_Click({ $guide.Close() })
 [void]$guide.ShowDialog($form)
}
function Run-Operation([string]$action,[object[]]$rows) {
 if ($script:Busy) { return }
 if ($rows.Count -eq 0) { [Windows.Forms.MessageBox]::Show('アプリを選択してください。'); return }
 $testing=$script:rbTest.Checked
 $mode=if ($testing) {'テストモード'} else {'実行モード'}
 $labels=($rows | ForEach-Object { $_.Text }) -join [Environment]::NewLine
 if (-not (Confirm-Action '処理内容の確認' ("モード：$mode`r`n操作：$action`r`n対象：$($rows.Count)件`r`n`r`n$labels`r`n`r`n続行しますか？"))) { return }
 if (-not $testing -and $action -eq '削除') {
  if (@($rows | Where-Object { $_.SubItems[1].Text -eq 'Xbox' }).Count -gt 0) {
   if (-not (Confirm-Action 'Xbox関連の注意' 'ゲームの起動・認証・録画などに影響し、復元できない場合があります。理解して削除しますか？')) { return }
  }
  if (-not (Confirm-Action '削除と復元に関する警告' 'アプリの設定・データが失われたり、再インストールできない場合があります。理解して削除しますか？')) { return }
 }
 Set-Busy $true
 $success=0; $failed=0; $skipped=0; $storeNeeded=@()
 try {
  $script:progress.Value=0
  Write-Log ('['+$mode+'：'+$action+'開始] 対象：'+$rows.Count+'件')
  if (-not $testing -and $action -eq '削除') {
   try { Save-Snapshot } catch { Write-Log ('安全のため削除中止：'+$_.Exception.Message); return }
   if ($script:rbPoint.Checked) {
    if (-not (Create-Point)) {
     Write-Log '復元ポイント作成に失敗したため削除を中止しました。'
     [Windows.Forms.MessageBox]::Show('復元ポイント作成に失敗したため削除を中止しました。','安全のため中止')
     return
    }
   }
  }
  $index=0
  foreach ($row in $rows) {
   $index++; $name=[string]$row.Tag
   Write-Log ('['+$index+'/'+$rows.Count+'] '+$row.Text+' / パッケージ：'+$name)
   try {
    $before=Test-Installed $name
    Write-Log ('処理前の状態：'+$(if ($before) {'インストール済み'} else {'未検出'}))
    if ($testing) {
     if ($action -eq '削除') {
      if (-not $before) { Write-Log '予定処理：スキップ（未検出）'; $skipped++ }
      else { Write-Log '予定処理：アンインストール候補（実際には削除しません）'; if ($row.SubItems[1].Text -eq 'Xbox') { Write-Log '注意：Xbox関連機能に影響する可能性があります。' }; $success++ }
     } else {
      if ($before) { Write-Log '予定処理：スキップ（インストール済み）'; $skipped++ }
      else { Write-Log '予定処理：ローカル再登録を確認。不可ならStoreで手動確認（テスト中は開きません）'; $success++ }
     }
    } elseif ($action -eq '削除') {
     if (-not $before) { Write-Log '結果：スキップ（未検出）'; $skipped++ }
     else {
      $packages=@(Get-ExactPackage $name)
      if (@($packages | Where-Object { $_.NonRemovable -eq $true }).Count -gt 0) { Write-Log '結果：スキップ（削除不可パッケージ）'; $skipped++ }
      else {
       foreach ($pkg in $packages) { Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction Stop }
       if (Test-Installed $name) { Write-Log '結果：失敗（削除後も登録が残っています）'; $failed++ }
       else { Write-Log '結果：成功（削除後に未検出を確認）'; $success++ }
      }
     }
    } else {
     if ($before) { Write-Log '結果：スキップ（インストール済み）'; $skipped++ }
     elseif (Restore-Local $name) { Write-Log '結果：成功（再登録後の状態を確認）'; $success++ }
     else { Write-Log '結果：復元失敗（再登録後も未検出）。Microsoft Storeで手動確認してください。提供が終了している可能性もあります。'; $failed++; $storeNeeded+= $row.Text }
    }
   } catch { Write-Log ('結果：失敗 / エラー：'+$_.Exception.Message); $failed++ }
   $script:progress.Value=[Math]::Min(100,[int](100*$index/$rows.Count))
   [Windows.Forms.Application]::DoEvents()
  }
  if (-not $testing) { Refresh-Apps }
  Write-Log ('['+$mode+'：'+$action+'終了] '+$(if ($testing) {'確認候補'} else {'成功'})+'：'+$success+'件 / 失敗：'+$failed+'件 / スキップ：'+$skipped+'件 / 実際の変更：'+$(if ($testing) {'0件'} else {'上記の処理結果を参照'}))
  if (-not $testing -and $action -eq '復元' -and $storeNeeded.Count -gt 0) {
   Write-Log ('復元失敗：'+($storeNeeded -join '、')+'。Microsoft Storeで確認してください。提供終了の可能性があります。')
   Show-StoreGuide ([string[]]$storeNeeded)
  }
 } finally { Set-Busy $false }
}
$form=New-Object Windows.Forms.Form
$form.Text='Win11 App Manager b1.0'; $form.StartPosition='CenterScreen'
$form.Size=New-Object Drawing.Size(960,760); $form.MinimumSize=New-Object Drawing.Size(760,620)
$form.Font=New-Object Drawing.Font('Yu Gothic UI',9)
$top=New-Object Windows.Forms.FlowLayoutPanel
$top.Dock='Top'; $top.Height=45; $top.Padding=New-Object Windows.Forms.Padding(8,7,0,0)
$form.Controls.Add($top)
function Top-Button([string]$label,[int]$width) {
 $b=New-Object Windows.Forms.Button; $b.Text=$label; $b.Width=$width; $b.Height=29
 [void]$top.Controls.Add($b); return $b
}
$script:btnAll=Top-Button '全選択' 82
$script:btnNone=Top-Button '全解除' 82
$script:btnXbox=Top-Button 'Xbox全選択' 108
$script:btnXboxNone=Top-Button 'Xbox全解除' 108
$script:btnRefresh=Top-Button '状態更新' 95
$script:lblCount=New-Object Windows.Forms.Label
$script:lblCount.AutoSize=$true; $script:lblCount.Padding=New-Object Windows.Forms.Padding(12,7,0,0)
[void]$top.Controls.Add($script:lblCount)
$settings=New-Object Windows.Forms.GroupBox
$settings.Text='安全設定'; $settings.Dock='Top'; $settings.Height=112
$form.Controls.Add($settings)
$modeBox=New-Object Windows.Forms.GroupBox
$modeBox.Text='操作モード'; $modeBox.Location=New-Object Drawing.Point(12,18); $modeBox.Size=New-Object Drawing.Size(465,40)
$settings.Controls.Add($modeBox)
$script:rbTest=New-Object Windows.Forms.RadioButton
$script:rbTest.Text='テストモードON'; $script:rbTest.Location=New-Object Drawing.Point(12,15); $script:rbTest.Width=180; $script:rbTest.Checked=$true
$script:rbRun=New-Object Windows.Forms.RadioButton
$script:rbRun.Text='実行'; $script:rbRun.Location=New-Object Drawing.Point(220,15); $script:rbRun.Width=130
$modeBox.Controls.AddRange(@($script:rbTest,$script:rbRun))
$pointBox=New-Object Windows.Forms.GroupBox
$pointBox.Text='削除前の復元ポイント'; $pointBox.Location=New-Object Drawing.Point(12,61); $pointBox.Size=New-Object Drawing.Size(680,44)
$settings.Controls.Add($pointBox)
$script:rbPoint=New-Object Windows.Forms.RadioButton
$script:rbPoint.Text='毎回作成を試みる（推奨）'; $script:rbPoint.Location=New-Object Drawing.Point(12,17); $script:rbPoint.Width=290; $script:rbPoint.Checked=$true
$script:rbNoPoint=New-Object Windows.Forms.RadioButton
$script:rbNoPoint.Text='作成しない'; $script:rbNoPoint.Location=New-Object Drawing.Point(330,17); $script:rbNoPoint.Width=130
$pointBox.Controls.AddRange(@($script:rbPoint,$script:rbNoPoint))
$script:btnPoint=New-Object Windows.Forms.Button
$script:btnPoint.Text='復元ポイントのみ作成'
$script:btnPoint.Location=New-Object Drawing.Point(477,12)
$script:btnPoint.Size=New-Object Drawing.Size(184,28)
[void]$pointBox.Controls.Add($script:btnPoint)
$script:list=New-Object Windows.Forms.ListView
$script:list.Dock='Fill'; $script:list.View='Details'; $script:list.CheckBoxes=$true
$script:list.FullRowSelect=$true; $script:list.GridLines=$true; $script:list.HideSelection=$false
[void]$script:list.Columns.Add('アプリ名',290)
[void]$script:list.Columns.Add('分類',110)
[void]$script:list.Columns.Add('状態',135)
[void]$script:list.Columns.Add('バージョン',145)
$script:list.Add_ItemChecked({ Update-Count })
$bottom=New-Object Windows.Forms.TableLayoutPanel
$bottom.Dock='Bottom'; $bottom.Height=225; $bottom.ColumnCount=1; $bottom.RowCount=3
[void]$bottom.RowStyles.Add((New-Object Windows.Forms.RowStyle([Windows.Forms.SizeType]::Absolute,46)))
[void]$bottom.RowStyles.Add((New-Object Windows.Forms.RowStyle([Windows.Forms.SizeType]::Absolute,20)))
[void]$bottom.RowStyles.Add((New-Object Windows.Forms.RowStyle([Windows.Forms.SizeType]::Percent,100)))
$form.Controls.Add($bottom)
$actions=New-Object Windows.Forms.FlowLayoutPanel
$actions.Dock='Fill'; $actions.Padding=New-Object Windows.Forms.Padding(8,5,0,0)
$bottom.Controls.Add($actions,0,0)
function Action-Button([string]$label,[int]$width) {
 $b=New-Object Windows.Forms.Button; $b.Text=$label; $b.Width=$width; $b.Height=30
 [void]$actions.Controls.Add($b); return $b
}
$script:btnRemove=Action-Button '選択アプリを削除' 150
$script:btnRestore=Action-Button '選択アプリを復元' 150
$script:btnReset=Action-Button '保存構成に戻す' 145

$script:progress=New-Object Windows.Forms.ProgressBar
$script:progress.Dock='Fill'; $bottom.Controls.Add($script:progress,0,1)
$script:txtLog=New-Object Windows.Forms.TextBox
$script:txtLog.Dock='Fill'; $script:txtLog.Multiline=$true
$script:txtLog.ScrollBars='Vertical'; $script:txtLog.ReadOnly=$true
$bottom.Controls.Add($script:txtLog,0,2)
$form.Controls.Add($script:list)
$script:list.BringToFront()
foreach ($entry in $script:Catalog) {
 $item=New-Object Windows.Forms.ListViewItem([string]$entry[0])
 [void]$item.SubItems.Add([string]$entry[2])
 [void]$item.SubItems.Add('確認中...')
 [void]$item.SubItems.Add('')
 $item.Tag=[string]$entry[1]
 [void]$script:list.Items.Add($item)
 $script:Rows[[string]$entry[1]]=$item
}
$script:btnAll.Add_Click({ foreach ($r in $script:list.Items) { if ($r.SubItems[2].Text -eq 'インストール済み') { $r.Checked=$true } } })
$script:btnNone.Add_Click({ foreach ($r in $script:list.Items) { $r.Checked=$false } })
$script:btnXbox.Add_Click({ foreach ($r in $script:list.Items) { if ($r.SubItems[1].Text -eq 'Xbox' -and $r.SubItems[2].Text -eq 'インストール済み') { $r.Checked=$true } } })
$script:btnXboxNone.Add_Click({ foreach ($r in $script:list.Items) { if ($r.SubItems[1].Text -eq 'Xbox') { $r.Checked=$false } } })
$script:btnRefresh.Add_Click({ Refresh-Apps })
$script:btnRemove.Add_Click({ Run-Operation '削除' @(Selected-Rows) })
$script:btnRestore.Add_Click({ Run-Operation '復元' @(Selected-Rows) })
$script:btnReset.Add_Click({
 if (-not (Test-Path -LiteralPath $script:SnapshotFile)) { [Windows.Forms.MessageBox]::Show('保存した構成がありません。'); return }
 try {
  $old=Get-Content -LiteralPath $script:SnapshotFile -Raw -ErrorAction Stop | ConvertFrom-Json
  $wanted=@($old.Packages | ForEach-Object { $_.Name } | Select-Object -Unique)
  $rows=@($script:list.Items | Where-Object { $_.Tag -in $wanted })
  Run-Operation '復元' $rows
 } catch { Write-Log ('保存構成の読込失敗：'+$_.Exception.Message) }
})
$script:btnPoint.Add_Click({
 if ($script:Busy) { return }
 if (-not (Confirm-Action '復元ポイントのみ作成' 'アプリを削除せず、システム復元ポイントの作成を試みます。テストモードでも実際に作成します。続行しますか？')) { return }
 Set-Busy $true
 try {
  if (Create-Point) { [Windows.Forms.MessageBox]::Show('復元ポイントの作成要求が成功しました。','結果') }
  else { [Windows.Forms.MessageBox]::Show('復元ポイントを作成できませんでした。ログを確認してください。','結果') }
 } finally { Set-Busy $false }
})
$form.Add_Shown({ Refresh-Apps; Write-Log '起動しました。テストモードON。対象パッケージは完全一致で照合します。' })
[void]$form.ShowDialog()
