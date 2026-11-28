#pragma once
// GDI/GDI+ only: these controls retain native button keyboard and accessibility behavior.
namespace Theme {
const COLORREF Ink=RGB(30,41,59), Muted=RGB(104,124,136), Accent=RGB(19,117,104);
const COLORREF Canvas=RGB(246,248,250), Sidebar=RGB(248,250,251), Line=RGB(224,231,235);
inline HBRUSH Brush(COLORREF color) {
    static std::map<COLORREF,HBRUSH> brushes;
    auto found=brushes.find(color); if(found!=brushes.end()) return found->second;
    return brushes[color]=CreateSolidBrush(color);
}
inline bool HighContrast() { HIGHCONTRASTW state={sizeof(state)}; return SystemParametersInfoW(SPI_GETHIGHCONTRAST,sizeof(state),&state,0) && (state.dwFlags&HCF_HIGHCONTRASTON); }
inline void Round(HDC dc, RECT r, COLORREF fill, COLORREF edge, int radius=9) {
    Gdiplus::Graphics g(dc); g.SetSmoothingMode(Gdiplus::SmoothingModeAntiAlias);
    Gdiplus::GraphicsPath p; float d=static_cast<float>(radius*2), x=static_cast<float>(r.left)+.5f,y=static_cast<float>(r.top)+.5f;
    float w=static_cast<float>(r.right-r.left)-1,h=static_cast<float>(r.bottom-r.top)-1;
    p.AddArc(x,y,d,d,180,90); p.AddArc(x+w-d,y,d,d,270,90); p.AddArc(x+w-d,y+h-d,d,d,0,90); p.AddArc(x,y+h-d,d,d,90,90); p.CloseFigure();
    Gdiplus::SolidBrush b(Gdiplus::Color(255,GetRValue(fill),GetGValue(fill),GetBValue(fill))); g.FillPath(&b,&p);
    Gdiplus::Pen pen(Gdiplus::Color(255,GetRValue(edge),GetGValue(edge),GetBValue(edge))); g.DrawPath(&pen,&p);
}
inline LRESULT CALLBACK ButtonProc(HWND h,UINT m,WPARAM w,LPARAM l,UINT_PTR,DWORD_PTR primary) {
    if(m==WM_NCDESTROY) { RemoveWindowSubclass(h,ButtonProc,1); return DefSubclassProc(h,m,w,l); }
    if(m==WM_MOUSEMOVE) { TRACKMOUSEEVENT t={sizeof(t),TME_LEAVE,h,0}; TrackMouseEvent(&t); SetPropW(h,L"LanTrans.Hover",reinterpret_cast<HANDLE>(1)); InvalidateRect(h,nullptr,FALSE); }
    if(m==WM_MOUSELEAVE) { RemovePropW(h,L"LanTrans.Hover"); InvalidateRect(h,nullptr,FALSE); }
    if(m==WM_PAINT && !HighContrast()) {
        PAINTSTRUCT ps; HDC dc=BeginPaint(h,&ps); RECT r; GetClientRect(h,&r); FillRect(dc,&r,Brush(RGB(255,255,255)));
        bool enabled=IsWindowEnabled(h)!=FALSE,hot=GetPropW(h,L"LanTrans.Hover")!=nullptr,pressed=(SendMessageW(h,BM_GETSTATE,0,0)&BST_PUSHED)!=0;
        COLORREF fill=primary ? Accent : RGB(255,255,255);
        if(hot || pressed) fill=primary ? RGB(15,99,88) : RGB(232,243,239);
        if(!enabled) fill=RGB(242,245,246);
        Round(dc,r,fill,primary&&enabled?fill:Line,7); SetBkMode(dc,TRANSPARENT);
        SetTextColor(dc,!enabled?RGB(160,172,180):primary?RGB(255,255,255):Ink);
        auto old=SelectObject(dc,reinterpret_cast<HFONT>(SendMessageW(h,WM_GETFONT,0,0)));
        wchar_t text[128]; GetWindowTextW(h,text,128); DrawTextW(dc,text,-1,&r,DT_CENTER|DT_VCENTER|DT_SINGLELINE);
        if(GetFocus()==h && !(SendMessageW(h,WM_QUERYUISTATE,0,0)&UISF_HIDEFOCUS)) { InflateRect(&r,-4,-4); DrawFocusRect(dc,&r); }
        SelectObject(dc,old); EndPaint(h,&ps); return 0;
    }
    LRESULT result=DefSubclassProc(h,m,w,l);
    if(m==WM_SETFOCUS || m==WM_KILLFOCUS || m==WM_ENABLE || m==BM_SETSTATE) InvalidateRect(h,nullptr,FALSE);
    return result;
}
inline void Button(HWND h,bool primary=false) { SetWindowSubclass(h,ButtonProc,1,primary?1:0); }
inline LRESULT CALLBACK FieldProc(HWND h,UINT m,WPARAM w,LPARAM l,UINT_PTR,DWORD_PTR) {
    if(m==WM_NCDESTROY) { RemoveWindowSubclass(h,FieldProc,2); return DefSubclassProc(h,m,w,l); }
    LRESULT result=DefSubclassProc(h,m,w,l);
    if(m==WM_SETFOCUS || m==WM_KILLFOCUS) InvalidateRect(GetParent(h),nullptr,FALSE);
    return result;
}
inline void Field(HWND h) { SetWindowSubclass(h,FieldProc,2,0); SendMessageW(h,EM_SETMARGINS,EC_LEFTMARGIN|EC_RIGHTMARGIN,0); }
inline void FieldFrame(HWND parent,HWND h,HDC dc) {
    RECT r; GetWindowRect(h,&r); MapWindowPoints(nullptr,parent,reinterpret_cast<POINT*>(&r),2); InflateRect(&r,10,8);
    Round(dc,r,RGB(255,255,255),GetFocus()==h?RGB(88,162,142):Line,7);
}
inline LRESULT CALLBACK ComboProc(HWND h,UINT m,WPARAM w,LPARAM l,UINT_PTR,DWORD_PTR) {
    if(m==WM_NCDESTROY) { RemoveWindowSubclass(h,ComboProc,3); return DefSubclassProc(h,m,w,l); }
    if(m==WM_PAINT && !HighContrast()) {
        PAINTSTRUCT ps; HDC dc=BeginPaint(h,&ps); RECT r; GetClientRect(h,&r); FillRect(dc,&r,Brush(RGB(255,255,255)));
        bool active=GetFocus()==h || SendMessageW(h,CB_GETDROPPEDSTATE,0,0)!=0;
        Round(dc,r,RGB(255,255,255),active?RGB(88,162,142):Line,7);
        int index=static_cast<int>(SendMessageW(h,CB_GETCURSEL,0,0));
        if(index!=CB_ERR) {
            int length=static_cast<int>(SendMessageW(h,CB_GETLBTEXTLEN,index,0)); std::vector<wchar_t> text(max(0,length)+1);
            if(length>=0) SendMessageW(h,CB_GETLBTEXT,index,reinterpret_cast<LPARAM>(text.data()));
            auto old=SelectObject(dc,reinterpret_cast<HFONT>(SendMessageW(h,WM_GETFONT,0,0))); SetBkMode(dc,TRANSPARENT); SetTextColor(dc,IsWindowEnabled(h)?Ink:Muted);
            RECT label={12,0,r.right-36,r.bottom}; DrawTextW(dc,text.data(),-1,&label,DT_LEFT|DT_VCENTER|DT_SINGLELINE|DT_END_ELLIPSIS|DT_NOPREFIX); SelectObject(dc,old);
        }
        HPEN pen=CreatePen(PS_SOLID,2,Muted); auto oldPen=SelectObject(dc,pen); int x=r.right-21,y=r.bottom/2;
        MoveToEx(dc,x-4,y-2,nullptr); LineTo(dc,x,y+2); LineTo(dc,x+4,y-2); SelectObject(dc,oldPen); DeleteObject(pen);
        if(GetFocus()==h && !(SendMessageW(h,WM_QUERYUISTATE,0,0)&UISF_HIDEFOCUS)) { InflateRect(&r,-5,-5); DrawFocusRect(dc,&r); }
        EndPaint(h,&ps); return 0;
    }
    LRESULT result=DefSubclassProc(h,m,w,l);
    if(m==WM_SETFOCUS || m==WM_KILLFOCUS || m==CB_SETCURSEL || m==CB_SHOWDROPDOWN || m==WM_ENABLE) InvalidateRect(h,nullptr,FALSE);
    return result;
}
inline void Combo(HWND h) {
    SendMessageW(h,CB_SETITEMHEIGHT,static_cast<WPARAM>(-1),32); SendMessageW(h,CB_SETITEMHEIGHT,0,30); SetWindowSubclass(h,ComboProc,3,0);
}
inline void Tip(HWND parent,HWND control,const wchar_t* text) {
    HWND tip=CreateWindowExW(WS_EX_TOPMOST,TOOLTIPS_CLASSW,nullptr,WS_POPUP|TTS_ALWAYSTIP,0,0,0,0,parent,nullptr,GetModuleHandleW(nullptr),nullptr);
    TOOLINFOW info={sizeof(info)}; info.uFlags=TTF_IDISHWND|TTF_SUBCLASS; info.hwnd=parent; info.uId=reinterpret_cast<UINT_PTR>(control); info.lpszText=const_cast<wchar_t*>(text);
    SendMessageW(tip,TTM_ADDTOOLW,0,reinterpret_cast<LPARAM>(&info)); SendMessageW(tip,TTM_SETMAXTIPWIDTH,0,300);
}
}
