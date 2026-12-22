; SPDX-License-Identifier: GPL-3.0-or-later
Unicode true
RequestExecutionLevel user
ManifestDPIAware true
!include "MUI2.nsh"
!include "FileFunc.nsh"
!include "x64.nsh"
!include "LogicLib.nsh"
!define APP "Egregore"
!define REG "Software\Microsoft\Windows\CurrentVersion\Uninstall\Egregore"
!define SLOT "app-test-${BUILD}"
Name "Egregore  ·  Daily ${BUILD}"
OutFile "${OUTPUT}"
InstallDir "$LOCALAPPDATA\Programs\Egregore"
InstallDirRegKey HKCU "${REG}" "InstallLocation"
SetCompressor zlib
!define MUI_ICON "egregore.ico"
!define MUI_UNICON "egregore.ico"
!define MUI_ABORTWARNING
!define MUI_WELCOMEPAGE_TITLE "Egregore"
!define MUI_WELCOMEPAGE_TEXT "Install the standalone game for this Windows account.$\r$\n$\r$\nYou can adjust graphics and controls before signing in. Use your Fluxer account to create or resume a pilot.$\r$\n$\r$\nThe launcher checks for new Daily builds at startup."
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN "$INSTDIR\${SLOT}\egregore-launcher.exe"
!define MUI_FINISHPAGE_RUN_TEXT "Play Egregore"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"
Var update
Var previous

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_ICONSTOP "Egregore requires 64-bit Windows." /SD IDOK
    Abort
  ${EndIf}
  SetShellVarContext current
  ${GetParameters} $0
  ClearErrors
  ${GetOptions} $0 "/UPDATE" $1
  ${IfNot} ${Errors}
    StrCpy $update 1
  ${EndIf}
  ReadRegDWORD $previous HKCU "${REG}" "Build"
  ${If} $previous > ${BUILD}
    MessageBox MB_ICONSTOP "A newer version is already installed." /SD IDOK
    Abort
  ${EndIf}
FunctionEnd

Section "Egregore"
  ; Never replace another program's uninstaller in a manually selected folder.
  ${If} ${FileExists} "$INSTDIR\Uninstall.exe"
  ${AndIfNot} ${FileExists} "$INSTDIR\app-test-$previous\egregore-launcher.exe"
    MessageBox MB_ICONSTOP "Choose a separate folder for Egregore." /SD IDOK
    Abort
  ${EndIf}
  SetOutPath "$INSTDIR\${SLOT}"
  File /r "${DIST}\*"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortCut "$DESKTOP\Egregore.lnk" "$OUTDIR\egregore-launcher.exe"
  CreateShortCut "$SMPROGRAMS\Egregore.lnk" "$OUTDIR\egregore-launcher.exe"
  CreateShortCut "$SMPROGRAMS\Egregore (Compatibility).lnk" "$OUTDIR\egregore-launcher.exe" "--compatibility"
  WriteRegStr HKCU "${REG}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKCU "${REG}" "DisplayName" "Egregore"
  WriteRegStr HKCU "${REG}" "DisplayVersion" "Daily ${BUILD}"
  WriteRegStr HKCU "${REG}" "Publisher" "OctoFox"
  WriteRegStr HKCU "${REG}" "DisplayIcon" "$OUTDIR\egregore-launcher.exe"
  WriteRegStr HKCU "${REG}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${REG}" "Build" ${BUILD}
  WriteRegDWORD HKCU "${REG}" "NoModify" 1
  WriteRegDWORD HKCU "${REG}" "NoRepair" 1
  ${If} $previous != ""
  ${AndIf} $previous < ${BUILD}
    IfFileExists "$INSTDIR\app-test-$previous\egregore-launcher.exe" 0 +2
    RMDir /r "$INSTDIR\app-test-$previous"
  ${EndIf}
  ${If} $update == 1
    Exec '"$OUTDIR\egregore.exe"'
  ${EndIf}
SectionEnd

Section "Uninstall"
  SetShellVarContext current
  ReadRegStr $0 HKCU "${REG}" "InstallLocation"
  ${If} $0 == "$INSTDIR"
    Delete "$DESKTOP\Egregore.lnk"
    Delete "$SMPROGRAMS\Egregore.lnk"
    Delete "$SMPROGRAMS\Egregore (Compatibility).lnk"
    DeleteRegKey HKCU "${REG}"
  ${EndIf}
  RMDir /r "$INSTDIR\${SLOT}"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
SectionEnd
