$ErrorActionPreference = 'Stop'
Push-Location (Join-Path $PSScriptRoot '..')
try {
  $secret = Read-Host 'Set the reserved Buddy Mentor admin password (12 or more characters)' -AsSecureString
  $confirm = Read-Host 'Confirm new password' -AsSecureString
  $password = [System.Net.NetworkCredential]::new('', $secret).Password
  if ($password -cne [System.Net.NetworkCredential]::new('', $confirm).Password) { throw 'Passwords differ.' }
  if ($password.Length -lt 12 -or [Text.Encoding]::UTF8.GetByteCount($password) -gt 72) { throw 'Use 12 or more characters, up to 72 UTF-8 bytes.' }
  $OutputEncoding = [System.Text.UTF8Encoding]::new($false)
  $password | node scripts/activate-admin.cjs
  if ($LASTEXITCODE -ne 0) { throw 'Activation failed.' }
} finally {
  $password = $null
  Pop-Location
}
