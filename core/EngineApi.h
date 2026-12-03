#pragma once
#include <stdint.h>

#ifdef LANTRANS_ENGINE_EXPORTS
#define LT_API extern "C" __declspec(dllexport)
#else
#define LT_API extern "C" __declspec(dllimport)
#endif

LT_API char * __cdecl LT_Start(int port);
LT_API char * __cdecl LT_Stop();
LT_API char * __cdecl LT_GetSnapshot();
LT_API char * __cdecl LT_Refresh();
LT_API char * __cdecl LT_SetVisible(uint32_t visible);
LT_API char * __cdecl LT_InspectAttachment(const wchar_t *path);
LT_API char * __cdecl LT_Discover(const wchar_t *address, int port);
LT_API char * __cdecl LT_SetProfile(const wchar_t *name);
LT_API char * __cdecl LT_SetPrintPolicy(const wchar_t *policy);
LT_API char * __cdecl LT_ReleaseControls(const wchar_t *messageIds);
LT_API char * __cdecl LT_SendControl(const wchar_t *peerId, const wchar_t *payload, const wchar_t *imagePath);
LT_API char * __cdecl LT_ReceiveFiles(const wchar_t *messageId, const wchar_t *directory);
LT_API char * __cdecl LT_CancelTransfer(const wchar_t *messageId);
LT_API char * __cdecl LT_SendImage(const wchar_t *peerId, const wchar_t *path);
LT_API char * __cdecl LT_SendMessage(const wchar_t *peerId, const wchar_t *body,
    const wchar_t *const *paths, int pathCount);
LT_API void __cdecl LT_Free(void *value);
