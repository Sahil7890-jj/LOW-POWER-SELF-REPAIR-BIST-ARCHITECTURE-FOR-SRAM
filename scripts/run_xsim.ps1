$ErrorActionPreference="Stop"
Set-Location (Join-Path $PSScriptRoot "..")
New-Item -ItemType Directory -Force build | Out-Null
$rtl=Get-Content sim/rtl.f | ForEach-Object { "../$_" }
Push-Location build
try {
  xvlog -sv -i ../src/include @rtl ../test/integration/tb_lp_bisr_top.v
  if ($LASTEXITCODE) {throw "compile failed"}
  xelab tb_lp_bisr_top -s integrated
  if ($LASTEXITCODE) {throw "elaboration failed"}
  xsim integrated -runall | Tee-Object regression.log
  if ($LASTEXITCODE -or !(Select-String -Path regression.log -Pattern "^PASS integrated regression") -or (Select-String -Path regression.log -Pattern "^(Fatal|Error):")) {throw "regression failed"}
} finally {Pop-Location}
