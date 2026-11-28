#pragma once

class LanTransSettingsRegistry : public TRegistry {
    int baseDepth;
    bool Allowed(const char *key) const {
        return openCnt > baseDepth || (key && (!strcmp(key, "HostInfo2") || !strcmp(key, "Crypt") || !strcmp(key, "Crypt2")));
    }
public:
    LanTransSettingsRegistry(const char *company, char *application) : TRegistry(company, application), baseDepth(openCnt) {}
    BOOL OpenKey(const char *key, BOOL create = FALSE) { return Allowed(key) ? TRegistry::OpenKey(key, create) : FALSE; }
    BOOL CreateKey(const char *key) { return OpenKey(key, TRUE); }
    BOOL GetInt(const char *key, int *value) { return openCnt > baseDepth ? TRegistry::GetInt(key, value) : FALSE; }
    BOOL GetLong(const char *key, long *value) { return openCnt > baseDepth ? TRegistry::GetLong(key, value) : FALSE; }
    BOOL GetInt64(const char *key, int64 *value) { return openCnt > baseDepth ? TRegistry::GetInt64(key, value) : FALSE; }
    BOOL GetStr(const char *key, char *value, int length) { return openCnt > baseDepth ? TRegistry::GetStr(key, value, length) : FALSE; }
    BOOL GetStrW(const WCHAR *key, WCHAR *value, int length) { return openCnt > baseDepth ? TRegistry::GetStrW(key, value, length) : FALSE; }
};
