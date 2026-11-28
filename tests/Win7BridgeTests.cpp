#include "../win7/EngineBridge.h"
#include "../win7/Snapshot.h"
#include <windows.h>
#include <iostream>

int wmain(int argc, wchar_t** argv) {
    if (argc != 3 || FAILED(CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED))) return 1;
    int result = 1;
    try {
        std::wstring error, packet; EngineSnapshot parsed;
        const std::string sample = "<state api=\"4\" deviceId=\"LT3-abc\" nick=\"me\"><hosts><host id=\"LT3-peer\" name=\"A &amp; B\" online=\"1\" address=\"192.0.2.1\"/></hosts><messages><message id=\"a\" peer=\"LT3-peer\" direction=\"in\" kind=\"message\" time=\"10\"><body>hello &lt;world&gt;\n中文</body><files>one.txt\ntwo.txt</files></message></messages></state>";
        if (!ParseSnapshot(sample, parsed, error) || parsed.peers.size() != 1 || parsed.peers[0].name != L"A & B" || parsed.messages.size() != 1 || parsed.messages[0].body != L"hello <world>\n中文" || parsed.messages[0].files != L"one.txt\ntwo.txt") throw std::runtime_error("snapshot parse");
        if (ParseSnapshot("<!DOCTYPE state [<!ENTITY x SYSTEM 'file:///C:/Windows/win.ini'>]><state api='4'>&x;</state>", parsed, error)) throw std::runtime_error("DTD accepted");
        if (ParseResult("<result ok='0' error='failed'/>", error) || error != L"failed") throw std::runtime_error("engine error ignored");
        if (!ParseResult("<result ok='1' packet='42'/>", error, &packet) || packet != L"42") throw std::runtime_error("packet parse");
        EngineBridge bridge;
        if (!bridge.Load(argv[1], error)) throw std::runtime_error("load engine");
        if (!ParseResult(bridge.Start(_wtoi(argv[2])), error)) throw std::runtime_error("start engine");
        if (!ParseSnapshot(bridge.Snapshot(), parsed, error) || parsed.deviceId.empty()) throw std::runtime_error("real engine snapshot");
        if (!ParseResult(bridge.Refresh(), error) || !ParseResult(bridge.Stop(), error)) throw std::runtime_error("engine lifecycle");
        std::cout << "PASS native C ABI bridge, real engine lifecycle, UTF-8 XML, identity, DTD rejection and errors\n"; result = 0;
    } catch (const std::exception& exception) { std::cerr << "FAIL " << exception.what() << "\n"; }
    CoUninitialize(); return result;
}
