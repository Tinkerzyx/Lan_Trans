#include "Snapshot.h"
#include <windows.h>
#include <xmllite.h>
#include <shlwapi.h>
#include <map>
#include <cstdlib>
#include <wrl/client.h>
using Microsoft::WRL::ComPtr;
using Attributes = std::map<std::wstring, std::wstring>;

static std::wstring Get(const Attributes& attributes, const wchar_t* name) {
    auto item = attributes.find(name); return item == attributes.end() ? L"" : item->second;
}
static long long Number(const std::wstring& value) { return _wtoi64(value.c_str()); }
static Attributes ReadAttributes(IXmlReader* reader) {
    Attributes result; const wchar_t *name = nullptr, *value = nullptr; UINT n = 0, v = 0;
    if (reader->MoveToFirstAttribute() == S_OK) do {
        if (SUCCEEDED(reader->GetLocalName(&name, &n)) && SUCCEEDED(reader->GetValue(&value, &v))) result[std::wstring(name, n)] = std::wstring(value, v);
    } while (reader->MoveToNextAttribute() == S_OK);
    reader->MoveToElement(); return result;
}
static bool Reader(const std::string& xml, ComPtr<IStream>& stream, ComPtr<IXmlReader>& reader) {
    if (xml.size() > 16 * 1024 * 1024) return false;
    stream.Attach(SHCreateMemStream(reinterpret_cast<const BYTE*>(xml.data()), static_cast<UINT>(xml.size())));
    if (!stream || FAILED(CreateXmlReader(__uuidof(IXmlReader), reinterpret_cast<void**>(reader.GetAddressOf()), nullptr))) return false;
    return SUCCEEDED(reader->SetProperty(XmlReaderProperty_DtdProcessing, DtdProcessing_Prohibit)) && SUCCEEDED(reader->SetInput(stream.Get()));
}
bool ParseSnapshot(const std::string& xml, EngineSnapshot& result, std::wstring& error) {
    EngineSnapshot parsed; ComPtr<IStream> stream; ComPtr<IXmlReader> reader;
    if (!Reader(xml, stream, reader)) { error = L"无法读取引擎状态。"; return false; }
    XmlNodeType type; HRESULT hr; std::wstring element; MessageInfo current; bool inMessage = false, stateSeen = false;
    while ((hr = reader->Read(&type)) == S_OK) {
        const wchar_t* text = nullptr; UINT len = 0;
        if (type == XmlNodeType_Element) {
            if (FAILED(reader->GetLocalName(&text, &len))) return false;
            element.assign(text, len); Attributes attr = ReadAttributes(reader.Get());
            if (element == L"state") { stateSeen = Get(attr, L"api") == L"4"; parsed.deviceId = Get(attr, L"deviceId"); parsed.nickname = Get(attr, L"nick"); }
            else if (element == L"host") { PeerInfo p; p.id = Get(attr,L"id"); p.name = Get(attr,L"name"); p.address = Get(attr,L"address"); p.machine = Get(attr,L"machine"); p.online = Get(attr,L"online") == L"1"; parsed.peers.push_back(p); }
            else if (element == L"message") {
                current = MessageInfo(); inMessage = true;
                current.id = Get(attr,L"id"); current.peer = Get(attr,L"peer"); current.name = Get(attr,L"name"); current.direction = Get(attr,L"direction");
                current.kind = Get(attr,L"kind"); current.transfer = Get(attr,L"transfer"); current.delivery = Get(attr,L"delivery"); current.directory = Get(attr,L"directory");
                current.imagePath = Get(attr,L"imagePath"); current.imageState = Get(attr,L"imageState");
                current.time = Number(Get(attr,L"time")); current.imageSize = Number(Get(attr,L"imageSize"));
            }
        } else if (inMessage && (type == XmlNodeType_Text || type == XmlNodeType_CDATA || type == XmlNodeType_Whitespace)) {
            if (SUCCEEDED(reader->GetValue(&text, &len))) { if (element == L"body") current.body.append(text,len); else if (element == L"files") current.files.append(text,len); }
        } else if (type == XmlNodeType_EndElement) {
            if (FAILED(reader->GetLocalName(&text, &len))) return false;
            std::wstring end(text, len); if (end == L"message" && inMessage) { if (!current.id.empty() && !current.peer.empty()) parsed.messages.push_back(current); inMessage = false; } element.clear();
        }
    }
    if (hr != S_FALSE || !stateSeen) { error = L"引擎状态格式或接口版本不正确。"; return false; }
    result = std::move(parsed); return true;
}
bool ParseResult(const std::string& xml, std::wstring& error, std::wstring* packet) {
    ComPtr<IStream> stream; ComPtr<IXmlReader> reader;
    if (!Reader(xml, stream, reader)) { error = L"无法读取引擎结果。"; return false; }
    XmlNodeType type; HRESULT hr;
    while ((hr = reader->Read(&type)) == S_OK) if (type == XmlNodeType_Element) {
        const wchar_t* name = nullptr; UINT length = 0; reader->GetLocalName(&name, &length);
        if (std::wstring(name, length) != L"result") break;
        auto attributes = ReadAttributes(reader.Get()); if (packet) *packet = Get(attributes,L"packet");
        if (Get(attributes,L"ok") == L"1") return true;
        error = Get(attributes,L"error"); if (error.empty()) error = L"引擎操作失败。"; return false;
    }
    error = L"引擎返回格式无效。"; return false;
}
