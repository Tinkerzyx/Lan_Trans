#ifndef __APPLE__
#error MacIdentity requires the macOS SDK.
#endif
#include "IdentityInternal.h"
#include <IOKit/IOKitLib.h>
#include <IOKit/IOKitKeys.h>
#include <CoreFoundation/CoreFoundation.h>
#include <CommonCrypto/CommonDigest.h>
namespace {
int32_t readUuid(uint8_t *out,uint32_t capacity,uint32_t *length) {
    *length=0;
    auto matching=IOServiceMatching("IOPlatformExpertDevice");
    if(!matching) return LT_MI_READ;
    // GetMatchingService consumes matching on both success and failure.
    const io_service_t service=IOServiceGetMatchingService(kIOMainPortDefault,matching);
    if(!service) return LT_MI_READ;
    CFTypeRef property=IORegistryEntryCreateCFProperty(service,CFSTR(kIOPlatformUUIDKey),kCFAllocatorDefault,0);
    IOObjectRelease(service);
    if(!property) return LT_MI_READ;
    int32_t result=LT_MI_UUID;
    if(CFGetTypeID(property)==CFStringGetTypeID()) {
        const auto value=static_cast<CFStringRef>(property);
        const CFIndex count=CFStringGetLength(value);
        if(count>0 && count<=capacity) {
            CFIndex used=0;
            const CFIndex converted=CFStringGetBytes(value,CFRangeMake(0,count),kCFStringEncodingASCII,0,false,out,capacity,&used);
            if(converted==count && used>0 && used<=capacity) { *length=static_cast<uint32_t>(used); result=LT_MI_OK; }
        }
    }
    CFRelease(property); return result;
}
bool sha256(const uint8_t *bytes,uint32_t length,uint8_t *digest) { return CC_SHA256(bytes,length,digest)!=nullptr; }
}
extern "C" int32_t LT_MacIdentityRead(uint8_t *out,uint32_t capacity,uint32_t *length) {
    return lt_mac_identity::readUsing(readUuid,sha256,out,capacity,length);
}
