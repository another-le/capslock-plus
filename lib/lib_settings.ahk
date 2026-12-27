/*
提出settings.ini的设置信息

ini demo:
diko(Korean Dict)=http://cndic.naver.com/search/all?q={q}
CLSets object Demo:
CLSets.QRun=
{
    diko:{  //键值，排除掉括号里面的
        fullKey:"diko(Korean Dict)", //全名键值
        setValue:"http://cndic.naver.com/search/all?q={q}",
        iconIndex:17;   //icon索引
    }
}
*/
settingsInit:
global settingsModifyTime ;设置文件的修改时间
global CLSets:={} ;保存Capslock+settings.ini的各种设置
CLSets.length:={} ;保存settings.ini中每个字段的关键词数量
global setsChanges:={} ;保存哪些设置经过改变
;set.ini 里面所有字段名，有更新必须修改这里，否则会无法获取
global iniSections:=["Global","QSearch","QRun","QWeb","TabHotString","QStyle","TTranslate","Keys"]
FileGetTime, settingsModifyTime, CapsLock+settings.ini

;init CapsLock+settingsDemo.ini and CapsLock+settings.ini
IfNotExist, CapsLock+settingsDemo.ini
{       
    FileAppend, %lang_settingsDemoFileContent_1%, CapsLock+settingsDemo.ini, UTF-16
    FileAppend, %lang_settingsDemoFileContent_2%, CapsLock+settingsDemo.ini, UTF-16
    FileSetAttrib, +R, CapsLock+settingsDemo.ini
}
else
{
    FileGetTime, setDemoModifyTime, CapsLock+settingsDemo.ini
    IfExist, language
    {
        FileGetTime, thisScriptModifyTime, language
    }
    else
    {
        FileGetTime, thisScriptModifyTime, %A_ScriptName%
    }
    
    thisScriptModifyTime -= setDemoModifyTime, S
    if(thisScriptModifyTime > 0) ;如果主程序文件比较新，那就是更新过，那就覆盖一遍
    {
        FileSetAttrib, -R, CapsLock+settingsDemo.ini
        FileDelete, CapsLock+settingsDemo.ini
        FileAppend, %lang_settingsDemoFileContent_1%, CapsLock+settingsDemo.ini, UTF-16
        FileAppend, %lang_settingsDemoFileContent_2%, CapsLock+settingsDemo.ini, UTF-16
        FileSetAttrib, +R, CapsLock+settingsDemo.ini
    }
}
IfNotExist, CapsLock+settings.ini
{   
    FileAppend, %lang_settingsFileContent%, CapsLock+settings.ini, UTF-16
}
lang_settingsDemoFileContent_1:=""
lang_settingsDemoFileContent_2:=""
lang_settingsFileContent:=""
;  IniRead, settingsSections, CapsLock+settings.ini, , , %A_Space%
;  sectionArr:=StrSplit(settingsSections,"`n")
for key,sectionValue in iniSections
{
    setsChanges[sectionValue]:={}
    setsChanges[sectionValue].deleted:={}
    setsChanges[sectionValue].modified:={}
    setsChanges[sectionValue].appended:={}
    settingsSectionInit(sectionValue)
}
gosub, keysInit
SetTimer, globalSettings, -1
SetTimer, setShortcutKey, -1
SetTimer, hotStringInit, -1
SetTimer, monitorSettingsFile, 500
return

;监控设置文件的修改，并作出改动
monitorSettingsFile:
FileGetTime, latestModifyTime, CapsLock+settings.ini
if(latestModifyTime!=settingsModifyTime)
{
    settingsModifyTime:=latestModifyTime
    mouseGesture_loadRules()
    ;  IniRead, settingsSections, CapsLock+settings.ini, , , %A_Space%
    ;  sectionArr:=StrSplit(settingsSections,"`n")

    for key,sectionValue in iniSections ;sectionArr
    {
        isChange%sectionValue%:=settingsSectionInit(sectionValue)
        _test:=isChange%sectionValue%
        
    }
    if(isChangeKeys)
    {
        SetTimer, keysInit, -1
    }
    if(isChangeGlobal) ;如果global改过
    {
        winPinBorder_refreshSettings()
        mouseGesture_applySettings()
        imeSync_refreshSettings()
        desktopIcons_refreshSettings()
        
        for key1 in setsChanges.Global
        {
            for key2 in setsChanges.Global[key1]
            {
                if(key2="autostart")
                    SetTimer, globalSettings, -1
                else if(key2="loadScript")
                    SetTimer, jsEval_init, -1
                else if(key2="awakeMode")
                    awake_refreshSettings()
            }
        }
    }
    if(isChangeTabHotString)
    {
        SetTimer, hotStringInit, -1
    }
    if(isChangeTTranslate)
    {
        SetTimer, youdaoApiInit, -1
    }
    ;如果有新添加的字段，要在这句上面添加一个if，这样文件改动才会修改到相应的内容
    if(isChangeQStyle)
    {
        global needInitQ:=1 ;+q初始化标志位
        CLq()
        return ;如果整个Q都重绘，那也不用在单独重载QListView了，返回好了
    }
    if(isChangeQSearch)
    {
        SetTimer, QListIconInit, -1
    }
    if(isChangeQWeb||isChangeQRun)
    {
        SetTimer, QListIconInit, -1
        SetTimer, hotStringInit, -1
    }
}
return

getShortSetKey(str)
{
    return RegExReplace(str, "\s*<.*>$")
}

settingsSectionInit(sectionValue)
{
    isChange:=0 ;这个字段是否有改动过
    IniRead, settingsKeys, CapsLock+settings.ini, %sectionValue%, , %A_Space%
    settingsKeys:=RegExReplace(settingsKeys, "m`n)=.*$")
    keyArr:=StrSplit(settingsKeys,"`n")
    
    
    tempLen:=CLSets.length[sectionValue]
    if tempLen is not number ;如果还没初始化过
    {
        CLSets[sectionValue]:={}
        _clsetsSec:=CLSets[sectionValue]
        CLSets.length[sectionValue]:=0
        
        for key,keyValue in keyArr
        {
            IniRead, setValue, CapsLock+settings.ini, %sectionValue%, %keyValue%, %A_Space%
            
            if sectionValue in QSearch,QRun,QWeb  ;如果是这些里面的，用对象来保存，否则直接key=value
            {
                shortKey:=getShortSetKey(keyValue)    ;从 abc(xxx) 中提取出 abc，用来作关键字
                _clsetsSec[shortKey]:={}
                _t:=_clsetsSec[shortKey]
                _t.fullKey:=keyValue
                _t.setValue:=setValue
            }
            else if(sectionValue="Keys")
            {
                ;如果是 keys 项的值，控制它们的开头必须为 "keyFunc_" ，以避免调用到其他非 keyFunc_ 函数
                ;同时，也就要求所有按键函数名应该以 "keyFunc_" 开头
                if(SubStr(setValue,1,8)="keyFunc_")
                    _clsetsSec[keyValue]:=setValue
                ;  else
                ;      _clsetsSec[keyValue]:="keyFunc_" . setValue
            }
            else
            {
                _clsetsSec[keyValue]:=setValue
            }
            CLSets.length[sectionValue]++
        }
    }
    else    ;不是初始化
    {
        _clsetsSec:=CLSets[sectionValue]
        if sectionValue in QSearch,QRun,QWeb
        {
            for key,value in  _clsetsSec
            {
                _fullKey:=value.fullKey
                IniRead, valNew, CapsLock+settings.ini, %sectionValue%, %_fullKey%, %A_Space%
                if(valNew="") ;已删除
                {
                    ;在这里接直接删除CLSets的话，循环的index会被弄乱，跑完for才删除CLSets
                    setsChanges[sectionValue].deleted.insert(_fullKey)
                    isChange:=1
                }
                else
                {
                    if(value.setValue!=valNew)
                    {
                        shortKey:=getShortSetKey(key)
                        _t:=_clsetsSec[shortKey]
                        _t.fullKey:=key
                        _t.setValue:=valNew
                        ;  if(sectionValue!="TabHotString")
                            setsChanges[sectionValue].modified[key]:=valNew
                        isChange:=1
                    }
                }
            }

            for key, value in setsChanges[sectionValue].deleted
            {
                _clsetsSec.remove(value)
                CLSets.length[sectionValue]--
            }
            
            for key,value in keyArr
            {
                valOld:=_clsetsSec[getShortSetKey(value)].setValue
                if(!(valOld=0||valOld)) ;如果未声明过的变量， 新添加
                {
                    IniRead, valNew, CapsLock+settings.ini, %sectionValue%, %value%, %A_Space%
                    shortKey:=getShortSetKey(value)
                    _clsetsSec[shortKey]:={}
                    _t:=_clsetsSec[shortKey]
                    _t.fullKey:=value
                    _t.setValue:=valNew
                    CLSets.length[sectionValue]++
                    ;  if(sectionValue!="TabHotString")
                        setsChanges[sectionValue].appended[value]:=valNew
                    isChange:=1
                }
            }
        }
        else ;如果不在QSearch,QRun,QWeb之中
        {
            for key,value in  _clsetsSec
            {
                IniRead, valNew, CapsLock+settings.ini, %sectionValue%, %key%, %A_Space%
                if(valNew="") ;已删除
                {
                    ;在这里接直接删除CLSets的话，循环的index会被弄乱，跑完for才删除CLSets
                    setsChanges[sectionValue].deleted.insert(key)
                    isChange:=1
                }
                else
                {
                    if(value!=valNew)
                    {
                        ;  msgbox, % value . "@" . valNew
                        _clsetsSec[key]:=valNew
                        setsChanges[sectionValue].modified[key]:=valNew
                        isChange:=1
                    }
                }
            }

            for key, value in setsChanges[sectionValue].deleted
            {
                _clsetsSec.remove(value)
                CLSets.length[sectionValue]--
            }
            
            for key,value in keyArr
            {
                valOld:=_clsetsSec[value]
                if(!(valOld=0||valOld)) ;如果未声明过的变量， 新添加
                {
                    IniRead, valNew, CapsLock+settings.ini, %sectionValue%, %value%, %A_Space%
                    _clsetsSec[value]:=valNew
                    CLSets.length[sectionValue]++
                    setsChanges[sectionValue].appended[value]:=valNew
                    isChange:=1
                }
            }
        }
        
    }
return isChange
}


globalSettings:
;  scriptNameNoSuffix:=RegExReplace(A_ScriptName , "i)(\.ahk|\.exe)$")
;----------auto start-------------
; 开机自启统一交给「最高权限」的登录计划任务，不再使用启动文件夹快捷方式。
; 启动文件夹的快捷方式只能普通权限启动，脚本会再自提权一次；用户确认 UAC 期间
; 那个普通权限实例无法被关闭，#SingleInstance 就会弹出「无法关闭上一个实例」。
; 所以这里始终删掉快捷方式，只同步计划任务的启用状态。
autostartLnk:=A_StartupCommon . "\CapsLock+.lnk"
IfExist, % autostartLnk
{
    FileDelete, %autostartLnk%
}
autostart_taskApply(CLsets.global.autostart ? 1 : 0)

if(CLsets.Global.allowClipboard!="0")
	CLsets.Global.allowClipboard:=1

return

; 支持ctrl+alt+Capslock启动capslock+
setShortcutKey:
startMenuLnk:=A_ProgramsCommon . "\CapsLock+.lnk"
IfExist, % startMenuLnk
{
    FileGetShortcut, %startMenuLnk%, lnkTarget
    if(lnkTarget!=A_ScriptFullPath)
        FileCreateShortcut, %A_ScriptFullPath%, %startMenuLnk%, %A_WorkingDir%, , , , Capslock
}
else
{
    FileCreateShortcut, %A_ScriptFullPath%, %startMenuLnk%, %A_WorkingDir%, , , , Capslock
}
return

; caps+tab 热字串替换初始化；用拼接正则的方法实现关键字匹配
hotStringInit:
global regexHotString:="iS)("
for key,value in CLSets.TabHotString
{
    regexHotString.="\Q" . key . "\E" . "|"
}
for key,value in CLSets.QRun
{
    regexHotString.="\Q" . key . "\E" . "|"
}
for key,value in CLSets.QWeb
{
    regexHotString.="\Q" . key . "\E" . "|"
}
regexHotString.=")$"
return

CLhotString()
{
    matchKey:=""
    RegExMatch(Clipboard, regexHotString, matchKey)
    if(matchKey)
    {
        if(CLSets.TabHotString[matchKey])
        {
            temp:=RegExReplace(Clipboard, "\Q" . matchKey . "\E$", CLSets.TabHotString[matchKey])
            StringReplace, temp, temp, \n, `n, All ;替换换行符
            StringReplace, temp, temp, \`n, \n, All ;有转义符的换回来
            Clipboard:=temp
        }
        else if(IsObject(CLSets.QRun[matchKey]))
        {
            Clipboard:=RegExReplace(Clipboard, "\Q" . matchKey . "\E$", CLSets.QRun[matchKey].setValue)
        }
        else
        {
            Clipboard:=RegExReplace(Clipboard, "\Q" . matchKey . "\E$", CLSets.QWeb[matchKey].setValue)
        }
    }
    
    return matchKey
}

;---------------------------------------------------------------------------
; autostart_taskApply(enable) —— 把「开机自启」设置同步到登录计划任务
; 计划任务以「最高权限 + 登录触发」运行，开机时直接提权启动，不再经过 UAC，
; 因此不会出现「启动文件夹实例」与「自提权实例」并存的局面。
; enable: 1 启用 / 0 禁用。普通权限下改不了计划任务，直接跳过。
;---------------------------------------------------------------------------
autostart_taskApply(enable)
{
    ;普通权限改不了计划任务，直接跳过（脚本提权运行，正常走不到这里）
    if(!A_IsAdmin)
        return
    taskName:="CapsLock+"
    taskFile:="C:\Windows\System32\Tasks\" . taskName
    enable:=enable ? 1 : 0

    ;先清掉历史上遗留的重复自启任务，否则开机会被两个任务各拉起一个实例
    autostart_taskCleanupDuplicates()

    if(!FileExist(taskFile))
    {
        if(enable)
            autostart_taskRun(taskName, "create")
        return
    }
    ;任务指向的脚本路径变了（脚本被移动或改名），重建一次，否则开机会静默失败
    if(enable && !autostart_taskPathOk(taskName))
    {
        autostart_taskRun(taskName, "create")
        return
    }
    ;状态已经一致就不动它，避免每次开机都闪一下控制台
    if(autostart_taskIsEnabled(taskName)=enable)
        return
    autostart_taskRun(taskName, enable ? "enable" : "disable")
    return
}

; 清理历史上遗留的重复自启任务
; 曾经手工装过别的名字的登录任务（例如 \CapsLockPlus-Logon-cl），它会和本任务
; 在同一个登录时刻各拉起一个实例，而两个都是提权进程、互相关不掉，
; 于是每次都弹「无法关闭上一个实例」。这里把「登录触发 + 引用本脚本」的
; 其它任务一并删掉；没有登录触发的任务（如手工建立的临时任务）不碰。
autostart_taskCleanupDuplicates()
{
    tasksDir:="C:\Windows\System32\Tasks"
    delFile:=A_Temp . "\CapsLock+_dups.txt"
    FileDelete, %delFile%
    Loop, Files, %tasksDir%\*, R
    {
        relativePath:=SubStr(A_LoopFilePath, StrLen(tasksDir)+2)
        ;正牌任务本身绝不删
        if(relativePath="CapsLock+")
            continue
        xmlText:=""
        FileRead, xmlText, %A_LoopFilePath%
        if(ErrorLevel)
            continue
        ;只处理登录时会自己跑起来的任务，手工临时任务不碰
        if(!RegExMatch(xmlText, "i)<LogonTrigger>"))
            continue
        ;且必须确实引用本脚本，避免误伤无关任务
        if(!RegExMatch(xmlText, "i)capslock.{0,3}\.ahk"))
            continue
        FileAppend, %relativePath%`n, %delFile%
    }
    if(!FileExist(delFile))
        return
    Loop, Read, %delFile%
    {
        if(A_LoopReadLine="")
            continue
        autostart_taskRun(A_LoopReadLine, "delete")
    }
    FileDelete, %delFile%
    return
}

; 任务里记录的脚本路径是否就是当前这份脚本
autostart_taskPathOk(taskName)
{
    xmlText:=""
    FileRead, xmlText, C:\Windows\System32\Tasks\%taskName%
    if(ErrorLevel)
        return 1 ;读不到就不动它
    return InStr(xmlText, A_ScriptFullPath) ? 1 : 0
}

; 判断计划任务当前是否启用：任务 XML 是 UTF-16，禁用时 Settings 里是 <Enabled>false</Enabled>
autostart_taskIsEnabled(taskName)
{
    xmlText:=""
    FileRead, xmlText, C:\Windows\System32\Tasks\%taskName%
    if(ErrorLevel)
        return 1 ;读不到就当它是启用的，避免误关用户的开机自启
    return RegExMatch(xmlText, "<Enabled>\s*false\s*</Enabled>") ? 0 : 1
}

; 用临时 cmd 调 schtasks：绕开 AHK 与 cmd 之间多层的引号转义
autostart_taskRun(taskName, action)
{
    q:=Chr(34) ;一个双引号
    xmlFile:=A_Temp . "\CapsLock+_autostart_task.xml"
    if(action="create")
    {
        ;用完整 XML 建任务：/SC ONLOGON 的默认配置会在电池供电时拒绝启动，
        ;而 XML 能保留“不限运行时长、忽略重复实例、电池下也启动”这些设置。
        xmlText:=autostart_taskXmlText()
        if(xmlText="")
            return
        FileDelete, %xmlFile%
        FileAppend, %xmlText%, %xmlFile%, UTF-16
        if(ErrorLevel)
            return
        cmdLine:="schtasks /Create /TN " . q . taskName . q . " /XML " . q . xmlFile . q . " /F"
    }
    else if(action="enable")
        cmdLine:="schtasks /Change /TN " . q . taskName . q . " /ENABLE"
    else if(action="delete")
        cmdLine:="schtasks /Delete /TN " . q . taskName . q . " /F"
    else
        cmdLine:="schtasks /Change /TN " . q . taskName . q . " /DISABLE"

    cmdFile:=A_Temp . "\CapsLock+_autostart.cmd"
    FileDelete, %cmdFile%
    cmdText:="@echo off" . "`r`n" . cmdLine . "`r`n"
    FileAppend, %cmdText%, %cmdFile%
    if(ErrorLevel)
        return
    RunWait, %ComSpec% /c "%cmdFile%",, Hide
    FileDelete, %cmdFile%
    FileDelete, %xmlFile%
    return
}

; 生成计划任务 XML：最高权限 + 登录触发，等价于手工验证过的配置
autostart_taskXmlText()
{
    ;用户标识沿用系统格式「域\用户名」
    userId:=""
    try
    {
        net:=ComObjCreate("WScript.Network")
        userId:=net.UserDomain . "\" . net.UserName
    }
    if(userId="")
        return ""

    exePath:=A_IsCompiled ? A_ScriptFullPath : A_AhkPath
    cmdArgs:=A_IsCompiled ? "" : Chr(34) . A_ScriptFullPath . Chr(34)

    x:="<?xml version=""1.0"" encoding=""UTF-16""?>`r`n"
    x.="<Task version=""1.3"" xmlns=""http://schemas.microsoft.com/windows/2004/02/mit/task"">`r`n"
    x.="  <RegistrationInfo>`r`n"
    x.="    <Description>CapsLock+ 开机自动启动（最高权限，避免自提权产生的双实例冲突）</Description>`r`n"
    x.="    <URI>\CapsLock+</URI>`r`n"
    x.="  </RegistrationInfo>`r`n"
    x.="  <Principals>`r`n"
    x.="    <Principal id=""Author"">`r`n"
    x.="      <UserId>" . userId . "</UserId>`r`n"
    x.="      <LogonType>InteractiveToken</LogonType>`r`n"
    x.="      <RunLevel>HighestAvailable</RunLevel>`r`n"
    x.="    </Principal>`r`n"
    x.="  </Principals>`r`n"
    x.="  <Settings>`r`n"
    x.="    <DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries>`r`n"
    x.="    <StopIfGoingOnBatteries>false</StopIfGoingOnBatteries>`r`n"
    x.="    <ExecutionTimeLimit>PT0S</ExecutionTimeLimit>`r`n"
    x.="    <MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy>`r`n"
    x.="    <RestartOnFailure>`r`n"
    x.="      <Count>3</Count>`r`n"
    x.="      <Interval>PT1M</Interval>`r`n"
    x.="    </RestartOnFailure>`r`n"
    x.="    <StartWhenAvailable>true</StartWhenAvailable>`r`n"
    x.="    <UseUnifiedSchedulingEngine>true</UseUnifiedSchedulingEngine>`r`n"
    x.="  </Settings>`r`n"
    x.="  <Triggers>`r`n"
    x.="    <LogonTrigger>`r`n"
    x.="      <UserId>" . userId . "</UserId>`r`n"
    x.="    </LogonTrigger>`r`n"
    x.="  </Triggers>`r`n"
    x.="  <Actions Context=""Author"">`r`n"
    x.="    <Exec>`r`n"
    x.="      <Command>" . exePath . "</Command>`r`n"
    x.="      <Arguments>" . cmdArgs . "</Arguments>`r`n"
    x.="      <WorkingDirectory>" . A_ScriptDir . "</WorkingDirectory>`r`n"
    x.="    </Exec>`r`n"
    x.="  </Actions>`r`n"
    x.="</Task>`r`n"
    return x
}



