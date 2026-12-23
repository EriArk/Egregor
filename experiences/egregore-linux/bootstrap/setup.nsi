; SPDX-License-Identifier: GPL-3.0-or-later
Unicode true
Name "Egregore"
OutFile "${OUTPUT}"
RequestExecutionLevel user
SetCompressor /SOLID lzma
SetCompressorDictSize 16
SilentInstall silent
SilentUnInstall silent
Icon "${ICON}"
UninstallIcon "${ICON}"
ManifestDPIAware true
VIProductVersion "1.0.0.0"
VIAddVersionKey "ProductName" "Egregore"
VIAddVersionKey "CompanyName" "AbyssTail"
VIAddVersionKey "FileDescription" "Egregore Launcher Setup"
VIAddVersionKey "LegalCopyright" "2026 EriArk and contributors"
VIAddVersionKey "FileVersion" "1.0.0"

Section
    InitPluginsDir
    SetOutPath "$PLUGINSDIR\launcher"
    File /r "${PAYLOAD}/*"
    WriteUninstaller "$PLUGINSDIR\launcher\Uninstall.exe"
    ClearErrors
    ExecWait '"$PLUGINSDIR\launcher\Egregore.exe" --setup' $0
    IfErrors failed
    SetErrorLevel $0
    Quit
  failed:
    MessageBox MB_OK|MB_ICONSTOP "Egregore Launcher could not start."
    SetErrorLevel 2
SectionEnd

Section "Uninstall"
    SetOutPath "$TEMP"
    ClearErrors
    ExecWait '"$INSTDIR\Egregore.exe" --uninstall' $0
    IfErrors stop
    StrCmp $0 0 cleanup stop
  cleanup:
    !include "${WORK}/cleanup.nsh"
    Delete "$INSTDIR\launcher.files"
    Delete "$INSTDIR\Uninstall.exe"
    RMDir "$INSTDIR"
    RMDir "$INSTDIR\.."
    SetErrorLevel 0
    Quit
  stop:
    SetErrorLevel 1
SectionEnd
