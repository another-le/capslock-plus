; CapsLock+ IME Mode Persistence
;
; Window-switch Chinese/English mode persistence (imeGlobalSync=1, default 0):
;   - Ported from mangokingTW/ImeModePersistence (MIT) with zh-CN bits=0
;     fast path + passive Shift fast-adopt + 3-stage escalation.
;
; Note: lib_init.ahk ends the auto-execute section, so all globals are
; initialized inside imeSync_init().

global imeSyncEnabled
global imeSyncDebug
global imeSyncRunning
global imeSyncCurrentPid
global imeSyncFgHook
global imeSyncFocusHook
global imeSyncEventCallback
global imeSyncEventPendingType
global imeSyncEventPendingHwnd

; Observed foreground context
global imeSyncObsThread
global imeSyncObsLayout
global imeSyncObsFocus
global imeSyncContextGen

; Restore scheduler (schedule.cpp) + 3-stage write escalation
global imeSyncPendingWindow
global imeSyncRestoreAttempt
global imeSyncFocusDelays
global imeSyncDriftDelays
global imeSyncIsDriftRound
global imeSyncWriteStage
global imeSyncShiftFallbackGen
global imeSyncIgnoreShiftUntil

; Persistence engine (persist.h / persist.cpp)
global imeSyncDesired
global imeSyncObserved
global imeSyncNativeBits
global imeSyncContextSince
global imeSyncSwitchAt
global imeSyncSuppressUntil
global imeSyncAdoptCand
global imeSyncAdoptSince
global imeSyncShiftHwnd
global imeSyncShiftPrevMode
global imeSyncShiftRetry

imeSync_init(){
    global imeSyncEnabled, imeSyncDebug, imeSyncRunning, imeSyncCurrentPid
    global imeSyncFgHook, imeSyncFocusHook, imeSyncEventCallback
    global imeSyncEventPendingType, imeSyncEventPendingHwnd
    global imeSyncObsThread, imeSyncObsLayout, imeSyncObsFocus, imeSyncContextGen
    global imeSyncPendingWindow, imeSyncRestoreAttempt, imeSyncFocusDelays
    global imeSyncDriftDelays, imeSyncIsDriftRound, imeSyncWriteStage
    global imeSyncShiftFallbackGen, imeSyncIgnoreShiftUntil
    global imeSyncDesired, imeSyncObserved, imeSyncNativeBits, imeSyncContextSince, imeSyncSwitchAt
    global imeSyncSuppressUntil, imeSyncAdoptCand, imeSyncAdoptSince
    global imeSyncShiftHwnd, imeSyncShiftPrevMode, imeSyncShiftRetry

    imeSyncEnabled:=false
    imeSyncDebug:=false
    imeSyncRunning:=false
    imeSyncCurrentPid:=DllCall("kernel32\GetCurrentProcessId", "UInt")
    imeSyncFgHook:=0
    imeSyncFocusHook:=0
    imeSyncEventCallback:=0
    imeSyncEventPendingType:=0
    imeSyncEventPendingHwnd:=0

    imeSyncObsThread:=0
    imeSyncObsLayout:=0
    imeSyncObsFocus:=0
    imeSyncContextGen:=0

    imeSyncPendingWindow:=0
    imeSyncRestoreAttempt:=0
    imeSyncFocusDelays:=[60, 60, 60, 120, 250, 500]
    imeSyncDriftDelays:=[20, 40, 60, 120, 250, 500]
    imeSyncIsDriftRound:=false
    imeSyncWriteStage:=0
    imeSyncShiftFallbackGen:=0
    imeSyncIgnoreShiftUntil:=0

    ; Mode enum: 0 = Unknown, 1 = Native, 2 = Alphanumeric
    imeSyncDesired:=0
    imeSyncObserved:=0
    imeSyncNativeBits:=1025
    imeSyncContextSince:=0
    imeSyncSwitchAt:=0
    imeSyncSuppressUntil:=0
    imeSyncAdoptCand:=0
    imeSyncAdoptSince:=0
    imeSyncShiftHwnd:=0
    imeSyncShiftPrevMode:=0
    imeSyncShiftRetry:=0

    OnExit("imeSync_onExit")
    imeSync_refreshSettings()
    return
}

imeSync_readBoolSetting(keyName){
    global CLSets
    if(IsObject(CLSets) && IsObject(CLSets.Global) && CLSets.Global.HasKey(keyName))
        return CLSets.Global[keyName]="1"
    IniRead, rawVal, CapsLock+settings.ini, Global, %keyName%, 0
    return rawVal="1"
}

imeSync_debugLog(msg){
    global imeSyncDebug
    if(!imeSyncDebug)
        return
    FormatTime, ts, , HH:mm:ss
    FileAppend, % ts . "." . SubStr("00" . A_MSec, -2) . " " . msg . "`n", %A_ScriptDir%\ime_sync_debug.log, UTF-8
    return
}

imeSync_refreshSettings(){
    global imeSyncEnabled, imeSyncDebug, imeSyncRunning
    global imeSyncDesired, imeSyncAdoptCand

    wantSync:=imeSync_readBoolSetting("imeGlobalSync")
    imeSyncDebug:=imeSync_readBoolSetting("imeSyncDebug")

    prevSync:=imeSyncEnabled
    imeSyncEnabled:=wantSync

    if(prevSync && !wantSync)
    {
        imeSync_cancelRestore()
        imeSyncDesired:=0
        imeSyncAdoptCand:=0
    }

    if(wantSync)
    {
        if(!imeSyncRunning)
            imeSync_startEngine()
        else if(!prevSync)
        {
            ; Re-seed from current foreground context when newly enabled.
            imeSyncDesired:=0
            fgHwnd:=DllCall("user32\GetForegroundWindow", "Ptr")
            if(fgHwnd)
                imeSync_noteContextSwitch(fgHwnd)
        }
    }
    else if(imeSyncRunning)
    {
        imeSync_stopEngine()
    }
    return
}

imeSync_startEngine(){
    global imeSyncRunning, imeSyncFgHook, imeSyncFocusHook, imeSyncEventCallback
    global imeSyncObsThread, imeSyncObsLayout, imeSyncObsFocus
    global imeSyncDesired, imeSyncObserved, imeSyncAdoptCand

    imeSyncRunning:=true
    imeSyncObsThread:=0
    imeSyncObsLayout:=0
    imeSyncObsFocus:=0
    imeSyncDesired:=0
    imeSyncObserved:=0
    imeSyncAdoptCand:=0

    if(!imeSyncEventCallback)
        imeSyncEventCallback:=RegisterCallback("imeSync_winEventProc", "Fast")

    if(imeSyncEventCallback)
    {
        ; WINEVENT_OUTOFCONTEXT | WINEVENT_SKIPOWNPROCESS = 0x0002
        if(!imeSyncFgHook)
            imeSyncFgHook:=DllCall("user32\SetWinEventHook"
                , "UInt", 0x0003, "UInt", 0x0003
                , "Ptr", 0, "Ptr", imeSyncEventCallback
                , "UInt", 0, "UInt", 0, "UInt", 0x0002, "Ptr")
        if(!imeSyncFocusHook)
            imeSyncFocusHook:=DllCall("user32\SetWinEventHook"
                , "UInt", 0x8005, "UInt", 0x8005
                , "Ptr", 0, "Ptr", imeSyncEventCallback
                , "UInt", 0, "UInt", 0, "UInt", 0x0002, "Ptr")
    }

    fgHwnd:=DllCall("user32\GetForegroundWindow", "Ptr")
    if(fgHwnd)
        imeSync_noteContextSwitch(fgHwnd)

    SetTimer, imeSyncObserveTimer, 50
    return
}

imeSync_stopEngine(){
    global imeSyncRunning, imeSyncFgHook, imeSyncFocusHook
    global imeSyncObsThread, imeSyncObsLayout, imeSyncObsFocus
    global imeSyncDesired, imeSyncObserved, imeSyncAdoptCand

    imeSyncRunning:=false
    SetTimer, imeSyncObserveTimer, Off
    SetTimer, imeSyncRestoreTimer, Off
    SetTimer, imeSyncWinEventTimer, Off
    SetTimer, imeSyncShiftAdoptTimer, Off
    imeSync_cancelRestore()

    if(imeSyncFgHook)
    {
        DllCall("user32\UnhookWinEvent", "Ptr", imeSyncFgHook)
        imeSyncFgHook:=0
    }
    if(imeSyncFocusHook)
    {
        DllCall("user32\UnhookWinEvent", "Ptr", imeSyncFocusHook)
        imeSyncFocusHook:=0
    }

    imeSyncObsThread:=0
    imeSyncObsLayout:=0
    imeSyncObsFocus:=0
    imeSyncDesired:=0
    imeSyncObserved:=0
    imeSyncAdoptCand:=0
    return
}

imeSync_onExit(){
    imeSync_stopEngine()
    return 0
}

; ============================================================================
; WinEvent Hook Dispatch (non-blocking; hands off to timer immediately)
; ============================================================================

imeSync_winEventProc(hHook, event, hwnd, idObject, idChild, dwEventThread, dwmsEventTime){
    global imeSyncRunning, imeSyncEventPendingType, imeSyncEventPendingHwnd
    if(!imeSyncRunning || !hwnd)
        return
    if(event=0x0003)
    {
        imeSyncEventPendingType:=1
        imeSyncEventPendingHwnd:=hwnd
        SetTimer, imeSyncWinEventTimer, -1
    }
    else if(event=0x8005 && idObject=0)
    {
        if(imeSyncEventPendingType!=1)
        {
            imeSyncEventPendingType:=2
            imeSyncEventPendingHwnd:=hwnd
            SetTimer, imeSyncWinEventTimer, -1
        }
    }
    return
}

imeSyncWinEventTimer:
imeSync_handleQueuedWinEvent()
return

imeSyncObserveTimer:
imeSync_observeTick()
return

imeSyncRestoreTimer:
imeSync_restoreTick()
return

imeSyncShiftAdoptTimer:
imeSync_adoptAfterShift()
return

imeSync_onShiftTap(){
    global imeSyncEnabled, imeSyncSwitchAt, imeSyncObserved
    global imeSyncShiftHwnd, imeSyncShiftPrevMode, imeSyncShiftRetry, imeSyncIgnoreShiftUntil
    if(!imeSyncEnabled)
        return
    if(A_TickCount < imeSyncIgnoreShiftUntil)
        return
    if(GetKeyState("Control", "P") || GetKeyState("Alt", "P")
        || GetKeyState("LWin", "P") || GetKeyState("RWin", "P")
        || GetKeyState("CapsLock", "P"))
        return
    imeSyncShiftHwnd:=DllCall("user32\GetForegroundWindow", "Ptr")
    imeSyncShiftPrevMode:=imeSyncObserved
    imeSyncShiftRetry:=0
    ; Clear post-switch enforce window immediately so we never fight a real user Shift.
    imeSyncSwitchAt:=0
    imeSync_cancelRestore()
    SetTimer, imeSyncShiftAdoptTimer, -45
    return
}

imeSync_adoptAfterShift(){
    global imeSyncEnabled
    global imeSyncShiftHwnd, imeSyncShiftPrevMode, imeSyncShiftRetry
    global imeSyncDesired, imeSyncObserved, imeSyncAdoptCand, imeSyncSuppressUntil

    targetHwnd:=imeSyncShiftHwnd
    fgHwnd:=DllCall("user32\GetForegroundWindow", "Ptr")
    if(!targetHwnd || !DllCall("user32\IsWindow", "Ptr", targetHwnd))
        targetHwnd:=fgHwnd
    if(!targetHwnd || imeSync_ownWindow(targetHwnd) || imeSync_isShellWindow(targetHwnd))
    {
        imeSyncShiftHwnd:=0
        return
    }

    if(imeSync_queryState(targetHwnd, valid, o, b, mode) && valid && mode!=0)
    {
        ; Wait up to two extra short ticks if the IME has not committed Shift yet.
        if(imeSyncShiftPrevMode!=0 && mode=imeSyncShiftPrevMode && imeSyncShiftRetry<2)
        {
            imeSyncShiftRetry++
            SetTimer, imeSyncShiftAdoptTimer, -70
            return
        }
        imeSyncShiftHwnd:=0
        changed:=(imeSyncShiftPrevMode=0 || mode!=imeSyncShiftPrevMode)
        imeSyncObserved:=mode
        imeSyncAdoptCand:=0
        if(imeSyncEnabled)
        {
            imeSyncDesired:=mode
            imeSyncSuppressUntil:=A_TickCount + 250
            imeSync_debugLog("shift-adopt hwnd=" . targetHwnd . " mode=" . mode . " changed=" . changed)
            ; If the user switched windows before Shift adoption finished, immediately
            ; sync the newly focused window to the freshly adopted mode.
            if(fgHwnd && fgHwnd!=targetHwnd && !imeSync_ownWindow(fgHwnd) && !imeSync_isShellWindow(fgHwnd))
            {
                imeSync_noteContextSwitch(fgHwnd)
                return
            }
        }
        return
    }
    imeSyncShiftHwnd:=0
    return
}

imeSync_handleQueuedWinEvent(){
    global imeSyncRunning, imeSyncEventPendingType, imeSyncEventPendingHwnd, imeSyncObsFocus
    if(!imeSyncRunning)
        return
    evType:=imeSyncEventPendingType
    evHwnd:=imeSyncEventPendingHwnd
    imeSyncEventPendingType:=0
    imeSyncEventPendingHwnd:=0
    if(!evHwnd)
        return

    if(evType=1)
    {
        fgNow:=DllCall("user32\GetForegroundWindow", "Ptr")
        imeSync_noteContextSwitch(fgNow ? fgNow : evHwnd)
    }
    else if(evType=2)
    {
        fg:=DllCall("user32\GetForegroundWindow", "Ptr")
        if(fg && (evHwnd=fg || DllCall("user32\GetAncestor", "Ptr", evHwnd, "UInt", 2, "Ptr")=fg))
        {
            focusNow:=imeSync_currentFocusWindow(fg)
            if(focusNow && focusNow!=imeSyncObsFocus)
                imeSync_noteContextSwitch(fg)
        }
    }
    return
}

; ============================================================================
; Window Vetting (exact port of main.cpp + ime_interop.cpp)
; ============================================================================

imeSync_ownWindow(hwnd){
    global imeSyncCurrentPid
    pid:=0
    DllCall("user32\GetWindowThreadProcessId", "Ptr", hwnd, "UInt*", pid, "UInt")
    return pid=imeSyncCurrentPid
}

imeSync_ghostWindow(hwnd){
    if(!DllCall("user32\IsWindowVisible", "Ptr", hwnd))
        return true
    cloaked:=0
    ; DWMWA_CLOAKED = 14
    if(DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hwnd, "UInt", 14, "UInt*", cloaked, "UInt", 4, "Int")=0)
        return cloaked!=0
    return false
}

imeSync_windowClassLower(hwnd){
    if(!hwnd)
        return ""
    VarSetCapacity(buf, 512, 0)
    len:=DllCall("user32\GetClassNameW", "Ptr", hwnd, "Ptr", &buf, "Int", 256, "Int")
    if(len<=0)
        return ""
    cls:=StrGet(&buf, len, "UTF-16")
    StringLower, cls, cls
    return cls
}

imeSync_processNameLower(hwnd){
    if(!hwnd)
        return ""
    WinGet, proc, ProcessName, ahk_id %hwnd%
    StringLower, proc, proc
    return proc
}

imeSync_isShellUi(procLower){
    return (procLower="searchhost.exe"
        || procLower="startmenuexperiencehost.exe"
        || procLower="shellexperiencehost.exe"
        || procLower="textinputhost.exe"
        || procLower="lockapp.exe")
}

imeSync_isShellWindow(hwnd){
    cls:=imeSync_windowClassLower(hwnd)
    if(cls=""
        || cls="shell_traywnd"
        || cls="shell_secondarytraywnd"
        || cls="progman"
        || cls="workerw"
        || cls="notifyiconoverflowwindow"
        || cls="toplevelwindowforoverflowxamlisland"
        || cls="xaml_windowedpopupclass"
        || cls="windows.ui.core.corewindow"
        || cls="multitaskingviewframe"
        || cls="taskswitcherwnd"
        || cls="xamlexplorerhostislandwindow"
        || cls="foregroundstaging"
        || cls="tasklistthumbnailwnd"
        || cls="#32768")
        return true

    proc:=imeSync_processNameLower(hwnd)
    if(proc="explorer.exe")
    {
        if(cls!="cabinetwclass" && cls!="explorewclass"
            && cls!="operationstatuswindow" && cls!="#32770")
            return true
    }
    return false
}

imeSync_isExplorerOrDialog(topCls){
    return (topCls="cabinetwclass" || topCls="explorewclass" || topCls="#32770")
}

imeSync_allowUnelevatedFocusChild(topCls, focusCls){
    if(!imeSync_isExplorerOrDialog(topCls))
        return false
    return (focusCls="edit" || focusCls="richedit20w" || focusCls="richedit50w")
}

imeSync_isNonTextShellFocus(topHwnd, focusHwnd){
    topCls:=imeSync_windowClassLower(topHwnd)
    if(!imeSync_isExplorerOrDialog(topCls))
        return false
    focusCls:=focusHwnd ? imeSync_windowClassLower(focusHwnd) : ""
    if(focusCls="")
        return true
    return (focusCls="directuihwnd"
        || focusCls="syslistview32"
        || focusCls="systreeview32"
        || focusCls="toolbarwindow32"
        || focusCls="button"
        || focusCls="static"
        || focusCls="sysheader32"
        || focusCls="scrollbar"
        || focusCls="shelldll_defview"
        || focusCls="shelltabwindowclass"
        || focusCls="cabinetwclass"
        || focusCls="explorewclass"
        || focusCls="#32770")
}

; ============================================================================
; IMM32 <-> TSF Interop (exact port of ime_interop.cpp + ime_state.cpp)
; ============================================================================

imeSync_focusChild(topHwnd){
    if(!topHwnd || !DllCall("user32\IsWindow", "Ptr", topHwnd))
        return 0
    gtiSize:=24+6*A_PtrSize
    focusOff:=8+A_PtrSize

    VarSetCapacity(gti, gtiSize, 0)
    NumPut(gtiSize, gti, 0, "UInt")
    if(DllCall("user32\GetGUIThreadInfo", "UInt", 0, "Ptr", &gti))
    {
        hf:=NumGet(gti, focusOff, "Ptr")
        if(hf && DllCall("user32\IsWindow", "Ptr", hf))
        {
            ; GA_ROOT = 2
            if(hf=topHwnd || DllCall("user32\GetAncestor", "Ptr", hf, "UInt", 2, "Ptr")=topHwnd)
                return hf
        }
    }

    tid:=DllCall("user32\GetWindowThreadProcessId", "Ptr", topHwnd, "UInt*", 0, "UInt")
    if(tid)
    {
        VarSetCapacity(gti2, gtiSize, 0)
        NumPut(gtiSize, gti2, 0, "UInt")
        if(DllCall("user32\GetGUIThreadInfo", "UInt", tid, "Ptr", &gti2))
        {
            hf2:=NumGet(gti2, focusOff, "Ptr")
            if(hf2 && DllCall("user32\IsWindow", "Ptr", hf2))
                return hf2
        }
    }
    return 0
}

imeSync_currentFocusWindow(topHwnd){
    if(!topHwnd || !DllCall("user32\IsWindow", "Ptr", topHwnd))
        return 0
    fc:=imeSync_focusChild(topHwnd)
    return fc ? fc : topHwnd
}

imeSync_inputThread(topHwnd){
    if(!topHwnd || !DllCall("user32\IsWindow", "Ptr", topHwnd))
        return 0
    fc:=imeSync_focusChild(topHwnd)
    if(fc)
    {
        ft:=DllCall("user32\GetWindowThreadProcessId", "Ptr", fc, "UInt*", 0, "UInt")
        if(ft)
            return ft
    }
    return DllCall("user32\GetWindowThreadProcessId", "Ptr", topHwnd, "UInt*", 0, "UInt")
}

imeSync_targetsFor(hwnd){
    targets:=[]
    focus:=imeSync_focusChild(hwnd)
    if(focus && focus!=hwnd)
    {
        allow:=A_IsAdmin || imeSync_allowUnelevatedFocusChild(imeSync_windowClassLower(hwnd), imeSync_windowClassLower(focus))
        if(allow)
            targets.Push(focus)
    }
    targets.Push(hwnd)
    return targets
}

imeSync_defaultImeWindow(hwnd){
    if(!hwnd || !DllCall("user32\IsWindow", "Ptr", hwnd))
        return 0
    tid:=DllCall("user32\GetWindowThreadProcessId", "Ptr", hwnd, "UInt*", 0, "UInt")
    if(!tid)
        return 0
    hkl:=DllCall("user32\GetKeyboardLayout", "UInt", tid, "Ptr")
    if(!DllCall("imm32\ImmIsIME", "Ptr", hkl))
        return 0
    imeWnd:=DllCall("imm32\ImmGetDefaultIMEWnd", "Ptr", hwnd, "Ptr")
    return (imeWnd && DllCall("user32\IsWindow", "Ptr", imeWnd)) ? imeWnd : 0
}

imeSync_sendImeControl(imeWnd, cmd, val, ByRef outRes){
    outRes:=0
    ; WM_IME_CONTROL = 0x0283, SMTO_ABORTIFHUNG | SMTO_ERRORONEXIT = 0x0022, timeout = 120 ms
    return DllCall("user32\SendMessageTimeoutW"
        , "Ptr", imeWnd
        , "UInt", 0x0283
        , "UPtr", cmd
        , "Ptr", val
        , "UInt", 0x0022
        , "UInt", 120
        , "UPtr*", outRes
        , "UPtr") != 0
}

imeSync_queryState(hwnd, ByRef outValid, ByRef outOpen, ByRef outBits, ByRef outMode){
    outValid:=false
    outOpen:=false
    outBits:=0
    outMode:=0

    targets:=imeSync_targetsFor(hwnd)
    for _, target in targets
    {
        imeWnd:=imeSync_defaultImeWindow(target)
        if(!imeWnd)
            continue
        if(!imeSync_sendImeControl(imeWnd, 0x0005, 0, openVal))
            continue
        if(!imeSync_sendImeControl(imeWnd, 0x0001, 0, bitsVal))
            continue
        outValid:=true
        outOpen:=(openVal!=0)
        outBits:=bitsVal
        ; !open -> Alphanumeric(2); open && (bits & 1) -> Native(1); else Alphanumeric(2)
        outMode:=(!outOpen) ? 2 : ((bitsVal & 1) ? 1 : 2)
        return true
    }
    return false
}

imeSync_writeOpen(hwnd, openFlag){
    targets:=imeSync_targetsFor(hwnd)
    for _, target in targets
    {
        imeWnd:=imeSync_defaultImeWindow(target)
        if(!imeWnd)
            continue
        if(imeSync_sendImeControl(imeWnd, 0x0006, openFlag ? 1 : 0, unused))
            return true
    }
    return false
}

imeSync_writeConversion(hwnd, bits){
    targets:=imeSync_targetsFor(hwnd)
    for _, target in targets
    {
        imeWnd:=imeSync_defaultImeWindow(target)
        if(!imeWnd)
            continue
        if(imeSync_sendImeControl(imeWnd, 0x0002, bits, unused))
            return true
    }
    return false
}

imeSync_isSimplifiedChineseIme(hwnd){
    tid:=imeSync_inputThread(hwnd)
    if(!tid)
        return false
    hkl:=DllCall("user32\GetKeyboardLayout", "UInt", tid, "Ptr")
    primary:=(hkl & 0xFFFF) & 0x3FF
    sublang:=((hkl & 0xFFFF) >> 10) & 0x3F
    return (primary=0x04 && sublang=0x02)
}

imeSync_setMode(hwnd, desiredMode, clearAllBits:=false){
    global imeSyncNativeBits
    if(desiredMode=0)
        return true
    if(!imeSync_queryState(hwnd, valid, curOpen, curBits, curMode) || !valid)
        return false
    if(curMode=desiredMode)
        return true

    isChs:=imeSync_isSimplifiedChineseIme(hwnd)
    bits:=curBits
    if(desiredMode=1)
    {
        if(isChs)
            bits:=(imeSyncNativeBits ? (imeSyncNativeBits | 1) : 1025)
        else
            bits:=clearAllBits ? (bits ? (bits | 1) : 1025) : (bits | 1)
        if(!curOpen && !imeSync_writeOpen(hwnd, true))
            return false
    }
    else
    {
        ; Simplified Chinese Microsoft Pinyin (Win11 TSF) uses bits=0 for English and
        ; snaps 1024 (IME_CMODE_SYMBOL without NATIVE) back to 1025 within 2 ms.
        ; Write bits=0 directly on Stage 0 for zh-CN while keeping IME open.
        bits:=(clearAllBits || isChs) ? 0 : (bits & ~1)
    }
    return imeSync_writeConversion(hwnd, bits)
}

imeSync_getNativeToggleKey(hwnd){
    tid:=imeSync_inputThread(hwnd)
    if(!tid)
        return ""
    hkl:=DllCall("user32\GetKeyboardLayout", "UInt", tid, "Ptr")
    primary:=(hkl & 0xFFFF) & 0x3FF
    ; Simplified Chinese Microsoft Pinyin only (LANG_CHINESE = 0x04, SUBLANG_CHINESE_SIMPLIFIED = 0x02)
    sublang:=((hkl & 0xFFFF) >> 10) & 0x3F
    if(primary!=0x04 || sublang!=0x02)
        return ""
    RegRead, switchKey, HKCU\Software\Microsoft\InputMethod\Settings\CHS, English Switch Key
    if(ErrorLevel || switchKey="" || switchKey=1)
        return "{LShift}"
    if(switchKey=2)
        return "{LCtrl}"
    return ""
}

imeSync_anyModifierHeld(){
    return GetKeyState("Shift", "P") || GetKeyState("Control", "P")
        || GetKeyState("Alt", "P") || GetKeyState("LWin", "P")
        || GetKeyState("RWin", "P") || GetKeyState("CapsLock", "P")
        || GetKeyState("LButton", "P") || GetKeyState("RButton", "P")
}

imeSync_sendToggleKey(toggleKey){
    SetKeyDelay, -1, -1
    SendEvent, %toggleKey%
    return
}

; ============================================================================
; Persistence Decision Engine (exact port of persist.cpp + schedule.cpp)
; ============================================================================

imeSync_isSettling(now, restorePending){
    global imeSyncSuppressUntil, imeSyncContextSince
    ; kPromotionDwellMs = 150
    return (now < imeSyncSuppressUntil) || ((now - imeSyncContextSince) < 150) || restorePending
}

imeSync_cancelRestore(){
    global imeSyncPendingWindow, imeSyncRestoreAttempt
    SetTimer, imeSyncRestoreTimer, Off
    imeSyncPendingWindow:=0
    imeSyncRestoreAttempt:=0
    return
}

imeSync_scheduleRestoreAttempt(hwnd){
    global imeSyncPendingWindow, imeSyncRestoreAttempt
    global imeSyncFocusDelays, imeSyncDriftDelays, imeSyncIsDriftRound, imeSyncObserved

    delays:=imeSyncIsDriftRound ? imeSyncDriftDelays : imeSyncFocusDelays
    maxAttempts:=delays.Length()
    if(imeSyncRestoreAttempt >= maxAttempts)
    {
        imeSync_queryState(hwnd, sValid, sOpen, sBits, settledMode)
        if(imeSyncPendingWindow!=hwnd)
            return
        imeSyncObserved:=settledMode
        imeSync_cancelRestore()
        return
    }

    delay:=delays[imeSyncRestoreAttempt + 1]
    imeSyncRestoreAttempt++
    imeSyncPendingWindow:=hwnd
    SetTimer, imeSyncRestoreTimer, % -delay
    return
}

imeSync_acceptRestoredState(hwnd, mode){
    global imeSyncObsThread, imeSyncObsLayout, imeSyncObsFocus
    global imeSyncObserved, imeSyncContextSince, imeSyncSuppressUntil

    now:=A_TickCount
    imeSyncObsThread:=imeSync_inputThread(hwnd)
    imeSyncObsLayout:=imeSyncObsThread ? DllCall("user32\GetKeyboardLayout", "UInt", imeSyncObsThread, "Ptr") : 0
    imeSyncObsFocus:=imeSync_currentFocusWindow(hwnd)
    imeSyncObserved:=mode
    imeSyncContextSince:=now
    ; kPostRestoreSuppressMs = 250
    imeSyncSuppressUntil:=now + 250
    imeSync_cancelRestore()
    return
}

imeSync_noteContextSwitch(hwnd){
    global imeSyncEnabled, imeSyncContextGen, imeSyncRestoreAttempt
    global imeSyncIsDriftRound, imeSyncWriteStage, imeSyncNativeBits
    global imeSyncObsThread, imeSyncObsLayout, imeSyncObsFocus
    global imeSyncContextSince, imeSyncSwitchAt, imeSyncObserved, imeSyncDesired, imeSyncAdoptCand

    if(!hwnd || imeSync_ownWindow(hwnd) || imeSync_ghostWindow(hwnd) || imeSync_isShellWindow(hwnd))
        return

    tid:=imeSync_inputThread(hwnd)
    if(!tid)
        return

    proc:=imeSync_processNameLower(hwnd)
    if(imeSync_isShellUi(proc))
        return

    imeSyncContextGen++
    gen:=imeSyncContextGen

    focusNow:=imeSync_currentFocusWindow(hwnd)
    now:=A_TickCount
    imeSyncObsThread:=tid
    imeSyncObsLayout:=DllCall("user32\GetKeyboardLayout", "UInt", tid, "Ptr")
    imeSyncObsFocus:=focusNow
    imeSyncContextSince:=now
    imeSyncSwitchAt:=now
    imeSyncAdoptCand:=0
    imeSyncIsDriftRound:=false
    imeSyncWriteStage:=0

    imeSync_queryState(hwnd, valid, openFlag, bits, mode)
    if(imeSyncContextGen!=gen)
        return
    imeSyncObserved:=mode
    if(valid && mode=1 && bits!=0)
        imeSyncNativeBits:=bits
    imeSync_debugLog("switch proc=" . proc . " hwnd=" . hwnd . " valid=" . valid . " open=" . openFlag . " bits=" . bits . " mode=" . mode . " desired=" . imeSyncDesired)

    if(!imeSyncEnabled)
    {
        imeSync_cancelRestore()
        return
    }

    if(imeSync_isNonTextShellFocus(hwnd, focusNow))
    {
        imeSync_cancelRestore()
        return
    }

    if(imeSyncDesired=0)
    {
        imeSyncDesired:=imeSyncObserved
        imeSync_cancelRestore()
        return
    }

    imeSyncRestoreAttempt:=0
    imeSync_scheduleRestoreAttempt(hwnd)
    return
}

imeSync_restoreTick(){
    global imeSyncEnabled, imeSyncPendingWindow, imeSyncDesired
    global imeSyncContextGen, imeSyncWriteStage, imeSyncShiftFallbackGen, imeSyncIgnoreShiftUntil

    SetTimer, imeSyncRestoreTimer, Off
    hwnd:=imeSyncPendingWindow
    desired:=imeSyncEnabled ? imeSyncDesired : 0
    if(!hwnd || !DllCall("user32\IsWindow", "Ptr", hwnd))
    {
        imeSync_cancelRestore()
        return
    }
    if(hwnd!=DllCall("user32\GetForegroundWindow", "Ptr"))
    {
        imeSync_cancelRestore()
        return
    }
    if(desired=0)
    {
        imeSync_cancelRestore()
        return
    }

    imeSync_queryState(hwnd, bValid, bOpen, bBits, bMode)
    if(imeSyncPendingWindow!=hwnd)
        return
    if(!bValid)
    {
        imeSync_scheduleRestoreAttempt(hwnd)
        return
    }
    if(bMode=desired)
    {
        imeSync_debugLog("restore-ok stage=" . imeSyncWriteStage . " hwnd=" . hwnd . " mode=" . bMode . " open=" . bOpen . " bits=" . bBits)
        imeSync_acceptRestoredState(hwnd, bMode)
        return
    }

    ; 3-stage escalation per context switch:
    ;   Stage 0: ImeModePersistence standard IMM32 IMC_SETCONVERSIONMODE (bits & ~1 / bits | 1)
    ;   Stage 1: Strict IMM32 IMC_SETCONVERSIONMODE (0 for English / bits | 1 for Chinese)
    ;   Stage 2: Single guarded native toggle key (max once per switch) for Win11 26H2
    ;            TSF-only Chromium/Electron contexts that revert CUAS WM_IME_CONTROL in 2 ms.
    if(imeSyncWriteStage<=1)
    {
        stageUsed:=imeSyncWriteStage
        imeSync_setMode(hwnd, desired, stageUsed=1)
        imeSyncWriteStage:=stageUsed + 1

        imeSync_queryState(hwnd, aValid, aOpen, aBits, aMode)
        if(imeSyncPendingWindow!=hwnd)
            return
        imeSync_debugLog("restore s=" . stageUsed . " hwnd=" . hwnd . " want=" . desired . " before=" . bMode . "(" . bOpen . "/" . bBits . ") after=" . aMode . "(" . aOpen . "/" . aBits . ")")
        if(aValid && aMode=desired)
        {
            imeSync_acceptRestoredState(hwnd, aMode)
            return
        }
        imeSync_scheduleRestoreAttempt(hwnd)
        return
    }

    if(imeSyncWriteStage=2 && imeSyncShiftFallbackGen!=imeSyncContextGen)
    {
        toggleKey:=imeSync_getNativeToggleKey(hwnd)
        if(toggleKey="")
        {
            imeSyncWriteStage:=3
            imeSync_scheduleRestoreAttempt(hwnd)
            return
        }
        if(imeSync_anyModifierHeld())
        {
            ; Wait for Alt+Tab / click / modifier release before toggling.
            imeSync_scheduleRestoreAttempt(hwnd)
            return
        }
        imeSyncShiftFallbackGen:=imeSyncContextGen
        imeSyncWriteStage:=3
        imeSyncIgnoreShiftUntil:=A_TickCount + 150
        imeSync_debugLog("restore s=2-key hwnd=" . hwnd . " want=" . desired . " before=" . bMode . "(" . bOpen . "/" . bBits . ") key=" . toggleKey)
        imeSync_sendToggleKey(toggleKey)
        ; Verify asynchronously on the next tick (do not send a second key).
        imeSync_scheduleRestoreAttempt(hwnd)
        return
    }

    imeSyncWriteStage:=3
    imeSync_scheduleRestoreAttempt(hwnd)
    return
}

imeSync_observeTick(){
    global imeSyncRunning, imeSyncEnabled
    global imeSyncObsThread, imeSyncObsLayout, imeSyncObsFocus
    global imeSyncContextGen, imeSyncPendingWindow, imeSyncRestoreAttempt
    global imeSyncIsDriftRound, imeSyncWriteStage, imeSyncNativeBits
    global imeSyncDesired, imeSyncObserved, imeSyncSwitchAt
    global imeSyncAdoptCand, imeSyncAdoptSince

    if(!imeSyncRunning)
        return

    hwnd:=DllCall("user32\GetForegroundWindow", "Ptr")
    if(!hwnd || imeSync_ownWindow(hwnd) || imeSync_ghostWindow(hwnd))
        return

    tid:=imeSync_inputThread(hwnd)
    if(!tid)
        return

    if(imeSync_isShellWindow(hwnd) || imeSync_isShellUi(imeSync_processNameLower(hwnd)))
        return

    now:=A_TickCount

    if(tid!=imeSyncObsThread)
    {
        imeSync_noteContextSwitch(hwnd)
        return
    }

    focusNow:=imeSync_currentFocusWindow(hwnd)
    if(focusNow && focusNow!=imeSyncObsFocus)
    {
        imeSyncObsFocus:=focusNow
        imeSync_noteContextSwitch(hwnd)
        return
    }

    layoutNow:=DllCall("user32\GetKeyboardLayout", "UInt", tid, "Ptr")
    if(layoutNow!=imeSyncObsLayout)
    {
        imeSync_noteContextSwitch(hwnd)
        return
    }

    gen:=imeSyncContextGen
    imeSync_queryState(hwnd, valid, openFlag, bits, mode)
    if(imeSyncContextGen!=gen)
        return

    if(imeSync_isNonTextShellFocus(hwnd, focusNow))
        return

    if(!valid)
    {
        imeSyncObserved:=0
        return
    }
    if(mode=1 && bits!=0)
        imeSyncNativeBits:=bits

    restorePending:=(imeSyncPendingWindow!=0)
    isSettling:=imeSync_isSettling(now, restorePending)

    ; 0. If startup/re-enable happened while an unreadable window had focus,
    ;    seed desired as soon as the active window becomes readable.
    if(imeSyncEnabled && !isSettling && imeSyncDesired=0 && mode!=0)
    {
        imeSyncDesired:=mode
        imeSyncObserved:=mode
        imeSync_debugLog("seed-observe hwnd=" . hwnd . " desired=" . mode)
        return
    }

    ; 1. Became readable only after restore attempts ran out.
    if(imeSyncEnabled && !isSettling && imeSyncObserved=0 && imeSyncDesired!=0 && mode!=imeSyncDesired)
    {
        imeSyncObserved:=mode
        imeSyncRestoreAttempt:=0
        imeSync_scheduleRestoreAttempt(hwnd)
        return
    }

    ; 2. Within kEnforceWindowMs (800 ms) of a window switch, a drift back to
    ;    default mode is Windows/Electron clobbering our restore: escalate and re-correct.
    ;    (Cleared immediately if the user taps Shift, so it never fights user intent.)
    if(imeSyncEnabled && !restorePending && imeSyncWriteStage<3 && mode!=0 && imeSyncDesired!=0
        && mode!=imeSyncDesired && imeSyncSwitchAt && (now - imeSyncSwitchAt) < 800)
    {
        imeSyncAdoptCand:=0
        imeSyncObserved:=mode
        imeSyncIsDriftRound:=true
        imeSyncRestoreAttempt:=0
        imeSync_debugLog("enforce-drift stage=" . imeSyncWriteStage . " hwnd=" . hwnd . " drifted=" . mode . " want=" . imeSyncDesired)
        imeSync_scheduleRestoreAttempt(hwnd)
        return
    }

    ; 3. Debounced user adoption (kAdoptDebounceMs = 600 ms).
    if(imeSyncEnabled && !isSettling && mode!=0 && imeSyncDesired!=0 && mode!=imeSyncDesired)
    {
        if(imeSyncAdoptCand!=mode)
        {
            imeSyncAdoptCand:=mode
            imeSyncAdoptSince:=now
        }
        else if((now - imeSyncAdoptSince) >= 600)
        {
            imeSyncDesired:=mode
            imeSyncAdoptCand:=0
            imeSync_debugLog("observe-adopt hwnd=" . hwnd . " desired=" . mode)
        }
    }
    else
    {
        imeSyncAdoptCand:=0
    }

    imeSyncObserved:=mode
    return
}

; Passive Shift listener for fast user-intent adoption (never blocks or synthesizes keys).
#If imeSyncEnabled
~*LShift up::
~*RShift up::
if(A_PriorKey="LShift" || A_PriorKey="RShift")
    imeSync_onShiftTap()
return
#If
