; CapsLock+ 桌面图标布局保存与恢复（支持多显示器/分辨率自动匹配，每档最多 3 套布局）
;
; 机制说明：
;   - 定位桌面 SysListView32（兼容 Progman 与 WorkerW 两种桌面宿主结构）
;   - 通过跨进程 VirtualAllocEx + LVM_GETITEMPOSITION / LVM_GETITEMTEXTW / LVM_SETITEMPOSITION32
;     读写桌面图标名称与 32 位有符号坐标（完整支持多屏负坐标）
;   - 按当前显示器拓扑与分辨率签名分档，每档最多保存 3 套布局（Slot 1~3）到 CapsLock+desktopIcons.ini（UTF-16）
;   - 监听 WM_DISPLAYCHANGE（0x007E），换显示器或改分辨率后自动匹配并恢复该档默认布局
;   - 默认快捷键：Caps+F9 恢复当前默认布局，Caps+Alt+F9 保存当前布局，Caps+F11 切换布局方案

global desktopIconsDataFile
global desktopIconsPreviewDir
global desktopIconsTrayMenuBuilt
global desktopIconsAutoMatch
global desktopIconsLastDisplayKey
global desktopIconsMaxSlots
global desktopIconsPromptOpen
global desktopIconsOsdHwnd
global desktopIconsOsdBar
global desktopIconsOsdTitle
global desktopIconsOsdSub
global desktopIconsOsdTitleHwnd
global desktopIconsOsdSubHwnd
global desktopPreviewHwnd
global desktopPreviewViewHwnd
global desktopPreviewPicHwnd
global desktopPreviewImgPath
global desktopPreviewImgW
global desktopPreviewImgH
global desktopPreviewViewW
global desktopPreviewViewH
global desktopPreviewZoom
global desktopPreviewFitZoom
global desktopPreviewOffX
global desktopPreviewOffY
global DesktopPreviewZoomLabel
global DesktopPreviewPic
global desktopPreviewToolbarH
global desktopPreviewFontReg
global desktopPreviewFontBold

desktopIcons_init(){
    global desktopIconsDataFile, desktopIconsPreviewDir, desktopIconsTrayMenuBuilt, desktopIconsMaxSlots, desktopIconsPromptOpen
    global desktopIconsAutoMatch, desktopIconsLastDisplayKey
    global desktopIconsOsdHwnd, desktopIconsOsdTitleHwnd, desktopIconsOsdSubHwnd
    global desktopPreviewHwnd, desktopPreviewViewHwnd, desktopPreviewPicHwnd
    global desktopPreviewImgPath, desktopPreviewImgW, desktopPreviewImgH
    global desktopPreviewViewW, desktopPreviewViewH
    global desktopPreviewZoom, desktopPreviewFitZoom, desktopPreviewOffX, desktopPreviewOffY
    global desktopPreviewToolbarH, desktopPreviewFontReg, desktopPreviewFontBold

    desktopIconsDataFile:=A_ScriptDir . "\CapsLock+desktopIcons.ini"
    desktopIconsPreviewDir:=A_ScriptDir . "\CapsLock+desktopPreviews"
    desktopIconsTrayMenuBuilt:=false
    desktopIconsMaxSlots:=3
    desktopIconsPromptOpen:=false
    desktopIconsOsdHwnd:=0
    desktopIconsOsdTitleHwnd:=0
    desktopIconsOsdSubHwnd:=0
    desktopPreviewHwnd:=0
    desktopPreviewViewHwnd:=0
    desktopPreviewPicHwnd:=0
    desktopPreviewImgPath:=""
    desktopPreviewImgW:=0
    desktopPreviewImgH:=0
    desktopPreviewViewW:=0
    desktopPreviewViewH:=0
    desktopPreviewZoom:=1.0
    desktopPreviewFitZoom:=1.0
    desktopPreviewOffX:=0
    desktopPreviewOffY:=0
    desktopPreviewToolbarH:=40
    desktopPreviewFontReg:=0
    desktopPreviewFontBold:=0

    desktopIcons_readSettings()
    desktopIconsLastDisplayKey:=desktopIcons_getDisplayKey()

    ; 监听分辨率/显示器增减变化，延迟防抖后自动匹配已保存的默认布局
    OnMessage(0x007E, "desktopIcons_onDisplayChange")
    OnMessage(0x020A, "desktopIcons_onPreviewWheel")
    OnMessage(0x0201, "desktopIcons_onPreviewLButtonDown")
    return
}

desktopIcons_readSettings(){
    global desktopIconsAutoMatch
    IniRead, autoVal, CapsLock+settings.ini, Global, desktopIconsAutoMatch, 1
    desktopIconsAutoMatch:=(autoVal != "0")
    desktopIcons_applyChecks()
    return
}

desktopIcons_refreshSettings(){
    desktopIcons_readSettings()
    return
}

desktopIcons_setAutoMatch(enable, showToast:=false){
    global desktopIconsAutoMatch
    desktopIconsAutoMatch:=enable ? true : false
    setSettings("Global", "desktopIconsAutoMatch", desktopIconsAutoMatch ? "1" : "0")
    desktopIcons_applyChecks()
    if(showToast)
    {
        if(isLangChinese())
        {
            title:=desktopIconsAutoMatch ? "已开启：换屏自动恢复桌面布局" : "已关闭：换屏自动恢复桌面布局"
            sub:=desktopIconsAutoMatch
                ? "切换显示器或分辨率时将自动匹配该档默认布局"
                : "仅在手动操作或按快捷键时恢复"
        }
        else
        {
            title:=desktopIconsAutoMatch ? "Desktop layout auto-restore: on" : "Desktop layout auto-restore: off"
            sub:=desktopIconsAutoMatch
                ? "Default layout will restore on display change"
                : "Layouts will only restore manually"
        }
        desktopIcons_osdShow(title, sub, desktopIconsAutoMatch ? "ok" : "muted")
    }
    return
}

; ---------------- 托盘菜单 ----------------

desktopIcons_buildTrayMenu(){
    global desktopIconsTrayMenuBuilt

    Menu, desktopIconsTrayMenu, Add, % desktopIcons_restoreLabel(), desktopIconsMenuRestore
    Menu, desktopIconsTrayMenu, Add, % desktopIcons_saveLabel(), desktopIconsMenuSave
    Menu, desktopIconsTrayMenu, Add, % desktopIcons_cycleLabel(), desktopIconsMenuCycle
    Menu, desktopIconsTrayMenu, Add
    Menu, desktopIconsTrayMenu, Add, % desktopIcons_autoMatchLabel(), desktopIconsMenuToggleAuto
    Menu, desktopIconsTrayMenu, Add, % desktopIcons_manageLabel(), desktopIconsMenuManage
    Menu, Tray, Add, % desktopIcons_trayLabel(), :desktopIconsTrayMenu

    desktopIconsTrayMenuBuilt:=true
    desktopIcons_applyChecks()
    return
}

desktopIcons_trayLabel(){
    return isLangChinese() ? "桌面图标布局" : "Desktop Icon Layout"
}

desktopIcons_restoreLabel(){
    return isLangChinese() ? "恢复默认布局 (Caps+F9)" : "Restore default layout (Caps+F9)"
}

desktopIcons_saveLabel(){
    return isLangChinese() ? "保存当前布局 (Caps+Alt+F9)" : "Save current layout (Caps+Alt+F9)"
}

desktopIcons_cycleLabel(){
    return isLangChinese() ? "切换下一套布局 (Caps+F11)" : "Switch to next layout (Caps+F11)"
}

desktopIcons_autoMatchLabel(){
    return isLangChinese() ? "换显示器/改分辨率时自动恢复" : "Auto-restore on display change"
}

desktopIcons_manageLabel(){
    return isLangChinese() ? "在设置中查看/管理布局..." : "Manage layouts in Settings..."
}

desktopIcons_applyChecks(){
    global desktopIconsAutoMatch, desktopIconsTrayMenuBuilt
    if(!desktopIconsTrayMenuBuilt)
        return
    if(desktopIconsAutoMatch)
        Menu, desktopIconsTrayMenu, Check, % desktopIcons_autoMatchLabel()
    else
        Menu, desktopIconsTrayMenu, Uncheck, % desktopIcons_autoMatchLabel()
    return
}

desktopIconsMenuRestore:
desktopIcons_restore(0, true)
return

desktopIconsMenuSave:
desktopIcons_save(0, true)
return

desktopIconsMenuCycle:
desktopIcons_cycle(true)
return

desktopIconsMenuToggleAuto:
desktopIcons_setAutoMatch(!desktopIconsAutoMatch, true)
return

desktopIconsMenuManage:
settingsGui_openPage("desktop")
return

; ---------------- 显示器 / 分辨率签名 ----------------

desktopIcons_enterPhysicalDpi(){
    ; DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2 = -4
    ; 让 SysGet / GetWindowRect 返回与 explorer.exe 一致的真实物理像素，
    ; 避免 200% 等高分缩放下被虚拟化成 1440×900 导致截图和模拟图只画到左上角。
    return DllCall("user32\SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")
}

desktopIcons_leavePhysicalDpi(oldCtx){
    if(oldCtx)
        DllCall("user32\SetThreadDpiAwarenessContext", "Ptr", oldCtx, "Ptr")
    return
}

desktopIcons_getDisplayInfo(byref outKey, byref outLabel){
    oldDpiCtx:=desktopIcons_enterPhysicalDpi()
    SysGet, monCount, MonitorCount
    if(monCount < 1)
    {
        SysGet, virtW, 78
        SysGet, virtH, 79
        desktopIcons_leavePhysicalDpi(oldDpiCtx)
        if(virtW <= 0)
            virtW:=A_ScreenWidth
        if(virtH <= 0)
            virtH:=A_ScreenHeight
        outKey:="1M_0x0_" . virtW . "x" . virtH
        outLabel:=virtW . "×" . virtH
        return
    }

    parts:=[]
    Loop, %monCount%
    {
        SysGet, m, Monitor, %A_Index%
        w:=mRight - mLeft
        h:=mBottom - mTop
        ; 排序键按左上角坐标，避免插拔显示器后枚举顺序变化导致匹配失败
        sortKey:=Format("{:08d}_{:08d}_{:06d}_{:06d}", mLeft + 1000000, mTop + 1000000, w, h)
        parts.Push({sort: sortKey, sig: mLeft . "x" . mTop . "_" . w . "x" . h, lbl: w . "×" . h})
    }
    desktopIcons_leavePhysicalDpi(oldDpiCtx)

    n:=parts.Length()
    Loop, % n - 1
    {
        i:=A_Index + 1
        cur:=parts[i]
        j:=i - 1
        while(j >= 1 && parts[j].sort > cur.sort)
        {
            parts[j + 1]:=parts[j]
            j--
        }
        parts[j + 1]:=cur
    }

    sigJoin:=""
    lblJoin:=""
    Loop, %n%
    {
        if(A_Index > 1)
        {
            sigJoin.="+"
            lblJoin.=" + "
        }
        sigJoin.=parts[A_Index].sig
        lblJoin.=parts[A_Index].lbl
    }
    outKey:=monCount . "M_" . sigJoin
    outLabel:=(monCount > 1 ? (isLangChinese() ? monCount . "屏 " : monCount . " displays ") : "") . lblJoin
    return
}

desktopIcons_getDisplayKey(){
    desktopIcons_getDisplayInfo(key, label)
    return key
}

desktopIcons_onDisplayChange(wParam, lParam, msg, hwnd){
    ; 防抖：插拔显示器/切分辨率时系统会连续发出多次 WM_DISPLAYCHANGE，
    ; 且 explorer.exe 需要约 1 秒完成桌面重排。
    SetTimer, desktopIcons_displayChangedTimer, -1500
    return
}

desktopIcons_displayChangedTimer:
desktopIcons_handleDisplayChange()
return

desktopIcons_handleDisplayChange(){
    global desktopIconsAutoMatch, desktopIconsLastDisplayKey

    desktopIcons_getDisplayInfo(newKey, newLabel)
    if(newKey = desktopIconsLastDisplayKey)
        return
    desktopIconsLastDisplayKey:=newKey

    if(!desktopIconsAutoMatch)
        return
    activeSlot:=desktopIcons_getActiveSlot(newKey)
    if(!desktopIcons_hasSavedSlot(newKey, activeSlot))
        return
    desktopIcons_restore(activeSlot, true, true)
    return
}

; ---------------- 桌面 SysListView32 读写 ----------------

desktopIcons_findListView(){
    hProgman:=DllCall("FindWindow", "Str", "Progman", "Ptr", 0, "Ptr")
    if(hProgman)
    {
        hDefView:=DllCall("FindWindowEx", "Ptr", hProgman, "Ptr", 0, "Str", "SHELLDLL_DefView", "Ptr", 0, "Ptr")
        if(hDefView)
        {
            hLV:=DllCall("FindWindowEx", "Ptr", hDefView, "Ptr", 0, "Str", "SysListView32", "Ptr", 0, "Ptr")
            if(hLV)
                return hLV
        }
    }

    hWorkerW:=0
    Loop
    {
        hWorkerW:=DllCall("FindWindowEx", "Ptr", 0, "Ptr", hWorkerW, "Str", "WorkerW", "Ptr", 0, "Ptr")
        if(!hWorkerW)
            break
        hDefView:=DllCall("FindWindowEx", "Ptr", hWorkerW, "Ptr", 0, "Str", "SHELLDLL_DefView", "Ptr", 0, "Ptr")
        if(hDefView)
        {
            hLV:=DllCall("FindWindowEx", "Ptr", hDefView, "Ptr", 0, "Str", "SysListView32", "Ptr", 0, "Ptr")
            if(hLV)
                return hLV
        }
    }
    return 0
}

desktopIcons_isAutoArrangeOn(hLV){
    ; GWL_STYLE = -16, LVS_AUTOARRANGE = 0x0100
    style:=DllCall("GetWindowLong", "Ptr", hLV, "Int", -16, "UInt")
    return (style & 0x0100) ? true : false
}

desktopIcons_openExplorerMem(hLV, byref hProc, byref pRemoteMem){
    hProc:=0
    pRemoteMem:=0
    pid:=0
    DllCall("GetWindowThreadProcessId", "Ptr", hLV, "UInt*", pid)
    if(!pid)
        return false
    ; PROCESS_VM_OPERATION(0x08) | PROCESS_VM_READ(0x10) | PROCESS_VM_WRITE(0x20) = 0x38
    hProc:=DllCall("OpenProcess", "UInt", 0x38, "Int", 0, "UInt", pid, "Ptr")
    if(!hProc)
        return false
    ; 分配一块 2048 字节共享缓冲区：[0..15]=POINT, [16..159]=LVITEMW, [160..1200]=WCHAR[520]
    pRemoteMem:=DllCall("VirtualAllocEx", "Ptr", hProc, "Ptr", 0, "UPtr", 2048, "UInt", 0x3000, "UInt", 0x04, "Ptr")
    if(!pRemoteMem)
    {
        DllCall("CloseHandle", "Ptr", hProc)
        hProc:=0
        return false
    }
    return true
}

desktopIcons_closeExplorerMem(hProc, pRemoteMem){
    if(hProc && pRemoteMem)
        DllCall("VirtualFreeEx", "Ptr", hProc, "Ptr", pRemoteMem, "UPtr", 0, "UInt", 0x8000)
    if(hProc)
        DllCall("CloseHandle", "Ptr", hProc)
    return
}

desktopIcons_readItemName(hLV, hProc, pRemoteMem, index){
    isRemote64:=A_Is64bitOS ? true : false
    pRemoteLvItem:=pRemoteMem + 16
    pRemoteText:=pRemoteMem + 160
    lvSize:=isRemote64 ? 88 : 60

    VarSetCapacity(lvItem, lvSize, 0)
    NumPut(0, lvItem, 8, "Int") ; iSubItem = 0
    if(isRemote64)
    {
        NumPut(pRemoteText, lvItem, 24, "Int64") ; pszText
        NumPut(512, lvItem, 32, "Int")           ; cchTextMax
    }
    else
    {
        NumPut(pRemoteText, lvItem, 20, "UInt")  ; pszText
        NumPut(512, lvItem, 24, "Int")           ; cchTextMax
    }

    if(!DllCall("WriteProcessMemory", "Ptr", hProc, "Ptr", pRemoteLvItem, "Ptr", &lvItem, "UPtr", lvSize, "Ptr", 0))
        return ""
    ; LVM_GETITEMTEXTW = 0x1073
    len:=DllCall("SendMessage", "Ptr", hLV, "UInt", 0x1073, "UPtr", index, "Ptr", pRemoteLvItem, "Int")
    if(len <= 0)
        return ""

    VarSetCapacity(textBuf, 1040, 0)
    if(!DllCall("ReadProcessMemory", "Ptr", hProc, "Ptr", pRemoteText, "Ptr", &textBuf, "UPtr", 1040, "Ptr", 0))
        return ""
    return StrGet(&textBuf, len, "UTF-16")
}

desktopIcons_readAll(byref items){
    items:=[]
    hLV:=desktopIcons_findListView()
    if(!hLV)
        return false

    ; LVM_GETITEMCOUNT = 0x1004
    count:=DllCall("SendMessage", "Ptr", hLV, "UInt", 0x1004, "UPtr", 0, "Ptr", 0, "Int")
    if(count <= 0)
        return true

    if(!desktopIcons_openExplorerMem(hLV, hProc, pRemoteMem))
        return false

    VarSetCapacity(ptBuf, 8, 0)
    Loop, %count%
    {
        idx:=A_Index - 1
        ; LVM_GETITEMPOSITION = 0x1010
        if(!DllCall("SendMessage", "Ptr", hLV, "UInt", 0x1010, "UPtr", idx, "Ptr", pRemoteMem))
            continue
        if(!DllCall("ReadProcessMemory", "Ptr", hProc, "Ptr", pRemoteMem, "Ptr", &ptBuf, "UPtr", 8, "Ptr", 0))
            continue
        x:=NumGet(ptBuf, 0, "Int")
        y:=NumGet(ptBuf, 4, "Int")
        name:=desktopIcons_readItemName(hLV, hProc, pRemoteMem, idx)
        if(name != "")
            items.Push({name: name, x: x, y: y})
    }

    desktopIcons_closeExplorerMem(hProc, pRemoteMem)
    return true
}

; ---------------- 分档与 3 槽位持久化 ----------------

desktopIcons_ensureDataFile(){
    global desktopIconsDataFile
    if(!FileExist(desktopIconsDataFile))
        FileAppend, % ";------------ Encoding: UTF-16 ------------`r`n", %desktopIconsDataFile%, UTF-16
    return
}

desktopIcons_normalizeSlot(slot){
    global desktopIconsMaxSlots
    s:=slot + 0
    if(s < 1 || s > desktopIconsMaxSlots)
        return 1
    return s
}

desktopIcons_defaultSlotName(slot){
    return (isLangChinese() ? "布局 " : "Layout ") . desktopIcons_normalizeSlot(slot)
}

desktopIcons_profileSection(displayKey){
    return "Profile_" . displayKey
}

desktopIcons_slotSection(displayKey, slot){
    return "Layout_" . displayKey . "_Slot" . desktopIcons_normalizeSlot(slot)
}

desktopIcons_getActiveSlot(displayKey){
    global desktopIconsDataFile
    if(!FileExist(desktopIconsDataFile))
        return 1
    sec:=desktopIcons_profileSection(displayKey)
    IniRead, s, %desktopIconsDataFile%, %sec%, activeSlot, 1
    return desktopIcons_normalizeSlot(s)
}

desktopIcons_setActiveSlot(displayKey, slot){
    global desktopIconsDataFile
    s:=desktopIcons_normalizeSlot(slot)
    desktopIcons_ensureDataFile()
    sec:=desktopIcons_profileSection(displayKey)
    IniWrite, %s%, %desktopIconsDataFile%, %sec%, activeSlot
    return s
}

desktopIcons_hasSavedSlot(displayKey, slot){
    global desktopIconsDataFile
    if(!FileExist(desktopIconsDataFile))
        return false
    sec:=desktopIcons_slotSection(displayKey, slot)
    IniRead, cnt, %desktopIconsDataFile%, %sec%, count, 0
    return (cnt + 0 > 0)
}

desktopIcons_getSlotMeta(displayKey, slot){
    global desktopIconsDataFile
    s:=desktopIcons_normalizeSlot(slot)
    defaultName:=desktopIcons_defaultSlotName(s)
    meta:={slot: s, name: defaultName, savedAt: "", count: 0, hasData: false}
    if(!FileExist(desktopIconsDataFile))
        return meta
    sec:=desktopIcons_slotSection(displayKey, s)
    IniRead, cnt, %desktopIconsDataFile%, %sec%, count, 0
    IniRead, nameVal, %desktopIconsDataFile%, %sec%, name, %defaultName%
    IniRead, savedAt, %desktopIconsDataFile%, %sec%, savedAt,
    if(Trim(nameVal) = "")
        nameVal:=defaultName
    meta.name:=nameVal
    meta.savedAt:=savedAt
    meta.count:=cnt + 0
    meta.hasData:=(meta.count > 0)
    return meta
}

desktopIcons_getSlotItems(displayKey, slot){
    global desktopIconsDataFile
    items:=[]
    if(!FileExist(desktopIconsDataFile))
        return items
    sec:=desktopIcons_slotSection(displayKey, slot)
    IniRead, cnt, %desktopIconsDataFile%, %sec%, count, 0
    Loop, %cnt%
    {
        IniRead, sName, %desktopIconsDataFile%, %sec%, item%A_Index%_name,
        IniRead, sX, %desktopIconsDataFile%, %sec%, item%A_Index%_x, ERROR
        IniRead, sY, %desktopIconsDataFile%, %sec%, item%A_Index%_y, ERROR
        IniRead, sKind, %desktopIconsDataFile%, %sec%, item%A_Index%_kind,
        if(sName = "" || sX = "ERROR" || sY = "ERROR")
            continue
        if(sKind = "")
            sKind:=desktopIcons_classifyIcon(sName)
        items.Push({name: sName, x: sX + 0, y: sY + 0, kind: sKind})
    }
    return items
}

desktopIcons_profileHasAnySavedSlot(displayKey){
    global desktopIconsMaxSlots
    Loop, %desktopIconsMaxSlots%
    {
        if(desktopIcons_hasSavedSlot(displayKey, A_Index))
            return true
    }
    return false
}

desktopIcons_deleteProfile(displayKey){
    global desktopIconsDataFile, desktopIconsMaxSlots
    if(!FileExist(desktopIconsDataFile))
        return false
    Loop, %desktopIconsMaxSlots%
    {
        slotSec:=desktopIcons_slotSection(displayKey, A_Index)
        IniDelete, %desktopIconsDataFile%, %slotSec%
        realPath:=desktopIcons_getPreviewPath(displayKey, A_Index, "real")
        if(FileExist(realPath))
            FileDelete, %realPath%
        simPath:=desktopIcons_getPreviewPath(displayKey, A_Index, "sim")
        if(FileExist(simPath))
            FileDelete, %simPath%
    }
    profSec:=desktopIcons_profileSection(displayKey)
    IniDelete, %desktopIconsDataFile%, %profSec%
    return true
}

desktopIcons_listProfiles(){
    global desktopIconsDataFile
    desktopIcons_getDisplayInfo(curKey, curLabel)
    profiles:=[]
    seen:={}
    profiles.Push({key: curKey, label: curLabel, isCurrent: true})
    seen[curKey]:=true

    if(!FileExist(desktopIconsDataFile))
        return profiles

    IniRead, allSections, %desktopIconsDataFile%
    Loop, Parse, allSections, `n, `r
    {
        sec:=Trim(A_LoopField)
        if(SubStr(sec, 1, 8) != "Profile_")
            continue
        pKey:=SubStr(sec, 9)
        if(pKey = "" || seen[pKey])
            continue
        ; 该分辨率下若没有任何已保存布局，自动清理掉空档位
        if(!desktopIcons_profileHasAnySavedSlot(pKey))
        {
            IniDelete, %desktopIconsDataFile%, %sec%
            continue
        }
        IniRead, pLabel, %desktopIconsDataFile%, %sec%, label, %pKey%
        if(Trim(pLabel) = "")
            pLabel:=pKey
        profiles.Push({key: pKey, label: pLabel, isCurrent: false})
        seen[pKey]:=true
    }
    return profiles
}

desktopIcons_renameSlot(displayKey, slot, newName){
    global desktopIconsDataFile
    s:=desktopIcons_normalizeSlot(slot)
    cleanName:=Trim(newName)
    if(cleanName = "")
        cleanName:=desktopIcons_defaultSlotName(s)
    desktopIcons_ensureDataFile()
    sec:=desktopIcons_slotSection(displayKey, s)
    IniWrite, %cleanName%, %desktopIconsDataFile%, %sec%, name
    return cleanName
}

desktopIcons_deleteSlot(displayKey, slot){
    global desktopIconsDataFile, desktopIconsMaxSlots
    if(!FileExist(desktopIconsDataFile))
        return false
    s:=desktopIcons_normalizeSlot(slot)
    sec:=desktopIcons_slotSection(displayKey, s)
    IniDelete, %desktopIconsDataFile%, %sec%
    previewPath:=desktopIcons_getPreviewPath(displayKey, s, "real")
    if(FileExist(previewPath))
        FileDelete, %previewPath%
    simPath:=desktopIcons_getPreviewPath(displayKey, s, "sim")
    if(FileExist(simPath))
        FileDelete, %simPath%
    ; 如果该分辨率档位下已没有任何布局，自动移除该分辨率档位记录；
    ; 若删掉的是当前默认槽位且还有其他已保存布局，则自动把默认切到第一个剩余槽位。
    if(!desktopIcons_profileHasAnySavedSlot(displayKey))
    {
        profSec:=desktopIcons_profileSection(displayKey)
        IniDelete, %desktopIconsDataFile%, %profSec%
    }
    else if(desktopIcons_getActiveSlot(displayKey) = s)
    {
        Loop, %desktopIconsMaxSlots%
        {
            if(desktopIcons_hasSavedSlot(displayKey, A_Index))
            {
                desktopIcons_setActiveSlot(displayKey, A_Index)
                break
            }
        }
    }
    return true
}

desktopIcons_classifyIcon(name){
    if(RegExMatch(name, "i)^(回收站|此电脑|控制面板|网络|Recycle Bin|This PC|Control Panel|Network)$"))
        return "system"
    if(RegExMatch(name, "i)\.(lnk|url)$"))
        return "shortcut"
    if(FileExist(A_Desktop . "\" . name . ".lnk") || FileExist(A_DesktopCommon . "\" . name . ".lnk")
        || FileExist(A_Desktop . "\" . name . ".url") || FileExist(A_DesktopCommon . "\" . name . ".url"))
        return "shortcut"
    attrUser:=FileExist(A_Desktop . "\" . name)
    if(InStr(attrUser, "D"))
        return "folder"
    attrCommon:=FileExist(A_DesktopCommon . "\" . name)
    if(InStr(attrCommon, "D"))
        return "folder"
    if(RegExMatch(name, "i)\.[a-z0-9]{1,6}$"))
        return "file"
    return "folder"
}

; ---------------- 桌面布局预览（实景截图 + 模拟示意图）与可缩放查看器 ----------------

desktopIcons_getPreviewPath(displayKey, slot, mode:="real"){
    global desktopIconsPreviewDir
    s:=desktopIcons_normalizeSlot(slot)
    safeKey:=RegExReplace(displayKey, "[^A-Za-z0-9_\-+]", "_")
    suffix:=(mode="sim") ? "_sim" : ""
    return desktopIconsPreviewDir . "\" . safeKey . "_Slot" . s . suffix . ".png"
}

desktopIcons_hasNonBlackIconPixels(pBits, capW, capH, items){
    if(!pBits || capW <= 0 || capH <= 0)
        return false
    stride:=capW * 4
    checked:=0
    for idx, it in items
    {
        if(checked >= 12)
            break
        Loop, 3
        {
            sx:=it.x + 12 + (A_Index * 10)
            sy:=it.y + 10 + (A_Index * 10)
            if(sx < 0 || sy < 0 || sx >= capW || sy >= capH)
                continue
            px:=NumGet(pBits + 0, sy * stride + sx * 4, "UInt")
            if((px & 0x00FFFFFF) != 0)
                return true
        }
        checked++
    }
    Loop, 5
    {
        sx:=Round(capW * A_Index / 6)
        sy:=Round(capH * A_Index / 6)
        px:=NumGet(pBits + 0, sy * stride + sx * 4, "UInt")
        if((px & 0x00FFFFFF) != 0)
            return true
    }
    return false
}

desktopIcons_parseMonitorsFromKey(displayKey){
    monitors:=[]
    pos:=InStr(displayKey, "M_")
    body:=pos ? SubStr(displayKey, pos + 2) : displayKey
    for idx, seg in StrSplit(body, "+")
    {
        if(RegExMatch(seg, "^(-?\d+)x(-?\d+)_(\d+)x(\d+)$", m))
        {
            monitors.Push({l: m1 + 0, t: m2 + 0, w: m3 + 0, h: m4 + 0})
        }
    }
    if(monitors.Length() = 0)
        monitors.Push({l: 0, t: 0, w: A_ScreenWidth, h: A_ScreenHeight})
    return monitors
}

desktopIcons_drawSimulatedPreview(pG, minX, minY, capW, capH, monitors, items){
    ; 1. 尝试铺一层用户壁纸并叠加暗色遮罩，让图标卡片与文字清晰可读
    pWp:=0
    RegRead, wpPath, HKCU, Control Panel\Desktop, WallPaper
    if(wpPath != "" && FileExist(wpPath))
        DllCall("gdiplus\GdipLoadImageFromFile", "WStr", wpPath, "Ptr*", pWp)

    pBgBrush:=0
    pScrimBrush:=0
    pGridPen:=0
    pMonBorderPen:=0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFF151E2B, "Ptr*", pBgBrush)
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0x7A0E1520, "Ptr*", pScrimBrush)
    DllCall("gdiplus\GdipCreatePen1", "UInt", 0x16FFFFFF, "Float", 1.0, "Int", 2, "Ptr*", pGridPen)
    DllCall("gdiplus\GdipCreatePen1", "UInt", 0x558AB4F8, "Float", 2.0, "Int", 2, "Ptr*", pMonBorderPen)

    if(pBgBrush)
        DllCall("gdiplus\GdipFillRectangleI", "Ptr", pG, "Ptr", pBgBrush, "Int", 0, "Int", 0, "Int", capW, "Int", capH)

    for idx, mon in monitors
    {
        mx:=mon.l - minX
        my:=mon.t - minY
        if(pWp)
        {
            DllCall("gdiplus\GdipDrawImageRectI", "Ptr", pG, "Ptr", pWp, "Int", mx, "Int", my, "Int", mon.w, "Int", mon.h)
            if(pScrimBrush)
                DllCall("gdiplus\GdipFillRectangleI", "Ptr", pG, "Ptr", pScrimBrush, "Int", mx, "Int", my, "Int", mon.w, "Int", mon.h)
        }
        else if(pGridPen)
        {
            gx:=mx + 96
            while(gx < mx + mon.w)
            {
                DllCall("gdiplus\GdipDrawLineI", "Ptr", pG, "Ptr", pGridPen, "Int", gx, "Int", my, "Int", gx, "Int", my + mon.h)
                gx+=96
            }
            gy:=my + 96
            while(gy < my + mon.h)
            {
                DllCall("gdiplus\GdipDrawLineI", "Ptr", pG, "Ptr", pGridPen, "Int", mx, "Int", gy, "Int", mx + mon.w, "Int", gy)
                gy+=96
            }
        }
        if(monitors.Length() > 1 && pMonBorderPen)
            DllCall("gdiplus\GdipDrawRectangleI", "Ptr", pG, "Ptr", pMonBorderPen, "Int", mx + 1, "Int", my + 1, "Int", mon.w - 2, "Int", mon.h - 2)
    }

    if(pWp)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pWp)
    if(pBgBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBgBrush)
    if(pScrimBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pScrimBrush)
    if(pGridPen)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pGridPen)
    if(pMonBorderPen)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pMonBorderPen)

    ; 2. 在每个图标的真实坐标处绘制模拟卡片（区分系统图标 / 文件夹 / 快捷方式 / 文件）
    ; 按画布高度自适应缩放卡片与字号，确保 2880×1800 等高分屏与 1080p 视觉比例一致
    uiScale:=capH / 1080.0
    if(uiScale < 0.85)
        uiScale:=0.85
    if(uiScale > 2.2)
        uiScale:=2.2

    cardW:=Round(78 * uiScale)
    cardH:=Round(88 * uiScale)
    fontSize:=11.5 * uiScale
    borderW:=1.5 * uiScale
    arrowW:=2.0 * uiScale

    pCardBrush:=0
    pBorderPen:=0
    pFolderBrush:=0
    pFolderTabBrush:=0
    pShortcutBrush:=0
    pBadgeBgBrush:=0
    pBadgeArrowPen:=0
    pFileBrush:=0
    pFileAccentBrush:=0
    pSysBrush:=0
    pTextBrush:=0
    pFamily:=0
    pFont:=0
    pFmt:=0
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xCC16202F, "Ptr*", pCardBrush)
    DllCall("gdiplus\GdipCreatePen1", "UInt", 0xAA60A5FA, "Float", borderW, "Int", 2, "Ptr*", pBorderPen)
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFFF5B841, "Ptr*", pFolderBrush)
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFFD99824, "Ptr*", pFolderTabBrush)
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFF818CF8, "Ptr*", pShortcutBrush)
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFFFFFFFF, "Ptr*", pBadgeBgBrush)
    DllCall("gdiplus\GdipCreatePen1", "UInt", 0xFF1D4ED8, "Float", arrowW, "Int", 2, "Ptr*", pBadgeArrowPen)
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFFE6EDF5, "Ptr*", pFileBrush)
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFF60A5FA, "Ptr*", pFileAccentBrush)
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFF38BDF8, "Ptr*", pSysBrush)
    DllCall("gdiplus\GdipCreateSolidFill", "UInt", 0xFFFFFFFF, "Ptr*", pTextBrush)
    DllCall("gdiplus\GdipCreateFontFamilyFromName", "WStr", "Microsoft YaHei UI", "Ptr", 0, "Ptr*", pFamily)
    if(pFamily)
        DllCall("gdiplus\GdipCreateFont", "Ptr", pFamily, "Float", fontSize, "Int", 0, "Int", 2, "Ptr*", pFont)
    DllCall("gdiplus\GdipCreateStringFormat", "Int", 0, "UShort", 0, "Ptr*", pFmt)
    if(pFmt)
    {
        DllCall("gdiplus\GdipSetStringFormatAlign", "Ptr", pFmt, "Int", 1) ; Center
        DllCall("gdiplus\GdipSetStringFormatTrimming", "Ptr", pFmt, "Int", 3) ; EllipsisCharacter
    }

    VarSetCapacity(rectF, 16, 0)
    for idx, it in items
    {
        ix:=it.x - minX
        iy:=it.y - minY
        if(pCardBrush)
            DllCall("gdiplus\GdipFillRectangleI", "Ptr", pG, "Ptr", pCardBrush, "Int", ix, "Int", iy, "Int", cardW, "Int", cardH)
        if(pBorderPen)
            DllCall("gdiplus\GdipDrawRectangleI", "Ptr", pG, "Ptr", pBorderPen, "Int", ix, "Int", iy, "Int", cardW, "Int", cardH)

        kind:=it.kind != "" ? it.kind : desktopIcons_classifyIcon(it.name)
        if(kind = "system")
        {
            ; 系统图标：天蓝色块
            if(pSysBrush)
                DllCall("gdiplus\GdipFillRectangleI", "Ptr", pG, "Ptr", pSysBrush, "Int", ix + Round(23 * uiScale), "Int", iy + Round(12 * uiScale), "Int", Round(32 * uiScale), "Int", Round(28 * uiScale))
        }
        else if(kind = "shortcut")
        {
            ; 快捷方式：靛紫色应用块 + 左下角白色快捷箭头小角标
            if(pShortcutBrush)
                DllCall("gdiplus\GdipFillRectangleI", "Ptr", pG, "Ptr", pShortcutBrush, "Int", ix + Round(23 * uiScale), "Int", iy + Round(11 * uiScale), "Int", Round(32 * uiScale), "Int", Round(30 * uiScale))
            if(pBadgeBgBrush)
                DllCall("gdiplus\GdipFillRectangleI", "Ptr", pG, "Ptr", pBadgeBgBrush, "Int", ix + Round(21 * uiScale), "Int", iy + Round(29 * uiScale), "Int", Round(13 * uiScale), "Int", Round(13 * uiScale))
            if(pBadgeArrowPen)
            {
                DllCall("gdiplus\GdipDrawLineI", "Ptr", pG, "Ptr", pBadgeArrowPen, "Int", ix + Round(24 * uiScale), "Int", iy + Round(39 * uiScale), "Int", ix + Round(31 * uiScale), "Int", iy + Round(32 * uiScale))
                DllCall("gdiplus\GdipDrawLineI", "Ptr", pG, "Ptr", pBadgeArrowPen, "Int", ix + Round(26 * uiScale), "Int", iy + Round(32 * uiScale), "Int", ix + Round(31 * uiScale), "Int", iy + Round(32 * uiScale))
                DllCall("gdiplus\GdipDrawLineI", "Ptr", pG, "Ptr", pBadgeArrowPen, "Int", ix + Round(31 * uiScale), "Int", iy + Round(32 * uiScale), "Int", ix + Round(31 * uiScale), "Int", iy + Round(37 * uiScale))
            }
        }
        else if(kind = "file")
        {
            ; 普通文件：白底蓝顶文档样式
            if(pFileBrush)
                DllCall("gdiplus\GdipFillRectangleI", "Ptr", pG, "Ptr", pFileBrush, "Int", ix + Round(26 * uiScale), "Int", iy + Round(10 * uiScale), "Int", Round(26 * uiScale), "Int", Round(32 * uiScale))
            if(pFileAccentBrush)
                DllCall("gdiplus\GdipFillRectangleI", "Ptr", pG, "Ptr", pFileAccentBrush, "Int", ix + Round(26 * uiScale), "Int", iy + Round(10 * uiScale), "Int", Round(26 * uiScale), "Int", Round(6 * uiScale))
        }
        else
        {
            ; 文件夹：暖黄色带左上标签
            if(pFolderTabBrush)
                DllCall("gdiplus\GdipFillRectangleI", "Ptr", pG, "Ptr", pFolderTabBrush, "Int", ix + Round(21 * uiScale), "Int", iy + Round(11 * uiScale), "Int", Round(15 * uiScale), "Int", Round(6 * uiScale))
            if(pFolderBrush)
                DllCall("gdiplus\GdipFillRectangleI", "Ptr", pG, "Ptr", pFolderBrush, "Int", ix + Round(21 * uiScale), "Int", iy + Round(16 * uiScale), "Int", Round(36 * uiScale), "Int", Round(25 * uiScale))
        }

        if(pFont && pTextBrush && pFmt)
        {
            NumPut(ix + Round(3 * uiScale), rectF, 0, "Float")
            NumPut(iy + Round(46 * uiScale), rectF, 4, "Float")
            NumPut(72.0 * uiScale, rectF, 8, "Float")
            NumPut(38.0 * uiScale, rectF, 12, "Float")
            DllCall("gdiplus\GdipDrawString", "Ptr", pG, "WStr", it.name, "Int", -1, "Ptr", pFont, "Ptr", &rectF, "Ptr", pFmt, "Ptr", pTextBrush)
        }
    }

    if(pFmt)
        DllCall("gdiplus\GdipDeleteStringFormat", "Ptr", pFmt)
    if(pFont)
        DllCall("gdiplus\GdipDeleteFont", "Ptr", pFont)
    if(pFamily)
        DllCall("gdiplus\GdipDeleteFontFamily", "Ptr", pFamily)
    if(pTextBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pTextBrush)
    if(pSysBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pSysBrush)
    if(pFileAccentBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pFileAccentBrush)
    if(pFileBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pFileBrush)
    if(pBadgeArrowPen)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pBadgeArrowPen)
    if(pBadgeBgBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pBadgeBgBrush)
    if(pShortcutBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pShortcutBrush)
    if(pFolderTabBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pFolderTabBrush)
    if(pFolderBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pFolderBrush)
    if(pBorderPen)
        DllCall("gdiplus\GdipDeletePen", "Ptr", pBorderPen)
    if(pCardBrush)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", pCardBrush)
    return
}

desktopIcons_saveGdipBitmapPng(pSrcBmp, capW, capH, outPath){
    if(!pSrcBmp)
        return false
    pSaveBmp:=pSrcBmp
    if(capW > 1920)
    {
        outW:=1920
        outH:=Round(capH * 1920 / capW)
        pScaled:=0
        if(DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", outW, "Int", outH, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", pScaled) = 0 && pScaled)
        {
            pScaleG:=0
            if(DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pScaled, "Ptr*", pScaleG) = 0 && pScaleG)
            {
                DllCall("gdiplus\GdipSetInterpolationMode", "Ptr", pScaleG, "Int", 7)
                DllCall("gdiplus\GdipDrawImageRectI", "Ptr", pScaleG, "Ptr", pSrcBmp, "Int", 0, "Int", 0, "Int", outW, "Int", outH)
                DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pScaleG)
                pSaveBmp:=pScaled
            }
            else
                DllCall("gdiplus\GdipDisposeImage", "Ptr", pScaled)
        }
    }

    VarSetCapacity(pngClsid, 16, 0)
    DllCall("ole32\CLSIDFromString", "WStr", "{557CF406-1A04-11D3-9A73-0000F81EF32E}", "Ptr", &pngClsid)
    savedOk:=(DllCall("gdiplus\GdipSaveImageToFile", "Ptr", pSaveBmp, "WStr", outPath, "Ptr", &pngClsid, "Ptr", 0) = 0)
    if(pSaveBmp != pSrcBmp)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pSaveBmp)
    return savedOk
}

desktopIcons_renderSimPreview(displayKey, slot, items){
    global desktopIconsPreviewDir
    if(!FileExist(desktopIconsPreviewDir))
        FileCreateDir, %desktopIconsPreviewDir%

    monitors:=desktopIcons_parseMonitorsFromKey(displayKey)
    minX:=monitors[1].l
    minY:=monitors[1].t
    maxX:=monitors[1].l + monitors[1].w
    maxY:=monitors[1].t + monitors[1].h
    for idx, mon in monitors
    {
        if(mon.l < minX)
            minX:=mon.l
        if(mon.t < minY)
            minY:=mon.t
        if(mon.l + mon.w > maxX)
            maxX:=mon.l + mon.w
        if(mon.t + mon.h > maxY)
            maxY:=mon.t + mon.h
    }
    ; 兜底：若有旧版逻辑分辨率下保存的物理像素图标超出边界，自动按图标外包框扩展画布
    for idx, it in items
    {
        if(it.x < minX)
            minX:=it.x
        if(it.y < minY)
            minY:=it.y
        if(it.x + 160 > maxX)
            maxX:=it.x + 160
        if(it.y + 180 > maxY)
            maxY:=it.y + 180
    }
    capW:=maxX - minX
    capH:=maxY - minY
    ; 若是单屏但因旧版逻辑分辨率扩展过画布，顺便把画布尺寸同步到第一台显示器矩形以便壁纸铺满
    if(monitors.Length() = 1 && (capW > monitors[1].w || capH > monitors[1].h))
    {
        monitors[1].l:=minX
        monitors[1].t:=minY
        monitors[1].w:=capW
        monitors[1].h:=capH
    }
    if(capW <= 0 || capH <= 0)
    {
        capW:=A_ScreenWidth
        capH:=A_ScreenHeight
        minX:=0
        minY:=0
    }

    hGdiplus:=DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
    if(!hGdiplus)
        return false
    VarSetCapacity(si, A_PtrSize = 8 ? 24 : 16, 0)
    NumPut(1, si, 0, "UInt")
    pToken:=0
    if(DllCall("gdiplus\GdiplusStartup", "Ptr*", pToken, "Ptr", &si, "Ptr", 0) != 0 || !pToken)
    {
        DllCall("FreeLibrary", "Ptr", hGdiplus)
        return false
    }

    savedOk:=false
    pSrcBmp:=0
    DllCall("gdiplus\GdipCreateBitmapFromScan0", "Int", capW, "Int", capH, "Int", 0, "Int", 0x26200A, "Ptr", 0, "Ptr*", pSrcBmp)
    if(pSrcBmp)
    {
        pG:=0
        if(DllCall("gdiplus\GdipGetImageGraphicsContext", "Ptr", pSrcBmp, "Ptr*", pG) = 0 && pG)
        {
            DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", pG, "Int", 4)
            DllCall("gdiplus\GdipSetTextRenderingHint", "Ptr", pG, "Int", 5)
            desktopIcons_drawSimulatedPreview(pG, minX, minY, capW, capH, monitors, items)
            DllCall("gdiplus\GdipDeleteGraphics", "Ptr", pG)
        }
        outPath:=desktopIcons_getPreviewPath(displayKey, slot, "sim")
        savedOk:=desktopIcons_saveGdipBitmapPng(pSrcBmp, capW, capH, outPath)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pSrcBmp)
    }

    DllCall("gdiplus\GdiplusShutdown", "Ptr", pToken)
    DllCall("FreeLibrary", "Ptr", hGdiplus)
    return savedOk
}

desktopIcons_captureRealScreenshot(displayKey, slot, items){
    global desktopIconsPreviewDir
    if(!FileExist(desktopIconsPreviewDir))
        FileCreateDir, %desktopIconsPreviewDir%

    hLV:=desktopIcons_findListView()
    if(!hLV)
        return false
    hDefView:=DllCall("GetParent", "Ptr", hLV, "Ptr")
    hHost:=hDefView ? DllCall("GetParent", "Ptr", hDefView, "Ptr") : 0

    oldDpiCtx:=desktopIcons_enterPhysicalDpi()
    VarSetCapacity(rc, 16, 0)
    if(hDefView && DllCall("GetWindowRect", "Ptr", hDefView, "Ptr", &rc))
    {
        capW:=NumGet(rc, 8, "Int") - NumGet(rc, 0, "Int")
        capH:=NumGet(rc, 12, "Int") - NumGet(rc, 4, "Int")
    }
    else
    {
        SysGet, capW, 78
        SysGet, capH, 79
    }
    if(capW <= 0 || capH <= 0)
    {
        capW:=A_ScreenWidth
        capH:=A_ScreenHeight
    }

    hGdiplus:=DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
    if(!hGdiplus)
    {
        desktopIcons_leavePhysicalDpi(oldDpiCtx)
        return false
    }
    VarSetCapacity(si, A_PtrSize = 8 ? 24 : 16, 0)
    NumPut(1, si, 0, "UInt")
    pToken:=0
    if(DllCall("gdiplus\GdiplusStartup", "Ptr*", pToken, "Ptr", &si, "Ptr", 0) != 0 || !pToken)
    {
        DllCall("FreeLibrary", "Ptr", hGdiplus)
        desktopIcons_leavePhysicalDpi(oldDpiCtx)
        return false
    }

    hdcScreen:=DllCall("GetDC", "Ptr", 0, "Ptr")
    hdcMem:=DllCall("CreateCompatibleDC", "Ptr", hdcScreen, "Ptr")
    VarSetCapacity(bi, 40, 0)
    NumPut(40, bi, 0, "UInt")
    NumPut(capW, bi, 4, "Int")
    NumPut(-capH, bi, 8, "Int")
    NumPut(1, bi, 12, "UShort")
    NumPut(32, bi, 14, "UShort")
    pBits:=0
    hBmp:=DllCall("CreateDIBSection", "Ptr", hdcMem, "Ptr", &bi, "UInt", 0, "Ptr*", pBits, "Ptr", 0, "UInt", 0, "Ptr")
    if(!hBmp)
    {
        DllCall("DeleteDC", "Ptr", hdcMem)
        DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
        DllCall("gdiplus\GdiplusShutdown", "Ptr", pToken)
        DllCall("FreeLibrary", "Ptr", hGdiplus)
        desktopIcons_leavePhysicalDpi(oldDpiCtx)
        return false
    }
    oldBmp:=DllCall("SelectObject", "Ptr", hdcMem, "Ptr", hBmp, "Ptr")

    captured:=false
    if(hHost)
    {
        DllCall("PrintWindow", "Ptr", hHost, "Ptr", hdcMem, "UInt", 2)
        captured:=desktopIcons_hasNonBlackIconPixels(pBits, capW, capH, items)
    }
    if(!captured && hDefView)
    {
        DllCall("PrintWindow", "Ptr", hDefView, "Ptr", hdcMem, "UInt", 2)
        captured:=desktopIcons_hasNonBlackIconPixels(pBits, capW, capH, items)
    }
    desktopIcons_leavePhysicalDpi(oldDpiCtx)

    savedOk:=false
    if(captured)
    {
        pSrcBmp:=0
        DllCall("gdiplus\GdipCreateBitmapFromHBITMAP", "Ptr", hBmp, "Ptr", 0, "Ptr*", pSrcBmp)
        if(pSrcBmp)
        {
            outPath:=desktopIcons_getPreviewPath(displayKey, slot, "real")
            savedOk:=desktopIcons_saveGdipBitmapPng(pSrcBmp, capW, capH, outPath)
            DllCall("gdiplus\GdipDisposeImage", "Ptr", pSrcBmp)
        }
    }

    DllCall("SelectObject", "Ptr", hdcMem, "Ptr", oldBmp)
    DllCall("DeleteObject", "Ptr", hBmp)
    DllCall("DeleteDC", "Ptr", hdcMem)
    DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdcScreen)
    DllCall("gdiplus\GdiplusShutdown", "Ptr", pToken)
    DllCall("FreeLibrary", "Ptr", hGdiplus)
    return savedOk
}

desktopIcons_capturePreview(displayKey, slot, items){
    ; 优先抓取真实桌面截图；仅在抓取失败时回退生成模拟示意图作为兜底
    realOk:=desktopIcons_captureRealScreenshot(displayKey, slot, items)
    if(realOk)
    {
        simPath:=desktopIcons_getPreviewPath(displayKey, slot, "sim")
        if(FileExist(simPath))
            FileDelete, %simPath%
        return true
    }
    realPath:=desktopIcons_getPreviewPath(displayKey, slot, "real")
    if(FileExist(realPath))
        FileDelete, %realPath%
    return desktopIcons_renderSimPreview(displayKey, slot, items)
}

desktopIcons_ensurePreview(displayKey, slot, preferMode:="real"){
    if(!desktopIcons_hasSavedSlot(displayKey, slot))
        return ""
    if(preferMode = "real")
    {
        realPath:=desktopIcons_getPreviewPath(displayKey, slot, "real")
        if(FileExist(realPath))
            return realPath
    }
    simPath:=desktopIcons_getPreviewPath(displayKey, slot, "sim")
    if(!FileExist(simPath))
    {
        items:=desktopIcons_getSlotItems(displayKey, slot)
        desktopIcons_renderSimPreview(displayKey, slot, items)
    }
    return FileExist(simPath) ? simPath : ""
}

desktopIcons_getImageSize(imgPath, byref outW, byref outH){
    outW:=0
    outH:=0
    if(!FileExist(imgPath))
        return false
    hGdiplus:=DllCall("LoadLibrary", "Str", "gdiplus", "Ptr")
    if(!hGdiplus)
        return false
    VarSetCapacity(si, A_PtrSize = 8 ? 24 : 16, 0)
    NumPut(1, si, 0, "UInt")
    pToken:=0
    if(DllCall("gdiplus\GdiplusStartup", "Ptr*", pToken, "Ptr", &si, "Ptr", 0) != 0 || !pToken)
    {
        DllCall("FreeLibrary", "Ptr", hGdiplus)
        return false
    }
    pImg:=0
    ok:=false
    if(DllCall("gdiplus\GdipLoadImageFromFile", "WStr", imgPath, "Ptr*", pImg) = 0 && pImg)
    {
        DllCall("gdiplus\GdipGetImageWidth", "Ptr", pImg, "UInt*", outW)
        DllCall("gdiplus\GdipGetImageHeight", "Ptr", pImg, "UInt*", outH)
        DllCall("gdiplus\GdipDisposeImage", "Ptr", pImg)
        ok:=(outW > 0 && outH > 0)
    }
    DllCall("gdiplus\GdiplusShutdown", "Ptr", pToken)
    DllCall("FreeLibrary", "Ptr", hGdiplus)
    return ok
}

desktopIcons_previewApplyZoom(newZoom, resetCenter:=false){
    global desktopPreviewHwnd, desktopPreviewViewHwnd, desktopPreviewImgPath
    global desktopPreviewImgW, desktopPreviewImgH, desktopPreviewViewW, desktopPreviewViewH
    global desktopPreviewZoom, desktopPreviewOffX, desktopPreviewOffY

    if(!desktopPreviewHwnd || !desktopPreviewViewHwnd || !FileExist(desktopPreviewImgPath))
        return

    if(newZoom < 0.25)
        newZoom:=0.25
    if(newZoom > 3.0)
        newZoom:=3.0

    oldZoom:=desktopPreviewZoom > 0 ? desktopPreviewZoom : 1.0
    if(!resetCenter && oldZoom > 0)
    {
        centerImgX:=(desktopPreviewViewW / 2 - desktopPreviewOffX) / oldZoom
        centerImgY:=(desktopPreviewViewH / 2 - desktopPreviewOffY) / oldZoom
        desktopPreviewOffX:=Round(desktopPreviewViewW / 2 - centerImgX * newZoom)
        desktopPreviewOffY:=Round(desktopPreviewViewH / 2 - centerImgY * newZoom)
    }

    desktopPreviewZoom:=newZoom
    drawW:=Round(desktopPreviewImgW * desktopPreviewZoom)
    drawH:=Round(desktopPreviewImgH * desktopPreviewZoom)
    if(drawW < 16)
        drawW:=16
    if(drawH < 16)
        drawH:=16

    if(resetCenter || drawW <= desktopPreviewViewW)
        desktopPreviewOffX:=Round((desktopPreviewViewW - drawW) / 2)
    else
    {
        if(desktopPreviewOffX > 0)
            desktopPreviewOffX:=0
        if(desktopPreviewOffX < desktopPreviewViewW - drawW)
            desktopPreviewOffX:=desktopPreviewViewW - drawW
    }

    if(resetCenter || drawH <= desktopPreviewViewH)
        desktopPreviewOffY:=Round((desktopPreviewViewH - drawH) / 2)
    else
    {
        if(desktopPreviewOffY > 0)
            desktopPreviewOffY:=0
        if(desktopPreviewOffY < desktopPreviewViewH - drawH)
            desktopPreviewOffY:=desktopPreviewViewH - drawH
    }

    oldDpiCtx:=desktopIcons_enterPhysicalDpi()
    GuiControl, DesktopPreviewView:, DesktopPreviewPic, *w%drawW% *h%drawH% %desktopPreviewImgPath%
    GuiControl, DesktopPreviewView:MoveDraw, DesktopPreviewPic, x%desktopPreviewOffX% y%desktopPreviewOffY% w%drawW% h%drawH%
    GuiControl, DesktopPreviewGui:, DesktopPreviewZoomLabel, % Round(desktopPreviewZoom * 100) . "%"
    desktopIcons_leavePhysicalDpi(oldDpiCtx)
    return
}

desktopIcons_onPreviewWheel(wParam, lParam, msg, hwnd){
    global desktopPreviewHwnd, desktopPreviewViewHwnd, desktopPreviewPicHwnd, desktopPreviewZoom
    if(!desktopPreviewHwnd || !DllCall("IsWindowVisible", "Ptr", desktopPreviewHwnd))
        return
    if(hwnd != desktopPreviewHwnd && hwnd != desktopPreviewViewHwnd && hwnd != desktopPreviewPicHwnd)
        return
    delta:=(wParam >> 16) & 0xFFFF
    if(delta >= 0x8000)
        delta-=0x10000
    factor:=delta > 0 ? 1.2 : (1 / 1.2)
    desktopIcons_previewApplyZoom(desktopPreviewZoom * factor, false)
    return 0
}

desktopIcons_onPreviewLButtonDown(wParam, lParam, msg, hwnd){
    global desktopPreviewHwnd, desktopPreviewViewHwnd, desktopPreviewPicHwnd
    global desktopPreviewImgW, desktopPreviewImgH, desktopPreviewViewW, desktopPreviewViewH
    global desktopPreviewZoom, desktopPreviewOffX, desktopPreviewOffY

    if(!desktopPreviewHwnd || !desktopPreviewViewHwnd)
        return
    if(hwnd != desktopPreviewViewHwnd && hwnd != desktopPreviewPicHwnd)
        return

    drawW:=Round(desktopPreviewImgW * desktopPreviewZoom)
    drawH:=Round(desktopPreviewImgH * desktopPreviewZoom)
    if(drawW <= desktopPreviewViewW && drawH <= desktopPreviewViewH)
        return

    oldDpiCtx:=desktopIcons_enterPhysicalDpi()
    CoordMode, Mouse, Screen
    MouseGetPos, startX, startY
    origOffX:=desktopPreviewOffX
    origOffY:=desktopPreviewOffY

    while(GetKeyState("LButton", "P"))
    {
        MouseGetPos, curX, curY
        newOffX:=origOffX + (curX - startX)
        newOffY:=origOffY + (curY - startY)

        if(drawW <= desktopPreviewViewW)
            newOffX:=Round((desktopPreviewViewW - drawW) / 2)
        else
        {
            if(newOffX > 0)
                newOffX:=0
            if(newOffX < desktopPreviewViewW - drawW)
                newOffX:=desktopPreviewViewW - drawW
        }

        if(drawH <= desktopPreviewViewH)
            newOffY:=Round((desktopPreviewViewH - drawH) / 2)
        else
        {
            if(newOffY > 0)
                newOffY:=0
            if(newOffY < desktopPreviewViewH - drawH)
                newOffY:=desktopPreviewViewH - drawH
        }

        if(newOffX != desktopPreviewOffX || newOffY != desktopPreviewOffY)
        {
            desktopPreviewOffX:=newOffX
            desktopPreviewOffY:=newOffY
            GuiControl, DesktopPreviewView:Move, DesktopPreviewPic, x%desktopPreviewOffX% y%desktopPreviewOffY%
        }
        Sleep, 12
    }
    desktopIcons_leavePhysicalDpi(oldDpiCtx)
    return 0
}

desktopIcons_createToolbarFont(pxHeight, weight:=400){
    return DllCall("gdi32\CreateFontW"
        , "Int", -Abs(pxHeight)
        , "Int", 0
        , "Int", 0
        , "Int", 0
        , "Int", weight
        , "UInt", 0
        , "UInt", 0
        , "UInt", 0
        , "UInt", 1
        , "UInt", 0
        , "UInt", 0
        , "UInt", 5
        , "UInt", 0
        , "WStr", "Microsoft YaHei UI"
        , "Ptr")
}

desktopIcons_destroyPreviewFonts(){
    global desktopPreviewFontReg, desktopPreviewFontBold
    if(desktopPreviewFontReg)
    {
        DllCall("DeleteObject", "Ptr", desktopPreviewFontReg)
        desktopPreviewFontReg:=0
    }
    if(desktopPreviewFontBold)
    {
        DllCall("DeleteObject", "Ptr", desktopPreviewFontBold)
        desktopPreviewFontBold:=0
    }
    return
}

desktopIcons_showZoomPreview(displayKey, displayLabel, slot){
    global desktopPreviewHwnd, desktopPreviewViewHwnd, desktopPreviewPicHwnd
    global desktopPreviewImgPath, desktopPreviewImgW, desktopPreviewImgH
    global desktopPreviewViewW, desktopPreviewViewH
    global desktopPreviewZoom, desktopPreviewFitZoom, desktopPreviewOffX, desktopPreviewOffY
    global DesktopPreviewZoomLabel, DesktopPreviewPic
    global desktopPreviewToolbarH, desktopPreviewFontReg, desktopPreviewFontBold

    imgPath:=desktopIcons_ensurePreview(displayKey, slot, "real")
    if(imgPath = "")
        return false

    meta:=desktopIcons_getSlotMeta(displayKey, slot)
    desktopIcons_getImageSize(imgPath, imgW, imgH)
    if(imgW <= 0 || imgH <= 0)
    {
        imgW:=1920
        imgH:=1080
    }

    ; 用 Per-Monitor DPI v2 创建缩放预览窗，让图片 1:1 物理像素锐利显示
    oldDpiCtx:=desktopIcons_enterPhysicalDpi()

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

    Gui, DesktopPreviewView:Destroy
    Gui, DesktopPreviewGui:Destroy
    desktopIcons_destroyPreviewFonts()
    desktopPreviewHwnd:=0
    desktopPreviewViewHwnd:=0
    desktopPreviewPicHwnd:=0

    ; 先建窗口再查真实 DPI，直接用 CreateFontW 指定精确像素字高（绕开 AHK v1 的 DPI 字号缓存）
    Gui, DesktopPreviewGui:New, +AlwaysOnTop +Resize -DPIScale +HwnddesktopPreviewHwnd +LabelDesktopPreviewGui
    Gui, DesktopPreviewGui:Margin, 0, 0
    Gui, DesktopPreviewGui:Color, 20242B

    winDpi:=DllCall("user32\GetDpiForWindow", "Ptr", desktopPreviewHwnd, "UInt")
    if(winDpi < 96)
        winDpi:=96
    uiScale:=winDpi / 96.0
    fontPx:=Round(14 * uiScale)
    toolbarH:=Round(44 * uiScale)
    desktopPreviewToolbarH:=toolbarH

    winW:=Round((areaRight - areaLeft) * 0.80)
    winH:=Round((areaBottom - areaTop) * 0.80)
    if(winW < Round(760 * uiScale))
        winW:=Round(760 * uiScale)
    if(winH < Round(460 * uiScale))
        winH:=Round(460 * uiScale)

    viewW:=winW
    viewH:=winH - toolbarH
    scaleW:=(viewW - 24) / imgW
    scaleH:=(viewH - 24) / imgH
    fitZoom:=scaleW < scaleH ? scaleW : scaleH
    if(fitZoom > 1.0)
        fitZoom:=1.0
    if(fitZoom < 0.25)
        fitZoom:=0.25

    desktopPreviewImgPath:=imgPath
    desktopPreviewImgW:=imgW
    desktopPreviewImgH:=imgH
    desktopPreviewViewW:=viewW
    desktopPreviewViewH:=viewH
    desktopPreviewFitZoom:=fitZoom
    desktopPreviewZoom:=fitZoom
    desktopPreviewOffX:=0
    desktopPreviewOffY:=0

    chinese:=isLangChinese()
    winTitle:=chinese
        ? ("桌面布局预览 - " . meta.name . "（" . displayLabel . " · " . meta.count . " 个图标）")
        : ("Desktop Layout Preview - " . meta.name . " (" . displayLabel . " · " . meta.count . " icons)")
    zoomOutLbl:=chinese ? "缩小 (-)" : "Zoom -"
    zoomInLbl:=chinese ? "放大 (+)" : "Zoom +"
    fitLbl:=chinese ? "适应窗口" : "Fit"
    origLbl:="1:1"
    hintLbl:=chinese ? "滚轮缩放 · 左键拖拽平移 · Esc 关闭" : "Wheel to zoom · Drag to pan · Esc to close"

    btnY:=Round(8 * uiScale)
    btnH:=Round(28 * uiScale)
    txtY:=Round(8 * uiScale)
    txtH:=Round(28 * uiScale)
    x1:=Round(10 * uiScale), w1:=Round(86 * uiScale)
    x2:=x1 + w1 + Round(6 * uiScale), w2:=Round(66 * uiScale)
    x3:=x2 + w2 + Round(6 * uiScale), w3:=Round(86 * uiScale)
    x4:=x3 + w3 + Round(8 * uiScale), w4:=Round(96 * uiScale)
    x5:=x4 + w4 + Round(6 * uiScale), w5:=Round(56 * uiScale)
    x6:=x5 + w5 + Round(14 * uiScale), w6:=Round(460 * uiScale)

    Gui, DesktopPreviewGui:Font, s9 w400 c20242B, Microsoft YaHei UI
    Gui, DesktopPreviewGui:Add, Button, x%x1% y%btnY% w%w1% h%btnH% +HwndhBtnOut gDesktopPreviewZoomOut, %zoomOutLbl%
    Gui, DesktopPreviewGui:Font, s9 w600 cFFFFFF, Microsoft YaHei UI
    Gui, DesktopPreviewGui:Add, Text, x%x2% y%txtY% w%w2% h%txtH% Center +0x200 +HwndhTxtZoom vDesktopPreviewZoomLabel, 100`%
    Gui, DesktopPreviewGui:Font, s9 w400 c20242B, Microsoft YaHei UI
    Gui, DesktopPreviewGui:Add, Button, x%x3% y%btnY% w%w3% h%btnH% +HwndhBtnIn gDesktopPreviewZoomIn, %zoomInLbl%
    Gui, DesktopPreviewGui:Add, Button, x%x4% y%btnY% w%w4% h%btnH% +HwndhBtnFit gDesktopPreviewZoomFit, %fitLbl%
    Gui, DesktopPreviewGui:Add, Button, x%x5% y%btnY% w%w5% h%btnH% +HwndhBtn100 gDesktopPreviewZoom100, %origLbl%
    Gui, DesktopPreviewGui:Font, s9 w400 c9AA5B4, Microsoft YaHei UI
    Gui, DesktopPreviewGui:Add, Text, x%x6% y%txtY% w%w6% h%txtH% +0x200 +HwndhTxtHint BackgroundTrans, %hintLbl%

    desktopPreviewFontReg:=desktopIcons_createToolbarFont(fontPx, 400)
    desktopPreviewFontBold:=desktopIcons_createToolbarFont(fontPx, 600)
    if(desktopPreviewFontReg)
    {
        for idx, hCtrl in [hBtnOut, hBtnIn, hBtnFit, hBtn100, hTxtHint]
            DllCall("SendMessage", "Ptr", hCtrl, "UInt", 0x30, "Ptr", desktopPreviewFontReg, "Ptr", 1)
    }
    if(desktopPreviewFontBold)
        DllCall("SendMessage", "Ptr", hTxtZoom, "UInt", 0x30, "Ptr", desktopPreviewFontBold, "Ptr", 1)

    Gui, DesktopPreviewView:New, +Parent%desktopPreviewHwnd% -Caption +0x40000000 -DPIScale +HwnddesktopPreviewViewHwnd
    Gui, DesktopPreviewView:Margin, 0, 0
    Gui, DesktopPreviewView:Color, 11161F
    Gui, DesktopPreviewView:Add, Picture, x0 y0 w100 h100 vDesktopPreviewPic +HwnddesktopPreviewPicHwnd

    posX:=areaLeft + Round((areaRight - areaLeft - winW) / 2)
    posY:=areaTop + Round((areaBottom - areaTop - winH) / 2)
    Gui, DesktopPreviewGui:Show, x%posX% y%posY% w%winW% h%winH%, %winTitle%
    Gui, DesktopPreviewView:Show, x0 y%toolbarH% w%viewW% h%viewH% NA
    desktopIcons_leavePhysicalDpi(oldDpiCtx)

    desktopIcons_previewApplyZoom(fitZoom, true)
    return true
}

DesktopPreviewZoomIn:
desktopIcons_previewApplyZoom(desktopPreviewZoom * 1.25, false)
return

DesktopPreviewZoomOut:
desktopIcons_previewApplyZoom(desktopPreviewZoom / 1.25, false)
return

DesktopPreviewZoomFit:
scaleW:=(desktopPreviewViewW - 24) / (desktopPreviewImgW > 0 ? desktopPreviewImgW : 1)
scaleH:=(desktopPreviewViewH - 24) / (desktopPreviewImgH > 0 ? desktopPreviewImgH : 1)
fitZ:=scaleW < scaleH ? scaleW : scaleH
if(fitZ > 1.0)
    fitZ:=1.0
desktopIcons_previewApplyZoom(fitZ, true)
return

DesktopPreviewZoom100:
desktopIcons_previewApplyZoom(1.0, false)
return

DesktopPreviewGuiSize:
if(A_EventInfo = 1 || !desktopPreviewViewHwnd)
    return
oldSizeDpi:=desktopIcons_enterPhysicalDpi()
tbH:=desktopPreviewToolbarH > 0 ? desktopPreviewToolbarH : 40
desktopPreviewViewW:=A_GuiWidth
desktopPreviewViewH:=A_GuiHeight - tbH
if(desktopPreviewViewH < 60)
    desktopPreviewViewH:=60
Gui, DesktopPreviewView:Show, x0 y%tbH% w%desktopPreviewViewW% h%desktopPreviewViewH% NA
desktopIcons_leavePhysicalDpi(oldSizeDpi)
desktopIcons_previewApplyZoom(desktopPreviewZoom, false)
return

DesktopPreviewGuiClose:
DesktopPreviewGuiEscape:
Gui, DesktopPreviewView:Destroy
Gui, DesktopPreviewGui:Destroy
desktopIcons_destroyPreviewFonts()
desktopPreviewHwnd:=0
desktopPreviewViewHwnd:=0
desktopPreviewPicHwnd:=0
return

; ---------------- 保存 / 恢复 / 切换 ----------------

desktopIcons_save(slot:=0, showToast:=true, customName:=""){
    global desktopIconsDataFile, desktopIconsLastDisplayKey

    if(!desktopIcons_readAll(items))
    {
        if(showToast)
        {
            if(isLangChinese())
                desktopIcons_osdShow("保存失败：无法读取桌面图标", "请确认资源管理器桌面正常", "warn")
            else
                desktopIcons_osdShow("Save failed: desktop not found", "Could not access Explorer desktop ListView", "warn")
        }
        return false
    }

    desktopIcons_getDisplayInfo(displayKey, displayLabel)
    desktopIconsLastDisplayKey:=displayKey
    targetSlot:=(slot + 0 >= 1) ? desktopIcons_normalizeSlot(slot) : desktopIcons_getActiveSlot(displayKey)

    oldMeta:=desktopIcons_getSlotMeta(displayKey, targetSlot)
    slotName:=Trim(customName) != "" ? Trim(customName) : oldMeta.name

    desktopIcons_ensureDataFile()
    profSec:=desktopIcons_profileSection(displayKey)
    IniWrite, %displayLabel%, %desktopIconsDataFile%, %profSec%, label
    curActive:=desktopIcons_getActiveSlot(displayKey)
    ; 仅当原默认槽位为空时才自动将其设为默认，避免保存布局 2/3 时抢走用户指定的默认标记
    if(!desktopIcons_hasSavedSlot(displayKey, curActive))
        IniWrite, %targetSlot%, %desktopIconsDataFile%, %profSec%, activeSlot

    slotSec:=desktopIcons_slotSection(displayKey, targetSlot)
    IniDelete, %desktopIconsDataFile%, %slotSec%

    FormatTime, nowStr, , yyyy-MM-dd HH:mm:ss
    count:=items.Length()
    IniWrite, %slotName%, %desktopIconsDataFile%, %slotSec%, name
    IniWrite, %nowStr%, %desktopIconsDataFile%, %slotSec%, savedAt
    IniWrite, %count%, %desktopIconsDataFile%, %slotSec%, count

    Loop, %count%
    {
        item:=items[A_Index]
        item.kind:=desktopIcons_classifyIcon(item.name)
        IniWrite, % item.name, %desktopIconsDataFile%, %slotSec%, item%A_Index%_name
        IniWrite, % item.x, %desktopIconsDataFile%, %slotSec%, item%A_Index%_x
        IniWrite, % item.y, %desktopIconsDataFile%, %slotSec%, item%A_Index%_y
        IniWrite, % item.kind, %desktopIconsDataFile%, %slotSec%, item%A_Index%_kind
    }

    desktopIcons_capturePreview(displayKey, targetSlot, items)

    if(showToast)
    {
        if(isLangChinese())
            desktopIcons_osdShow("已保存「" . slotName . "」（" . count . " 个图标）", displayLabel . " · " . nowStr, "ok")
        else
            desktopIcons_osdShow("Saved """ . slotName . """ (" . count . " icons)", displayLabel . " · " . nowStr, "ok")
    }
    return true
}

desktopIcons_restore(slot:=0, showToast:=true, isAuto:=false){
    global desktopIconsLastDisplayKey

    desktopIcons_getDisplayInfo(displayKey, displayLabel)
    desktopIconsLastDisplayKey:=displayKey
    targetSlot:=(slot + 0 >= 1) ? desktopIcons_normalizeSlot(slot) : desktopIcons_getActiveSlot(displayKey)

    if(!desktopIcons_hasSavedSlot(displayKey, targetSlot))
    {
        if(showToast)
        {
            slotTitle:=desktopIcons_defaultSlotName(targetSlot)
            if(isLangChinese())
                desktopIcons_osdShow("未找到「" . slotTitle . "」的已保存布局", displayLabel . " · 按 Caps+Alt+F9 保存当前桌面", "warn")
            else
                desktopIcons_osdShow("No saved layout in " . slotTitle, displayLabel . " · Press Caps+Alt+F9 to save", "warn")
        }
        return false
    }

    hLV:=desktopIcons_findListView()
    if(!hLV)
    {
        if(showToast)
        {
            if(isLangChinese())
                desktopIcons_osdShow("恢复失败：无法定位桌面", "请确认资源管理器桌面正常", "warn")
            else
                desktopIcons_osdShow("Restore failed: desktop not found", "Could not access Explorer desktop ListView", "warn")
        }
        return false
    }

    if(desktopIcons_isAutoArrangeOn(hLV))
    {
        if(showToast)
        {
            if(isLangChinese())
                desktopIcons_osdShow("无法恢复：桌面开启了「自动排列图标」", "请桌面右键 → 查看 → 取消勾选「自动排列图标」", "warn")
            else
                desktopIcons_osdShow("Cannot restore: Auto Arrange is on", "Desktop right-click -> View -> uncheck Auto arrange icons", "warn")
        }
        return false
    }

    meta:=desktopIcons_getSlotMeta(displayKey, targetSlot)
    savedItems:=desktopIcons_getSlotItems(displayKey, targetSlot)
    savedMap:={}
    for idx, it in savedItems
    {
        if(!IsObject(savedMap[it.name]))
            savedMap[it.name]:=[]
        savedMap[it.name].Push({x: it.x, y: it.y})
    }

    ; LVM_GETITEMCOUNT = 0x1004
    curCount:=DllCall("SendMessage", "Ptr", hLV, "UInt", 0x1004, "UPtr", 0, "Ptr", 0, "Int")
    if(curCount <= 0)
        return true

    if(!desktopIcons_openExplorerMem(hLV, hProc, pRemoteMem))
        return false

    restored:=0
    VarSetCapacity(ptBuf, 8, 0)
    DllCall("SendMessage", "Ptr", hLV, "UInt", 0x000B, "UPtr", 0, "Ptr", 0) ; WM_SETREDRAW = 0

    Loop, %curCount%
    {
        idx:=A_Index - 1
        name:=desktopIcons_readItemName(hLV, hProc, pRemoteMem, idx)
        if(name = "" || !IsObject(savedMap[name]) || savedMap[name].Length() = 0)
            continue
        pos:=savedMap[name].RemoveAt(1)
        NumPut(pos.x, ptBuf, 0, "Int")
        NumPut(pos.y, ptBuf, 4, "Int")
        if(!DllCall("WriteProcessMemory", "Ptr", hProc, "Ptr", pRemoteMem, "Ptr", &ptBuf, "UPtr", 8, "Ptr", 0))
            continue
        ; LVM_SETITEMPOSITION32 = 0x1031（支持 32 位有符号多屏负坐标）
        DllCall("SendMessage", "Ptr", hLV, "UInt", 0x1031, "UPtr", idx, "Ptr", pRemoteMem)
        restored++
    }

    DllCall("SendMessage", "Ptr", hLV, "UInt", 0x000B, "UPtr", 1, "Ptr", 0) ; WM_SETREDRAW = 1
    DllCall("InvalidateRect", "Ptr", hLV, "Ptr", 0, "Int", 1)
    desktopIcons_closeExplorerMem(hProc, pRemoteMem)

    desktopIcons_setActiveSlot(displayKey, targetSlot)

    ; 收集已保存但当前桌面已不存在（被删除/移走/重命名）的图标
    missingNames:=[]
    for idx, it in savedItems
    {
        if(IsObject(savedMap[it.name]) && savedMap[it.name].Length() > 0)
        {
            missingNames.Push(it.name)
            savedMap[it.name].RemoveAt(1)
        }
    }

    if(showToast)
    {
        if(isLangChinese())
        {
            prefix:=isAuto ? "已自动恢复「" : "已恢复「"
            extra:=missingNames.Length() > 0 ? ("，缺失 " . missingNames.Length() . " 个") : ""
            desktopIcons_osdShow(prefix . meta.name . "」（" . restored . " 个图标" . extra . "）", displayLabel, missingNames.Length() > 0 ? "warn" : "ok")
        }
        else
        {
            prefix:=isAuto ? "Auto-restored """ : "Restored """
            extra:=missingNames.Length() > 0 ? (", " . missingNames.Length() . " missing") : ""
            desktopIcons_osdShow(prefix . meta.name . """ (" . restored . " icons" . extra . ")", displayLabel, missingNames.Length() > 0 ? "warn" : "ok")
        }
    }

    if(showToast && missingNames.Length() > 0)
        desktopIcons_promptUpdateOnMissing(targetSlot, meta.name, missingNames)
    return true
}

desktopIcons_promptUpdateOnMissing(slot, slotName, missingNames){
    global desktopIconsPromptOpen
    if(desktopIconsPromptOpen)
        return
    desktopIconsPromptOpen:=true

    maxPreview:=8
    preview:=""
    total:=missingNames.Length()
    Loop, % (total > maxPreview ? maxPreview : total)
        preview.="  · " . missingNames[A_Index] . "`n"
    if(total > maxPreview)
        preview.=isLangChinese() ? ("  … 等共 " . total . " 个`n") : ("  ... and " . (total - maxPreview) . " more (" . total . " total)`n")

    if(isLangChinese())
    {
        title:="CapsLock+ 桌面图标布局"
        msg:="布局「" . slotName . "」中有 " . total . " 个项目在当前桌面已不存在：`n`n"
            . preview . "`n是否用当前桌面更新保存「" . slotName . "」？`n（保留已归位图标，移除缺失项目）"
    }
    else
    {
        title:="CapsLock+ Desktop Icon Layout"
        msg:=total . " item(s) in """ . slotName . """ no longer exist on the desktop:`n`n"
            . preview . "`nUpdate """ . slotName . """ with the current desktop layout?"
    }

    ; 0x40024 = MB_YESNO(0x4) | MB_ICONQUESTION(0x20) | MB_TOPMOST(0x40000)
    MsgBox, 0x40024, %title%, %msg%
    IfMsgBox, Yes
    {
        desktopIcons_save(slot, true, slotName)
    }
    desktopIconsPromptOpen:=false
    return
}

desktopIcons_cycle(showToast:=true){
    global desktopIconsMaxSlots

    desktopIcons_getDisplayInfo(displayKey, displayLabel)
    curSlot:=desktopIcons_getActiveSlot(displayKey)

    savedSlots:=[]
    Loop, %desktopIconsMaxSlots%
    {
        if(desktopIcons_hasSavedSlot(displayKey, A_Index))
            savedSlots.Push(A_Index)
    }

    if(savedSlots.Length() = 0)
    {
        if(showToast)
        {
            if(isLangChinese())
                desktopIcons_osdShow("当前分辨率尚未保存任何布局", displayLabel . " · 按 Caps+Alt+F9 保存布局", "warn")
            else
                desktopIcons_osdShow("No saved layouts for this display", displayLabel . " · Press Caps+Alt+F9 to save", "warn")
        }
        return false
    }

    nextSlot:=savedSlots[1]
    for idx, s in savedSlots
    {
        if(s > curSlot)
        {
            nextSlot:=s
            break
        }
    }
    return desktopIcons_restore(nextSlot, showToast, false)
}

; ---------------- 轻量提示窗 ----------------

desktopIcons_osdShow(title, sub, tone:="ok"){
    global desktopIconsOsdHwnd, desktopIconsOsdTitleHwnd, desktopIconsOsdSubHwnd

    if(!desktopIconsOsdHwnd || !DllCall("IsWindow", "Ptr", desktopIconsOsdHwnd))
        desktopIcons_osdInit()
    if(!desktopIconsOsdHwnd)
    {
        showMsg(title . "`n" . sub)
        return
    }

    if(tone="warn")
    {
        bgColor:="2B2112"
        barColor:="FFB020"
        titleColor:="FFE082"
        subColor:="D6C3A3"
    }
    else if(tone="muted")
    {
        bgColor:="22202A"
        barColor:="8A8499"
        titleColor:="E2DFEB"
        subColor:="A39EB0"
    }
    else
    {
        bgColor:="122920"
        barColor:="3AD680"
        titleColor:="A7F3D0"
        subColor:="9CC9B5"
    }

    Gui, DesktopIconsOsd:Color, %bgColor%
    GuiControl, DesktopIconsOsd:+Background%bgColor% +c%barColor%, desktopIconsOsdBar
    Gui, DesktopIconsOsd:Font, s12 w600 c%titleColor%, Microsoft YaHei UI
    GuiControl, DesktopIconsOsd:Font, desktopIconsOsdTitle
    Gui, DesktopIconsOsd:Font, s9 w400 c%subColor%, Microsoft YaHei UI
    GuiControl, DesktopIconsOsd:Font, desktopIconsOsdSub

    GuiControl, DesktopIconsOsd:, desktopIconsOsdTitle, %title%
    GuiControl, DesktopIconsOsd:, desktopIconsOsdSub, %sub%

    awake_textSize(awake_osdFontHandle(desktopIconsOsdTitleHwnd), title, titleW, titleH)
    awake_textSize(awake_osdFontHandle(desktopIconsOsdSubHwnd), sub, subW, subH)
    if(titleH<8)
        titleH:=16
    if(titleW<8)
        titleW:=80
    if(subH<8)
        subH:=14
    if(subW<8)
        subW:=60

    em:=titleH
    padX:=Round(em*0.55)
    barW:=Round(em*0.20)
    if(barW<4)
        barW:=4
    textX:=padX+barW+Round(em*0.50)
    rightPad:=Round(em*0.7)
    titleY:=Round(em*0.36)
    subY:=titleY+titleH+Round(em*0.30)
    barH:=subY+subH-titleY

    contentW:=titleW > subW ? titleW : subW
    textW:=contentW+Round(em*0.2)
    width:=textX+textW+rightPad
    height:=subY+subH+titleY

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

    maxWidth:=areaRight-areaLeft-40
    if(width>maxWidth)
    {
        width:=maxWidth
        textW:=width-textX-rightPad
        if(textW<40)
            textW:=40
    }

    GuiControl, DesktopIconsOsd:MoveDraw, desktopIconsOsdBar, x%padX% y%titleY% w%barW% h%barH%
    GuiControl, DesktopIconsOsd:MoveDraw, desktopIconsOsdTitle, x%textX% y%titleY% w%textW% h%titleH%
    GuiControl, DesktopIconsOsd:MoveDraw, desktopIconsOsdSub, x%textX% y%subY% w%textW% h%subH%

    left:=areaLeft+Round((areaRight-areaLeft-width)/2)
    top:=areaBottom-height-16
    if(top<areaTop)
        top:=areaTop

    Gui, DesktopIconsOsd:Show, x%left% y%top% w%width% h%height% NA
    WinSet, Transparent, 240, ahk_id %desktopIconsOsdHwnd%
    WinSet, Region, 0-0 w%width% h%height% R16-16, ahk_id %desktopIconsOsdHwnd%
    SetTimer, desktopIcons_osdHide, -2000
    return
}

desktopIcons_osdInit(){
    global desktopIconsOsdHwnd, desktopIconsOsdBar, desktopIconsOsdTitle, desktopIconsOsdSub
    global desktopIconsOsdTitleHwnd, desktopIconsOsdSubHwnd

    desktopIconsOsdHwnd:=0
    desktopIconsOsdTitleHwnd:=0
    desktopIconsOsdSubHwnd:=0
    Gui, DesktopIconsOsd:New, +AlwaysOnTop -Caption +ToolWindow +E0x20 -DPIScale +HwnddesktopIconsOsdHwnd
    if(!desktopIconsOsdHwnd)
        return
    Gui, DesktopIconsOsd:Color, 122920
    Gui, DesktopIconsOsd:Add, Progress, vdesktopIconsOsdBar x20 y14 w4 h40 Background122920 c3AD680 Disabled, 100
    Gui, DesktopIconsOsd:Font, s12 w600 cA7F3D0, Microsoft YaHei UI
    Gui, DesktopIconsOsd:Add, Text, vdesktopIconsOsdTitle x36 y12 w600 +0x200 BackgroundTrans +HwnddesktopIconsOsdTitleHwnd
    Gui, DesktopIconsOsd:Font, s9 w400 c9CC9B5, Microsoft YaHei UI
    Gui, DesktopIconsOsd:Add, Text, vdesktopIconsOsdSub x36 y50 w600 +0x200 BackgroundTrans +HwnddesktopIconsOsdSubHwnd
    return
}

desktopIcons_osdHide:
Gui, DesktopIconsOsd:Hide
return
