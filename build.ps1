param([Parameter(Mandatory=$true)][string]$Zig)
$ErrorActionPreference='Stop'
Push-Location $PSScriptRoot
try {
 $env:ZIG_GLOBAL_CACHE_DIR=Join-Path $PWD '.build-cache'
 $cc=@('cc','-target','mipsel-linux-musl','-march=mips1','-msoft-float','-mno-abicalls','-fno-pic','-G0','-ffreestanding','-fno-builtin','-fno-stack-protector','-Os','-c')
 & $Zig @cc panel.c -o panel.o
 if($LASTEXITCODE){throw 'C compile failed'}
 & $Zig @cc start.S -o start.o
 if($LASTEXITCODE){throw 'Assembly compile failed'}
 & $Zig build-exe start.o panel.o -target mipsel-linux-musl -mcpu=mips1 -fno-compiler-rt -static -fentry=_start -fstrip -femit-bin=panel
 if($LASTEXITCODE){throw 'Link failed'}
} finally {Pop-Location}
