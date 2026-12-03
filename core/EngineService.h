#pragma once
#include <string>
#include <memory>
#include <vector>

enum class EngineOperation { Snapshot, Refresh, Discover, Profile, Receive, Cancel, Send, SendImage, PrintPolicy, Control, ReleaseControls, Visibility };

struct EngineRequest {
    EngineOperation operation;
    std::vector<std::string> arguments;
    std::string output;
};

class TMainWin;
class TRecvDlg;
class SendMsg;
struct MsgBuf;
class EngineService {
public:
    static void Start(TMainWin *main);
    static ULONG PrintFlags();
    static bool CanAnnounce(ULONG command);
    static void Reset();
    static void CancelActive(TRecvDlg *dialog);
    static bool PacketReceived(const MsgBuf *message);
    static void Tick();
    static void DiscoverPeers();
    static bool Dispatch(UINT message, LPARAM parameter);
    static void Received(TRecvDlg *dialog);
    static void Completed(TRecvDlg *dialog, bool success);
    static void Track(std::shared_ptr<SendMsg> message);
    static void SentFile(ULONG packet, int fileId, bool success, long long bytes, const std::string &sourceError);
    static std::string Execute(EngineOperation operation, const std::vector<std::string> &arguments);
};
