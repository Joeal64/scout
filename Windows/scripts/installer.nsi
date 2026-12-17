Unicode True
!include "MUI2.nsh"
!include "x64.nsh"
!include "FileFunc.nsh"
Name "Scout"
OutFile "..\dist\${OUT}"
InstallDir "$LOCALAPPDATA\Programs\Scout"
RequestExecutionLevel user
SetCompressor zlib
!define MUI_ICON "..\dist\app\Scout.ico"
!define MUI_UNICON "..\dist\app\Scout.ico"
!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_RUN "$INSTDIR\Scout.exe"
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"
!define REG "Software\Microsoft\Windows\CurrentVersion\Uninstall\ScoutDesktop"
Function CheckClosed
  StrCpy $1 0
  wait:
  FindWindow $0 "Chrome_WidgetWin_1" "Scout"
  StrCmp $0 0 done
  IntOp $1 $1 + 1
  IntCmp $1 30 0 0 give
  Sleep 500
  Goto wait
  give:
  MessageBox MB_OK "Quit Scout from the system tray before continuing." /SD IDOK
  Abort
  done:
  Sleep 1000
FunctionEnd
Section "Scout"
  Call CheckClosed
  SetOutPath "$INSTDIR"
  File /r "..\dist\win-${ARCH}\*.*"
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  CreateShortcut "$SMPROGRAMS\Scout.lnk" "$INSTDIR\Scout.exe"
  WriteRegStr HKCU "${REG}" "DisplayName" "Scout"
  WriteRegStr HKCU "${REG}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${REG}" "DisplayIcon" "$INSTDIR\Scout.exe"
  WriteRegStr HKCU "${REG}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  ${GetParameters} $R0
  ClearErrors
  ${GetOptions} $R0 "/RELAUNCH" $R1
  IfErrors +2 0
  Exec '"$INSTDIR\Scout.exe"'
SectionEnd
Section "Uninstall"
  Delete "$SMPROGRAMS\Scout.lnk"
  DeleteRegKey HKCU "${REG}"
  DeleteRegValue HKCU "Software\Microsoft\Windows\CurrentVersion\Run" "Scout"
  Delete "$INSTDIR\*.dll"
  Delete "$INSTDIR\*.bin"
  Delete "$INSTDIR\*.dat"
  Delete "$INSTDIR\*.pak"
  Delete "$INSTDIR\*.json"
  Delete "$INSTDIR\LICENSE*"
  RMDir /r "$INSTDIR\resources"
  RMDir /r "$INSTDIR\locales"
  Delete "$INSTDIR\Scout.exe"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
SectionEnd
