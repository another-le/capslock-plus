; 1. Include the .ahk file(s) containing custom key functions here,
;   or just put the functions here.
;   * A key function must start with "keyFunc_" (case insensitive)

; 2. Add a setting under the [Keys] section in `CapsLock+settings.ini`

; Example:
; 1. There is a key function `keyFunc_example2` in demo.ahk.
; 2. Add below setting under the [Keys] section in `CapsLock+settings.ini`:
;   caps_f7=keyFunc_example2
; 3. Save, reload Capslock+ (CapsLock+F5)
; 4. Press `CapsLock+F7` to invoke the function

#include demo.ahk

keyFunc_example1(){
  msgbox, example1
}

; Starts the external Qbar application and returns 0 on success.
;
; CapsLock+ runs elevated, so a plain Run would launch the external app as
; administrator too - inherited from this process. That breaks apps which must
; stay at normal integrity (e.g. iTunes.SMTC.exe stops publishing media
; sessions), so an elevated CapsLock+ routes the launch through explorer.exe,
; which always runs unelevated.
;
; viaShell asks the shell to do the launch instead. explorer.exe is not usable
; when the app has to be summoned: it swallows the single-instance hand-off, so
; the running instance never learns it should show its panel.
launchExternalApp(path, viaShell){
    if(viaShell)
    {
        try
        {
            ComObjCreate("Shell.Application").ShellExecute(path, "", "", "open", 1)
            return 0
        }
        catch
        {
            ; fall through to a plain Run
        }
    }
    if(A_IsAdmin)
    {
        Run, explorer.exe "%path%",, UseErrorLevel
        return ErrorLevel
    }
    quotedPath:="""" . path . """"
    Run, %quotedPath%,, UseErrorLevel
    return ErrorLevel
}

keyFunc_qbarExternalApp(){
    global CLSets, CapsLock, CapsLock2
    CapsLock2:=""
    KeyWait, CapsLock, T0.5
    if(!GetKeyState("CapsLock", "P"))
        CapsLock:=""
    externalPath:=""
    if(IsObject(CLSets) && IsObject(CLSets.Global))
    {
        externalPath:=Trim(CLSets.Global.externalAppPath)
        if(externalPath="")
            externalPath:=Trim(CLSets.Global.listaryPath)
    }
    if(externalPath="")
    {
        message:="Set the external application path in Settings > Qbar first."
        MsgBox, 0x40030, CapsLock+, %message%
        return
    }
    if(!FileExist(externalPath))
    {
        message:="The external application path does not exist. Configure it again."
        MsgBox, 0x40030, CapsLock+, %message%
        return
    }
    externalExeName:=""
    SplitPath, externalPath, externalExeName
    StringLower, externalExeNameLower, externalExeName
    isListary:=externalExeNameLower="listary.exe"
    ; Some launchers keep their panel window hidden while sitting in the tray
    ; (Win顺 / WinShun, and most launcher-style apps). Their only way to be
    ; summoned is to start the executable again: the new process sees the
    ; running instance, asks it to show the panel, then exits by itself.
    ; `WinActivate` cannot do that - it would only bring the app's *settings*
    ; window to the front, which is exactly the "nothing happens" symptom.
    ;
    ; `qbarRelaunchSummon` in the [Global] section forces this behaviour for
    ; any app (1 = on, 0 = off). Without it, well-known launchers are detected
    ; by executable name.
    isRelaunchSummon:=false
    if(IsObject(CLSets) && IsObject(CLSets.Global))
    {
        relaunchSetting:=Trim(CLSets.Global.qbarRelaunchSummon)
        if(relaunchSetting="1")
            isRelaunchSummon:=true
        else if(relaunchSetting="0")
            isRelaunchSummon:=false
        else
            isRelaunchSummon:=InStr(",winshun.exe,", "," . externalExeNameLower . ",")>0
    }
    if(isListary)
        selText:=getSelText()

    if(isRelaunchSummon)
    {
        ; Always start the executable again, even while it is already running.
        ; The throwaway instance detects the running one, asks it to show the
        ; panel and quits - that hand-off is the only way to summon these
        ; launchers, because their panel window is hidden while they sit in
        ; the tray and `WinActivate` would only surface their settings window.
        ; Process, Exist is not consulted on purpose: it is unreliable for
        ; some of these apps and would skip the relaunch.
        startError:=launchExternalApp(externalPath, true)
        if(startError)
        {
            message:="The external application could not be started. Check its path."
            MsgBox, 0x40030, CapsLock+, %message%
            return
        }
        Sleep, 400
        WinWait, ahk_exe %externalExeName%, , 1.5
        WinActivate, ahk_exe %externalExeName%
        return
    }

    Process, Exist, %externalExeName%
    if(!ErrorLevel)
    {
        startError:=launchExternalApp(externalPath, false)
        if(startError)
        {
            message:="The external application could not be started. Check its path."
            MsgBox, 0x40030, CapsLock+, %message%
            return
        }
        Sleep, % A_IsAdmin ? 900 : 300
    }
    if(isListary)
    {
        SendInput, !{Space}
        WinWait, ahk_exe %externalExeName%, , 0.8
        if(selText!="")
        {
            selText:="gg " . selText
            SendInput, %selText%
            SendInput, {Home}
        }
    }
    else
    {
        WinWait, ahk_exe %externalExeName%, , 1.5
        WinActivate, ahk_exe %externalExeName%
    }
    return
}

; Keep the legacy function name working for existing configuration files.
keyFunc_qbarListary(){
    keyFunc_qbarExternalApp()
    return
}

; end demo


#include translate.ahk


; This function calls the Youdao translation web API to achieve free translation functionality.
; It is an unconventional method, but I hope it can give you some inspiration.
; How to use:
; 1. add below setting under the [Keys] section in `CapsLock+settings.ini`:
;   caps_f9=keyFunc_translate_cus
; 2. Save, reload Capslock+ (CapsLock+F5)
; 3. Press `CapsLock+F9` to invoke the function
keyFunc_translate_cus(){
    global
    selText:=getSelText()
    if(selText)
    {
        ydTranslate_cus(selText)
    }
    else
    {
        ClipboardOld:=ClipboardAll
        Clipboard:=""
        SendInput, ^{Left}^+{Right}^{insert}
        ClipWait, 0.05
        selText:=Clipboard
        ydTranslate_cus(selText)
        Clipboard:=ClipboardOld
    }
    SetTimer, setTransGuiActive, -400
    Return

}
