; CapsLock+ tray icon persistence guard for elevated (Administrator) runs.
;
; Why the tray icon disappears after boot or Explorer/Taskbar restarts:
; CapsLock+ runs elevated (High Integrity via scheduled task / RunAs), while
; explorer.exe runs at Medium Integrity. When the taskbar initializes after
; logon or restarts later, explorer.exe broadcasts "TaskbarCreated", which
; Windows UIPI drops before it reaches elevated windows unless explicitly
; allowed via ChangeWindowMessageFilterEx.
;
; This module:
; 1. Whitelists "TaskbarCreated" across UIPI and re-registers the tray icon.
; 2. Watches Shell_TrayWnd HWND changes (handles early-boot race before
;    Explorer creates the taskbar).
; 3. Runs a zero-flicker Shell_NotifyIconW(NIM_MODIFY, uFlags=0) liveness probe
;    (only active once verified supported at startup) to catch silent Windows 11
;    XAML system-tray resets without reloading the script.
;
; Note: lib_init.ahk ends the auto-execute section, so all globals are
; initialized inside trayGuard_init().

global trayGuardMsgId
global trayGuardLastTrayHwnd
global trayGuardProbeReady
global trayGuardCheckInterval

trayGuard_init(){
    global trayGuardMsgId, trayGuardLastTrayHwnd, trayGuardProbeReady, trayGuardCheckInterval

    trayGuardMsgId:=0
    trayGuardLastTrayHwnd:=0
    trayGuardProbeReady:=false
    trayGuardCheckInterval:=5000

    trayGuardMsgId:=DllCall("user32\RegisterWindowMessageW", "Str", "TaskbarCreated", "UInt")
    if(trayGuardMsgId)
    {
        ; MSGFLT_ALLOW = 1
        DllCall("user32\ChangeWindowMessageFilterEx", "Ptr", A_ScriptHwnd, "UInt", trayGuardMsgId, "UInt", 1, "Ptr", 0)
        OnMessage(trayGuardMsgId, "trayGuard_onTaskbarCreated")
    }

    trayGuardLastTrayHwnd:=DllCall("user32\FindWindowW", "Str", "Shell_TrayWnd", "Ptr", 0, "Ptr")
    if(trayGuardLastTrayHwnd)
    {
        if(trayGuard_isIconPresent())
            trayGuardProbeReady:=true
        else
            SetTimer, trayGuardRebuildTimer, -1000
    }
    SetTimer, trayGuardCheckTimer, %trayGuardCheckInterval%
    return
}

trayGuard_onTaskbarCreated(wParam, lParam, msg, hwnd){
    SetTimer, trayGuardRebuildTimer, -800
    return
}

trayGuardRebuildTimer:
trayGuard_rebuildIcon()
return

trayGuardCheckTimer:
trayGuard_check()
return

trayGuard_isIconPresent(){
    ; AutoHotkey v1 registers its tray icon on A_ScriptHwnd with uID = 1028 (AHK_NOTIFYICON).
    ; Sending NIM_MODIFY (1) with uFlags = 0 mutates nothing and returns non-zero iff the
    ; icon entry currently exists in Explorer's notification area.
    nidSize:=A_PtrSize=8 ? 976 : (A_IsUnicode ? 956 : 504)
    VarSetCapacity(nid, nidSize, 0)
    NumPut(nidSize, nid, 0, "UInt")
    NumPut(A_ScriptHwnd, nid, A_PtrSize=8 ? 8 : 4, "Ptr")
    NumPut(1028, nid, A_PtrSize=8 ? 16 : 8, "UInt")
    NumPut(0, nid, A_PtrSize=8 ? 20 : 12, "UInt")
    if(A_IsUnicode)
        return DllCall("shell32\Shell_NotifyIconW", "UInt", 1, "Ptr", &nid) != 0
    return DllCall("shell32\Shell_NotifyIconA", "UInt", 1, "Ptr", &nid) != 0
}

trayGuard_rebuildIcon(){
    global trayGuardLastTrayHwnd, trayGuardProbeReady

    trayHwnd:=DllCall("user32\FindWindowW", "Str", "Shell_TrayWnd", "Ptr", 0, "Ptr")
    if(!trayHwnd)
        return

    Menu, Tray, NoIcon
    iconFile:=A_ScriptDir . "\capslock+icon.ico"
    if(FileExist(iconFile))
        Menu, Tray, Icon, %iconFile%, , 1
    else
        Menu, Tray, Icon, , , 1
    Menu, Tray, Icon

    trayGuardLastTrayHwnd:=trayHwnd
    if(trayGuard_isIconPresent())
        trayGuardProbeReady:=true
    return
}

trayGuard_check(){
    global trayGuardLastTrayHwnd, trayGuardProbeReady

    trayHwnd:=DllCall("user32\FindWindowW", "Str", "Shell_TrayWnd", "Ptr", 0, "Ptr")
    if(!trayHwnd)
        return

    if(trayHwnd!=trayGuardLastTrayHwnd)
    {
        trayGuard_rebuildIcon()
        return
    }

    if(trayGuardProbeReady && !trayGuard_isIconPresent())
    {
        trayGuard_rebuildIcon()
        return
    }
    return
}
