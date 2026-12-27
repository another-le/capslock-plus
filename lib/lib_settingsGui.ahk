; CapsLock+ 可视化设置面板。先承载窗口顶置设置，后续分类可继续迁入。

global settingsGuiHwnd:=0
global settingsGuiTrayLabel:=""
global settingsGuiPage:="general"
global settingsGuiPhrases:=[]
global settingsGuiGestureRules:=[]
global settingsGuiGestureRulesDiskSignature:=""
global settingsGuiGestureEditIndex:=0
global settingsGuiGestureEditorHwnd:=0
global settingsGuiGestureBuiltinRows:=0
global settingsGuiGestureBuiltinRules:=[]
global settingsGuiGestureEditingBuiltin:=""
global settingsGuiDesktopProfiles:=[]
global settingsGuiUseGdiScaled:=false

settingsGui_init(){
    global settingsGuiTrayLabel

    settingsGuiTrayLabel:=isLangChinese() ? "设置..." : "Settings..."
    ; 标准托盘项不能直接用 Menu, Insert 定位。先暂时移除并恢复标准项，
    ; 将设置放在标准项之前，因此自然位于 Exit 上方且不会破坏系统菜单。
    Menu, Tray, NoStandard
    Menu, Tray, Add, %settingsGuiTrayLabel%, settingsGuiOpenFromTray
    awake_buildTrayMenu()
    desktopIcons_buildTrayMenu()
    Menu, Tray, Standard
    settingsGui_cleanupConfigDefaults()
}

settingsGui_openPage(page){
    settingsGui_show()
    settingsGui_setPage(page)
    return
}

settingsGui_show(){
    global settingsGuiHwnd, SettingsNavGeneralHighlight, SettingsNavPinHighlight, SettingsNavQbarHighlight, SettingsNavHotkeysHighlight, SettingsNavPhrasesHighlight, SettingsNavGesturesHighlight
    global settingsGuiPage
    global settingsGuiUseGdiScaled
    global settingsGuiGestureEditorHwnd
    global SettingsNavGeneral, SettingsNavPin, SettingsNavQbar, SettingsNavHotkeys, SettingsNavPhrases, SettingsNavGestures, SettingsNavDesktop
    global SettingsNavDesktopHighlight
    global SettingsDesktopTitle, SettingsDesktopDescription, SettingsDesktopAutoMatch
    global SettingsDesktopProfileLabel, SettingsDesktopProfileSelect, SettingsDesktopDeleteProfileBtn, SettingsDesktopSlotList
    global SettingsDesktopSaveBtn, SettingsDesktopRestoreBtn, SettingsDesktopSetDefaultBtn, SettingsDesktopRenameBtn, SettingsDesktopDeleteBtn
    global SettingsDesktopDetailLabel, SettingsDesktopZoomBtn, SettingsDesktopPreviewPic, SettingsDesktopPreviewEmpty, SettingsDesktopDetail
    global settingsGuiStatusHwnd
    global SettingsGeneralTitle, SettingsGeneralDescription, SettingsAutostart, SettingsLoadingAnimation, SettingsAllowClipboard, SettingsImeGlobalSync
    global SettingsMouseSpeedLabel, SettingsMouseSpeed, SettingsSchemeLabel, SettingsHotkeyScheme
    global SettingsHotkeysTitle, SettingsHotkeysDescription, SettingsHotkeysHint
    global SettingsPinTitle, SettingsPinDescription, SettingsPinColorLabel, SettingsPinColorPreview, SettingsPinColorEdit
    global SettingsPinChooseColor, SettingsPinColorHint, SettingsPinSoundEnabled, SettingsPinSoundFileLabel
    global SettingsPinSoundFile, SettingsPinChooseSound, SettingsPinSoundDefaultHint
    global SettingsQbarTitle, SettingsQbarDescription, SettingsQbarExternalApp, SettingsQbarExternalAppLabel, SettingsQbarExternalAppHint
    global SettingsQbarExternalPath, SettingsQbarExternalPathLabel, SettingsQbarExternalPathHint, SettingsQbarChooseExternalPath
    global SettingsPhrasesTitle, SettingsPhrasesDescription, SettingsPhraseListView, SettingsPhraseTriggerLabel, SettingsPhraseReplacementLabel
    global SettingsPhraseTrigger, SettingsPhraseReplacement, SettingsPhraseAddButton, SettingsPhraseDeleteButton
    global SettingsGesturesTitle, SettingsGesturesDescription, SettingsGestureEnabled, SettingsGestureDrawTrail
    global SettingsGestureThresholdLabel, SettingsGestureThreshold, SettingsGestureThresholdHint
    global SettingsGestureTimeout, SettingsGestureReleaseHint
    global SettingsGestureList, SettingsGestureAdd, SettingsGestureEdit, SettingsGestureDelete
    global SettingsGuiStatus

    if(settingsGuiHwnd && DllCall("IsWindow", "Ptr", settingsGuiHwnd))
    {
        ; An editor which failed to show must not leave the owner unclickable.
        if(!settingsGuiGestureEditorHwnd
            || !DllCall("IsWindowVisible", "Ptr", settingsGuiGestureEditorHwnd))
        {
            if(settingsGuiGestureEditorHwnd)
                Gui, GestureEditor:Destroy
            settingsGuiGestureEditorHwnd:=0
            Gui, SettingsGui:-Disabled
        }
        settingsGui_loadValues()
        ; Loading Qbar values may update controls while another page is open.
        ; Reapply the active page before showing the existing window.
        settingsGui_setPage(settingsGuiPage)
        Gui, SettingsGui:Show
        WinActivate, ahk_id %settingsGuiHwnd%
        return
    }

    chinese:=isLangChinese()
    if(chinese)
    {
        windowTitle:="CapsLock+ 设置"
        pinCategory:="窗口顶置"
        generalLabel:="常规"
        hotkeysLabel:="快捷键"
        hotkeysTitle:="快捷键"
        hotkeysDescription:="选择 CapsLock+ 的快捷键布局。"
        hotkeysHint:="Capslox 为新版布局；CapsLock+ 旧版适合习惯旧快捷键的用户。"
        phrasesLabel:="常用语"
        phrasesTitle:="常用语"
        phrasesDescription:="设置 CapsLock+Tab 的文字替换短语；选中条目后直接编辑，点击底部“保存”。"
        phrasesTriggerLabel:="触发词"
        phrasesReplacementLabel:="替换内容"
        phrasesAddLabel:="添加"
        phrasesDeleteLabel:="删除"
        gesturesLabel:="鼠标手势"
        gesturesTitle:="鼠标手势"
        gesturesDescription:="按住右键绘制轨迹；下方可添加仅在指定应用生效的规则。"
        gestureEnabledLabel:="启用鼠标右键手势"
        gestureTrailLabel:="绘制手势轨迹"
        gestureThresholdLabel:="移动阈值（像素）"
        gestureThresholdHint:="推荐 25；数值越小越灵敏。"
        gestureReleaseHint:="松开右键时执行屏幕上显示的手势；停顿不会静默取消。"
        gestureColumns:="手势|动作|范围"
        gestureAddLabel:="新增"
        gestureEditLabel:="编辑"
        gestureDeleteLabel:="删除"
        desktopLabel:="桌面布局"
        desktopTitle:="桌面图标布局"
        desktopDescription:="每种显示器/分辨率最多保存 3 套布局；Caps+F9 恢复 · Caps+Alt+F9 保存 · Caps+F11 切换。"
        desktopAutoMatchLabel:="换显示器或改分辨率时自动恢复该档默认布局"
        desktopProfileLabel:="显示器/分辨率档位"
        desktopDeleteProfileBtnLabel:="删除档位"
        desktopSlotColumns:="槽位|方案名称|图标数|保存时间|状态"
        desktopSaveBtnLabel:="保存当前到此"
        desktopRestoreBtnLabel:="恢复此布局"
        desktopSetDefaultBtnLabel:="设为默认"
        desktopRenameBtnLabel:="重命名"
        desktopDeleteBtnLabel:="删除"
        desktopDetailLabel:="布局预览（点击图片打开缩放视图）"
        desktopZoomBtnLabel:="放大查看"
        desktopPreviewEmptyLabel:="暂无预览图`n保存布局后自动生成"
        qbarLabel:="Qbar"
        qbarTitle:="Qbar"
        qbarDescription:="选择 CapsLock+Q 使用内置 Qbar，或绑定外部程序。"
        qExternalAppLabel:="CapsLock+Q 绑定"
        qExternalAppItems:="内置 Qbar|外部程序"
        qExternalAppHint:="选择外部程序后，CapsLock+Q 会启动或激活该程序。"
        qExternalPathLabel:="外部程序路径"
        qExternalChoosePathLabel:="选择程序..."
        qExternalPathHint:="选择外部程序后必须填写有效路径，保存时会检查文件是否存在。"
        generalTitle:="常规"
        generalDescription:="管理 CapsLock+ 的启动方式与基础行为。"
        autostartLabel:="开机时自动启动 CapsLock+"
        loadingLabel:="启动时显示加载动画"
        clipboardLabel:="启用独立剪贴板"
        imeGlobalSyncLabel:="切换窗口时保持输入法中英文状态不变"
        mouseSpeedLabel:="CapsLock + 左 Alt 临时鼠标速度"
        schemeLabel:="快捷键布局"
        schemeItems:="Capslox（推荐）|CapsLock+ 旧版"
        pageTitle:="窗口顶置"
        pageDescription:="设置窗口顶置后的视觉边框与操作反馈。"
        colorLabel:="外边框颜色"
        colorHint:="支持 RGB（65, 131, 143）或十六进制（#fdfdfd）"
        chooseLabel:="选择颜色..."
        soundLabel:="顶置或取消顶置时播放提示音"
        soundFileLabel:="自定义音效文件"
        chooseSoundLabel:="选择音效..."
        soundDefaultHint:="留空时使用 PowerToys 同款的 Speech On / Speech Sleep"
        resetLabel:="恢复默认"
        cancelLabel:="取消"
        saveLabel:="保存"
        advancedLabel:="打开高级配置文件"
    }
    else
    {
        windowTitle:="CapsLock+ Settings"
        pinCategory:="Always on top"
        generalLabel:="General"
        hotkeysLabel:="Hotkeys"
        hotkeysTitle:="Hotkeys"
        hotkeysDescription:="Choose the CapsLock+ keyboard layout."
        hotkeysHint:="Capslox is the current layout; Legacy keeps the older shortcut arrangement."
        phrasesLabel:="Phrases"
        phrasesTitle:="Phrases"
        phrasesDescription:="Manage CapsLock+Tab phrases; edit a selected row and click Save below."
        phrasesTriggerLabel:="Trigger"
        phrasesReplacementLabel:="Replacement"
        phrasesAddLabel:="Add"
        phrasesDeleteLabel:="Delete"
        gesturesLabel:="Mouse gestures"
        gesturesTitle:="Mouse gestures"
        gesturesDescription:="Hold right-click to draw; add rules scoped to a specific application below."
        gestureEnabledLabel:="Enable right-button gestures"
        gestureTrailLabel:="Draw gesture trail"
        gestureThresholdLabel:="Movement threshold (px)"
        gestureThresholdHint:="25 is recommended; lower values are more sensitive."
        gestureReleaseHint:="The gesture shown on screen runs when you release the right button, even after a pause."
        gestureColumns:="Gesture|Action|Scope"
        gestureAddLabel:="Add"
        gestureEditLabel:="Edit"
        gestureDeleteLabel:="Delete"
        desktopLabel:="Desktop Layout"
        desktopTitle:="Desktop Icon Layout"
        desktopDescription:="Up to 3 layouts per display/resolution; Caps+F9 restore · Caps+Alt+F9 save · Caps+F11 switch."
        desktopAutoMatchLabel:="Auto-restore default layout when display or resolution changes"
        desktopProfileLabel:="Display / resolution profile"
        desktopDeleteProfileBtnLabel:="Delete profile"
        desktopSlotColumns:="Slot|Name|Icons|Saved at|Status"
        desktopSaveBtnLabel:="Save to slot"
        desktopRestoreBtnLabel:="Restore"
        desktopSetDefaultBtnLabel:="Set default"
        desktopRenameBtnLabel:="Rename"
        desktopDeleteBtnLabel:="Delete"
        desktopDetailLabel:="Layout preview (click image to zoom)"
        desktopZoomBtnLabel:="Zoom"
        desktopPreviewEmptyLabel:="No preview image yet`nSave layout to capture"
        qbarLabel:="Qbar"
        qbarTitle:="Qbar"
        qbarDescription:="Use the built-in Qbar or bind CapsLock+Q to an external app."
        qExternalAppLabel:="CapsLock+Q binding"
        qExternalAppItems:="Built-in Qbar|External app"
        qExternalAppHint:="When an external app is selected, CapsLock+Q starts or activates it."
        qExternalPathLabel:="External app path"
        qExternalChoosePathLabel:="Browse..."
        qExternalPathHint:="An existing path is required when an external app is selected."
        generalTitle:="General"
        generalDescription:="Manage startup and basic CapsLock+ behavior."
        autostartLabel:="Start CapsLock+ when Windows starts"
        loadingLabel:="Show the loading animation at startup"
        clipboardLabel:="Enable independent clipboards"
        imeGlobalSyncLabel:="Keep IME Chinese/English mode across windows"
        mouseSpeedLabel:="Temporary mouse speed for CapsLock + Left Alt"
        schemeLabel:="Hotkey layout"
        schemeItems:="Capslox (recommended)|Legacy CapsLock+"
        pageTitle:="Always on top"
        pageDescription:="Configure the border and feedback for pinned windows."
        colorLabel:="Border color"
        colorHint:="RGB (65, 131, 143) or hex (#fdfdfd)"
        chooseLabel:="Choose color..."
        soundLabel:="Play a sound when pinning or unpinning"
        soundFileLabel:="Custom sound file"
        chooseSoundLabel:="Choose sound..."
        soundDefaultHint:="Leave empty to use PowerToys Speech On / Speech Sleep"
        resetLabel:="Reset"
        cancelLabel:="Cancel"
        saveLabel:="Save"
        advancedLabel:="Open advanced config"
    }

    ; DPI_AWARENESS_CONTEXT_UNAWARE_GDISCALED (-5)：让 Windows 用原生高 DPI 矢量渲染 GDI 字体和控件，
    ; 即使从 1080p(100%) 切到 2880×1800(200%) 也保持字迹锐利且尺寸不缩水。
    oldDpiCtx:=DllCall("user32\SetThreadDpiAwarenessContext", "Ptr", -5, "Ptr")
    settingsGuiUseGdiScaled:=(oldDpiCtx != 0)
    dpiOpt:=settingsGuiUseGdiScaled ? " -DPIScale" : ""
    Gui, SettingsGui:New, +HwndsettingsGuiHwnd -MaximizeBox +MinimizeBox%dpiOpt%, %windowTitle%
    Gui, SettingsGui:Margin, 0, 0
    Gui, SettingsGui:Color, FFFFFF

    ; 左侧分类栏
    Gui, SettingsGui:Add, Progress, x0 y0 w190 h610 Background20242B c20242B Disabled, 100
    Gui, SettingsGui:Font, s15 w600 cFFFFFF, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x20 y22 w150 h30 BackgroundTrans, CapsLock+
    Gui, SettingsGui:Font, s9 w400 c89919D, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x20 y55 w150 h22 BackgroundTrans, %windowTitle%
    Gui, SettingsGui:Add, Progress, x12 y96 w4 h42 vSettingsNavGeneralHighlight Background1677FF c1677FF Disabled, 100
    Gui, SettingsGui:Font, s10 w600 cFFFFFF, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x12 y96 w166 h42 vSettingsNavGeneral Border BackgroundTrans Center +0x100 +0x200 gSettingsGuiShowGeneral, %generalLabel%
    Gui, SettingsGui:Add, Progress, x12 y144 w4 h42 vSettingsNavPinHighlight Background1677FF c1677FF Disabled, 100
    Gui, SettingsGui:Add, Text, x12 y144 w166 h42 vSettingsNavPin Border BackgroundTrans Center +0x100 +0x200 gSettingsGuiShowPin, %pinCategory%
    Gui, SettingsGui:Add, Progress, x12 y192 w4 h42 vSettingsNavQbarHighlight Background1677FF c1677FF Disabled, 100
    Gui, SettingsGui:Add, Text, x12 y192 w166 h42 vSettingsNavQbar Border BackgroundTrans Center +0x100 +0x200 gSettingsGuiShowQbar, %qbarLabel%
    Gui, SettingsGui:Add, Progress, x12 y246 w4 h42 vSettingsNavHotkeysHighlight Background1677FF c1677FF Disabled, 100
    Gui, SettingsGui:Add, Text, x12 y246 w166 h42 vSettingsNavHotkeys Border BackgroundTrans Center +0x100 +0x200 gSettingsGuiShowHotkeys, %hotkeysLabel%
    Gui, SettingsGui:Add, Progress, x12 y300 w4 h42 vSettingsNavPhrasesHighlight Background1677FF c1677FF Disabled, 100
    Gui, SettingsGui:Add, Text, x12 y300 w166 h42 vSettingsNavPhrases Border BackgroundTrans Center +0x100 +0x200 gSettingsGuiShowPhrases, %phrasesLabel%
    Gui, SettingsGui:Add, Progress, x12 y348 w4 h42 vSettingsNavGesturesHighlight Background1677FF c1677FF Disabled, 100
    Gui, SettingsGui:Add, Text, x12 y348 w166 h42 vSettingsNavGestures Border BackgroundTrans Center +0x100 +0x200 gSettingsGuiShowGestures, %gesturesLabel%
    Gui, SettingsGui:Add, Progress, x12 y396 w4 h42 vSettingsNavDesktopHighlight Background1677FF c1677FF Disabled, 100
    Gui, SettingsGui:Add, Text, x12 y396 w166 h42 vSettingsNavDesktop Border BackgroundTrans Center +0x100 +0x200 gSettingsGuiShowDesktop, %desktopLabel%
    Gui, SettingsGui:Font, s9 w400 cAAB1BA, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x22 y562 w150 h28 BackgroundTrans gSettingsGuiOpenAdvanced Center 0x200, %advancedLabel%

    ; 右侧内容区直接使用窗口纯白底色（FFFFFF），不再叠加全屏白色 Progress，
    ; 避免禁用态 Progress 遮挡缩略图 Picture 或导致状态栏文字重绘残影。
    ; 常规设置页
    Gui, SettingsGui:Font, s18 w600 c20242B, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x226 y28 w510 h36 vSettingsGeneralTitle BackgroundTrans, %generalTitle%
    Gui, SettingsGui:Font, s9 w400 c68717D, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y70 w500 h24 vSettingsGeneralDescription BackgroundTrans, %generalDescription%
    Gui, SettingsGui:Font, s10 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Checkbox, x228 y126 w460 h26 vSettingsAutostart, %autostartLabel%
    Gui, SettingsGui:Add, Checkbox, x228 y168 w460 h26 vSettingsLoadingAnimation, %loadingLabel%
    Gui, SettingsGui:Add, Checkbox, x228 y210 w460 h26 vSettingsAllowClipboard, %clipboardLabel%
    Gui, SettingsGui:Add, Checkbox, x228 y252 w460 h26 vSettingsImeGlobalSync, %imeGlobalSyncLabel%
    Gui, SettingsGui:Font, s10 w600 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y302 w350 h24 vSettingsMouseSpeedLabel BackgroundTrans, %mouseSpeedLabel%
    Gui, SettingsGui:Font, s10 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, DropDownList, x228 y334 w150 vSettingsMouseSpeed, 1|2|3|4|5|6|7|8|9|10|11|12|13|14|15|16|17|18|19|20
    ; 快捷键设置页
    Gui, SettingsGui:Font, s18 w600 c20242B, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x226 y28 w510 h36 vSettingsHotkeysTitle BackgroundTrans, %hotkeysTitle%
    Gui, SettingsGui:Font, s9 w400 c68717D, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y70 w500 h24 vSettingsHotkeysDescription BackgroundTrans, %hotkeysDescription%
    Gui, SettingsGui:Font, s10 w600 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y132 w240 h24 vSettingsSchemeLabel BackgroundTrans, %schemeLabel%
    Gui, SettingsGui:Font, s10 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, DropDownList, x228 y166 w300 r2 vSettingsHotkeyScheme AltSubmit, %schemeItems%
    Gui, SettingsGui:Font, s9 w400 c68717D, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y216 w500 h40 vSettingsHotkeysHint BackgroundTrans, %hotkeysHint%

    ; 窗口顶置设置页
    Gui, SettingsGui:Font, s18 w600 c20242B, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x226 y28 w510 h36 vSettingsPinTitle BackgroundTrans, %pageTitle%
    Gui, SettingsGui:Font, s9 w400 c68717D, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y70 w500 h24 vSettingsPinDescription BackgroundTrans, %pageDescription%

    Gui, SettingsGui:Font, s10 w600 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y126 w180 h24 vSettingsPinColorLabel BackgroundTrans, %colorLabel%
    Gui, SettingsGui:Add, Progress, x228 y158 w44 h36 vSettingsPinColorPreview Background00ADEF c00ADEF Disabled, 100
    Gui, SettingsGui:Font, s10 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Edit, x284 y158 w220 h36 vSettingsPinColorEdit gSettingsGuiColorChanged
    Gui, SettingsGui:Add, Button, x516 y157 w112 h38 vSettingsPinChooseColor gSettingsGuiChooseColor, %chooseLabel%
    Gui, SettingsGui:Font, s8 w400 c7B8490, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x284 y200 w350 h20 vSettingsPinColorHint BackgroundTrans, %colorHint%

    Gui, SettingsGui:Font, s10 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Checkbox, x228 y258 w380 h26 vSettingsPinSoundEnabled, %soundLabel%
    Gui, SettingsGui:Font, s10 w600 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y304 w240 h24 vSettingsPinSoundFileLabel BackgroundTrans, %soundFileLabel%
    Gui, SettingsGui:Font, s9 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Edit, x228 y336 w380 h36 vSettingsPinSoundFile ReadOnly
    Gui, SettingsGui:Add, Button, x620 y335 w118 h38 vSettingsPinChooseSound gSettingsGuiChooseSound, %chooseSoundLabel%
    Gui, SettingsGui:Font, s8 w400 c7B8490, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y378 w500 h20 vSettingsPinSoundDefaultHint BackgroundTrans, %soundDefaultHint%

    ; Qbar 设置页：只保留外部程序绑定，样式继续使用配置文件中的默认值。
    Gui, SettingsGui:Font, s18 w600 c20242B, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x226 y28 w510 h36 vSettingsQbarTitle BackgroundTrans, %qbarTitle%
    Gui, SettingsGui:Font, s9 w400 c68717D, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y70 w500 h24 vSettingsQbarDescription BackgroundTrans, %qbarDescription%
    Gui, SettingsGui:Font, s10 w600 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y132 w180 h24 vSettingsQbarExternalAppLabel BackgroundTrans, %qExternalAppLabel%
    Gui, SettingsGui:Font, s10 w400 c252A31, Microsoft YaHei UI
    ; r2 让下拉列表一次显示两个选项。
    Gui, SettingsGui:Add, DropDownList, x228 y166 w280 r2 vSettingsQbarExternalApp gSettingsGuiQbarExternalChanged AltSubmit, %qExternalAppItems%
    Gui, SettingsGui:Font, s9 w400 c68717D, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y216 w500 h40 vSettingsQbarExternalAppHint BackgroundTrans, %qExternalAppHint%
    Gui, SettingsGui:Font, s10 w600 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y276 w240 h24 vSettingsQbarExternalPathLabel BackgroundTrans, %qExternalPathLabel%
    Gui, SettingsGui:Font, s9 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Edit, x228 y310 w380 h32 vSettingsQbarExternalPath
    Gui, SettingsGui:Add, Button, x620 y309 w118 h34 vSettingsQbarChooseExternalPath gSettingsGuiChooseExternalPath, %qExternalChoosePathLabel%
    Gui, SettingsGui:Font, s8 w400 c68717D, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y350 w500 h32 vSettingsQbarExternalPathHint BackgroundTrans, %qExternalPathHint%

    ; 常用语设置页
    phraseColumns:=phrasesTriggerLabel . "|" . phrasesReplacementLabel
    Gui, SettingsGui:Font, s18 w600 c20242B, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x226 y28 w510 h36 vSettingsPhrasesTitle BackgroundTrans, %phrasesTitle%
    Gui, SettingsGui:Font, s9 w400 c68717D, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y70 w500 h24 vSettingsPhrasesDescription BackgroundTrans, %phrasesDescription%
    Gui, SettingsGui:Font, s9 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, ListView, x228 y112 w510 h190 vSettingsPhraseListView gSettingsGuiPhraseListChanged Grid AltSubmit, %phraseColumns%
    Gui, SettingsGui:Font, s9 w600 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y318 w245 h22 vSettingsPhraseTriggerLabel BackgroundTrans, %phrasesTriggerLabel%
    Gui, SettingsGui:Add, Text, x493 y318 w245 h22 vSettingsPhraseReplacementLabel BackgroundTrans, %phrasesReplacementLabel%
    Gui, SettingsGui:Font, s9 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Edit, x228 y342 w245 h48 vSettingsPhraseTrigger
    Gui, SettingsGui:Add, Edit, x493 y342 w245 h48 r3 vSettingsPhraseReplacement
    Gui, SettingsGui:Add, Button, x228 y400 w96 h32 vSettingsPhraseAddButton gSettingsGuiPhraseAdd, %phrasesAddLabel%
    Gui, SettingsGui:Add, Button, x334 y400 w96 h32 vSettingsPhraseDeleteButton gSettingsGuiPhraseDelete, %phrasesDeleteLabel%

    ; 鼠标手势设置页
    Gui, SettingsGui:Font, s18 w600 c20242B, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x226 y28 w510 h36 vSettingsGesturesTitle BackgroundTrans, %gesturesTitle%
    Gui, SettingsGui:Font, s9 w400 c68717D, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y70 w500 h30 vSettingsGesturesDescription BackgroundTrans, %gesturesDescription%
    Gui, SettingsGui:Font, s10 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Checkbox, x228 y116 w205 h26 vSettingsGestureEnabled, %gestureEnabledLabel%
    Gui, SettingsGui:Add, Checkbox, x228 y154 w205 h26 vSettingsGestureDrawTrail, %gestureTrailLabel%
    Gui, SettingsGui:Font, s9 w600 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y204 w195 h22 vSettingsGestureThresholdLabel BackgroundTrans, %gestureThresholdLabel%
    Gui, SettingsGui:Font, s9 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Edit, x228 y230 w92 h30 Number vSettingsGestureThreshold
    Gui, SettingsGui:Font, s8 w400 c68717D, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y264 w205 h34 vSettingsGestureThresholdHint BackgroundTrans, %gestureThresholdHint%
    Gui, SettingsGui:Font, s8 w400 c68717D, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y306 w205 h65 vSettingsGestureReleaseHint BackgroundTrans, %gestureReleaseHint%
    ; Retain the legacy value for configuration compatibility, but do not
    ; expose a timeout control that silently discards visible right gestures.
    Gui, SettingsGui:Add, Edit, x0 y0 w1 h1 Hidden Number vSettingsGestureTimeout
    Gui, SettingsGui:Font, s9 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, ListView, x448 y112 w290 h270 vSettingsGestureList Grid NoSortHdr, %gestureColumns%
    Gui, SettingsGui:Add, Button, x448 y391 w88 h32 vSettingsGestureAdd gSettingsGuiGestureAdd, %gestureAddLabel%
    Gui, SettingsGui:Add, Button, x549 y391 w88 h32 vSettingsGestureEdit gSettingsGuiGestureEdit, %gestureEditLabel%
    Gui, SettingsGui:Add, Button, x650 y391 w88 h32 vSettingsGestureDelete gSettingsGuiGestureDelete, %gestureDeleteLabel%

    ; 桌面图标布局设置页
    Gui, SettingsGui:Font, s18 w600 c20242B, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x226 y26 w590 h36 vSettingsDesktopTitle BackgroundTrans, %desktopTitle%
    Gui, SettingsGui:Font, s9 w400 c68717D, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y66 w590 h24 vSettingsDesktopDescription BackgroundTrans, %desktopDescription%
    Gui, SettingsGui:Font, s9 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Checkbox, x228 y98 w590 h24 vSettingsDesktopAutoMatch, %desktopAutoMatchLabel%
    Gui, SettingsGui:Font, s9 w600 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y132 w135 h22 vSettingsDesktopProfileLabel BackgroundTrans, %desktopProfileLabel%
    Gui, SettingsGui:Font, s9 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, DropDownList, x368 y128 w356 r6 vSettingsDesktopProfileSelect gSettingsGuiDesktopProfileChanged AltSubmit
    Gui, SettingsGui:Add, Button, x732 y126 w86 h26 vSettingsDesktopDeleteProfileBtn gSettingsGuiDesktopDeleteProfile, %desktopDeleteProfileBtnLabel%
    Gui, SettingsGui:Add, ListView, x228 y160 w590 h106 vSettingsDesktopSlotList gSettingsGuiDesktopSlotChanged Grid NoSortHdr AltSubmit, %desktopSlotColumns%
    Gui, SettingsGui:Add, Button, x228 y274 w118 h30 vSettingsDesktopSaveBtn gSettingsGuiDesktopSaveSlot, %desktopSaveBtnLabel%
    Gui, SettingsGui:Add, Button, x354 y274 w104 h30 vSettingsDesktopRestoreBtn gSettingsGuiDesktopRestoreSlot, %desktopRestoreBtnLabel%
    Gui, SettingsGui:Add, Button, x466 y274 w96 h30 vSettingsDesktopSetDefaultBtn gSettingsGuiDesktopSetDefault, %desktopSetDefaultBtnLabel%
    Gui, SettingsGui:Add, Button, x570 y274 w96 h30 vSettingsDesktopRenameBtn gSettingsGuiDesktopRenameSlot, %desktopRenameBtnLabel%
    Gui, SettingsGui:Add, Button, x674 y274 w96 h30 vSettingsDesktopDeleteBtn gSettingsGuiDesktopDeleteSlot, %desktopDeleteBtnLabel%
    Gui, SettingsGui:Font, s9 w600 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y314 w360 h20 vSettingsDesktopDetailLabel BackgroundTrans, %desktopDetailLabel%
    Gui, SettingsGui:Font, s9 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Button, x722 y310 w96 h24 vSettingsDesktopZoomBtn gSettingsGuiDesktopZoomPreview, %desktopZoomBtnLabel%
    Gui, SettingsGui:Add, Picture, x228 y338 w304 h171 vSettingsDesktopPreviewPic +Border gSettingsGuiDesktopZoomPreview Hidden
    Gui, SettingsGui:Font, s9 w400 c7B8490, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y338 w304 h171 vSettingsDesktopPreviewEmpty +Border +0x201 Center, %desktopPreviewEmptyLabel%
    Gui, SettingsGui:Font, s8 w400 c4B535E, Microsoft YaHei UI
    Gui, SettingsGui:Add, Edit, x546 y338 w272 h171 vSettingsDesktopDetail ReadOnly Multi VScroll

    Gui, SettingsGui:Font, s9 w400 c287A46, Microsoft YaHei UI
    Gui, SettingsGui:Add, Text, x228 y520 w580 h22 vSettingsGuiStatus +0x200 +HwndsettingsGuiStatusHwnd
    Gui, SettingsGui:Font, s9 w400 c252A31, Microsoft YaHei UI
    Gui, SettingsGui:Add, Button, x228 y550 w112 h38 gSettingsGuiReset, %resetLabel%
    Gui, SettingsGui:Add, Button, x602 y550 w96 h38 gSettingsGuiCancel, %cancelLabel%
    Gui, SettingsGui:Add, Button, x710 y550 w108 h38 gSettingsGuiSave Default, %saveLabel%

    settingsGui_loadValues()
    settingsGui_setPage("general")
    Gui, SettingsGui:Show, w860 h610 Center, %windowTitle%
    if(oldDpiCtx)
        DllCall("user32\SetThreadDpiAwarenessContext", "Ptr", oldDpiCtx, "Ptr")
}

settingsGui_loadValues(){
    global CLSets, settingsGuiPage

    autostart:=0
    loadingAnimation:=1
    allowClipboard:=1
    imeGlobalSync:=0
    mouseSpeed:=3
    hotkeyScheme:=1
    colorValue:="0, 173, 239"
    soundEnabled:=1
    soundFile:=""
    qbarExternalApp:=1
    externalPath:=""
    gestureEnabled:=1
    gestureDrawTrail:=1
    gestureThreshold:=25
    gestureTimeout:=1000
    if(IsObject(CLSets) && IsObject(CLSets.Global))
    {
        autostart:=CLSets.Global.autostart ? 1 : 0
        if(CLSets.Global.loadingAnimation="0")
            loadingAnimation:=0
        if(CLSets.Global.allowClipboard="0")
            allowClipboard:=0
        if(CLSets.Global.imeGlobalSync="1")
            imeGlobalSync:=1
        if(CLSets.Global.mouseSpeed>=1 && CLSets.Global.mouseSpeed<=20)
            mouseSpeed:=CLSets.Global.mouseSpeed
        if(CLSets.Global.default_hotkey_scheme="capslock_plus")
            hotkeyScheme:=2
        if(CLSets.Global.winPinBorderColor!="")
            colorValue:=CLSets.Global.winPinBorderColor
        if(CLSets.Global.winPinSoundEnabled="0")
            soundEnabled:=0
        if(CLSets.Global.winPinSoundFile!="")
            soundFile:=CLSets.Global.winPinSoundFile
        if(CLSets.Global.qbarExternalApp="external" || CLSets.Global.qbarExternalApp="listary")
            qbarExternalApp:=2
        if(CLSets.Global.externalAppPath!="")
            externalPath:=CLSets.Global.externalAppPath
        else if(CLSets.Global.listaryPath!="")
            externalPath:=CLSets.Global.listaryPath
        if(CLSets.Global.mouseGestureEnabled="0")
            gestureEnabled:=0
        if(CLSets.Global.mouseGestureDrawTrail="0")
            gestureDrawTrail:=0
        if(CLSets.Global.mouseGestureThreshold>=10 && CLSets.Global.mouseGestureThreshold<=100)
            gestureThreshold:=CLSets.Global.mouseGestureThreshold
        if(CLSets.Global.mouseGestureTimeout>=300 && CLSets.Global.mouseGestureTimeout<=5000)
            gestureTimeout:=CLSets.Global.mouseGestureTimeout
    }
    if(qbarExternalApp=1 && IsObject(CLSets) && IsObject(CLSets.Keys)
        && (InStr(CLSets.Keys.caps_q, "qbarExternalApp") || InStr(CLSets.Keys.caps_q, "qbarListary") || InStr(CLSets.Keys.caps_q, "listary")))
        qbarExternalApp:=2
    ; Qbar 样式不再由设置面板管理。只有检测到旧样式键时才重建 Qbar，
    ; 避免每次打开设置面板都把已初始化的 Qbar 标记为需要重建。
    styleHasValues:=false
    if(IsObject(CLSets) && IsObject(CLSets.QStyle))
    {
        for key,value in CLSets.QStyle
        {
            styleHasValues:=true
            break
        }
    }
    if(styleHasValues)
        settingsGui_restoreQbarDefaults()
    GuiControl, SettingsGui:, SettingsAutostart, %autostart%
    GuiControl, SettingsGui:, SettingsLoadingAnimation, %loadingAnimation%
    GuiControl, SettingsGui:, SettingsAllowClipboard, %allowClipboard%
    GuiControl, SettingsGui:, SettingsImeGlobalSync, %imeGlobalSync%
    GuiControl, SettingsGui:Choose, SettingsMouseSpeed, %mouseSpeed%
    GuiControl, SettingsGui:Choose, SettingsHotkeyScheme, %hotkeyScheme%
    GuiControl, SettingsGui:, SettingsPinColorEdit, %colorValue%
    GuiControl, SettingsGui:, SettingsPinSoundEnabled, %soundEnabled%
    GuiControl, SettingsGui:, SettingsPinSoundFile, %soundFile%
    GuiControl, SettingsGui:Choose, SettingsQbarExternalApp, %qbarExternalApp%
    GuiControl, SettingsGui:, SettingsQbarExternalPath, %externalPath%
    GuiControl, SettingsGui:, SettingsGestureEnabled, %gestureEnabled%
    GuiControl, SettingsGui:, SettingsGestureDrawTrail, %gestureDrawTrail%
    GuiControl, SettingsGui:, SettingsGestureThreshold, %gestureThreshold%
    GuiControl, SettingsGui:, SettingsGestureTimeout, %gestureTimeout%
    ; Read the file when opening Settings. Its in-memory copy may be stale after
    ; another script instance or an external edit updated gesture rules.
    settingsGui_reloadGestureRules()
    settingsGui_updateQbarExternalControls(qbarExternalApp=2)
    ; 打开或重新打开设置页时，先恢复已保存的 Qbar 路由，避免取消编辑留下临时预览状态。
    keysSet_applyQbarExternalApp()
    settingsGui_updateColorPreview(colorValue)
    settingsGui_loadPhrases()
    desktopAutoMatch:=1
    if(IsObject(CLSets) && IsObject(CLSets.Global) && CLSets.Global.desktopIconsAutoMatch="0")
        desktopAutoMatch:=0
    GuiControl, SettingsGui:, SettingsDesktopAutoMatch, %desktopAutoMatch%
    settingsGui_refreshDesktopProfiles()
    GuiControl, SettingsGui:, SettingsGuiStatus,
}

settingsGui_refreshGestureList(){
    global settingsGuiGestureRules, settingsGuiGestureBuiltinRows, settingsGuiGestureBuiltinRules
    Gui, SettingsGui:Default
    Gui, SettingsGui:ListView, SettingsGestureList
    LV_Delete()
    settingsGuiGestureBuiltinRules:=[]
    ; Three global defaults, then seven Chrome-specific defaults. An override
    ; replaces its default row rather than appearing as a duplicate.
    settingsGui_addBuiltinGesture("*", "L", 1, "!{Left}")
    settingsGui_addBuiltinGesture("*", "R", 2, "!{Right}")
    settingsGui_addBuiltinGesture("*", "DL", 10, "!{F4}")
    settingsGui_addBuiltinGesture("chrome.exe", "DR", 3, "^t")
    settingsGui_addBuiltinGesture("chrome.exe", "RD", 4, "^{End}")
    settingsGui_addBuiltinGesture("chrome.exe", "RU", 5, "^{Home}")
    settingsGui_addBuiltinGesture("chrome.exe", "UD", 6, "{F5}")
    settingsGui_addBuiltinGesture("chrome.exe", "UL", 7, "^{PgUp}")
    settingsGui_addBuiltinGesture("chrome.exe", "UR", 8, "^{PgDn}")
    settingsGui_addBuiltinGesture("chrome.exe", "DL", 9, "^w")
    settingsGuiGestureBuiltinRows:=LV_GetCount()
    for _, rule in settingsGuiGestureRules
    {
        arrows:=StrReplace(StrReplace(StrReplace(StrReplace(rule.path, "U", "↑"), "D", "↓"), "L", "←"), "R", "→")
        scope:=rule.scope="*" ? (isLangChinese() ? "全局" : "Global") : rule.scope
        LV_Add("", arrows, mouseGesture_ruleName(rule, rule.path), scope)
    }
    LV_ModifyCol(1, 55)
    LV_ModifyCol(2, 135)
    LV_ModifyCol(3, 92)
}

settingsGui_addBuiltinGesture(scope, path, action, shortcut){
    global settingsGuiGestureRules, settingsGuiGestureBuiltinRules
    for _, rule in settingsGuiGestureRules
        if(rule.scope=scope && rule.path=path)
            return
    arrows:=StrReplace(StrReplace(StrReplace(StrReplace(path, "U", "↑"), "D", "↓"), "L", "←"), "R", "→")
    scopeLabel:=scope="*" ? (isLangChinese() ? "全局" : "Global") : "Chrome"
    LV_Add("", arrows, mouseGesture_actionName(action, path), scopeLabel)
    settingsGuiGestureBuiltinRules.Push({scope:scope, path:path, action:action
        , kind:"send", value:shortcut, name:mouseGesture_actionName(action, path)})
}

settingsGui_reloadGestureRules(){
    global mouseGestureRules, settingsGuiGestureRules
    global settingsGuiGestureRulesDiskSignature
    mouseGesture_loadRules()
    settingsGuiGestureRules:=[]
    for _, rule in mouseGestureRules
        settingsGuiGestureRules.Push(rule.Clone())
    settingsGuiGestureRulesDiskSignature:=mouseGesture_rulesSignature(mouseGestureRules)
    settingsGui_refreshGestureList()
}

settingsGui_gestureSelectedIndex(){
    global settingsGuiGestureBuiltinRows
    Gui, SettingsGui:Default
    Gui, SettingsGui:ListView, SettingsGestureList
    selected:=LV_GetNext()
    return selected>settingsGuiGestureBuiltinRows ? selected-settingsGuiGestureBuiltinRows : 0
}

settingsGui_gestureSelectedBuiltin(){
    global settingsGuiGestureBuiltinRows, settingsGuiGestureBuiltinRules
    Gui, SettingsGui:Default
    Gui, SettingsGui:ListView, SettingsGestureList
    selected:=LV_GetNext()
    return selected>0 && selected<=settingsGuiGestureBuiltinRows
        ? settingsGuiGestureBuiltinRules[selected] : ""
}

settingsGui_gestureEdit(index:=0, builtin:=""){
    global settingsGuiHwnd, settingsGuiGestureRules, settingsGuiGestureEditIndex, settingsGuiGestureEditorHwnd
    global settingsGuiGestureEditingBuiltin
    if(index && !IsObject(settingsGuiGestureRules[index]))
        return
    if(!index && settingsGuiGestureRules.Length()>=64)
    {
        message:=isLangChinese() ? "最多支持 64 条自定义手势。" : "Up to 64 custom gestures are supported."
        MsgBox, 0x40030, CapsLock+, %message%
        return
    }
    settingsGuiGestureEditIndex:=index
    settingsGuiGestureEditingBuiltin:=IsObject(builtin) ? builtin : ""
    rule:=index ? settingsGuiGestureRules[index] : IsObject(builtin) ? builtin
        : {name:"", scope:"chrome.exe", path:"", kind:"send", value:""}
    chinese:=isLangChinese()
    title:=chinese ? (index || IsObject(builtin) ? "编辑鼠标手势" : "新增鼠标手势")
        : (index || IsObject(builtin) ? "Edit mouse gesture" : "Add mouse gesture")
    nameLabel:=chinese ? "行为名称（中央提示）" : "Action name (center hint)"
    appLabel:=chinese ? "适用应用进程（如 chrome.exe；* 表示全局）" : "Application process (e.g. chrome.exe; * = global)"
    pathLabel:=chinese ? "手势方向（可输入 U/D/L/R，或点击箭头）" : "Gesture path (U/D/L/R, or click arrows)"
    valueLabel:=chinese ? "点击框后按下 Ctrl / Alt / Shift + 主键" : "Click the box, then press Ctrl / Alt / Shift + a key"
    clearLabel:=chinese ? "清空" : "Clear"
    legacyHint:=chinese ? "旧规则无法直接录入；请重新按快捷键，或取消保留原规则。" : "Legacy rule cannot be captured; record a new shortcut or Cancel."
    saveLabel:=chinese ? "确定" : "OK"
    cancelLabel:=chinese ? "取消" : "Cancel"
    browseLabel:=chinese ? "选择程序..." : "Browse..."
    lockedOptions:=IsObject(builtin) ? "Disabled" : ""
    Gui, GestureEditor:New, +OwnerSettingsGui -MaximizeBox -MinimizeBox +HwndsettingsGuiGestureEditorHwnd, %title%
    Gui, GestureEditor:Margin, 20, 16
    Gui, GestureEditor:Color, F7F8FB
    Gui, GestureEditor:Font, s9 c252A31, Microsoft YaHei UI
    Gui, GestureEditor:Add, Text, x20 y18 w420 h22, %nameLabel%
    Gui, GestureEditor:Add, Edit, x20 y42 w440 h29 vGestureRuleName, % rule.name
    Gui, GestureEditor:Add, Text, x20 y82 w420 h22, %appLabel%
    Gui, GestureEditor:Add, Edit, x20 y106 w325 h29 vGestureRuleScope, % rule.scope
    Gui, GestureEditor:Add, Button, x355 y106 w105 h29 %lockedOptions% gGestureEditorBrowse, %browseLabel%
    Gui, GestureEditor:Add, Text, x20 y148 w420 h22, %pathLabel%
    Gui, GestureEditor:Add, Edit, x20 y172 w275 h29 vGestureRulePath, % rule.path
    Gui, GestureEditor:Add, Button, x305 y172 w36 h29 %lockedOptions% gGestureEditorUp, ↑
    Gui, GestureEditor:Add, Button, x345 y172 w36 h29 %lockedOptions% gGestureEditorDown, ↓
    Gui, GestureEditor:Add, Button, x385 y172 w36 h29 %lockedOptions% gGestureEditorLeft, ←
    Gui, GestureEditor:Add, Button, x425 y172 w36 h29 %lockedOptions% gGestureEditorRight, →
    Gui, GestureEditor:Add, Text, x20 y218 w440 h22, %valueLabel%
    shortcut:=rule.kind="send" ? rule.value
        : (rule.kind="close" && rule.scope="*" && rule.path="DL" ? "!{F4}" : "")
    hotkey:=settingsGui_shortcutToHotkey(shortcut)
    Gui, GestureEditor:Add, Hotkey, x20 y242 w325 h29 vGestureRuleHotkey, %hotkey%
    Gui, GestureEditor:Add, Button, x355 y242 w105 h29 gGestureEditorClearHotkey, %clearLabel%
    if(index && ((rule.kind!="send" && !(rule.kind="close" && rule.scope="*" && rule.path="DL"))
        || (shortcut!="" && hotkey="")))
        Gui, GestureEditor:Add, Text, x20 y278 w440 h25 c895D69, %legacyHint%
    Gui, GestureEditor:Add, Button, x246 y310 w102 h32 gGestureEditorCancel, %cancelLabel%
    Gui, GestureEditor:Add, Button, x358 y310 w102 h32 Default gGestureEditorSave, %saveLabel%
    if(IsObject(builtin))
    {
        ; A default is edited as an override of its original scope and path.
        GuiControl, GestureEditor:+ReadOnly, GestureRuleScope
        GuiControl, GestureEditor:+ReadOnly, GestureRulePath
    }
    Gui, GestureEditor:Show, w480 h350 Center, %title%
    ; Keep the main window usable if creating or showing the editor fails.
    Gui, SettingsGui:+Disabled
    WinActivate, ahk_id %settingsGuiGestureEditorHwnd%
    GuiControl, GestureEditor:Focus, GestureRuleHotkey
}

settingsGui_shortcutToHotkey(shortcut){
    modifiers:=""
    shortcut:=Trim(shortcut)
    Loop
    {
        char:=SubStr(shortcut, 1, 1)
        if(char!="^" && char!="!" && char!="+")
            break
        modifiers.=char
        shortcut:=SubStr(shortcut, 2)
    }
    if(RegExMatch(shortcut, "^\{([^{}]+)\}$", match))
        shortcut:=match1
    if(shortcut="" || InStr(shortcut, "{") || InStr(shortcut, "}"))
        return ""
    if(StrLen(shortcut)>1 && !RegExMatch(shortcut, "i)^(F\d{1,2}|[A-Z][A-Z0-9]*)$"))
        return ""
    return modifiers . shortcut
}

settingsGui_hotkeyToShortcut(hotkey){
    modifiers:=""
    hotkey:=Trim(hotkey)
    Loop
    {
        char:=SubStr(hotkey, 1, 1)
        if(char!="^" && char!="!" && char!="+")
            break
        modifiers.=char
        hotkey:=SubStr(hotkey, 2)
    }
    if(hotkey="")
        return ""
    if(InStr(hotkey, "{") || InStr(hotkey, "}"))
        return ""
    if(StrLen(hotkey)=1 && RegExMatch(hotkey, "i)^[a-z0-9]$"))
        key:=hotkey
    else if(StrLen(hotkey)=1)
    {
        vk:=GetKeyVK(hotkey)
        if(!vk)
            return ""
        key:="{vk" . Format("{:02X}", vk) . "}"
    }
    else
        key:="{" . hotkey . "}"
    return modifiers . key
}

settingsGui_gestureEditorClose(){
    global settingsGuiHwnd, settingsGuiGestureEditorHwnd, settingsGuiGestureEditingBuiltin
    Gui, GestureEditor:Destroy
    settingsGuiGestureEditorHwnd:=0
    settingsGuiGestureEditingBuiltin:=""
    Gui, SettingsGui:-Disabled
    WinActivate, ahk_id %settingsGuiHwnd%
}

settingsGui_gestureEditorSave(){
    global GestureRuleName, GestureRuleScope, GestureRulePath, GestureRuleHotkey
    global settingsGuiGestureRules, settingsGuiGestureEditIndex
    global settingsGuiGestureBuiltinRows
    global settingsGuiGestureEditingBuiltin
    Gui, GestureEditor:Submit, NoHide
    shortcut:=settingsGui_hotkeyToShortcut(GestureRuleHotkey)
    if(GestureRuleHotkey!="" && shortcut="")
    {
        message:=isLangChinese() ? "快捷键尚未录入完整，请按下主键后再保存。" : "Press a complete shortcut before saving."
        MsgBox, 0x40030, CapsLock+, %message%
        return
    }
    scope:=IsObject(settingsGuiGestureEditingBuiltin) ? settingsGuiGestureEditingBuiltin.scope : GestureRuleScope
    path:=IsObject(settingsGuiGestureEditingBuiltin) ? settingsGuiGestureEditingBuiltin.path : GestureRulePath
    keepCloseSemantics:=scope="*" && path="DL" && shortcut="!{F4}"
        && ((IsObject(settingsGuiGestureEditingBuiltin) && settingsGuiGestureEditingBuiltin.action=10)
            || (settingsGuiGestureEditIndex && settingsGuiGestureRules[settingsGuiGestureEditIndex].kind="close"))
    rule:=mouseGesture_makeRule(scope, path, keepCloseSemantics ? "close" : "send", shortcut, GestureRuleName)
    if(!IsObject(rule))
    {
        message:=isLangChinese() ? "规则无效：应用填写进程名（如 chrome.exe）或 *；方向为 1—8 段，快捷键最多 120 字符。" : "Invalid rule: use an .exe process or *, 1–8 directions, and a shortcut up to 120 characters."
        MsgBox, 0x40030, CapsLock+, %message%
        return
    }
    if(IsObject(settingsGuiGestureEditingBuiltin)
        && shortcut=settingsGuiGestureEditingBuiltin.value
        && rule.name=settingsGuiGestureEditingBuiltin.name)
    {
        ; Saving an unchanged default must not create a redundant override.
        settingsGui_gestureEditorClose()
        return
    }
    for index, existing in settingsGuiGestureRules
    {
        if(index!=settingsGuiGestureEditIndex && existing.scope=rule.scope && existing.path=rule.path)
        {
            message:=isLangChinese() ? "同一应用与方向的规则已存在，请编辑原规则。" : "A rule for this application and path already exists."
            MsgBox, 0x40030, CapsLock+, %message%
            return
        }
    }
    if(settingsGuiGestureEditIndex)
        settingsGuiGestureRules[settingsGuiGestureEditIndex]:=rule
    else
        settingsGuiGestureRules.Push(rule)
    settingsGui_gestureEditorClose()
    settingsGui_refreshGestureList()
    Gui, SettingsGui:Default
    Gui, SettingsGui:ListView, SettingsGestureList
    selected:=settingsGuiGestureEditIndex ? settingsGuiGestureEditIndex : settingsGuiGestureRules.Length()
    LV_Modify(selected+settingsGuiGestureBuiltinRows, "Select Focus Vis")
}

settingsGui_loadPhrases(){
    global CLSets, settingsGuiPhrases

    settingsGuiPhrases:=[]
    if(IsObject(CLSets) && IsObject(CLSets.TabHotString))
    {
        for key,value in CLSets.TabHotString
        {
            settingsGuiPhrases.Push({trigger:key, replacement:settingsGui_decodePhraseValue(value)})
        }
    }
    settingsGui_refreshPhraseList()
    GuiControl, SettingsGui:, SettingsPhraseTrigger,
    GuiControl, SettingsGui:, SettingsPhraseReplacement,
}

settingsGui_refreshPhraseList(selectRow:=0){
    global settingsGuiPhrases

    Gui, SettingsGui:ListView, SettingsPhraseListView
    LV_Delete()
    for index,phrase in settingsGuiPhrases
        LV_Add("", phrase.trigger, phrase.replacement)
    LV_ModifyCol(1, 245)
    LV_ModifyCol(2, 245)
    if(selectRow && selectRow<=settingsGuiPhrases.MaxIndex())
        LV_Modify(selectRow, "Select Focus")
}

settingsGui_phraseSelection(){
    Gui, SettingsGui:ListView, SettingsPhraseListView
    return LV_GetNext(0)
}

settingsGui_validatePhrase(trigger, replacement, currentRow:=0){
    global settingsGuiPhrases

    trigger:=Trim(trigger)
    if(trigger="")
    {
        message:=isLangChinese() ? "请输入触发词。" : "Enter a trigger."
        MsgBox, 0x40030, CapsLock+, %message%
        GuiControl, SettingsGui:Focus, SettingsPhraseTrigger
        return false
    }
    if(InStr(trigger, "=") || InStr(trigger, "`n") || InStr(trigger, "`r"))
    {
        message:=isLangChinese() ? "触发词不能包含等号或换行。" : "A trigger cannot contain '=' or a line break."
        MsgBox, 0x40030, CapsLock+, %message%
        GuiControl, SettingsGui:Focus, SettingsPhraseTrigger
        return false
    }
    if(replacement="")
    {
        message:=isLangChinese() ? "请输入替换内容。" : "Enter replacement text."
        MsgBox, 0x40030, CapsLock+, %message%
        GuiControl, SettingsGui:Focus, SettingsPhraseReplacement
        return false
    }
    for index,phrase in settingsGuiPhrases
    {
        if(index!=currentRow && phrase.trigger=trigger)
        {
            message:=isLangChinese() ? "这个触发词已经存在。" : "That trigger already exists."
            MsgBox, 0x40030, CapsLock+, %message%
            GuiControl, SettingsGui:Focus, SettingsPhraseTrigger
            return false
        }
    }
    return true
}

settingsGui_phraseLoadSelected(){
    global settingsGuiPhrases

    row:=settingsGui_phraseSelection()
    if(!row || !IsObject(settingsGuiPhrases[row]))
        return
    GuiControl, SettingsGui:, SettingsPhraseTrigger, % settingsGuiPhrases[row].trigger
    GuiControl, SettingsGui:, SettingsPhraseReplacement, % settingsGuiPhrases[row].replacement
}

settingsGui_phraseAdd(){
    global settingsGuiPhrases

    GuiControlGet, trigger, SettingsGui:, SettingsPhraseTrigger
    GuiControlGet, replacement, SettingsGui:, SettingsPhraseReplacement
    if(!settingsGui_validatePhrase(trigger, replacement))
        return
    settingsGuiPhrases.Push({trigger:Trim(trigger), replacement:replacement})
    settingsGui_refreshPhraseList()
    Gui, SettingsGui:ListView, SettingsPhraseListView
    LV_Modify(0, "-Select -Focus")
    GuiControl, SettingsGui:, SettingsPhraseTrigger,
    GuiControl, SettingsGui:, SettingsPhraseReplacement,
    GuiControl, SettingsGui:Focus, SettingsPhraseTrigger
    GuiControl, SettingsGui:, SettingsGuiStatus,
}

settingsGui_phraseDelete(){
    global settingsGuiPhrases

    row:=settingsGui_phraseSelection()
    if(!row || !IsObject(settingsGuiPhrases[row]))
    {
        message:=isLangChinese() ? "请先选择要删除的常用语。" : "Select a phrase to delete first."
        MsgBox, 0x40030, CapsLock+, %message%
        return
    }
    settingsGuiPhrases.Remove(row)
    settingsGui_refreshPhraseList()
    GuiControl, SettingsGui:, SettingsPhraseTrigger,
    GuiControl, SettingsGui:, SettingsPhraseReplacement,
}

settingsGui_encodePhraseValue(value){
    StringReplace, normalized, value, `r`n, `n, All
    StringReplace, normalized, normalized, `r, , All
    StringReplace, encoded, normalized, \n, \`n, All
    StringReplace, encoded, encoded, `n, \n, All
    return encoded
}

settingsGui_decodePhraseValue(value){
    StringReplace, decoded, value, \n, `n, All
    StringReplace, decoded, decoded, \`n, \n, All
    return decoded
}

settingsGui_applyPhraseEditor(){
    global settingsGuiPhrases

    row:=settingsGui_phraseSelection()
    if(!row || !IsObject(settingsGuiPhrases[row]))
        return true
    GuiControlGet, trigger, SettingsGui:, SettingsPhraseTrigger
    GuiControlGet, replacement, SettingsGui:, SettingsPhraseReplacement
    if(!settingsGui_validatePhrase(trigger, replacement, row))
        return false
    settingsGuiPhrases[row].trigger:=Trim(trigger)
    settingsGuiPhrases[row].replacement:=replacement
    settingsGui_refreshPhraseList(row)
    return true
}

settingsGui_savePhrases(){
    global CLSets, settingsGuiPhrases

    if(!settingsGui_applyPhraseEditor())
        return false
    if(!IsObject(CLSets.TabHotString))
        CLSets.TabHotString:={}
    for key,value in CLSets.TabHotString
        IniDelete, CapsLock+settings.ini, TabHotString, %key%

    CLSets.TabHotString:={}
    if(!IsObject(CLSets.length))
        CLSets.length:={}
    CLSets.length.TabHotString:=0
    for index,phrase in settingsGuiPhrases
    {
        encodedValue:=settingsGui_encodePhraseValue(phrase.replacement)
        phraseTrigger:=phrase.trigger
        IniWrite, %encodedValue%, CapsLock+settings.ini, TabHotString, %phraseTrigger%
        CLSets.TabHotString[phraseTrigger]:=encodedValue
        CLSets.length.TabHotString++
    }
    SetTimer, hotStringInit, -1
    savedText:=isLangChinese() ? "常用语已保存并立即生效。" : "Phrases saved and applied."
    GuiControl, SettingsGui:, SettingsGuiStatus, %savedText%
    return true
}

settingsGui_cleanupConfigDefaults(){
    global CLSets

    ; Qbar 样式现在完全使用 lib_clQ 的内置回退值，删除旧配置中的所有样式键。
    styleHasValues:=false
    if(IsObject(CLSets) && IsObject(CLSets.QStyle))
    {
        for key,value in CLSets.QStyle
        {
            styleHasValues:=true
            break
        }
    }
    if(styleHasValues)
        settingsGui_restoreQbarDefaults()

    if(!IsObject(CLSets) || !IsObject(CLSets.Global))
        return

    if(CLSets.Global.autostart="0")
        IniDelete, CapsLock+settings.ini, Global, autostart
    if(CLSets.Global.loadingAnimation="1")
        IniDelete, CapsLock+settings.ini, Global, loadingAnimation
    if(CLSets.Global.allowClipboard="1")
        IniDelete, CapsLock+settings.ini, Global, allowClipboard
    if(CLSets.Global.imeGlobalSync="0")
        IniDelete, CapsLock+settings.ini, Global, imeGlobalSync
    if(CLSets.Global.mouseSpeed="3")
        IniDelete, CapsLock+settings.ini, Global, mouseSpeed
    if(CLSets.Global.default_hotkey_scheme="capslox")
        IniDelete, CapsLock+settings.ini, Global, default_hotkey_scheme
    if(CLSets.Global.winPinSoundEnabled="1")
        IniDelete, CapsLock+settings.ini, Global, winPinSoundEnabled
    if(CLSets.Global.winPinSoundFile="")
        IniDelete, CapsLock+settings.ini, Global, winPinSoundFile
    if(CLSets.Global.qbarExternalApp="builtin")
        IniDelete, CapsLock+settings.ini, Global, qbarExternalApp
    if(CLSets.Global.mouseGestureEnabled="1")
        IniDelete, CapsLock+settings.ini, Global, mouseGestureEnabled
    if(CLSets.Global.mouseGestureDrawTrail="1")
        IniDelete, CapsLock+settings.ini, Global, mouseGestureDrawTrail
    if(CLSets.Global.mouseGestureThreshold="25")
        IniDelete, CapsLock+settings.ini, Global, mouseGestureThreshold
    if(CLSets.Global.mouseGestureTimeout="1000")
        IniDelete, CapsLock+settings.ini, Global, mouseGestureTimeout

    if(CLSets.Global.winPinBorderColor!=""
        && winPinBorder_tryParseColor(CLSets.Global.winPinBorderColor, normalizedColor)
        && normalizedColor="00ADEF")
        IniDelete, CapsLock+settings.ini, Global, winPinBorderColor

    externalPath:=CLSets.Global.externalAppPath
    if(externalPath="")
        externalPath:=CLSets.Global.listaryPath
    if(externalPath!="")
    {
        if(CLSets.Global.externalAppPath="")
        {
            IniWrite, %externalPath%, CapsLock+settings.ini, Global, externalAppPath
            CLSets.Global.externalAppPath:=externalPath
        }
    }
    else
        IniDelete, CapsLock+settings.ini, Global, externalAppPath

    if(CLSets.Global.qbarExternalApp="listary")
    {
        IniWrite, external, CapsLock+settings.ini, Global, qbarExternalApp
        CLSets.Global.qbarExternalApp:="external"
    }
    else if(CLSets.Global.qbarExternalApp="" && IsObject(CLSets.Keys)
        && (InStr(CLSets.Keys.caps_q, "qbarListary") || InStr(CLSets.Keys.caps_q, "qbarExternalApp") || InStr(CLSets.Keys.caps_q, "listary")))
    {
        IniWrite, external, CapsLock+settings.ini, Global, qbarExternalApp
        CLSets.Global.qbarExternalApp:="external"
    }
    IniDelete, CapsLock+settings.ini, Global, listaryPath
    keysSet_applyQbarExternalApp()
}

settingsGui_setPage(page){
    global settingsGuiPage

    generalControls:="SettingsGeneralTitle|SettingsGeneralDescription|SettingsAutostart|SettingsLoadingAnimation|SettingsAllowClipboard|SettingsImeGlobalSync|SettingsMouseSpeedLabel|SettingsMouseSpeed"
    hotkeysControls:="SettingsHotkeysTitle|SettingsHotkeysDescription|SettingsSchemeLabel|SettingsHotkeyScheme|SettingsHotkeysHint"
    pinControls:="SettingsPinTitle|SettingsPinDescription|SettingsPinColorLabel|SettingsPinColorPreview|SettingsPinColorEdit|SettingsPinChooseColor|SettingsPinColorHint|SettingsPinSoundEnabled|SettingsPinSoundFileLabel|SettingsPinSoundFile|SettingsPinChooseSound|SettingsPinSoundDefaultHint"
    qbarControls:="SettingsQbarTitle|SettingsQbarDescription|SettingsQbarExternalAppLabel|SettingsQbarExternalApp|SettingsQbarExternalAppHint|SettingsQbarExternalPathLabel|SettingsQbarExternalPath|SettingsQbarChooseExternalPath|SettingsQbarExternalPathHint"
    phrasesControls:="SettingsPhrasesTitle|SettingsPhrasesDescription|SettingsPhraseListView|SettingsPhraseTriggerLabel|SettingsPhraseReplacementLabel|SettingsPhraseTrigger|SettingsPhraseReplacement|SettingsPhraseAddButton|SettingsPhraseDeleteButton"
    gestureControls:="SettingsGesturesTitle|SettingsGesturesDescription|SettingsGestureEnabled|SettingsGestureDrawTrail|SettingsGestureThresholdLabel|SettingsGestureThreshold|SettingsGestureThresholdHint|SettingsGestureReleaseHint|SettingsGestureList|SettingsGestureAdd|SettingsGestureEdit|SettingsGestureDelete"
    desktopControls:="SettingsDesktopTitle|SettingsDesktopDescription|SettingsDesktopAutoMatch|SettingsDesktopProfileLabel|SettingsDesktopProfileSelect|SettingsDesktopDeleteProfileBtn|SettingsDesktopSlotList|SettingsDesktopSaveBtn|SettingsDesktopRestoreBtn|SettingsDesktopSetDefaultBtn|SettingsDesktopRenameBtn|SettingsDesktopDeleteBtn|SettingsDesktopDetailLabel|SettingsDesktopZoomBtn|SettingsDesktopPreviewPic|SettingsDesktopPreviewEmpty|SettingsDesktopDetail"
    if(page="pin")
    {
        settingsGuiPage:="pin"
        for index,controlName in StrSplit(generalControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(hotkeysControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(qbarControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(phrasesControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(gestureControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(desktopControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(pinControls, "|")
            GuiControl, SettingsGui:Show, %controlName%
        GuiControl, SettingsGui:Hide, SettingsNavGeneralHighlight
        GuiControl, SettingsGui:Hide, SettingsNavQbarHighlight
        GuiControl, SettingsGui:Hide, SettingsNavHotkeysHighlight
        GuiControl, SettingsGui:Hide, SettingsNavPhrasesHighlight
        GuiControl, SettingsGui:Hide, SettingsNavGesturesHighlight
        GuiControl, SettingsGui:Hide, SettingsNavDesktopHighlight
        GuiControl, SettingsGui:Show, SettingsNavPinHighlight
        GuiControl, SettingsGui:+c89919D, SettingsNavGeneral
        GuiControl, SettingsGui:+cFFFFFF, SettingsNavPin
        GuiControl, SettingsGui:+c89919D, SettingsNavQbar
        GuiControl, SettingsGui:+c89919D, SettingsNavHotkeys
        GuiControl, SettingsGui:+c89919D, SettingsNavPhrases
        GuiControl, SettingsGui:+c89919D, SettingsNavGestures
        GuiControl, SettingsGui:+c89919D, SettingsNavDesktop
    }
    else if(page="qbar")
    {
        settingsGuiPage:="qbar"
        for index,controlName in StrSplit(generalControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(hotkeysControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(pinControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(phrasesControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(gestureControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(desktopControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(qbarControls, "|")
            GuiControl, SettingsGui:Show, %controlName%
        GuiControlGet, qbarSelection, SettingsGui:, SettingsQbarExternalApp
        settingsGui_updateQbarExternalControls(qbarSelection=2)
        GuiControl, SettingsGui:Hide, SettingsNavGeneralHighlight
        GuiControl, SettingsGui:Hide, SettingsNavPinHighlight
        GuiControl, SettingsGui:Hide, SettingsNavHotkeysHighlight
        GuiControl, SettingsGui:Hide, SettingsNavPhrasesHighlight
        GuiControl, SettingsGui:Hide, SettingsNavGesturesHighlight
        GuiControl, SettingsGui:Hide, SettingsNavDesktopHighlight
        GuiControl, SettingsGui:Show, SettingsNavQbarHighlight
        GuiControl, SettingsGui:+c89919D, SettingsNavGeneral
        GuiControl, SettingsGui:+c89919D, SettingsNavPin
        GuiControl, SettingsGui:+cFFFFFF, SettingsNavQbar
        GuiControl, SettingsGui:+c89919D, SettingsNavHotkeys
        GuiControl, SettingsGui:+c89919D, SettingsNavPhrases
        GuiControl, SettingsGui:+c89919D, SettingsNavGestures
        GuiControl, SettingsGui:+c89919D, SettingsNavDesktop
    }
    else if(page="hotkeys")
    {
        settingsGuiPage:="hotkeys"
        for index,controlName in StrSplit(generalControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(pinControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(qbarControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(phrasesControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(gestureControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(desktopControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(hotkeysControls, "|")
            GuiControl, SettingsGui:Show, %controlName%
        GuiControl, SettingsGui:Hide, SettingsNavGeneralHighlight
        GuiControl, SettingsGui:Hide, SettingsNavPinHighlight
        GuiControl, SettingsGui:Hide, SettingsNavQbarHighlight
        GuiControl, SettingsGui:Hide, SettingsNavPhrasesHighlight
        GuiControl, SettingsGui:Hide, SettingsNavGesturesHighlight
        GuiControl, SettingsGui:Hide, SettingsNavDesktopHighlight
        GuiControl, SettingsGui:Show, SettingsNavHotkeysHighlight
        GuiControl, SettingsGui:+c89919D, SettingsNavGeneral
        GuiControl, SettingsGui:+c89919D, SettingsNavPin
        GuiControl, SettingsGui:+c89919D, SettingsNavQbar
        GuiControl, SettingsGui:+cFFFFFF, SettingsNavHotkeys
        GuiControl, SettingsGui:+c89919D, SettingsNavPhrases
        GuiControl, SettingsGui:+c89919D, SettingsNavGestures
        GuiControl, SettingsGui:+c89919D, SettingsNavDesktop
    }
    else if(page="phrases")
    {
        settingsGuiPage:="phrases"
        for index,controlName in StrSplit(generalControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(pinControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(qbarControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(hotkeysControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(gestureControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(desktopControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(phrasesControls, "|")
            GuiControl, SettingsGui:Show, %controlName%
        GuiControl, SettingsGui:Hide, SettingsNavGeneralHighlight
        GuiControl, SettingsGui:Hide, SettingsNavPinHighlight
        GuiControl, SettingsGui:Hide, SettingsNavQbarHighlight
        GuiControl, SettingsGui:Hide, SettingsNavHotkeysHighlight
        GuiControl, SettingsGui:Hide, SettingsNavGesturesHighlight
        GuiControl, SettingsGui:Hide, SettingsNavDesktopHighlight
        GuiControl, SettingsGui:Show, SettingsNavPhrasesHighlight
        GuiControl, SettingsGui:+c89919D, SettingsNavGeneral
        GuiControl, SettingsGui:+c89919D, SettingsNavPin
        GuiControl, SettingsGui:+c89919D, SettingsNavQbar
        GuiControl, SettingsGui:+c89919D, SettingsNavHotkeys
        GuiControl, SettingsGui:+cFFFFFF, SettingsNavPhrases
        GuiControl, SettingsGui:+c89919D, SettingsNavGestures
        GuiControl, SettingsGui:+c89919D, SettingsNavDesktop
    }
    else if(page="gestures")
    {
        settingsGuiPage:="gestures"
        for index,controlName in StrSplit(generalControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(pinControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(qbarControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(hotkeysControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(phrasesControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(desktopControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(gestureControls, "|")
            GuiControl, SettingsGui:Show, %controlName%
        GuiControl, SettingsGui:Hide, SettingsNavGeneralHighlight
        GuiControl, SettingsGui:Hide, SettingsNavPinHighlight
        GuiControl, SettingsGui:Hide, SettingsNavQbarHighlight
        GuiControl, SettingsGui:Hide, SettingsNavHotkeysHighlight
        GuiControl, SettingsGui:Hide, SettingsNavPhrasesHighlight
        GuiControl, SettingsGui:Hide, SettingsNavDesktopHighlight
        GuiControl, SettingsGui:Show, SettingsNavGesturesHighlight
        GuiControl, SettingsGui:+c89919D, SettingsNavGeneral
        GuiControl, SettingsGui:+c89919D, SettingsNavPin
        GuiControl, SettingsGui:+c89919D, SettingsNavQbar
        GuiControl, SettingsGui:+c89919D, SettingsNavHotkeys
        GuiControl, SettingsGui:+c89919D, SettingsNavPhrases
        GuiControl, SettingsGui:+cFFFFFF, SettingsNavGestures
        GuiControl, SettingsGui:+c89919D, SettingsNavDesktop
    }
    else if(page="desktop")
    {
        settingsGuiPage:="desktop"
        for index,controlName in StrSplit(generalControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(pinControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(qbarControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(hotkeysControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(phrasesControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(gestureControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(desktopControls, "|")
            GuiControl, SettingsGui:Show, %controlName%
        GuiControl, SettingsGui:Hide, SettingsNavGeneralHighlight
        GuiControl, SettingsGui:Hide, SettingsNavPinHighlight
        GuiControl, SettingsGui:Hide, SettingsNavQbarHighlight
        GuiControl, SettingsGui:Hide, SettingsNavHotkeysHighlight
        GuiControl, SettingsGui:Hide, SettingsNavPhrasesHighlight
        GuiControl, SettingsGui:Hide, SettingsNavGesturesHighlight
        GuiControl, SettingsGui:Show, SettingsNavDesktopHighlight
        GuiControl, SettingsGui:+c89919D, SettingsNavGeneral
        GuiControl, SettingsGui:+c89919D, SettingsNavPin
        GuiControl, SettingsGui:+c89919D, SettingsNavQbar
        GuiControl, SettingsGui:+c89919D, SettingsNavHotkeys
        GuiControl, SettingsGui:+c89919D, SettingsNavPhrases
        GuiControl, SettingsGui:+c89919D, SettingsNavGestures
        GuiControl, SettingsGui:+cFFFFFF, SettingsNavDesktop
        settingsGui_refreshDesktopProfiles()
    }
    else
    {
        settingsGuiPage:="general"
        for index,controlName in StrSplit(pinControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(hotkeysControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(qbarControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(phrasesControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(gestureControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(desktopControls, "|")
            GuiControl, SettingsGui:Hide, %controlName%
        for index,controlName in StrSplit(generalControls, "|")
            GuiControl, SettingsGui:Show, %controlName%
        GuiControl, SettingsGui:Hide, SettingsNavPinHighlight
        GuiControl, SettingsGui:Hide, SettingsNavQbarHighlight
        GuiControl, SettingsGui:Hide, SettingsNavHotkeysHighlight
        GuiControl, SettingsGui:Hide, SettingsNavPhrasesHighlight
        GuiControl, SettingsGui:Hide, SettingsNavGesturesHighlight
        GuiControl, SettingsGui:Hide, SettingsNavDesktopHighlight
        GuiControl, SettingsGui:Show, SettingsNavGeneralHighlight
        GuiControl, SettingsGui:+cFFFFFF, SettingsNavGeneral
        GuiControl, SettingsGui:+c89919D, SettingsNavPin
        GuiControl, SettingsGui:+c89919D, SettingsNavQbar
        GuiControl, SettingsGui:+c89919D, SettingsNavHotkeys
        GuiControl, SettingsGui:+c89919D, SettingsNavPhrases
        GuiControl, SettingsGui:+c89919D, SettingsNavGestures
        GuiControl, SettingsGui:+c89919D, SettingsNavDesktop
    }
    GuiControl, SettingsGui:, SettingsGuiStatus,
}

settingsGui_updateQbarExternalControls(showPath){
    global settingsGuiPage
    ; This helper also runs while loading settings on a different page.
    ; Never let Qbar's external-path controls leak across page boundaries.
    showPath:=showPath && settingsGuiPage="qbar"
    pathControls:="SettingsQbarExternalPathLabel|SettingsQbarExternalPath|SettingsQbarChooseExternalPath|SettingsQbarExternalPathHint"
    for index,controlName in StrSplit(pathControls, "|")
    {
        if(showPath)
            GuiControl, SettingsGui:Show, %controlName%
        else
            GuiControl, SettingsGui:Hide, %controlName%
    }
}

settingsGui_updateColorPreview(colorValue){
    if(!winPinBorder_tryParseColor(colorValue, normalizedColor))
        normalizedColor:="D9DEE5"
    GuiControl, SettingsGui:+c%normalizedColor%, SettingsPinColorPreview
    GuiControl, SettingsGui:, SettingsPinColorPreview, 100
}

settingsGui_save(){
    global CLSets, settingsGuiPage, SettingsAutostart, SettingsLoadingAnimation, SettingsAllowClipboard, SettingsImeGlobalSync, SettingsMouseSpeed, SettingsHotkeyScheme
    global SettingsPinColorEdit, SettingsPinSoundEnabled, SettingsPinSoundFile
    global SettingsQbarExternalApp, SettingsQbarExternalPath
    global SettingsGestureEnabled, SettingsGestureDrawTrail, SettingsGestureThreshold, SettingsGestureTimeout
    global SettingsDesktopAutoMatch
    global keyset, settingsGuiGestureRules, settingsGuiGestureRulesDiskSignature

    Gui, SettingsGui:Submit, NoHide
    if(mouseGesture_rulesSignature(mouseGesture_readRules())!=settingsGuiGestureRulesDiskSignature)
    {
        message:=isLangChinese() ? "鼠标手势规则已在其他地方修改。请关闭设置并重新打开，再保存更改。" : "Gesture rules changed outside Settings. Reopen Settings before saving."
        MsgBox, 0x40030, CapsLock+, %message%
        return false
    }
    oldHotkeyScheme:="capslox"
    if(IsObject(CLSets) && IsObject(CLSets.Global) && CLSets.Global.default_hotkey_scheme="capslock_plus")
        oldHotkeyScheme:="capslock_plus"
    colorValue:=Trim(SettingsPinColorEdit)
    if(!winPinBorder_tryParseColor(colorValue, normalizedColor))
    {
        message:=isLangChinese() ? "颜色格式无效。请输入 65, 131, 143 或 #fdfdfd。" : "Invalid color. Use 65, 131, 143 or #fdfdfd."
        MsgBox, 0x40030, CapsLock+, %message%
        return false
    }

    soundEnabled:=SettingsPinSoundEnabled ? 1 : 0
    soundFile:=Trim(SettingsPinSoundFile)
    if(soundFile!="" && !FileExist(soundFile))
    {
        message:=isLangChinese() ? "选择的音效文件不存在，请重新选择或恢复默认。" : "The selected sound file does not exist. Choose another file or reset it."
        MsgBox, 0x40030, CapsLock+, %message%
        return false
    }

    qbarExternalApp:=SettingsQbarExternalApp=2 ? "external" : "builtin"
    qbarKeyValue:=qbarExternalApp="external" ? "keyFunc_qbarExternalApp" : "keyFunc_qbar"
    externalPath:=Trim(SettingsQbarExternalPath)
    if(qbarExternalApp="external" && externalPath="")
    {
        message:=isLangChinese() ? "选择外部程序后必须填写程序路径。" : "Enter the external application's path before saving."
        MsgBox, 0x40030, CapsLock+, %message%
        GuiControl, SettingsGui:Focus, SettingsQbarExternalPath
        return false
    }
    if(qbarExternalApp="external" && !FileExist(externalPath))
    {
        message:=isLangChinese() ? "外部程序路径不存在，请重新选择。" : "The external application's path does not exist. Choose it again."
        MsgBox, 0x40030, CapsLock+, %message%
        return false
    }

    gestureEnabled:=SettingsGestureEnabled ? 1 : 0
    gestureDrawTrail:=SettingsGestureDrawTrail ? 1 : 0
    gestureThreshold:=SettingsGestureThreshold+0
    gestureTimeout:=SettingsGestureTimeout+0
    if(gestureThreshold<10 || gestureThreshold>100)
    {
        message:=isLangChinese() ? "鼠标手势移动阈值必须在 10 到 100 像素之间。" : "Gesture threshold must be between 10 and 100 pixels."
        MsgBox, 0x40030, CapsLock+, %message%
        GuiControl, SettingsGui:Focus, SettingsGestureThreshold
        return false
    }
    if(gestureTimeout<300 || gestureTimeout>5000)
    {
        message:=isLangChinese() ? "鼠标手势超时必须在 300 到 5000 毫秒之间。" : "Gesture timeout must be between 300 and 5000 ms."
        MsgBox, 0x40030, CapsLock+, %message%
        GuiControl, SettingsGui:Focus, SettingsGestureTimeout
        return false
    }
    if(!mouseGesture_validateRules(settingsGuiGestureRules))
    {
        message:=isLangChinese() ? "手势规则无效或重复，请检查应用、方向和动作。" : "Gesture rules are invalid or duplicated."
        MsgBox, 0x40030, CapsLock+, %message%
        return false
    }

    ; 内置 Qbar 不再暴露样式选项，切回内置模式时恢复项目原始样式。
    if(settingsGuiPage="qbar" && qbarExternalApp="builtin")
        settingsGui_restoreQbarDefaults()

    autostart:=SettingsAutostart ? 1 : 0
    loadingAnimation:=SettingsLoadingAnimation ? 1 : 0
    allowClipboard:=SettingsAllowClipboard ? 1 : 0
    imeGlobalSync:=SettingsImeGlobalSync ? 1 : 0
    mouseSpeed:=SettingsMouseSpeed
    hotkeyScheme:=SettingsHotkeyScheme=2 ? "capslock_plus" : "capslox"

    settingsGui_writeGlobalValue("autostart", autostart, 0)
    settingsGui_writeGlobalValue("loadingAnimation", loadingAnimation, 1)
    settingsGui_writeGlobalValue("allowClipboard", allowClipboard, 1)
    settingsGui_writeGlobalValue("imeGlobalSync", imeGlobalSync, 0)
    settingsGui_writeGlobalValue("mouseSpeed", mouseSpeed, 3)
    settingsGui_writeGlobalValue("default_hotkey_scheme", hotkeyScheme, "capslox")
    if(normalizedColor="00ADEF")
        IniDelete, CapsLock+settings.ini, Global, winPinBorderColor
    else
        IniWrite, %colorValue%, CapsLock+settings.ini, Global, winPinBorderColor
    settingsGui_writeGlobalValue("winPinSoundEnabled", soundEnabled, 1)
    settingsGui_writeGlobalValue("winPinSoundFile", soundFile, "")
    settingsGui_writeGlobalValue("qbarExternalApp", qbarExternalApp, "builtin")
    settingsGui_writeGlobalValue("externalAppPath", externalPath, "")
    settingsGui_writeGlobalValue("mouseGestureEnabled", gestureEnabled, 1)
    settingsGui_writeGlobalValue("mouseGestureDrawTrail", gestureDrawTrail, 1)
    settingsGui_writeGlobalValue("mouseGestureThreshold", gestureThreshold, 25)
    settingsGui_writeGlobalValue("mouseGestureTimeout", gestureTimeout, 1000)
    desktopAutoMatch:=SettingsDesktopAutoMatch ? 1 : 0
    settingsGui_writeGlobalValue("desktopIconsAutoMatch", desktopAutoMatch, 1)
    IniDelete, CapsLock+settings.ini, Global, listaryPath
    ; 显式保存 CapsLock+Q 的路由，避免删除默认键后旧运行实例仍保留外部程序路由。
    IniWrite, %qbarKeyValue%, CapsLock+settings.ini, Keys, caps_q
    if(!mouseGesture_saveRules(settingsGuiGestureRules))
        return false
    settingsGuiGestureRulesDiskSignature:=mouseGesture_rulesSignature(settingsGuiGestureRules)

    if(!IsObject(CLSets.Global))
        CLSets.Global:={}
    CLSets.Global.autostart:=autostart
    CLSets.Global.loadingAnimation:=loadingAnimation
    CLSets.Global.allowClipboard:=allowClipboard
    CLSets.Global.imeGlobalSync:=imeGlobalSync
    CLSets.Global.mouseSpeed:=mouseSpeed
    CLSets.Global.default_hotkey_scheme:=hotkeyScheme
    CLSets.Global.winPinBorderColor:=colorValue
    CLSets.Global.winPinSoundEnabled:=soundEnabled
    CLSets.Global.winPinSoundFile:=soundFile
    CLSets.Global.qbarExternalApp:=qbarExternalApp
    CLSets.Global.externalAppPath:=externalPath
    CLSets.Global.mouseGestureEnabled:=gestureEnabled
    CLSets.Global.mouseGestureDrawTrail:=gestureDrawTrail
    CLSets.Global.mouseGestureThreshold:=gestureThreshold
    CLSets.Global.mouseGestureTimeout:=gestureTimeout
    CLSets.Global.desktopIconsAutoMatch:=desktopAutoMatch
    ; 两套布局会为缺失按键补不同的默认值。切换布局时必须先从 INI
    ; 重新建立 Keys 对象，否则旧布局已经补齐的值会阻止新布局生效。
    if(oldHotkeyScheme!=hotkeyScheme)
    {
        CLSets.length.Keys:=""
        settingsSectionInit("Keys")
    }
    if(!IsObject(CLSets.Keys))
        CLSets.Keys:={}
    CLSets.Keys.caps_q:=qbarKeyValue
    if(IsObject(keyset))
        keyset.caps_q:=qbarKeyValue
    keysSet_applyQbarExternalApp()
    winPinBorder_refreshSettings()
    settingsGui_updateColorPreview(colorValue)
    mouseGesture_applySettings()
    imeSync_refreshSettings()
    desktopIcons_refreshSettings()
    if(IsLabel("globalSettings"))
    {
        settingsTimerLabel:="globalSettings"
        SetTimer, %settingsTimerLabel%, -1
    }
    if(IsLabel("keysInit"))
    {
        settingsTimerLabel:="keysInit"
        SetTimer, %settingsTimerLabel%, -1
    }
    ; keysInit 可能会被设置文件监控延后触发，再补一次路由同步，确保切换后无需 F5。
    SetTimer, settingsGuiApplyQbarRoute, -120
    if(IsLabel("mouseSpeedInit"))
    {
        settingsTimerLabel:="mouseSpeedInit"
        SetTimer, %settingsTimerLabel%, -1
    }

    if(settingsGuiPage="qbar")
        savedText:=isLangChinese() ? "设置已保存，Qbar 路由已立即切换。" : "Saved. Qbar routing switched immediately."
    else
        savedText:=isLangChinese() ? "设置已保存并立即生效。" : "Settings saved and applied."
    GuiControl, SettingsGui:, SettingsGuiStatus, %savedText%
    return true
}

settingsGui_writeGlobalValue(key, value, defaultValue){
    if(value=defaultValue)
        IniDelete, CapsLock+settings.ini, Global, %key%
    else
        IniWrite, %value%, CapsLock+settings.ini, Global, %key%
}

settingsGui_restoreQbarDefaults(){
    global CLSets, needInitQ
    styleChanged:=false
    if(IsObject(CLSets.QStyle))
    {
        for key,value in CLSets.QStyle
        {
            IniDelete, CapsLock+settings.ini, QStyle, %key%
            styleChanged:=true
        }
    }
    CLSets.QStyle:={}
    if(styleChanged)
        needInitQ:=1
}

settingsGui_chooseColor(ownerHwnd, initialColor){
    static customColors
    VarSetCapacity(customColors, 64, 0)
    if(!winPinBorder_tryParseColor(initialColor, normalizedColor))
        normalizedColor:="00ADEF"

    red:=("0x" . SubStr(normalizedColor, 1, 2))+0
    green:=("0x" . SubStr(normalizedColor, 3, 2))+0
    blue:=("0x" . SubStr(normalizedColor, 5, 2))+0
    colorRef:=red | (green << 8) | (blue << 16)

    structSize:=A_PtrSize=8 ? 72 : 36
    ownerOffset:=A_PtrSize=8 ? 8 : 4
    resultOffset:=A_PtrSize=8 ? 24 : 12
    customOffset:=A_PtrSize=8 ? 32 : 16
    flagsOffset:=A_PtrSize=8 ? 40 : 20
    VarSetCapacity(chooseColor, structSize, 0)
    NumPut(structSize, chooseColor, 0, "UInt")
    NumPut(ownerHwnd, chooseColor, ownerOffset, "Ptr")
    NumPut(colorRef, chooseColor, resultOffset, "UInt")
    NumPut(&customColors, chooseColor, customOffset, "Ptr")
    NumPut(0x103, chooseColor, flagsOffset, "UInt") ; CC_RGBINIT | CC_FULLOPEN

    if(!DllCall("Comdlg32\ChooseColorW", "Ptr", &chooseColor))
        return ""
    selected:=NumGet(chooseColor, resultOffset, "UInt")
    return (selected & 0xFF) . ", " . ((selected >> 8) & 0xFF) . ", " . ((selected >> 16) & 0xFF)
}

settingsGuiOpenFromTray:
settingsGui_show()
return

SettingsGuiColorChanged:
GuiControlGet, changedColor, SettingsGui:, SettingsPinColorEdit
settingsGui_updateColorPreview(changedColor)
return

SettingsGuiChooseColor:
GuiControlGet, currentColor, SettingsGui:, SettingsPinColorEdit
selectedColor:=settingsGui_chooseColor(settingsGuiHwnd, currentColor)
if(selectedColor!="")
{
    GuiControl, SettingsGui:, SettingsPinColorEdit, %selectedColor%
    settingsGui_updateColorPreview(selectedColor)
}
return

SettingsGuiShowGeneral:
settingsGui_setPage("general")
return

SettingsGuiShowPin:
settingsGui_setPage("pin")
return

SettingsGuiShowQbar:
settingsGui_setPage("qbar")
return

SettingsGuiShowHotkeys:
settingsGui_setPage("hotkeys")
return

SettingsGuiShowPhrases:
settingsGui_setPage("phrases")
return

SettingsGuiShowGestures:
settingsGui_setPage("gestures")
return

SettingsGuiShowDesktop:
settingsGui_setPage("desktop")
return

settingsGui_refreshDesktopProfiles(preserveKey:=""){
    global settingsGuiDesktopProfiles
    settingsGuiDesktopProfiles:=desktopIcons_listProfiles()
    listItems:=""
    selectedIdx:=1
    for idx, prof in settingsGuiDesktopProfiles
    {
        tag:=prof.isCurrent ? (isLangChinese() ? " [当前]" : " [Current]") : ""
        if(idx > 1)
            listItems.="|"
        listItems.=prof.label . tag
        if(preserveKey != "" && prof.key = preserveKey)
            selectedIdx:=idx
    }
    GuiControl, SettingsGui:, SettingsDesktopProfileSelect, |%listItems%
    GuiControl, SettingsGui:Choose, SettingsDesktopProfileSelect, %selectedIdx%
    settingsGui_refreshDesktopSlots(1)
    return
}

settingsGui_getSelectedDesktopProfile(){
    global settingsGuiDesktopProfiles
    GuiControlGet, idx, SettingsGui:, SettingsDesktopProfileSelect
    idx:=idx + 0
    if(idx < 1 || idx > settingsGuiDesktopProfiles.Length())
        idx:=1
    return settingsGuiDesktopProfiles[idx]
}

settingsGui_getSelectedDesktopSlot(){
    Gui, SettingsGui:Default
    Gui, SettingsGui:ListView, SettingsDesktopSlotList
    row:=LV_GetNext(0, "F")
    if(row < 1 || row > 3)
        row:=LV_GetNext(0)
    if(row < 1 || row > 3)
        row:=1
    return row
}

settingsGui_refreshDesktopSlots(selectSlot:=0){
    prof:=settingsGui_getSelectedDesktopProfile()
    if(!IsObject(prof))
        return
    if(selectSlot < 1 || selectSlot > 3)
        selectSlot:=settingsGui_getSelectedDesktopSlot()

    activeSlot:=desktopIcons_getActiveSlot(prof.key)
    chinese:=isLangChinese()

    Gui, SettingsGui:Default
    Gui, SettingsGui:ListView, SettingsDesktopSlotList
    LV_Delete()
    Loop, 3
    {
        meta:=desktopIcons_getSlotMeta(prof.key, A_Index)
        isDef:=(meta.hasData && A_Index = activeSlot)
        slotPrefix:=isDef ? "★ " : "    "
        slotCol:=slotPrefix . (chinese ? "布局 " : "Slot ") . A_Index
        savedStr:=meta.hasData ? meta.savedAt : "-"
        if(isDef)
            statusStr:=chinese ? "★ 默认方案" : "* Default"
        else if(meta.hasData)
            statusStr:=chinese ? "已保存" : "Saved"
        else
            statusStr:=chinese ? "未保存" : "Empty"
        LV_Add("", slotCol, meta.name, meta.count, savedStr, statusStr)
    }
    LV_ModifyCol(1, 78)
    LV_ModifyCol(2, 148)
    LV_ModifyCol(3, 56)
    LV_ModifyCol(4, 174)
    LV_ModifyCol(5, 114)
    LV_Modify(selectSlot, "Select Focus Vis")
    settingsGui_refreshDesktopDetail(selectSlot)
    return
}

settingsGui_refreshDesktopDetail(slot:=0){
    global settingsGuiPage, settingsGuiUseGdiScaled
    prof:=settingsGui_getSelectedDesktopProfile()
    if(!IsObject(prof))
        return
    if(slot < 1 || slot > 3)
        slot:=settingsGui_getSelectedDesktopSlot()

    meta:=desktopIcons_getSlotMeta(prof.key, slot)
    imgPath:=meta.hasData ? desktopIcons_ensurePreview(prof.key, slot) : ""
    hasImg:=(imgPath != "" && FileExist(imgPath))
    chinese:=isLangChinese()

    if(settingsGuiPage="desktop")
    {
        if(hasImg)
        {
            ; 按 300x167 缩略图框等比居中放置截图
            desktopIcons_getImageSize(imgPath, imgW, imgH)
            if(imgW <= 0 || imgH <= 0)
            {
                imgW:=16
                imgH:=9
            }
            boxW:=304
            boxH:=171
            scaleW:=boxW / imgW
            scaleH:=boxH / imgH
            scale:=scaleW < scaleH ? scaleW : scaleH
            drawW:=Round(imgW * scale)
            drawH:=Round(imgH * scale)
            if(drawW < 10)
                drawW:=boxW
            if(drawH < 10)
                drawH:=boxH
            drawX:=228 + Round((boxW - drawW) / 2)
            drawY:=338 + Round((boxH - drawH) / 2)
            ; 必须在与 SettingsGui 一致的 DPI 上下文（GDISCALED -5）下执行 MoveDraw 和加载位图，
            ; 否则高分屏下坐标系错位一半导致缩略图飞到左上角且被裁切。
            oldPreviewDpi:=0
            if(settingsGuiUseGdiScaled)
            {
                oldPreviewDpi:=DllCall("user32\SetThreadDpiAwarenessContext", "Ptr", -5, "Ptr")
                picW:=drawW
                picH:=drawH
            }
            else
            {
                picW:=Round(drawW * A_ScreenDPI / 96)
                picH:=Round(drawH * A_ScreenDPI / 96)
            }

            GuiControl, SettingsGui:Hide, SettingsDesktopPreviewEmpty
            GuiControl, SettingsGui:, SettingsDesktopPreviewPic, *w%picW% *h%picH% %imgPath%
            GuiControl, SettingsGui:MoveDraw, SettingsDesktopPreviewPic, x%drawX% y%drawY% w%drawW% h%drawH%
            GuiControl, SettingsGui:Show, SettingsDesktopPreviewPic
            if(oldPreviewDpi)
                DllCall("user32\SetThreadDpiAwarenessContext", "Ptr", oldPreviewDpi, "Ptr")
            GuiControl, SettingsGui:Enable, SettingsDesktopZoomBtn
        }
        else
        {
            GuiControl, SettingsGui:Hide, SettingsDesktopPreviewPic
            GuiControl, SettingsGui:Show, SettingsDesktopPreviewEmpty
            GuiControl, SettingsGui:Disable, SettingsDesktopZoomBtn
        }
    }

    if(!meta.hasData)
    {
        hint:=chinese
            ? "该槽位尚未保存布局。`r`n`r`n点击上方「保存当前到此」（仅当前分辨率档位可用）或按 Caps+Alt+F9 保存当前桌面并生成预览截图。"
            : "This slot is empty.`r`n`r`nClick 'Save to slot' (current display profile) or press Caps+Alt+F9 to save and capture a preview."
        GuiControl, SettingsGui:, SettingsDesktopDetail, %hint%
        return
    }

    items:=desktopIcons_getSlotItems(prof.key, slot)
    isDef:=(desktopIcons_getActiveSlot(prof.key) = slot)
    defTag:=isDef ? (chinese ? "  [★ 默认]" : "  [* Default]") : ""
    header:=chinese
        ? "方案：" . meta.name . defTag . "`r`n分辨率：" . prof.label . "`r`n图标数：" . meta.count . " 个`r`n保存时间：" . meta.savedAt . "`r`n------------------------"
        : "Layout: " . meta.name . defTag . "`r`nDisplay: " . prof.label . "`r`nIcons: " . meta.count . "`r`nSaved: " . meta.savedAt . "`r`n------------------------"
    lines:=header . "`r`n"
    for idx, it in items
    {
        if(idx > 1)
            lines.="`r`n"
        lines.=it.name . "  (" . it.x . ", " . it.y . ")"
    }
    GuiControl, SettingsGui:, SettingsDesktopDetail, %lines%
    return
}

SettingsGuiDesktopProfileChanged:
settingsGui_refreshDesktopSlots(1)
return

SettingsGuiDesktopSlotChanged:
if(A_GuiEvent="DoubleClick")
{
    gosub, SettingsGuiDesktopZoomPreview
    return
}
if(A_GuiEvent="Normal" || A_GuiEvent="I")
    settingsGui_refreshDesktopDetail()
return

SettingsGuiDesktopZoomPreview:
prof:=settingsGui_getSelectedDesktopProfile()
slot:=settingsGui_getSelectedDesktopSlot()
if(!IsObject(prof))
    return
if(!desktopIcons_showZoomPreview(prof.key, prof.label, slot))
{
    statusText:=isLangChinese() ? "该槽位暂无预览截图，请先保存一次布局。" : "No preview image for this slot yet. Save the layout first."
    GuiControl, SettingsGui:, SettingsGuiStatus, %statusText%
}
return

SettingsGuiDesktopSaveSlot:
prof:=settingsGui_getSelectedDesktopProfile()
slot:=settingsGui_getSelectedDesktopSlot()
if(!IsObject(prof) || !prof.isCurrent)
{
    statusText:=isLangChinese() ? "只能将当前桌面保存到 [当前] 显示器/分辨率档位。" : "You can only save the current desktop to the [Current] display profile."
    GuiControl, SettingsGui:, SettingsGuiStatus, %statusText%
    return
}
if(desktopIcons_save(slot, true))
{
    settingsGui_refreshDesktopProfiles(prof.key)
    settingsGui_refreshDesktopSlots(slot)
    statusText:=isLangChinese() ? "已保存当前桌面到布局 " . slot . "。" : "Saved current desktop to Slot " . slot . "."
    GuiControl, SettingsGui:, SettingsGuiStatus, %statusText%
}
return

SettingsGuiDesktopRestoreSlot:
prof:=settingsGui_getSelectedDesktopProfile()
slot:=settingsGui_getSelectedDesktopSlot()
if(!IsObject(prof) || !prof.isCurrent)
{
    statusText:=isLangChinese() ? "仅可恢复与 [当前] 显示器/分辨率匹配的布局。" : "Only layouts matching the [Current] display profile can be restored."
    GuiControl, SettingsGui:, SettingsGuiStatus, %statusText%
    return
}
if(desktopIcons_restore(slot, true, false))
{
    settingsGui_refreshDesktopSlots(slot)
    statusText:=isLangChinese() ? "已恢复布局 " . slot . "。" : "Restored Slot " . slot . "."
    GuiControl, SettingsGui:, SettingsGuiStatus, %statusText%
}
return

SettingsGuiDesktopSetDefault:
prof:=settingsGui_getSelectedDesktopProfile()
slot:=settingsGui_getSelectedDesktopSlot()
if(!IsObject(prof))
    return
if(!desktopIcons_hasSavedSlot(prof.key, slot))
{
    statusText:=isLangChinese() ? "该槽位为空，请先保存布局再设为默认。" : "Slot is empty. Save a layout before setting it as default."
    GuiControl, SettingsGui:, SettingsGuiStatus, %statusText%
    return
}
desktopIcons_setActiveSlot(prof.key, slot)
settingsGui_refreshDesktopSlots(slot)
statusText:=isLangChinese() ? "已将布局 " . slot . " 设为该分辨率的默认方案。" : "Set Slot " . slot . " as the default for this display profile."
GuiControl, SettingsGui:, SettingsGuiStatus, %statusText%
return

SettingsGuiDesktopRenameSlot:
prof:=settingsGui_getSelectedDesktopProfile()
slot:=settingsGui_getSelectedDesktopSlot()
if(!IsObject(prof))
    return
meta:=desktopIcons_getSlotMeta(prof.key, slot)
promptTitle:=isLangChinese() ? "重命名布局方案" : "Rename layout"
promptMsg:=isLangChinese() ? "请输入布局 " . slot . " 的新名称：" : "Enter a new name for Slot " . slot . ":"
InputBox, newSlotName, %promptTitle%, %promptMsg%, , 340, 140, , , , , % meta.name
if(!ErrorLevel)
{
    desktopIcons_renameSlot(prof.key, slot, newSlotName)
    settingsGui_refreshDesktopSlots(slot)
    statusText:=isLangChinese() ? "已更新布局名称。" : "Layout name updated."
    GuiControl, SettingsGui:, SettingsGuiStatus, %statusText%
}
return

SettingsGuiDesktopDeleteProfile:
prof:=settingsGui_getSelectedDesktopProfile()
if(!IsObject(prof))
    return
if(!desktopIcons_profileHasAnySavedSlot(prof.key))
{
    statusText:=isLangChinese() ? "该分辨率档位下暂无已保存布局。" : "No saved layouts in this display profile."
    GuiControl, SettingsGui:, SettingsGuiStatus, %statusText%
    return
}
confirmTitle:=isLangChinese() ? "删除分辨率档位" : "Delete display profile"
confirmMsg:=isLangChinese()
    ? ("确定删除「" . prof.label . "」下的全部已保存布局及预览图吗？")
    : ("Delete all saved layouts and previews for """ . prof.label . """?")
MsgBox, 0x40024, %confirmTitle%, %confirmMsg%
IfMsgBox, Yes
{
    desktopIcons_deleteProfile(prof.key)
    settingsGui_refreshDesktopProfiles()
    statusText:=isLangChinese() ? ("已删除「" . prof.label . "」档位。") : ("Deleted profile """ . prof.label . """.")
    GuiControl, SettingsGui:, SettingsGuiStatus, %statusText%
}
return

SettingsGuiDesktopDeleteSlot:
prof:=settingsGui_getSelectedDesktopProfile()
slot:=settingsGui_getSelectedDesktopSlot()
if(!IsObject(prof))
    return
if(!desktopIcons_hasSavedSlot(prof.key, slot))
    return
desktopIcons_deleteSlot(prof.key, slot)
if(desktopIcons_profileHasAnySavedSlot(prof.key) || prof.isCurrent)
{
    settingsGui_refreshDesktopProfiles(prof.key)
    settingsGui_refreshDesktopSlots(slot)
}
else
{
    settingsGui_refreshDesktopProfiles()
}
statusText:=isLangChinese() ? "已删除布局 " . slot . "。" : "Deleted Slot " . slot . "."
GuiControl, SettingsGui:, SettingsGuiStatus, %statusText%
return

SettingsGuiGestureAdd:
settingsGui_gestureEdit()
return

SettingsGuiGestureEdit:
gestureRuleIndex:=settingsGui_gestureSelectedIndex()
if(gestureRuleIndex)
    settingsGui_gestureEdit(gestureRuleIndex)
else
{
    gestureBuiltin:=settingsGui_gestureSelectedBuiltin()
    if(IsObject(gestureBuiltin))
        settingsGui_gestureEdit(0, gestureBuiltin)
    else
    {
        message:=isLangChinese() ? "请先选择一条手势规则。" : "Select a gesture rule first."
        MsgBox, 0x40040, CapsLock+, %message%
    }
}
return

SettingsGuiGestureDelete:
gestureRuleIndex:=settingsGui_gestureSelectedIndex()
if(gestureRuleIndex)
{
    settingsGuiGestureRules.RemoveAt(gestureRuleIndex)
    settingsGui_refreshGestureList()
}
return

GestureEditorUp:
GestureEditorDown:
GestureEditorLeft:
GestureEditorRight:
direction:=A_ThisLabel="GestureEditorUp" ? "U" : A_ThisLabel="GestureEditorDown" ? "D" : A_ThisLabel="GestureEditorLeft" ? "L" : "R"
GuiControlGet, currentPath, GestureEditor:, GestureRulePath
GuiControl, GestureEditor:, GestureRulePath, % currentPath . direction
return

GestureEditorBrowse:
dialogTitle:=isLangChinese() ? "选择适用应用" : "Choose application"
FileSelectFile, selectedApp, 1, %A_ProgramFiles%, %dialogTitle%, Applications (*.exe)
if(selectedApp!="")
{
    SplitPath, selectedApp, selectedAppName
    GuiControl, GestureEditor:, GestureRuleScope, %selectedAppName%
}
return

GestureEditorClearHotkey:
GuiControl, GestureEditor:, GestureRuleHotkey,
GuiControl, GestureEditor:Focus, GestureRuleHotkey
return

GestureEditorSave:
settingsGui_gestureEditorSave()
return

GestureEditorCancel:
GestureEditorClose:
GestureEditorEscape:
settingsGui_gestureEditorClose()
return

SettingsGuiPhraseListChanged:
settingsGui_phraseLoadSelected()
return

SettingsGuiPhraseAdd:
settingsGui_phraseAdd()
return

SettingsGuiPhraseDelete:
settingsGui_phraseDelete()
return

SettingsGuiQbarExternalChanged:
GuiControlGet, qbarSelection, SettingsGui:, SettingsQbarExternalApp
settingsGui_updateQbarExternalControls(qbarSelection=2)
return

settingsGuiApplyQbarRoute:
keysSet_applyQbarExternalApp()
return

SettingsGuiChooseExternalPath:
GuiControlGet, currentExternalPath, SettingsGui:, SettingsQbarExternalPath
externalStartDirectory:=A_ProgramFiles
if(currentExternalPath!="" && FileExist(currentExternalPath))
    SplitPath, currentExternalPath, , externalStartDirectory
externalDialogTitle:=isLangChinese() ? "选择外部程序" : "Choose external application"
FileSelectFile, selectedExternalPath, 1, %externalStartDirectory%, %externalDialogTitle%, Applications (*.exe)
if(selectedExternalPath!="")
    GuiControl, SettingsGui:, SettingsQbarExternalPath, %selectedExternalPath%
return

SettingsGuiChooseSound:
GuiControlGet, currentSoundFile, SettingsGui:, SettingsPinSoundFile
soundStartDirectory:=A_WinDir . "\Media"
if(currentSoundFile!="" && FileExist(currentSoundFile))
    SplitPath, currentSoundFile, , soundStartDirectory
soundDialogTitle:=isLangChinese() ? "选择顶置提示音" : "Choose pinning sound"
FileSelectFile, selectedSoundFile, 1, %soundStartDirectory%, %soundDialogTitle%, WAV Audio (*.wav)
if(selectedSoundFile!="")
    GuiControl, SettingsGui:, SettingsPinSoundFile, %selectedSoundFile%
return

SettingsGuiReset:
if(settingsGuiPage="pin")
{
    GuiControl, SettingsGui:, SettingsPinColorEdit, 0`, 173`, 239
    GuiControl, SettingsGui:, SettingsPinSoundEnabled, 1
    GuiControl, SettingsGui:, SettingsPinSoundFile,
    settingsGui_updateColorPreview("0, 173, 239")
}
else if(settingsGuiPage="qbar")
{
    GuiControl, SettingsGui:Choose, SettingsQbarExternalApp, 1
    GuiControl, SettingsGui:, SettingsQbarExternalPath,
    settingsGui_updateQbarExternalControls(false)
}
else if(settingsGuiPage="hotkeys")
{
    GuiControl, SettingsGui:Choose, SettingsHotkeyScheme, 1
}
else if(settingsGuiPage="phrases")
{
    settingsGuiPhrases:=[]
    settingsGui_refreshPhraseList()
    GuiControl, SettingsGui:, SettingsPhraseTrigger,
    GuiControl, SettingsGui:, SettingsPhraseReplacement,
}
else if(settingsGuiPage="gestures")
{
    GuiControl, SettingsGui:, SettingsGestureEnabled, 1
    GuiControl, SettingsGui:, SettingsGestureDrawTrail, 1
    GuiControl, SettingsGui:, SettingsGestureThreshold, 25
    GuiControl, SettingsGui:, SettingsGestureTimeout, 1000
}
else if(settingsGuiPage="desktop")
{
    GuiControl, SettingsGui:, SettingsDesktopAutoMatch, 1
}
else
{
    GuiControl, SettingsGui:, SettingsAutostart, 0
    GuiControl, SettingsGui:, SettingsLoadingAnimation, 1
    GuiControl, SettingsGui:, SettingsAllowClipboard, 1
    GuiControl, SettingsGui:, SettingsImeGlobalSync, 0
    GuiControl, SettingsGui:Choose, SettingsMouseSpeed, 3
}
GuiControl, SettingsGui:, SettingsGuiStatus,
return

SettingsGuiSave:
if(settingsGuiPage="phrases")
    settingsGui_savePhrases()
else
    settingsGui_save()
return

SettingsGuiOpenAdvanced:
Run, CapsLock+settings.ini
return

SettingsGuiCancel:
SettingsGuiClose:
SettingsGuiEscape:
if(settingsGuiPage="qbar")
    keysSet_applyQbarExternalApp()
Gui, SettingsGui:Hide
return
