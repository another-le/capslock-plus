; CapsLock+ 保持唤醒（防止息屏 / 休眠）
;
; 机制说明：这里调用的是 Windows 自带的电源管理接口 SetThreadExecutionState，
; 与 PowerToys Awake 使用的是同一个系统能力，效果等价：
;   ES_CONTINUOUS       持续声明需求，直到显式清除
;   ES_SYSTEM_REQUIRED  阻止系统自动睡眠
;   ES_DISPLAY_REQUIRED 阻止显示器自动关闭（永不息屏）
; 只使用系统标志位，没有引入任何第三方源码；托盘菜单与提示窗的写法
; 沿用本仓库已有风格（深色圆角提示窗，与鼠标手势提示同一视觉语言）。
;
; 入口：
;   - 托盘图标右键菜单「保持屏幕常亮」
;   - 托盘图标右键菜单「防止系统睡眠」
;   - Caps+F10（默认绑定，可在 CapsLock+settings.ini 的 [Keys] 中改）
;
; 两个开关各管一件系统本来会自己做的事，勾选状态就是当前生效状态，
; 勾着即开着，不再有「勾着不代表开着」这种需要解释的中间层。
; 包含关系：屏幕亮着，系统必然不能睡，所以打开「保持屏幕常亮」会自动
; 带上「防止系统睡眠」；反过来只防睡眠是合理的（例如夜里下载，屏幕可黑）。

; 本文件只有函数和标签，没有顶层可执行语句。
; 注意：lib_init.ahk 开头的 return 已经结束了 auto-execute 段，
; 所以这里顶层的 global 赋值不会被自动执行，必须由 awake_init() 负责初始化。
;
; 两个开关是独立的状态位，组合起来就是 Caps+F10 的三档：
;   awakeKeepDisplay=1, awakeKeepSystem=1  屏幕常亮（同时必然不睡眠）
;   awakeKeepDisplay=0, awakeKeepSystem=1  只防止系统睡眠，屏幕照常关闭
;   awakeKeepDisplay=0, awakeKeepSystem=0  都没开，交回系统电源计划
global awakeKeepDisplay
global awakeKeepSystem
global awakeTrayMenuBuilt
global awakeOsdHwnd
global awakeReassertInterval
global awakePowerReqHandle
global awakePowerReqExecActive

; EXECUTION_STATE 标志位
global AWKE_ES_CONTINUOUS
global AWKE_ES_SYSTEM_REQUIRED
global AWKE_ES_DISPLAY_REQUIRED
; POWER_REQUEST_TYPE（现代待机 S0 下补充保活后台执行）
global AWKE_POWER_REQUEST_EXECUTION_REQUIRED

awake_init(){
    global awakeKeepDisplay, awakeKeepSystem, awakeTrayMenuBuilt, awakeOsdHwnd, awakeReassertInterval
    global awakePowerReqHandle, awakePowerReqExecActive
    global AWKE_ES_CONTINUOUS, AWKE_ES_SYSTEM_REQUIRED, AWKE_ES_DISPLAY_REQUIRED
    global AWKE_POWER_REQUEST_EXECUTION_REQUIRED

    awakeKeepDisplay:=false
    awakeKeepSystem:=false
    awakeTrayMenuBuilt:=false
    awakeOsdHwnd:=0
    awakeReassertInterval:=60000
    awakePowerReqHandle:=0
    awakePowerReqExecActive:=false

    AWKE_ES_CONTINUOUS:=0x80000000
    AWKE_ES_SYSTEM_REQUIRED:=0x00000001
    AWKE_ES_DISPLAY_REQUIRED:=0x00000002
    AWKE_POWER_REQUEST_EXECUTION_REQUIRED:=3

    awake_readMode()
    SetTimer, awake_reassert, Off
    ; 读配置只是把「上次是开着的」这个印象读回内存，系统那边其实从未收到过请求。
    ; 不在这里补一次下发，开机 / 重启应用后的首次 Caps+F10 就会被当成
    ; 从「全开」关到「全关」，而系统状态本来就没请求，于是一次按键毫无反应。
    if(awake_isActive())
        awake_apply()
    OnExit("awake_onExit")
    return
}

; 屏幕上任何东西要能看见，系统就必须是醒的，所以「屏幕常亮」蕴含「不睡眠」；
; 反过来不成立。这个约束在这里统一兜住，各调用点就不用重复判断。
awake_normalize(){
    global awakeKeepDisplay, awakeKeepSystem
    if(awakeKeepDisplay)
        awakeKeepSystem:=true
    return
}

awake_isActive(){
    global awakeKeepDisplay, awakeKeepSystem
    return awakeKeepDisplay || awakeKeepSystem
}

awake_readMode(){
    global awakeKeepDisplay, awakeKeepSystem
    IniRead, awakeMode, CapsLock+settings.ini, Global, awakeMode, off
    awakeKeepDisplay:=(awakeMode="display")
    awakeKeepSystem:=(awakeMode="display" || awakeMode="system")
    awake_applyChecks()
    return
}

; 托盘菜单由 lib_settingsGui.ahk 的 settingsGui_init() 在 NoStandard/Standard
; 之间调用，因此这一项自然落在「设置...」之下、系统标准项之上。
; 父项「防止息屏与睡眠」下面挂两个子开关，各自独立勾选；
; 勾选状态就是该功能此刻是否生效，不做「子菜单勾着但总开关关着」这种两层判断。
awake_buildTrayMenu(){
    global awakeTrayMenuBuilt

    Menu, awakeTrayMenu, Add, % awake_displayLabel(), awakeMenuDisplay
    Menu, awakeTrayMenu, Add, % awake_systemLabel(), awakeMenuSystem
    Menu, Tray, Add, % awake_trayLabel(), :awakeTrayMenu

    awakeTrayMenuBuilt:=true
    awake_applyChecks()
    return
}

; 菜单项名称必须保持稳定：Menu 的 Check/Uncheck 是按名称定位的，
; 而按键绑定可以通过 [Keys] 改掉，所以按键提示只放进提示窗。
awake_trayLabel(){
    return isLangChinese() ? "防止息屏与睡眠" : "Prevent screen off and sleep"
}

awake_displayLabel(){
    return isLangChinese() ? "保持屏幕常亮" : "Keep the display on"
}

awake_systemLabel(){
    return isLangChinese() ? "防止系统睡眠" : "Prevent system sleep"
}

; 两个子开关的勾选状态都要刷新：屏幕常亮蕴含系统不睡眠，
; 所以两项之间不会出现「屏幕亮着却没勾不睡眠」的自相矛盾组合。
awake_applyChecks(){
    global awakeKeepDisplay, awakeKeepSystem, awakeTrayMenuBuilt
    if(!awakeTrayMenuBuilt)
        return
    if(awakeKeepDisplay)
        Menu, awakeTrayMenu, Check, % awake_displayLabel()
    else
        Menu, awakeTrayMenu, Uncheck, % awake_displayLabel()
    if(awakeKeepSystem)
        Menu, awakeTrayMenu, Check, % awake_systemLabel()
    else
        Menu, awakeTrayMenu, Uncheck, % awake_systemLabel()
    return
}

; 从当前键位设置里找出真实绑定，提示窗就不会和实际按键脱节
awake_hotkeyHint(){
    global keyset
    if(!IsObject(keyset))
        return ""
    for name, target in keyset
    {
        if(SubStr(name, 1, 5)!="caps_")
            continue
        if(SubStr(target, 1, 19)!="keyFunc_toggleAwake")
            continue
        return "Caps+" . awake_keyName(SubStr(name, 6))
    }
    return ""
}

awake_keyName(key){
    if(RegExMatch(key, "i)^f(\d+)$", m))
        return "F" . m1
    if(key="backquote")
        return "``"
    if(key="minus")
        return "-"
    if(key="equal")
        return "="
    if(key="backspace")
        return "Backspace"
    if(key="space")
        return "Space"
    if(StrLen(key)=1)
    {
        ; AHK v1 没有 StrUpper，用 StringUpper 命令取大写
        StringUpper, keyUpper, key
        return keyUpper
    }
    return key
}

; 两个子项各自是独立的开关，点哪项就只翻转哪项。
; 唯一的方向性约束：打开「保持屏幕常亮」必须同时保证系统不睡眠，
; 否则屏幕亮着而系统睡下去，屏幕上什么也看不见（见 awake_normalize）。
awakeMenuDisplay:
awake_toggleDisplay()
return

awakeMenuSystem:
awake_toggleSystem()
return

awake_toggleDisplay(){
    global awakeKeepDisplay, awakeKeepSystem
    awakeKeepDisplay:=!awakeKeepDisplay
    if(awakeKeepDisplay)
        awakeKeepSystem:=true
    awake_commit()
    return
}

awake_toggleSystem(){
    global awakeKeepDisplay, awakeKeepSystem
    awakeKeepSystem:=!awakeKeepSystem
    ; 关掉不睡眠时，如果屏幕还要求常亮就矛盾了，一并取消屏幕常亮
    if(!awakeKeepSystem)
        awakeKeepDisplay:=false
    awake_commit()
    return
}

; Caps+F10 三档循环：全关 -> 只防睡眠 -> 屏幕常亮 -> 全关
awake_cycle(){
    global awakeKeepDisplay, awakeKeepSystem
    if(!awakeKeepDisplay && !awakeKeepSystem)
        awakeKeepSystem:=true
    else if(!awakeKeepDisplay && awakeKeepSystem)
        awakeKeepDisplay:=true
    else
    {
        awakeKeepDisplay:=false
        awakeKeepSystem:=false
    }
    awake_commit()
    return
}

; 菜单和热键共用的收尾：归一化状态、下发到系统、刷新勾选、弹提示
awake_commit(){
    awake_normalize()
    if(awake_isActive())
        awake_apply()
    else
        awake_release()
    awake_saveMode()
    awake_applyChecks()
    awake_showHint()
    return
}

; 当前组合写回配置，下次启动沿用
awake_saveMode(){
    global awakeKeepDisplay, awakeKeepSystem
    if(awakeKeepDisplay)
        mode:="display"
    else if(awakeKeepSystem)
        mode:="system"
    else
        mode:="off"
    setSettings("Global", "awakeMode", mode)
    return
}

; 设置文件被外部改动时同步状态
awake_refreshSettings(){
    awake_readMode()
    if(awake_isActive())
        awake_apply()
    else
        awake_release()
    return
}

; S0 现代待机（Modern Standby）下，单独的 ES_SYSTEM_REQUIRED 会被系统忽略，
; 通过 PowerCreateRequest + PowerRequestExecutionRequired 补充声明后台执行需求，
; 让插电息屏后后台任务尽量不被挂起。按状态位去重，避免定时续期重复递增引用计数。
awake_ensurePowerRequest(){
    global awakePowerReqHandle
    if(awakePowerReqHandle)
        return awakePowerReqHandle

    reasonText:="CapsLock+ keep awake"
    VarSetCapacity(reasonBuf, (StrLen(reasonText) + 1) * 2, 0)
    StrPut(reasonText, &reasonBuf, "UTF-16")

    ; REASON_CONTEXT: Version(UInt=0), Flags(UInt=1 SIMPLE_STRING), SimpleReasonString(Ptr)
    VarSetCapacity(reasonCtx, 48, 0)
    NumPut(0, reasonCtx, 0, "UInt")
    NumPut(1, reasonCtx, 4, "UInt")
    NumPut(&reasonBuf, reasonCtx, 8, "Ptr")

    hReq:=DllCall("kernel32\PowerCreateRequest", "Ptr", &reasonCtx, "Ptr")
    if(!hReq || hReq = -1)
        return 0
    awakePowerReqHandle:=hReq
    return awakePowerReqHandle
}

awake_syncExecutionRequest(enable){
    global awakePowerReqHandle, awakePowerReqExecActive, AWKE_POWER_REQUEST_EXECUTION_REQUIRED
    if(enable)
    {
        if(awakePowerReqExecActive)
            return true
        hReq:=awake_ensurePowerRequest()
        if(!hReq)
            return false
        ok:=DllCall("kernel32\PowerSetRequest", "Ptr", hReq, "Int", AWKE_POWER_REQUEST_EXECUTION_REQUIRED, "Int")
        if(ok)
            awakePowerReqExecActive:=true
        return ok ? true : false
    }
    if(awakePowerReqHandle && awakePowerReqExecActive)
    {
        DllCall("kernel32\PowerClearRequest", "Ptr", awakePowerReqHandle, "Int", AWKE_POWER_REQUEST_EXECUTION_REQUIRED, "Int")
        awakePowerReqExecActive:=false
    }
    return true
}

awake_closePowerRequest(){
    global awakePowerReqHandle, awakePowerReqExecActive
    if(awakePowerReqHandle)
    {
        DllCall("kernel32\CloseHandle", "Ptr", awakePowerReqHandle, "Int")
        awakePowerReqHandle:=0
        awakePowerReqExecActive:=false
    }
    return
}

; 向系统声明需求。重复调用是安全的：每次都整体重设本线程的状态。
awake_apply(){
    global awakeKeepDisplay, awakeKeepSystem, awakeReassertInterval
    global AWKE_ES_CONTINUOUS, AWKE_ES_SYSTEM_REQUIRED, AWKE_ES_DISPLAY_REQUIRED

    flags:=AWKE_ES_CONTINUOUS
    if(awakeKeepSystem)
        flags:=flags | AWKE_ES_SYSTEM_REQUIRED
    if(awakeKeepDisplay)
        flags:=flags | AWKE_ES_DISPLAY_REQUIRED

    ok:=DllCall("SetThreadExecutionState", "UInt", flags, "UInt")
    awake_syncExecutionRequest(awakeKeepSystem)
    ; 从睡眠 / 休眠恢复后状态可能被系统重置，定时重新声明一次兜底
    SetTimer, awake_reassert, % awakeReassertInterval
    return ok ? true : false
}

; 清除需求，把电源控制交回系统
awake_release(){
    global AWKE_ES_CONTINUOUS
    SetTimer, awake_reassert, Off
    DllCall("SetThreadExecutionState", "UInt", AWKE_ES_CONTINUOUS, "UInt")
    awake_syncExecutionRequest(false)
    return
}

awake_reassert:
if(!awake_isActive())
{
    SetTimer, awake_reassert, Off
    return
}
awake_apply()
return

awake_onExit(exitReason, exitCode){
    ; 进程退出时系统也会回收，这里显式清除一次，避免残留到下次拉起
    awake_release()
    awake_closePowerRequest()
    return
}

; ---------------- 提示 ----------------
; 深色圆角小窗，不抢焦点，约 1.8 秒后自动消失
; 三个状态对应 Caps+F10 的三档，菜单点击只会在「全开」和「全关」之间走
awake_showHint(){
    global awakeKeepDisplay, awakeKeepSystem

    hotkey:=awake_hotkeyHint()
    if(hotkey="")
        hotkey:=isLangChinese() ? "未绑定按键" : "no hotkey"
    else
        hotkey:=hotkey . (isLangChinese() ? " 再按可切换模式" : " cycles modes")

    active:=awake_isActive()
    if(isLangChinese())
    {
        if(!active)
        {
            title:="已关闭：保持唤醒"
            sub:="已交回系统电源计划 · " . hotkey
        }
        else if(awakeKeepDisplay)
        {
            title:="已开启：屏幕常亮 + 系统不睡眠"
            sub:="屏幕不会关闭，系统不会睡眠 · " . hotkey
        }
        else
        {
            title:="已开启：防止系统睡眠"
            sub:="系统不会睡眠，屏幕仍按计划关闭 · " . hotkey
        }
    }
    else
    {
        if(!active)
        {
            title:="Keep-awake: off"
            sub:="Your power plan is back in control · " . hotkey
        }
        else if(awakeKeepDisplay)
        {
            title:="Keep-awake: display and PC"
            sub:="Display and PC stay awake · " . hotkey
        }
        else
        {
            title:="Keep-awake: PC only"
            sub:="PC stays awake, display may still sleep · " . hotkey
        }
    }
    if(!active)
        mode:="off"
    else if(awakeKeepDisplay)
        mode:="display"
    else
        mode:="system"
    awake_osdShow(title, sub, mode)
    return
}

awake_osdShow(title, sub, mode){
    global awakeOsdHwnd, awakeOsdIconHwnd, awakeOsdTitleHwnd, awakeOsdSubHwnd

    if(!awakeOsdHwnd || !DllCall("IsWindow", "Ptr", awakeOsdHwnd))
        awake_osdInit()
    if(!awakeOsdHwnd)
    {
        ; 提示窗创建失败时退回仓库原有的 ToolTip 提示
        showMsg(title . "`n" . sub)
        return
    }

    ; 三档配色与图标区分：
    ;   display（屏幕常亮+防睡眠）：暖琥珀金 + ☀ ⚡（双图标）
    ;   system （仅防系统睡眠）  ：清翠绿   + ⚡
    ;   off    （已关闭）        ：中性灰   + ✕
    if(mode="display")
    {
        bgColor:="2B2112"
        barColor:="FFB020"
        titleColor:="FFE082"
        subColor:="D6C3A3"
        icon:=Chr(0x2600) . " " . Chr(0x26A1) ; ☀ ⚡
    }
    else if(mode="system")
    {
        bgColor:="122920"
        barColor:="3AD680"
        titleColor:="A7F3D0"
        subColor:="9CC9B5"
        icon:=Chr(0x26A1) ; ⚡
    }
    else
    {
        bgColor:="22202A"
        barColor:="8A8499"
        titleColor:="E2DFEB"
        subColor:="A39EB0"
        icon:=Chr(0x2715) ; ✕
    }

    ; 刷新控件内容与配色，避免每次切换都重建窗口
    Gui, AwakeOsd:Color, %bgColor%
    GuiControl, AwakeOsd:+Background%bgColor% +c%barColor%, AwakeOsdBar
    Gui, AwakeOsd:Font, s18 w400 c%barColor%, Segoe UI Symbol
    GuiControl, AwakeOsd:Font, AwakeOsdIcon
    Gui, AwakeOsd:Font, s12 w600 c%titleColor%, Microsoft YaHei UI
    GuiControl, AwakeOsd:Font, AwakeOsdTitle
    Gui, AwakeOsd:Font, s9 w400 c%subColor%, Microsoft YaHei UI
    GuiControl, AwakeOsd:Font, AwakeOsdSub

    GuiControl, AwakeOsd:, AwakeOsdIcon, %icon%
    GuiControl, AwakeOsd:, AwakeOsdTitle, %title%
    GuiControl, AwakeOsd:, AwakeOsdSub, %sub%

    ; 先量出图标和两行文字的真实像素尺寸，再据此排版。
    ; 不能写死行高：200% 缩放下 12pt 实际高 32px，写死 26px 就会两行叠在一起。
    awake_textSize(awake_osdFontHandle(awakeOsdIconHwnd), icon, iconW, iconH)
    awake_textSize(awake_osdFontHandle(awakeOsdTitleHwnd), title, titleW, titleH)
    awake_textSize(awake_osdFontHandle(awakeOsdSubHwnd), sub, subW, subH)
    if(titleH<8)
        titleH:=16
    if(titleW<8)
        titleW:=80
    if(subH<8)
        subH:=14
    if(subW<8)
        subW:=60
    if(iconH<8)
        iconH:=Round(titleH*1.2)
    if(iconW<8)
        iconW:=Round(titleH*1.2)

    ; 用标题字高当排版基准，padding 跟着 DPI 一起放大
    em:=titleH
    padX:=Round(em*0.50)
    barW:=Round(em*0.20)
    if(barW<4)
        barW:=4
    iconBoxW:=iconW+Round(em*0.20)
    iconX:=padX+barW+Round(em*0.42)
    textX:=iconX+iconBoxW+Round(em*0.36)
    rightPad:=Round(em*0.7)
    titleY:=Round(em*0.38)
    subY:=titleY+titleH+Round(em*0.30)
    barH:=subY+subH-titleY
    iconY:=titleY+Round((barH-iconH)/2)

    contentW:=titleW > subW ? titleW : subW
    textW:=contentW+Round(em*0.2)                ; 留一点余量，免得最后一个字被削
    width:=textX+textW+rightPad
    height:=subY+subH+titleY

    ; 找鼠标所在显示器的工作区，作为居中与上限的依据
    SysGet, monitorCount, MonitorCount
    MouseGetPos, mouseX, mouseY
    areaLeft:=0
    areaTop:=0
    areaRight:=A_ScreenWidth
    areaBottom:=A_ScreenHeight
    Loop, %monitorCount%
    {
        SysGet, wa, MonitorWorkArea, %A_Index%
        if(mouseX>=waLeft && mouseX<waRight && mouseY>=waTop && mouseY<waBottom)
        {
            areaLeft:=waLeft
            areaTop:=waTop
            areaRight:=waRight
            areaBottom:=waBottom
            break
        }
    }

    ; 再长的内容也不超出当前显示器
    maxWidth:=areaRight-areaLeft-40
    if(width>maxWidth)
    {
        width:=maxWidth
        textW:=width-textX-rightPad
        if(textW<40)
            textW:=40
    }

    ; 位置与尺寸都按实测结果设置，控件和窗口同步
    GuiControl, AwakeOsd:MoveDraw, AwakeOsdBar, x%padX% y%titleY% w%barW% h%barH%
    GuiControl, AwakeOsd:MoveDraw, AwakeOsdIcon, x%iconX% y%iconY% w%iconBoxW% h%iconH%
    GuiControl, AwakeOsd:MoveDraw, AwakeOsdTitle, x%textX% y%titleY% w%textW% h%titleH%
    GuiControl, AwakeOsd:MoveDraw, AwakeOsdSub, x%textX% y%subY% w%textW% h%subH%

    left:=areaLeft+Round((areaRight-areaLeft-width)/2)
    top:=areaBottom-height-16
    if(top<areaTop)
        top:=areaTop

    Gui, AwakeOsd:Show, x%left% y%top% w%width% h%height% NA
    ; Show 之后窗口才真实存在，此时设置才生效，否则 WS_EX_LAYERED 加不上
    WinSet, Transparent, 240, ahk_id %awakeOsdHwnd%
    WinSet, Region, 0-0 w%width% h%height% R16-16, ahk_id %awakeOsdHwnd%
    SetTimer, awake_osdHide, -1800
    return
}

; 取控件当前实际使用的字体句柄
awake_osdFontHandle(hCtrl){
    if(!hCtrl)
        return 0
    return DllCall("SendMessage", "Ptr", hCtrl, "UInt", 0x31, "Ptr", 0, "Ptr", 0, "Ptr")
}

; 用控件当前字体实测文字的像素宽高。
; 200% 缩放下 12pt 实际是 32px 高，只有实测才不会把行高和宽度排错。
awake_textSize(hFont, text, byref w, byref h){
    w:=0
    h:=0
    if(!hFont || text="")
        return
    hdc:=DllCall("GetDC", "Ptr", 0, "Ptr")
    if(!hdc)
        return
    oldFont:=DllCall("SelectObject", "Ptr", hdc, "Ptr", hFont, "Ptr")
    VarSetCapacity(sz, 8, 0)
    DllCall("GetTextExtentPoint32W", "Ptr", hdc, "WStr", text, "Int", StrLen(text), "Ptr", &sz)
    w:=NumGet(sz, 0, "Int")
    h:=NumGet(sz, 4, "Int")
    if(oldFont)
        DllCall("SelectObject", "Ptr", hdc, "Ptr", oldFont, "Ptr")
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdc)
    return
}

awake_osdInit(){
    ; AHK v1 要求 Gui Add 的 v 变量在函数内必须是 global/static，否则弹错
    global awakeOsdHwnd, AwakeOsdBar, AwakeOsdIcon, AwakeOsdTitle, AwakeOsdSub
    global awakeOsdIconHwnd, awakeOsdTitleHwnd, awakeOsdSubHwnd
    awakeOsdHwnd:=0
    awakeOsdIconHwnd:=0
    awakeOsdTitleHwnd:=0
    awakeOsdSubHwnd:=0
    Gui, AwakeOsd:New, +AlwaysOnTop -Caption +ToolWindow +E0x20 -DPIScale +HwndawakeOsdHwnd
    if(!awakeOsdHwnd)
        return
    Gui, AwakeOsd:Color, 22202A
    ; 位置和尺寸都由 awake_osdShow() 按实测文字重新计算，这里只建控件
    Gui, AwakeOsd:Add, Progress, vAwakeOsdBar x20 y14 w4 h40 Background22202A c8A8499 Disabled, 100
    Gui, AwakeOsd:Font, s18 w400 c8A8499, Segoe UI Symbol
    Gui, AwakeOsd:Add, Text, vAwakeOsdIcon x32 y14 w32 h32 +0x201 BackgroundTrans +HwndawakeOsdIconHwnd
    Gui, AwakeOsd:Font, s12 w600 cFFFFFF, Microsoft YaHei UI
    Gui, AwakeOsd:Add, Text, vAwakeOsdTitle x70 y12 w600 +0x200 BackgroundTrans +HwndawakeOsdTitleHwnd
    Gui, AwakeOsd:Font, s9 w400 cB8B2CC, Microsoft YaHei UI
    Gui, AwakeOsd:Add, Text, vAwakeOsdSub x70 y50 w600 +0x200 BackgroundTrans +HwndawakeOsdSubHwnd
    ; 半透明必须等到窗口真正显示之后再加：窗口还没显示时 WinSet 会直接报错，
    ; 而调用方（热键分支的 try）会把错误吞掉，首次按键就整个提示都不弹。见 awake_osdShow()。
    return
}
awake_osdHide:
Gui, AwakeOsd:Hide
return
