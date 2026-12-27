; keys functions start-------------
; 所有按键对应功能都放在这，为防止从set.ini通过按键设置调用到非按键功能函数，
; 规定函数以"keyFunc_"开头

keyFunc_doNothing(){
    return
}

keyFunc_test(){
    MsgBox, , , testing, 1
    return
}

keyFunc_send(p){
    sendinput, % p
    return
}

keyFunc_run(p){
    run, % p
    return
}

keyFunc_toggleCapsLock(){
    SetCapsLockState, % GetKeyState("CapsLock","T") ? "Off" : "On"
    return
}

keyFunc_mouseSpeedIncrease(){
    global
    mouseSpeed+=1
    if(mouseSpeed>20)
    {
        mouseSpeed:=20
    }
    showMsg("mouse speed: " . mouseSpeed, 1000)
    setSettings("Global","mouseSpeed",mouseSpeed)
    return
}


keyFunc_mouseSpeedDecrease(){
    global
    mouseSpeed-=1
    if(mouseSpeed<1)
    {
        mouseSpeed:=1
    }
    showMsg("mouse speed: " . mouseSpeed, 1000)
    setSettings("Global","mouseSpeed",mouseSpeed)
    return
}


; 导航/编辑类按键使用 SendEvent + 零延迟，避免 SendInput 临时卸载键盘钩子
; 导致 CapsLock 物理松开事件丢失而出现“长按卡死”。
keyFunc_sendNav(keys){
    oldDelay:=A_KeyDelay
    oldDuration:=A_KeyDuration
    SetKeyDelay, -1, -1
    SendEvent, %keys%
    SetKeyDelay, %oldDelay%, %oldDuration%
    return
}

keyFunc_moveLeft(i:=1){
    keyFunc_sendNav("{left " . i . "}")
    return
}


keyFunc_moveRight(i:=1){
    keyFunc_sendNav("{right " . i . "}")
    Return
}


keyFunc_moveUp(i:=1){
    global
    if(WinActive("ahk_id" . GuiHwnd))
    {
        ControlFocus, , ahk_id %LV_show_Hwnd%
        keyFunc_sendNav("{Up " . i . "}")
        Sleep, 5
        ControlFocus, , ahk_id %editHwnd%
    }
    else
        keyFunc_sendNav("{up " . i . "}")
    Return
}


keyFunc_moveDown(i:=1){
    global
    if(WinActive("ahk_id" . GuiHwnd))
    {
        ControlFocus, , ahk_id %LV_show_Hwnd%
        keyFunc_sendNav("{Down " . i . "}")
        Sleep, 5
        ControlFocus, , ahk_id %editHwnd%
    }
    else
        keyFunc_sendNav("{down " . i . "}")
    Return
}


keyFunc_moveWordLeft(i:=1){
    keyFunc_sendNav("^{Left " . i . "}")
    Return
}


keyFunc_moveWordRight(i:=1){
    keyFunc_sendNav("^{Right " . i . "}")
    Return
}


keyFunc_backspace(){
    keyFunc_sendNav("{backspace}")
    Return
}


keyFunc_delete(){
    keyFunc_sendNav("{delete}")
    Return
}

keyFunc_deleteAll(){
    keyFunc_deleteSelectedText("^a")
    Return
}

keyFunc_deleteWord(){
    keyFunc_deleteSelectedText("+^{Left}")
    Return
}


keyFunc_forwardDeleteWord(){
    keyFunc_deleteSelectedText("+^{Right}")
    Return
}


keyFunc_translate(){
    global
    selText:=getSelText()
    if(selText)
    {
        ydTranslate(selText)
    }
    else
    {
        ClipboardOld:=ClipboardAll
        Clipboard:=""
        keyFunc_sendTimedKeys("^{Left}^+{Right}^{Insert}")
        ClipWait, 0.05
        selText:=Clipboard
        ydTranslate(selText)
        Clipboard:=ClipboardOld
    }
    SetTimer, setTransGuiActive, -400
    Return
}


keyFunc_end(){
    keyFunc_sendNav("{End}")
    Return
}


keyFunc_home(){
    keyFunc_sendNav("{Home}")
    Return
}


keyFunc_moveToPageBeginning(){
    keyFunc_sendNav("^{Home}")
    Return
}


keyFunc_moveToPageEnd(){
    keyFunc_sendNav("^{End}")
    Return
}

keyFunc_deleteLine(){
    keyFunc_deleteSelectedText("{End}+{Home}")
    Return
}

keyFunc_deleteToLineBeginning(){
    keyFunc_deleteSelectedText("+{Home}")
    Return
}

keyFunc_deleteToLineEnd(){
    keyFunc_deleteSelectedText("+{End}")
    Return
}

keyFunc_deleteSelectedText(selectionKeys){
    global deleteSelectionClipboardActive
    WinGet, activeProcess, ProcessName, A
    if RegExMatch(activeProcess, "i)^(chrome|msedge|firefox|brave|opera|vivaldi)\.exe$")
    {
        ; 浏览器输入框无选区时剪切不会误删单个字符。
        oldClipboard:=ClipboardAll
        deleteSelectionClipboardActive:=true
        keyFunc_sendTimedKeys(selectionKeys . "^x")
        Clipboard:=oldClipboard
        Sleep, 20
        deleteSelectionClipboardActive:=false
    }
    else
        keyFunc_sendTimedKeys(selectionKeys . "{Delete}")
    Return
}

keyFunc_sendTimedKeys(keys){
    oldDelay:=A_KeyDelay
    oldDuration:=A_KeyDuration
    ; 给连续按键留出按下时长，不等待剪贴板回传。
    SetKeyDelay, 0, 20
    SendEvent, %keys%
    SetKeyDelay, %oldDelay%, %oldDuration%
    Return
}

keyFunc_deleteToPageBeginning(){
    keyFunc_deleteSelectedText("+^{Home}")
    Return
}

keyFunc_deleteToPageEnd(){
    keyFunc_deleteSelectedText("+^{End}")
    Return
}

keyFunc_enterWherever(){
    keyFunc_sendTimedKeys("{End}{Enter}")
    Return
}

keyFunc_esc(){
    keyFunc_sendNav("{Esc}")
    Return
}

keyFunc_enter(){
    keyFunc_sendNav("{Enter}")
    Return
}

;双字符
keyFunc_doubleChar(char1,char2:=""){
    if(char2=="")
    {
        char2:=char1
    }
    charLen:=StrLen(char2)
    selText:=getSelText()
    ClipboardOld:=ClipboardAll
    if(selText)
    {
        Clipboard:=char1 . selText . char2
        SendInput, +{insert}
    }
    else
    {
        Clipboard:=char1 . char2
        SendInput, +{insert}
        ; prevent the left input from interrupting the paste (may occur in vscode)
        ; fact: tests show that 50ms is not enough
        Sleep, 75
        SendInput, {left %charLen%}
    }
    Sleep, 100
    Clipboard:=ClipboardOld
    Return
}

keyFunc_sendChar(char){
    ClipboardOld:=ClipboardAll
    Clipboard:=char
    SendInput, +{insert}
    Sleep, 50
    Clipboard:=ClipboardOld
    return
}

keyFunc_doubleAngle(){
    if(!keyFunc_qbar_upperFolderPath())
        keyFunc_doubleChar("<",">")
    return
}

keyFunc_pageUp(){
    global
    if(WinActive("ahk_id" . GuiHwnd))
    {
        ControlFocus, , ahk_id %LV_show_Hwnd%
        keyFunc_sendNav("{PgUp}")
        ControlFocus, , ahk_id %editHwnd%
    }
    else
        keyFunc_sendNav("{PgUp}")
    return
}


keyFunc_pageDown(){
    global
    if(WinActive("ahk_id" . GuiHwnd))
    {
        ControlFocus, , ahk_id %LV_show_Hwnd%
        keyFunc_sendNav("{PgDn}")
        ControlFocus, , ahk_id %editHwnd%
    }
    else
        keyFunc_sendNav("{PgDn}")
    Return
}

;页面向上移动一页，光标不动
keyFunc_pageMoveUp(){
    keyFunc_sendNav("^{PgUp}")
    return
}

;页面向下移动一页，光标不动
keyFunc_pageMoveDown(){
    keyFunc_sendNav("^{PgDn}")
    return
}

keyFunc_switchClipboard(){
    global
    if(CLsets.global.allowClipboard)
    {
        CLsets.global.allowClipboard:="0"
        setSettings("Global","allowClipboard","0")
        showMsg("Clipboard OFF",1500)
    }
    else
    {
        CLsets.global.allowClipboard:="1"
        setSettings("Global","allowClipboard","1")
        showMsg("Clipboard ON",1500)
    }
    return
}


keyFunc_pasteSystem(){
    global

    ; ;
    ; 禁止 OnClipboardChange 运行，防止 Clipboard:=sClipboardAll 重复执行，导致偶尔会粘贴出空白
    ;  if(!CLsets.global.allowClipboard)  ;禁用剪贴板功能
    ;  {
    ;      CapsLock2:=""
    ;      return
    ;  }
    if (whichClipboardNow!=0)
    {
        allowRunOnClipboardChange:=false
        Clipboard:=sClipboardAll
        whichClipboardNow:=0
    }
    SendInput, ^{v}
    return
}


keyFunc_cut_1(){
    global
    if(CLsets.global.allowClipboard="0")  ;禁用剪贴板功能
    {
        CapsLock2:=""
        return
    }

    ClipboardOld:=ClipboardAll
    Clipboard:=""
    SendInput, ^{x}
    ClipWait, 0.1
    if (ErrorLevel)
    {
        keyFunc_sendTimedKeys("{Home}+{End}^x")
        ClipWait, 0.1
    }
    if (!ErrorLevel)
    {
        ;cClipboardAll:=ClipboardAll
        clipSaver("c")
        whichClipboardNow:=1
    }
    else
    {
        Clipboard:=ClipboardOld
    }
    Return
}


keyFunc_copy_1(){
    global
    if(CLsets.global.allowClipboard="0")  ;禁用剪贴板功能
    {
        CapsLock2:=""
        return
    }

    ClipboardOld:=ClipboardAll
    Clipboard:=""
    SendInput, ^{insert}
    ClipWait, 0.1
    if (ErrorLevel)
    {
        keyFunc_sendTimedKeys("{Home}+{End}^{Insert}{End}")
        ClipWait, 0.1
    }
    if (!ErrorLevel)
    {
        ;  cClipboardAll:=ClipboardAll
        clipSaver("c")
        whichClipboardNow:=1
    }
    else
    {
        Clipboard:=ClipboardOld
    }
    return
}


keyFunc_paste_1(){
    global
    if(CLsets.global.allowClipboard="0")  ;禁用剪贴板功能
    {
        CapsLock2:=""
        return
    }

    if (whichClipboardNow!=1)
    {
        Clipboard:=cClipboardAll
        whichClipboardNow:=1
    }
    SendInput, ^{v}
    Return
}


keyFunc_undoRedo(){
    global
    if(ctrlZ)
    {
        SendInput, ^{z}
        ctrlZ:=""
    }
    Else
    {
        SendInput, ^{y}
        ctrlZ:=1
    }
    Return
}


keyFunc_cut_2(){
    global
    if(CLsets.global.allowClipboard="0")  ;禁用剪贴板功能
    {
        CapsLock2:=""
        return
    }

    ClipboardOld:=ClipboardAll
    Clipboard:=""
    SendInput, ^{x}
    ClipWait, 0.1
    if (ErrorLevel)
    {
        keyFunc_sendTimedKeys("{Home}+{End}^x")
        ClipWait, 0.1
    }
    if (!ErrorLevel)
    {
        ;  caClipboardAll:=ClipboardAll
        clipSaver("ca")
        whichClipboardNow:=2
    }
    else
    {
        Clipboard:=ClipboardOld
    }
    Return
}


keyFunc_copy_2(){
    global
    if(CLsets.global.allowClipboard="0")  ;禁用剪贴板功能
    {
        CapsLock2:=""
        return
    }

    ClipboardOld:=ClipboardAll
    Clipboard:=""
    SendInput, ^{insert}
    ClipWait, 0.1
    if (ErrorLevel)
    {
        keyFunc_sendTimedKeys("{Home}+{End}^{Insert}{End}")
        ClipWait, 0.1
    }
    if (!ErrorLevel)
    {
        ;  caClipboardAll:=ClipboardAll
        clipSaver("ca")
        whichClipboardNow:=2
    }
    else
    {
        Clipboard:=ClipboardOld
    }
    return
}


keyFunc_paste_2(){
    global
    if(CLsets.global.allowClipboard="0")  ;禁用剪贴板功能
    {
        CapsLock2:=""
        return
    }

    if (whichClipboardNow!=2)
    {
        Clipboard:=caClipboardAll
        whichClipboardNow:=2
    }
    SendInput, ^{v}
    Return
}


keyFunc_qbar(){
    global
    SetTimer, setCLqActive, 50
    ;先关闭所有Caps热键，然后再打开
    ;防止其他功能在 qbar 出来这段时间因为输入文字而被触发
    CapsLock:=CapsLock2:=""
    needsQbarInit:=needInitQ
    CLq()
    ; 设置面板或样式变化可能刚重建了 Qbar。第一次调用负责重建，
    ; 第二次立即显示，避免用户必须再次按 CapsLock+Q。
    if(needsQbarInit)
    {
        DetectHiddenWindows, Off
        CLq()
    }
    if(GetKeyState("CapsLock", "P"))
        CapsLock:=1
    return

    setCLqActive:
    IfWinExist, ahk_id %GuiHwnd%
    {
        SetTimer, ,Off
        WinActivate, ahk_id %GuiHwnd%
    }
    return
}


keyFunc_tabPrve(){
    SendInput, ^+{tab}
    return
}


keyFunc_tabNext(){
    SendInput, ^{tab}
    return
}


keyFunc_jumpPageTop(){
    SendInput, ^{Home}
    return
}


keyFunc_jumpPageBottom(){
    SendInput, ^{End}
    return
}


keyFunc_selectUp(i:=1){
    keyFunc_sendNav("+{Up " . i . "}")
    return
}


keyFunc_selectDown(i:=1){
    keyFunc_sendNav("+{Down " . i . "}")
    return
}


keyFunc_selectLeft(i:=1){
    keyFunc_sendNav("+{Left " . i . "}")
    return
}


keyFunc_selectRight(i:=1){
    keyFunc_sendNav("+{Right " . i . "}")
    return
}


keyFunc_selectHome(){
    keyFunc_sendNav("+{Home}")
    return
}


keyFunc_selectEnd(){
    keyFunc_sendNav("+{End}")
    return
}

keyFunc_selectToPageBeginning(){
    keyFunc_sendNav("+^{Home}")
    return
}


keyFunc_selectToPageEnd(){
    keyFunc_sendNav("+^{End}")
    return
}


keyFunc_selectCurrentWord(){
    global deleteSelectionClipboardActive
    oldClipboard:=ClipboardAll
    deleteSelectionClipboardActive:=true
    Clipboard:=""
    keyFunc_sendTimedKeys("^{Left}+^{Right}^{Insert}")
    ClipWait, 0.1
    if (!ErrorLevel)
    {
        selText:=Clipboard
        if (RegExMatch(selText, "([ \t]+)$", m) && StrLen(m1) < StrLen(selText))
            keyFunc_sendNav("+{Left " . StrLen(m1) . "}")
    }
    Clipboard:=oldClipboard
    oldClipboard:=""
    Sleep, 20
    deleteSelectionClipboardActive:=false
    return
}


keyFunc_selectCurrentLine(){
    keyFunc_sendTimedKeys("{Home}+{End}")
    return
}


keyFunc_selectWordLeft(i:=1){
    keyFunc_sendNav("+^{Left " . i . "}")
    return
}


keyFunc_selectWordRight(i:=1){
    keyFunc_sendNav("+^{Right " . i . "}")
    return
}

;页面移动一行，光标不动
keyFunc_pageMoveLineUp(i:=1){
    keyFunc_sendNav("^{Up " . i . "}")
    return
}


keyFunc_pageMoveLineDown(i:=1){
    keyFunc_sendNav("^{Down " . i . "}")
    return
}



keyFunc_getJSEvalString(){
    global
    ClipboardOld:=ClipboardAll
    Clipboard:=""
    SendInput, ^{insert} ;
    ClipWait, 0.1
    if(!ErrorLevel)
    {
        result:=escapeString(Clipboard)
        inputbox, result,,%lang_kf_getDebugText%,,,,,,,, % result
        if(!ErrorLevel)
        {
            Clipboard:=result

            return
        }
    }
    Sleep, 200
    Clipboard:=ClipboardOld
    return
}


keyFunc_tabScript(){
    tabAction()
    Return
}


keyFunc_openCpasDocs(){
    if(isLangChinese())
    {
        Run, https://capslox.com/capslock-plus
    } else {
        Run, https://capslox.com/capslock-plus/en.html
    }
    return
}


keyFunc_mediaPrev(){
    SendInput, {Media_Prev}
    return
}


keyFunc_mediaNext(){
    SendInput, {Media_Next}
    return
}


keyFunc_mediaPlayPause(){
    SendInput, {Media_Play_Pause}
    return
}


keyFunc_volumeUp(){
    SendInput, {Volume_Up}
    return
}


keyFunc_volumeDown(){
    SendInput, {Volume_Down}
    return
}


keyFunc_volumeMute(){
    SendInput, {Volume_Mute}
    return
}


keyFunc_reload(){
    MsgBox, , , reload, 0.5
    Reload
    return
}

keyFunc_send_dot(){
    if(!keyFunc_qbar_lowerFolderPath())
        SendInput, {U+002e}
    return
}

;qbar中跳到上层文件路径
keyFunc_qbar_upperFolderPath(){
    global
    if(!WinActive("ahk_id" . GuiHwnd))
    {
        return
    }
    if(LVlistsType=0)
    {

        return true
    }
    ControlGetText, editText, , ahk_id %editHwnd%
    ;  if(historyIndex>1)
    ;      historyIndex--

    ;  _t:=qbarPathHistory[historyIndex+1]
    ;  if(_t=editText)
    ;  {
    ;      editText:=qbarPathHistory[historyIndex]
    ;  }
    ;  else
    ;      editText:=_t
    qbarPathFuture.insert(editText)    ;记录路径历史
    editText := RegExReplace(editText,"i)([^\\]*\\|[^\\]*)$")
    ;  ifInsertHistory:=0  ;禁止记录地址
    ifClearFuture:=0
    ControlSetText, , %editText%, ahk_id %editHwnd%
    sendinput, {end}
    return true
}

;qbar中跳到下层文件路径
keyFunc_qbar_lowerFolderPath(){
    global
    if(!WinActive("ahk_id" . GuiHwnd))
    {
        return
    }
    ;  ifInsertHistory:=0  ;禁止记录地址
    editText:=qbarPathFuture.remove()
    if(editText)
    {
        ifClearFuture:=0
        ControlSetText, , %editText%, ahk_id %editHwnd%
        sendinput, {end}
    }
    return true
}

;winbind-------------
keyFunc_winbind_activate(n){
    global
    activateWinAction(n)
    return
}


keyFunc_winbind_binding(n){
    global
    if(tapTimes[n]=="")
        initWinsInfos(n)
    tapTimes(n)
    return
}


keyFunc_winPin(){
    _id:=WinExist("A")
    if(!_id)
        return

    WinSet, AlwaysOnTop, Toggle, ahk_id %_id%
    WinGet, ExStyle, ExStyle, ahk_id %_id%

    if(ExStyle & 0x8)
    {
        winPinBorder_add(_id)
        winPin_playSound(true)
    }
    else
    {
        winPinBorder_remove(_id)
        winPin_playSound(false)
    }
    ;  WinSet, Transparent, 210
    return
}

; 保持唤醒，默认绑定 Caps+F10，三档循环：全关 -> 只防睡眠 -> 屏幕常亮 -> 全关
keyFunc_toggleAwake(){
    awake_cycle()
    return
}

; 桌面图标布局：恢复默认/指定槽位（默认 Caps+F9）
keyFunc_restoreDesktopIcons(slot:=0){
    desktopIcons_restore(slot, true, false)
    return
}

; 桌面图标布局：保存当前桌面到默认/指定槽位（默认 Caps+LAlt+F9）
keyFunc_saveDesktopIcons(slot:=0){
    desktopIcons_save(slot, true)
    return
}

; 桌面图标布局：在当前分辨率已保存的布局方案间循环切换（默认 Caps+F11）
keyFunc_cycleDesktopIcons(){
    desktopIcons_cycle(true)
    return
}


keyFunc_goCjkPage(){
    global
    run, http://cjkis.me
    return
}

; 鼠标左键点击
keyfunc_click_left(){
    Click, Left
}

; 鼠标右键点击
keyfunc_click_right(){
    Click, Right
}

; 移动鼠标
keyfunc_mouse_up(){
    MouseMove, 0, -dynamic_speed(), 0, R
}

keyfunc_mouse_down(){
    MouseMove, 0, dynamic_speed(), 0, R
}

keyfunc_mouse_left(){
    MouseMove, -dynamic_speed(), 0, 0, R
}

keyfunc_mouse_right(){
    MouseMove, dynamic_speed(), 0, 0, R
}

; 上滑滚轮
keyfunc_wheel_up(){
    Send, {WheelUp 3}
}

; 下滑滚轮
keyfunc_wheel_down(){
    Send, {Wheeldown 3}
}


;keys functions end-------------


; 判断是否为连续点击，连续点击时指数增加移动速度
; init 初始单次移动距离
; a 加速度
; max 最大单次移动距离
dynamic_speed(init:=10, a:=0.2, max:=80)
{
    static N := 0
    if (A_ThisHotkey = A_PriorHotkey) and (A_TimeSincePriorHotkey < 300)
        N += a
    else
        N = 0
    return Min(Floor(init+Exp(N)), max)
}


; testing area ---

keyFunc_activateSideWin(UDLR){
    activateSideWin(UDLR)
}

keyFunc_putWinToBottom(){
    putWinToBottom()
}

keyFunc_winJumpIgnore(){
    winJumpIgnore()
}

keyFunc_clearWinMinimizeStach(){
    clearWinMinimizeStach()
}

keyFunc_popWinMinimizeStack(){
    popWinMinimizeStack()
}

keyFunc_pushWinMinimizeStack(){
    pushWinMinimizeStack()
}

keyFunc_unshiftWinMinimizeStack(){
    unshiftWinMinimizeStack()
}

keyFunc_winTransparent(){
    winTransparent()
}
