#include "../win7/Client.cpp"
#include <stdexcept>
#include <iostream>

namespace {
int sends=0; std::wstring sent;
void Require(bool condition,const char* reason) { if(!condition) throw std::runtime_error(reason); }
LRESULT CALLBACK Capture(HWND h,UINT m,WPARAM w,LPARAM l) {
    if(m==WM_COMMAND && LOWORD(w)==ID_SEND) { ++sends; sent=WindowText(inputBox); SetWindowTextW(inputBox,L""); return 0; }
    return DefWindowProcW(h,m,w,l);
}
void Pump() { MSG message; while(PeekMessageW(&message,nullptr,0,0,PM_REMOVE)) { TranslateMessage(&message); DispatchMessageW(&message); } }
void Enter(bool shift,bool repeat=false) {
    BYTE keys[256]={}; if(shift) keys[VK_SHIFT]=keys[VK_LSHIFT]=0x80; SetKeyboardState(keys);
    MSG key={}; key.hwnd=inputBox; key.message=WM_KEYDOWN; key.wParam=VK_RETURN; key.lParam=1|(static_cast<LPARAM>(MapVirtualKeyW(VK_RETURN,MAPVK_VK_TO_VSC))<<16)|(repeat?(1LL<<30):0);
    TranslateMessage(&key); DispatchMessageW(&key); Pump();
}
}
int wmain() {
    BYTE originalKeys[256]; GetKeyboardState(originalKeys);
    try {
        HINSTANCE instance=GetModuleHandleW(nullptr); WNDCLASSW cls={}; cls.hInstance=instance; cls.lpszClassName=L"LanTrans.ComposerRegression"; cls.lpfnWndProc=Capture; RegisterClassW(&cls);
        mainWindow=CreateWindowW(cls.lpszClassName,L"",WS_OVERLAPPED,0,0,500,400,nullptr,nullptr,instance,nullptr);
        inputBox=CreateWindowW(L"EDIT",L"",WS_CHILD|ES_MULTILINE|ES_WANTRETURN|ES_AUTOVSCROLL,0,0,300,100,mainWindow,nullptr,instance,nullptr);
        Require(inputBox!=nullptr,"create test composer"); ImmAssociateContext(inputBox,nullptr);
        originalInput=reinterpret_cast<WNDPROC>(SetWindowLongPtrW(inputBox,GWLP_WNDPROC,reinterpret_cast<LONG_PTR>(InputProc)));
        SetWindowTextW(inputBox,L"plain message"); Enter(false);
        Require(sends==1 && sent==L"plain message","Enter must send exactly the typed body without a synthetic newline");
        Require(WindowText(inputBox).empty(),"Enter must leave the composer empty after sending");
        SetWindowTextW(inputBox,L"line one"); SendMessageW(inputBox,EM_SETSEL,8,8); Enter(true);
        Require(sends==1 && WindowText(inputBox)==L"line one\r\n","Shift+Enter must insert a deliberate newline without sending");
        SendMessageW(inputBox,EM_REPLACESEL,FALSE,reinterpret_cast<LPARAM>(L"line two")); Enter(false);
        Require(sends==2 && sent==L"line one\r\nline two","Enter must preserve deliberate internal newlines");
        Enter(false,true); Require(sends==2 && WindowText(inputBox).empty(),"held Enter must neither resend nor insert a newline");
        SendMessageW(inputBox,WM_CHAR,L'\r',1); SendMessageW(inputBox,WM_CHAR,L'\n',1);
        Require(WindowText(inputBox).empty(),"late CR/LF character messages must not create a new draft");
        MessageInfo outgoing; outgoing.direction=L"out"; outgoing.delivery=L"delivered"; outgoing.time=1793160000;
        Require(!MessageTime(outgoing).empty(),"outgoing messages need a local timestamp");
        Require(MessageStatus(outgoing)==L"已送达","delivery belongs in a separate status label");
        outgoing.transfer=L"complete"; Require(MessageStatus(outgoing)==L"已接收","completed attachment status");
        DestroyWindow(mainWindow); SetKeyboardState(originalKeys);
        std::cout<<"PASS production composer Win32 key/character queue, Enter, Shift+Enter, repeated Enter, empty post-send draft and message metadata\n"; return 0;
    } catch(const std::exception& error) { SetKeyboardState(originalKeys); std::cerr<<error.what()<<"\n"; return 1; }
}
