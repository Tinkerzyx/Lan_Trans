#include "../upstream/ipmsg-master/src/ipmsg.h"
#include "EngineService.h"
#include "DeviceIdentity.h"
#include "TransferDiagnostics.h"
#include "../build/ProductVersion.h"
#include <sstream>
#include <set>
#include <algorithm>
#include <stdexcept>
#include <atomic>

using namespace std;

namespace {
const UINT BridgeMessage = WM_APP + 900;
const UINT ImageAttribute = 0x01000000;
const int64 ImageLimit = 50 * 1024 * 1024;
const ULONG ControlOption = IPMSG_FLAG_RESV1;
ULONG printFlags = 0;
atomic<bool> visible { true };
set<ULONG> controlPackets;
bool IsImage(FileInfo *file) {
    string name = file->Fname();
    size_t dot = name.find_last_of('.');
    string extension = dot == string::npos ? "" : name.substr(dot);
    transform(extension.begin(), extension.end(), extension.begin(), [](unsigned char character) { return (char)tolower(character); });
    return GET_MODE(file->Attr()) == IPMSG_FILE_REGULAR && file->Size() > 0 && file->Size() <= ImageLimit
        && (extension == ".png" || extension == ".jpg" || extension == ".jpeg" || extension == ".gif" || extension == ".bmp");
}
TMainWin *engine = NULL;
struct Inbox {
    DWORD dialogId;
    string id, peer, name, body, files, attachments;
    time_t timestamp;
    bool sealed, encrypted, signedMessage, opened;
    string transfer, directory, transferError;
    int64 bytes = 0, totalBytes = 0;
    bool image = false;
    int64 imageSize = 0;
    bool control = false;
};
vector<Inbox> inbox;
vector<shared_ptr<SendMsg>> outgoing;
map<ULONG, string> outgoingFiles;
map<ULONG, string> outgoingAttachments;
map<ULONG, string> outgoingSourceErrors;
map<ULONG, int> outgoingFileCount;
map<ULONG, set<int>> completedFiles, failedFiles;
map<ULONG, int64> outgoingImages, outgoingTotals;
map<ULONG, map<int, int64>> terminalFileBytes;
uint64 receivedPackets = 0;
ULONG lastMode = 0;
map<string, ULONGLONG> lastSeen;
map<string, ULONGLONG> lastChallenge;
ULONGLONG nextDiscovery = 0;
vector<HostSub> directedTargets;

string Encode(const string &value) {
    vector<char> buffer(value.size() * 2 + 8);
    bin2b64str((const BYTE *)value.data(), value.size(), buffer.data());
    return buffer.data();
}
string Xml(const string &value) {
    string output;
    for (unsigned char letter: value) {
        switch (letter) {
        case '&': output += "&amp;"; break;
        case '<': output += "&lt;"; break;
        case '>': output += "&gt;"; break;
        case '"': output += "&quot;"; break;
        case '\'': output += "&apos;"; break;
        default: if (letter >= 32 || letter == '\n' || letter == '\r' || letter == '\t') output += letter;
        }
    }
    return output;
}
string Peer(const HostSub &host) {
    if (DeviceIdentity::IsToken(host.u.userName)) return DeviceIdentity::Peer(host.u.userName);
    return Encode(string(host.u.userName) + "\n" + host.u.hostName);
}
string Attr(const char *name, const string &value) { return string(" ") + name + "=\"" + Xml(value) + "\""; }
string AttachmentXml(FileInfo *file) {
    return "<attachment" + Attr("name", file->Fname())
        + Attr("type", GET_MODE(file->Attr()) == IPMSG_FILE_DIR ? "folder" : "file") + "/>";
}
string Number(int64 value) { return to_string(value); }
string Ok() { return "<result ok=\"1\"/>"; }
string Error(const string &message) { return "<result ok=\"0\"" + Attr("error", message) + "/>"; }

}

void EngineService::Start(TMainWin *main) { engine = main; nextDiscovery = GetTickCount64() + 1500; }
ULONG EngineService::PrintFlags() { return printFlags; }
bool EngineService::CanAnnounce(ULONG command) {
    ULONG mode = GET_MODE(command);
    return visible || (mode != IPMSG_BR_ENTRY && mode != IPMSG_ANSENTRY && mode != IPMSG_BR_ABSENCE);
}
bool EngineService::PacketReceived(const MsgBuf *message) {
    receivedPackets++;
    lastMode = GET_MODE(message->command);
    if (!engine) return true;
    if (IsSameHost(const_cast<HostSub *>(&message->hostSub), engine->msgMng->GetLocalHost())) return false;
    string peer = Peer(message->hostSub);
    if (lastMode == IPMSG_BR_EXIT) {
        Host *host = engine->hosts.GetHostByAddr(const_cast<HostSub *>(&message->hostSub));
        if (!host || !IsSameHost(&host->hostSub, const_cast<HostSub *>(&message->hostSub))) return false;
        lastSeen.erase(peer); return true;
    }
    ULONGLONG now = GetTickCount64();
    lastSeen[peer] = now;
    if (lastMode == IPMSG_ANSENTRY && (!lastChallenge.count(peer) || now - lastChallenge[peer] >= 10000)) {
        lastChallenge[peer] = now;
        engine->BroadcastEntrySub(message->hostSub.addr, message->hostSub.portNo, IPMSG_BR_ENTRY);
    }
    return true;
}
void EngineService::DiscoverPeers() {
    if (!engine) return;
    if (!visible) { nextDiscovery = GetTickCount64() + 10000; return; }
    engine->MakeBrListEx();
    for (auto address = engine->brListEx.TopObj(); address; address = engine->brListEx.NextObj(address))
        engine->BroadcastEntrySub(address->Addr(), engine->portNo, IPMSG_BR_ENTRY);
    set<string> targets;
    for (auto &target : directedTargets) {
        string endpoint = string(target.addr.S()) + ":" + Number(target.portNo);
        if (targets.insert(endpoint).second) engine->BroadcastEntrySub(&target, IPMSG_BR_ENTRY);
    }
    for (int index = 0; index < engine->cfg->priorityHosts.HostCnt() && targets.size() < 256; index++) {
        Host *host = engine->cfg->priorityHosts.GetHost(index);
        if (IsSameHost(&host->hostSub, engine->msgMng->GetLocalHost())) continue;
        string endpoint = string(host->hostSub.addr.S()) + ":" + Number(host->hostSub.portNo);
        if (targets.insert(endpoint).second) engine->BroadcastEntrySub(&host->hostSub, IPMSG_BR_ENTRY);
    }
    nextDiscovery = GetTickCount64() + 10000;
}
void EngineService::Tick() {
    if (!engine) return;
    ULONGLONG now = GetTickCount64();
    for (int index = 0; index < engine->hosts.HostCnt(); index++) {
        Host *host = engine->hosts.GetHost(index);
        auto seen = lastSeen.find(Peer(host->hostSub));
        if (seen == lastSeen.end() || now - seen->second >= 45000) {
            if(host->active&&host->fileCapabilityEpoch!=UINT64_MAX)++host->fileCapabilityEpoch;
            host->active = false;
        }
    }
    if (now >= nextDiscovery) DiscoverPeers();
}
void EngineService::CancelActive(TRecvDlg *dialog) {
	lt_transfer::Record(lt_transfer::Cancelled,dialog->msg.packetNo);
    if (dialog->fileObj && dialog->fileObj->conInfo) {
        shutdown(dialog->fileObj->conInfo->sd, SD_BOTH);
        dialog->EndRecvFile(true);
    }
}
void EngineService::Reset() {
    outgoing.clear();
    inbox.clear();
    outgoingFiles.clear();
    outgoingAttachments.clear();
    outgoingSourceErrors.clear();
    outgoingFileCount.clear();
    completedFiles.clear();
    failedFiles.clear();
    outgoingImages.clear(); outgoingTotals.clear(); terminalFileBytes.clear();
    controlPackets.clear(); printFlags = 0; visible = true;
    receivedPackets = 0;
    lastMode = 0;
    lastSeen.clear(); lastChallenge.clear(); nextDiscovery = 0;
    directedTargets.clear();
    engine = NULL;
}
bool EngineService::Dispatch(UINT message, LPARAM parameter) {
    if (message != BridgeMessage) return false;
    EngineRequest *request = (EngineRequest *)parameter;
    try { request->output = Execute(request->operation, request->arguments); }
    catch (const exception &failure) { request->output = Error(failure.what()); }
    catch (...) { request->output = Error("Native engine operation failed."); }
    return true;
}
void EngineService::Track(shared_ptr<SendMsg> message) {
    // Recovered send queues retain command flags, but not our process-local index.
    if (message->Size() > 0 && (message->Entry(0)->Command() & ControlOption)) controlPackets.insert(message->PacketNo());
    if (message->shareStr.Len()) {
        lt_transfer::Record(lt_transfer::Offered,message->PacketNo(),0,0,0,0,0,0,0,0,0,0,0,0,1);
        ShareInfo share(message->shareStr.Buf());
        string names, attachments;
        for (int index = 0; index < share.fileCnt; index++) {
            if (!names.empty()) names += "\n";
            names += share.fileInfo[index]->Fname();
            attachments += AttachmentXml(share.fileInfo[index]);
        }
        outgoingFiles[message->PacketNo()] = names;
        outgoingAttachments[message->PacketNo()] = attachments;
        outgoingFileCount[message->PacketNo()] = share.fileCnt;
        if (share.fileCnt == 1 && (share.fileInfo[0]->Attr() & ImageAttribute) && IsImage(share.fileInfo[0])) outgoingImages[message->PacketNo()] = share.fileInfo[0]->Size();
    }
    outgoing.push_back(message);
}
void EngineService::SentFile(ULONG packet, int fileId, bool success, long long bytes, const string &sourceError) {
    lt_transfer::Record(success?lt_transfer::Complete:lt_transfer::Stopped,packet,0,0,0,0,0,0,0,0,0,success?0:1,bytes,0,1);
    terminalFileBytes[packet][fileId]=bytes;
    if (success) { completedFiles[packet].insert(fileId); failedFiles[packet].erase(fileId); }
    else failedFiles[packet].insert(fileId);
    if (!sourceError.empty()) outgoingSourceErrors[packet]=sourceError;
    if (success && failedFiles[packet].empty()) outgoingSourceErrors.erase(packet);
}
void EngineService::Received(TRecvDlg *dialog) {
    Inbox item;
    MsgBuf &message = *dialog->GetMsgBuf();
    item.dialogId = dialog->twinId;
    item.peer = Peer(message.hostSub);
    item.id = "r-" + item.peer + "-" + Number(message.packetNo);
    auto duplicate = find_if(inbox.begin(), inbox.end(), [&](const Inbox &entry) { return entry.id == item.id; });
    if (duplicate != inbox.end()) { duplicate->dialogId = item.dialogId; return; }
    char nickname[MAX_LISTBUF] = {};
    MakeNick(dialog->cfg, &message.hostSub, dialog->hosts, nickname);
    item.name = nickname;
    item.body = message.msgBuf.s();
    item.control = (message.command & ControlOption) != 0;
    item.timestamp = message.timestamp;
    item.sealed = (message.command & IPMSG_SECRETOPT) != 0;
    item.encrypted = (dialog->logOpt & (LOG_ENC0 | LOG_ENC1 | LOG_ENC2 | LOG_SIGN_OK | LOG_SIGN2_OK)) != 0;
    item.signedMessage = (dialog->logOpt & (LOG_SIGN_OK | LOG_SIGN2_OK)) != 0;
    item.opened = dialog->openFlg;
    if (dialog->shareInfo) {
        if (dialog->shareInfo->fileCnt == 1) {
            FileInfo *file = dialog->shareInfo->fileInfo[0];
            item.image = (file->Attr() & ImageAttribute) && IsImage(file) && DeviceIdentity::IsToken(message.hostSub.u.userName);
            if (item.image) item.imageSize = file->Size();
        }
        for (int index = 0; index < dialog->shareInfo->fileCnt; index++) {
            FileInfo *file = dialog->shareInfo->fileInfo[index]; item.totalBytes += file->Size();
            if (GET_MODE(file->Attr()) == IPMSG_FILE_CLIPBOARD) continue;
            if (!item.files.empty()) item.files += "\n";
            item.files += file->Fname();
            item.attachments += AttachmentXml(file);
        }
    }
    item.transfer = item.files.empty() ? "" : "offered";
    inbox.push_back(item);
}
void EngineService::Completed(TRecvDlg *dialog, bool success) {
    if(dialog->receiveIo){dialog->receiveIo->progress(dialog->fileObj->totalTrans);dialog->receiveIo->finish(success);}
    if(success)dialog->fileOfferCancelled=true;
	lt_transfer::Record(success?lt_transfer::Complete:lt_transfer::Stopped,dialog->msg.packetNo,dialog->fileRequestPacket,dialog->fileRequestCommand,dialog->fileRequestSuite,0,0,0,0,0,0,success?0:1,
		dialog->fileObj->totalTrans,dialog->fileObj->fileInfo?dialog->fileObj->fileInfo->Size():0);
    for (Inbox &entry: inbox) {
        if (entry.dialogId != dialog->twinId) continue;
        entry.transfer = success ? "complete" : "error";
        entry.transferError = success ? "" : *dialog->fileObj->transferError ? dialog->fileObj->transferError : "接收已取消或连接已中断";
        entry.bytes = dialog->fileObj->totalTrans;
        entry.directory = dialog->fileObj->saveDir;
    }
}

string EngineService::Execute(EngineOperation operation, const vector<string> &arguments) {
    vector<string> fields(1);
    fields.insert(fields.end(), arguments.begin(), arguments.end());
    if (operation == EngineOperation::Visibility) {
        if (fields.at(1) != "0" && fields.at(1) != "1") return Error("在线状态无效。");
        bool requested = fields[1] == "1";
        if (visible != requested) {
            visible = requested;
            // The native message loop owns both this transition and UDP sends.
            // Drop delayed answers so they cannot survive a quick hidden/online cycle.
            engine->KillTimer(IPMSG_ANS_TIMER);
            engine->ansTimerID = 0;
            while (auto answer = engine->ansList->GetObj(USED_LIST)) engine->ansList->PutObj(FREE_LIST, answer);
            engine->KillTimer(IPMSG_ENTRY_TIMER);
            engine->KillTimer(IPMSG_DELAYENTRY_TIMER);
            if (visible) { DiscoverPeers(); }
            else {
                engine->BroadcastEntry(IPMSG_BR_EXIT);
                // Known direct peers may not receive a subnet broadcast.
                set<string> targets;
                auto leave = [&](HostSub &peer) {
                    if (IsSameHost(&peer, engine->msgMng->GetLocalHost())) return;
                    if (!peer.addr.IsEnabled() || !peer.portNo || targets.size() >= 256) return;
                    string endpoint = string(peer.addr.S()) + ":" + Number(peer.portNo);
                    if (targets.insert(endpoint).second) engine->BroadcastEntrySub(&peer, IPMSG_BR_EXIT);
                };
                for (int i = 0; i < engine->hosts.HostCnt(); ++i) leave(engine->hosts.GetHost(i)->hostSub);
                for (auto &target : directedTargets) leave(target);
                for (int i = 0; i < engine->cfg->priorityHosts.HostCnt(); ++i) leave(engine->cfg->priorityHosts.GetHost(i)->hostSub);
            }
        }
        return "<result ok=\"1\"" + Attr("visible", visible ? "1" : "0") + "/>";
    }
    if (operation == EngineOperation::ReleaseControls) {
        string selected = "\n" + fields.at(1) + "\n";
        if (selected.size() > 1024 * 1024) return Error("控制消息回收列表过大。");
        inbox.erase(remove_if(inbox.begin(), inbox.end(), [&](const Inbox &item) {
            return item.control && (!item.image || item.transfer == "complete" || item.transfer == "error" || item.transfer == "unavailable")
                && selected.find("\n" + item.id + "\n") != string::npos;
        }), inbox.end());
        // Delivered controls are not chat history. Keep active attachment shares until complete.
        outgoing.erase(remove_if(outgoing.begin(), outgoing.end(), [&](const shared_ptr<SendMsg> &message) {
            ULONG packet = message->PacketNo();
            if (!controlPackets.count(packet) || !message->IsSendFinish()) return false;
            if (outgoingImages.count(packet) && completedFiles[packet].size() < outgoingFileCount[packet]) return false;
            controlPackets.erase(packet); outgoingFiles.erase(packet); outgoingAttachments.erase(packet); outgoingFileCount.erase(packet); completedFiles.erase(packet); failedFiles.erase(packet); outgoingImages.erase(packet); terminalFileBytes.erase(packet);
            return true;
        }), outgoing.end());
        return Ok();
    }
    if (operation == EngineOperation::Snapshot) {
        string output = "<state api=\"4\" engine=\"in-process\"" + Attr("nick", engine->cfg->NickNameStr) + Attr("group", engine->cfg->GroupNameStr)
            + Attr("appVersion", LT_PRODUCT_VERSION) + Attr("visible", visible ? "1" : "0") + Attr("deviceId", Peer(*engine->msgMng->GetLocalHost()))
            + Attr("port", Number(engine->portNo)) + Attr("absence", Number(engine->cfg->AbsenceCheck))
            + Attr("pid", Number(GetCurrentProcessId())) + Attr("receivedPackets", Number(receivedPackets))
            + Attr("lastMode", Number(lastMode)) + "><policy"
            + Attr("updates", Number(engine->cfg->updateFlag))
            + Attr("remoteCommands", Number(engine->cfg->RemoteRebootMode | engine->cfg->RemoteExitMode | engine->cfg->RemoteIPMsgExitMode))
            + Attr("forwarding", Number(engine->cfg->hookMode)) + Attr("master", Number(engine->cfg->DirMode))
            + Attr("hotkeys", Number(engine->cfg->HotKeyCheck)) + Attr("autoReceive", Number(engine->cfg->autoSaveFlags))
            + Attr("clipboard", Number(engine->cfg->ClipMode)) + " nativeSettings=\"0\"/><hosts>";
        set<string> known;
        auto addHost = [&](Host *host, bool online) {
            string peer = Peer(host->hostSub);
            if (IsSameHost(&host->hostSub, engine->msgMng->GetLocalHost())) return;
            if (known.count(peer)) return;
            known.insert(peer);
            auto seen = lastSeen.find(peer);
            online = online && seen != lastSeen.end() && GetTickCount64() - seen->second < 45000;
            output += "<host" + Attr("id", peer) + Attr("name", *host->nickName ? host->nickName : host->hostSub.u.userName)
                + Attr("machine", host->hostSub.u.hostName) + Attr("address", host->hostSub.addr.S())
                + Attr("port", Number(host->hostSub.portNo)) + Attr("group", host->groupName)
                + Attr("online", online ? "1" : "0") + Attr("away", (host->hostStatus & IPMSG_ABSENCEOPT) ? "1" : "0")
                + Attr("encryption", (host->hostStatus & IPMSG_ENCRYPTOPT) ? "1" : "0")
                + Attr("printProtocol", (host->hostStatus & IPMSG_FLAG_RESV1) ? "1" : "0")
                + Attr("printImages", (host->hostStatus & IPMSG_FLAG_RESV2) && (host->hostStatus & LANTRANS_PRINT_V2) ? "1" : "0") + "/>";
        };
        for (int index = 0; index < engine->hosts.HostCnt(); index++) {
            Host *host = engine->hosts.GetHost(index);
            addHost(host, host->active);
        }
        for (int index = 0; index < engine->cfg->priorityHosts.HostCnt(); index++) addHost(engine->cfg->priorityHosts.GetHost(index), false);
        output += "</hosts><messages>";
        for (const auto &message: outgoing) {
            for (size_t index = 0; index < message->Size(); index++) {
                SendEntry *entry = message->Entry((int)index);
                Host *host = entry->Host();
                string delivery = entry->Status() == ST_DONE ? "delivered" : !host->active ? "queued"
                    : entry->Status() == ST_GETCRYPT ? "negotiating" : "sending";
                string transfer;
                if (entry->UseFile()) {
                    transfer = completedFiles[message->PacketNo()].size() >= outgoingFileCount[message->PacketNo()] && outgoingFileCount[message->PacketNo()] > 0 ? "complete" : "unavailable";
                    if (ShareInfo *share = engine->shareMng->Search(message->PacketNo())) {
                        transfer = failedFiles[message->PacketNo()].empty() ? "offered" : "error";
                        for (int count = 0; count < share->hostCnt; count++) {
                            for (int file = 0; file < share->fileCnt; file++) {
                                if (share->transStat[count * share->fileCnt + file] == ShareMng::TRANS_BUSY) transfer = "transferring";
                            }
                        }
                    }
                }
                // Retain failed attempt bytes; an active retry replaces its previous
                // attempt rather than counting retransmitted bytes twice.
                auto perFile=terminalFileBytes[message->PacketNo()];
                for(auto active=engine->sendFileList.TopObj();active;active=engine->sendFileList.NextObj(active)) if(active->packetNo==message->PacketNo()) perFile[active->fileInfo->Id()]=InterlockedCompareExchange64(&active->payloadBytes,0,0);
                int64 progress=0;for(const auto &file:perFile) progress+=file.second;
                string files = outgoingFiles[message->PacketNo()];
                string attachments = outgoingAttachments[message->PacketNo()];
                if (ShareInfo *share = engine->shareMng->Search(message->PacketNo())) {
                    files.clear();
                    attachments.clear();
                    for (int file = 0; file < share->fileCnt; file++) {
                        if (!files.empty()) files += "\n";
                        files += share->fileInfo[file]->Fname();
                        attachments += AttachmentXml(share->fileInfo[file]);
                    }
                }
                bool encrypted = (entry->Command() & IPMSG_ENCRYPTOPT) && entry->Status() >= ST_SENDMSG;
                output += "<message" + Attr("id", "s-" + Number(message->PacketNo()) + "-" + Peer(host->hostSub))
                    + Attr("peer", Peer(host->hostSub)) + Attr("name", *host->nickName ? host->nickName : host->hostSub.u.userName)
                    + Attr("direction", "out") + Attr("time", Number(message->timestamp)) + Attr("delivery", delivery)
                    + Attr("encrypted", encrypted ? "1" : "0") + Attr("sealed", (entry->Command() & IPMSG_SECRETOPT) ? "1" : "0")
                    + Attr("kind", controlPackets.count(message->PacketNo()) ? (outgoingImages.count(message->PacketNo()) ? "repair" : "control") : outgoingImages.count(message->PacketNo()) ? "image" : "message")
                    + Attr("imageSize", Number(outgoingImages.count(message->PacketNo()) ? outgoingImages.at(message->PacketNo()) : 0))
                    + Attr("transferError",outgoingSourceErrors[message->PacketNo()])
                    + Attr("bytes",Number(progress)) + Attr("totalBytes",Number(outgoingTotals[message->PacketNo()])) + Attr("transfer", transfer) + "><body>" + Xml(message->msgBuf.s()) + "</body><files>" + Xml(files) + "</files><attachments>" + attachments + "</attachments></message>";
            }
        }
        for (Inbox &entry: inbox) {
            TRecvDlg *dialog = engine->recvList.Search(entry.dialogId);
            if (dialog) {
                entry.opened = dialog->openFlg;
                if (dialog->fileObj && dialog->fileObj->conInfo) {
                    entry.transfer = "transferring";
                    entry.bytes = dialog->fileObj->totalTrans + dialog->fileObj->offset;
                }
                if (dialog->openFlg && !dialog->FileAttacheRemain() && !dialog->UseClipboard() && !dialog->IsOpenMsgSending()) {
                    engine->PostMessage(WM_RECVDLG_EXIT, 0, dialog->twinId);
                }
            }
            output += "<message" + Attr("id", entry.id) + Attr("peer", entry.peer) + Attr("name", entry.name)
                + Attr("direction", "in") + Attr("time", Number(entry.timestamp)) + Attr("delivery", "received")
                + Attr("encrypted", entry.encrypted ? "1" : "0") + Attr("signed", entry.signedMessage ? "1" : "0")
                + Attr("sealed", entry.sealed && !entry.opened ? "1" : "0") + Attr("transfer", entry.transfer)
                + Attr("kind", entry.control ? (entry.image ? "repair" : "control") : entry.image ? "image" : "message") + Attr("imageSize", Number(entry.imageSize))
                + Attr("totalBytes",Number(entry.totalBytes)) + Attr("bytes", Number(entry.bytes)) + Attr("directory", entry.directory) + Attr("transferError", entry.transferError) + "><body>"
                + Xml(entry.sealed && !entry.opened ? "" : entry.body) + "</body><files>" + Xml(entry.files) + "</files><attachments>" + entry.attachments + "</attachments></message>";
        }
        return output + "</messages>" + lt_transfer::SnapshotXml() + "</state>";
    }
    if (operation == EngineOperation::Refresh) { DiscoverPeers(); return Ok(); }
    if (operation == EngineOperation::PrintPolicy) {
        printFlags = IPMSG_FLAG_RESV1 | LANTRANS_PRINT_V2 | (fields.at(1) == "image" ? IPMSG_FLAG_RESV2 : 0);
        engine->BroadcastEntry(IPMSG_BR_NOTIFY); return Ok();
    }
    if (operation == EngineOperation::Discover) {
        Addr address(fields.at(1).c_str());
        int port = stoi(fields.at(2));
        if (!address.IsEnabled() || port < 1 || port > 65535) return Error("请输入有效的 IP 地址和端口。");
        auto target = find_if(directedTargets.begin(), directedTargets.end(), [&](const HostSub &value) { return value.addr == address && value.portNo == port; });
        if (target == directedTargets.end()) {
            if (directedTargets.size() >= 256) return Error("定向发现设备过多，请重启后重试。");
            HostSub destination = {};
            destination.addr = address; destination.portNo = port;
            directedTargets.push_back(destination);
        }
        engine->BroadcastEntrySub(address, port, IPMSG_BR_ENTRY);
        return Ok();
    }
    if (operation == EngineOperation::Profile) {
        if (fields.at(1).empty() || fields.at(1).size() >= sizeof(engine->cfg->NickNameStr)) return Error("显示名称为空或过长。");
        strncpyz(engine->cfg->NickNameStr, fields[1].c_str(), sizeof(engine->cfg->NickNameStr));
        *engine->cfg->GroupNameStr = 0;
        engine->BroadcastEntry(IPMSG_BR_NOTIFY);
        return Ok();
    }
    if (operation == EngineOperation::Receive || operation == EngineOperation::Cancel) {
        auto iterator = find_if(inbox.begin(), inbox.end(), [&](const Inbox &entry) { return entry.id == fields.at(1); });
        if (iterator == inbox.end()) return Error("找不到这条消息。");
        TRecvDlg *dialog = engine->recvList.Search(iterator->dialogId);
        if (!dialog) return Error("附件会话已结束，请让发送方重新发送。");
        if (operation == EngineOperation::Cancel) {
            dialog->fileOfferCancelled=true;
            lt_transfer::Record(lt_transfer::Cancelled,dialog->msg.packetNo,dialog->fileRequestPacket,dialog->fileRequestCommand,dialog->fileRequestSuite);
            if (dialog->fileObj && dialog->fileObj->conInfo) dialog->EndRecvFile(true);
            return Ok();
        }
        if (!dialog->openFlg) return Error("不支持此消息类型，请使用同一版 LanTrans 重新发送。");
        if (!dialog->shareInfo || !dialog->shareInfo->fileCnt || !dialog->fileObj) return Error("没有可接收的附件。");
        if (dialog->fileObj->conInfo) return Error("文件正在接收中。");
        string directory = fields.at(2);
        DWORD attributes = GetFileAttributesU8(directory.c_str());
        if (directory.size() >= MAX_PATH_U8 || attributes == INVALID_FILE_ATTRIBUTES || !(attributes & FILE_ATTRIBUTE_DIRECTORY)) return Error("保存目录无效。");
        for (int index = 0; index < dialog->shareInfo->fileCnt; index++) {
            FileInfo *file = dialog->shareInfo->fileInfo[index];
            string name = file->Fname();
            if (name.empty() || name == "." || name == ".." || name.find_first_of("\\/:*") != string::npos) return Error("附件名称无效。");
            string target = directory + "\\" + name;
            if (GetFileAttributesU8(target.c_str()) != INVALID_FILE_ATTRIBUTES) return Error("保存目录中已有同名文件或文件夹，请选择其他目录。");
            file->SetSelected(GET_MODE(file->Attr()) != IPMSG_FILE_CLIPBOARD);
        }
        dialog->fileObj->Init();
        strncpyz(dialog->fileObj->saveDir, directory.c_str(), MAX_PATH_U8);
        iterator->directory = directory;
        iterator->transfer = "transferring";
        iterator->transferError.clear();
        if (!dialog->SaveFile() || !dialog->fileObj->conInfo) {
            iterator->transfer = "error";
            if (iterator->transferError.empty()) iterator->transferError = "无法连接发送方，发送方需要保持运行。";
            return Error(iterator->transferError);
        }
        return Ok();
    }
    if (operation == EngineOperation::Send || operation == EngineOperation::SendImage || operation == EngineOperation::Control) {
        Host *target = NULL;
        for (int index = 0; index < engine->hosts.HostCnt(); index++) {
            Host *host = engine->hosts.GetHost(index);
            if (Peer(host->hostSub) == fields.at(1)) { target = host; break; }
        }
        if (!target) for (int index = 0; index < engine->cfg->priorityHosts.HostCnt(); index++) {
            Host *host = engine->cfg->priorityHosts.GetHost(index);
            if (Peer(host->hostSub) == fields.at(1)) { target = host; break; }
        }
        if (!target) return Error("联系人尚未被发现，刷新或手动添加 IP 后重试。");
        bool control = operation == EngineOperation::Control;
        if (control && (!(target->hostStatus & IPMSG_FLAG_RESV1) || !(target->hostStatus & IPMSG_ENCRYPTOPT) || !DeviceIdentity::IsToken(target->hostSub.u.userName))) return Error("对方尚未启用新版打印协议或加密通信。");
        string body = fields.at(2);
        vector<string> paths;
        for (size_t index = 4; index < fields.size(); index++) if (!fields[index].empty()) paths.push_back(fields[index]);
        if (body.empty() && paths.empty()) return Error("请输入消息或添加附件。");
        if (body.size() > 16000) return Error("消息过长，请保存为文件后发送。");
        if (paths.size() > 100) return Error("每条消息最多附加 100 个项目。");
        if (operation == EngineOperation::SendImage && paths.size() != 1) return Error("每条图片消息只能包含一张图片。");
        ULONG packet = engine->msgMng->MakePacketNo();
        ShareInfo *share = NULL;
        if (!paths.empty()) {
            if (!engine->msgMng->IsAvailableTCP() || !(target->hostStatus & IPMSG_FILEATTACHOPT)) return Error("对方不支持文件传输。");
            for (const string &path: paths) if (path.size() >= MAX_PATH_U8 || GetFileAttributesU8(path.c_str()) == INVALID_FILE_ATTRIBUTES) return Error("附件不存在或路径过长。");
            share = engine->shareMng->CreateShare(packet);
            for (const string &path: paths) {
                vector<char> mutablePath(path.begin(), path.end()); mutablePath.push_back(0);
                if (!engine->shareMng->AddFileShare(share, mutablePath.data())) {
                    engine->shareMng->DestroyShare(share);
                    return Error("无法附加文件或文件夹。");
                }
            }
            if (operation == EngineOperation::Send) {
                std::istringstream sizes(fields.at(3)); int64 total=0;
                for(int i=0;i<share->fileCnt;i++) {int64 size=0; if(!(sizes>>size) || size<0) {engine->shareMng->DestroyShare(share);return Error("附件大小统计无效。");} share->fileInfo[i]->SetSize(size);total+=size;}
                outgoingTotals[packet]=total;
            }
            if (operation == EngineOperation::SendImage || control) {
                if (share->fileCnt != 1 || !IsImage(share->fileInfo[0])) {
                    engine->shareMng->DestroyShare(share);
                    return Error("图片必须为 PNG、JPEG、GIF 或 BMP，且不超过 50 MB。");
                }
                share->fileInfo[0]->SetAttr(share->fileInfo[0]->Attr() | ImageAttribute);
            }
        }
        ULONG options = (IPMSG_CAPUTF8OPT | (engine->cfg->GetCapa() ? IPMSG_ENCRYPTOPT : 0)
            | (share ? IPMSG_ENCEXTMSGOPT : 0)) & target->hostStatus;
        if (options & IPMSG_CAPUTF8OPT) options |= IPMSG_UTF8OPT;
        ULONG flags = IPMSG_SENDMSG | IPMSG_SENDCHECKOPT | options;
        if (control) flags |= ControlOption | IPMSG_NOLOGOPT;
        if (share) flags |= IPMSG_FILEATTACHOPT;
        auto message = make_shared<SendMsg>(engine->cfg, engine->msgMng, 1, packet, (HWND)NULL, false, time(NULL));
        message->RegisterHost(target);
        SendEntry *entry = message->Entry(0);
        entry->SetCommand(flags);
        entry->SetStatus(ST_INIT);
        entry->SetUseFile(share != NULL);
        int shareLength = share ? message->RegisterShare(share) : 0;
        if (body.size() + shareLength + 100 > (size_t)engine->msgMng->GetEncryptMaxMsgLen()) {
            if (share) engine->shareMng->DestroyShare(share);
            return Error("消息与附件信息超出协议容量，请分开发送。");
        }
        message->RegisterMsg(body.c_str());
        if (share) engine->shareMng->AddHostShare(share, message);
        if (!control) {
            engine->logmng->WriteSendStart(); engine->logmng->WriteSendHead(target);
            engine->logmng->WriteSendMsg(packet, body.c_str(), flags, target->active ? 0 : LOG_DELAY, time(NULL), share);
        }
        if (control) controlPackets.insert(packet);
        message->Send();
        engine->sendMng->AddMsg(message);
        return "<result ok=\"1\"" + Attr("packet", Number(packet)) + "/>";
    }
    return Error("未知操作。");
}
