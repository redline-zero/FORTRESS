FORTRESS TESTNET BUILD PACK — PowerShell 5.1 compatible

1) Extract this folder into C:\FORTRESS (merge with the existing project).
2) Open Windows PowerShell and run:
   cd C:\FORTRESS
   powershell -NoProfile -ExecutionPolicy Bypass -File .\FORTRESS-TESTNET-BUILD-PACK\BUILD-FORTRESS-TESTNET.ps1

This package fixes here-string terminators for Windows PowerShell 5.1.
The script creates backups before editing. It builds a console diagnostic EXE,
not a complete graphical wallet. No signing or broadcasting is implemented.
Use test networks only.
