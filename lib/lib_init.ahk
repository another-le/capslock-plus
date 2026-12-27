;~ 初始化段，也就是自动运行段，所有需要自动运行的代码放这里，然后放到程序最开头
Suspend, On ;启动瞬间立刻挂起所有热键，避免加载前按键触发未初始化的钩子
SetTimer, initAll, -1

return

initAll:
Suspend, On ;挂起所有热键

IniRead, loadingAnimation, CapsLock+settings.ini, Global, loadingAnimation, 1
IniRead, language, CapsLock+settings.ini, Global, language, 0

if(loadingAnimation != "0")
	gosub, showLoading

;------------  language -----------
;  language:=CLsets.global.language

; 字符串初始化,这个要第一个运行
;  if(language and IsLabel("language_" . language))
;  	gosub, language_%language%
;  else if(getSystemLanguage() == "Chinese_PRC")
;  	gosub, language_Simplified_Chinese
;  else if(getSystemLanguage() == "Chinese_Hong_Kong" or getSystemLanguage() == "Chinese_Taiwan")
;  	gosub, language_Traditional_Chinese
;  else
;  	gosub, language_English


if(isLangChinese())
{
    gosub, language_Simplified_Chinese
} else {
    gosub, language_English
}
;------------  /language -----------

gosub, settingsInit ;初始化设置
awake_init()
desktopIcons_init()
imeSync_init()
settingsGui_init()
trayGuard_init()
mouseGesture_init()


gosub, bindWinsInit

gosub, jsEval_init
setTimer, youdaoApiInit, -1 ;初始化翻译api
gosub, getDefaultBrowser

global needInitQ:=1 ;+q初始化标志位

setTimer, mouseSpeedInit, -1
Suspend, Off

if(loadingAnimation != "0")
	gosub, hideLoading

; 仅在使用内置 Qbar 时延迟后台预热图标，避免启动加载动画期间阻塞按键钩子；
; 使用外部启动器（如 WinShun）时保留 needInitQ=1，切回内置模式再按需初始化。
if(!(IsObject(CLSets) && IsObject(CLSets.Global)
    && (CLSets.Global.qbarExternalApp="external" || CLSets.Global.qbarExternalApp="listary")))
{
    SetTimer, initQbarDeferred, -150
}

return

initQbarDeferred:
if(needInitQ)
    CLq()
return

getDefaultBrowser:
global defaultBrowser
;获取默认浏览器图标，QWeb的listview用
RegRead, defaultBrowser, HKCU, SOFTWARE\Microsoft\Windows\Shell\Associations\UrlAssociations\http\UserChoice, ProgId
RegRead, defaultBrowser, HKLM, SOFTWARE\Classes\%defaultBrowser%\shell\open\command
RegExMatch(defaultBrowser, "[a-zA-Z]:\\[\s\S]*\.exe", defaultBrowser)
;~ MsgBox, % defaultBrowser
if(defaultBrowser="")
	defaultBrowser:="C:\Program Files (x86)\Internet Explorer\IExplore.exe"
return
