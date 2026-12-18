param([string]$Action, [string]$Dir)
$k = [Microsoft.Win32.Registry]::CurrentUser.OpenSubKey('Environment', $true)
$cur = [string]$k.GetValue('Path', '', [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames)
$norm = $Dir.TrimEnd('\')
$rest = @($cur -split ';' | Where-Object { $_ -ne '' -and $_.TrimEnd('\') -ine $norm })
if ($Action -eq 'Add') { $new = $rest + $norm } else { $new = $rest }
$k.SetValue('Path', ($new -join ';'), [Microsoft.Win32.RegistryValueKind]::ExpandString)
$k.Close()
