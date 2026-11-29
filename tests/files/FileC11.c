#include "../../shared/engine/FileWire.h"
#include "../../platform/macos/MacSession.h"
#include <assert.h>
#include <stddef.h>
int main(void){LT_FRequest request;LT_FMeta meta={0};LT_MSEvent event={0};assert(sizeof(meta.size)==8&&sizeof(event.transfer)==8);assert(LT_FRequestParse(NULL,0,0,0,&request)!=0);assert(request.offer==0);LT_FGrant grant={0};assert(LT_FGrantBegin(&grant,1,1,1,1,0)==0);assert(LT_FGrantAuthorize(&grant,&request,1,1,0)!=0);LT_FGrantEnd(&grant);return 0;}
