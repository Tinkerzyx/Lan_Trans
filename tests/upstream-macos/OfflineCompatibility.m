// Calls original upstream object code with existing synthetic Windows fixtures.
#import <Cocoa/Cocoa.h>
#import "MessageCenter.h"
#import "RecvMessage.h"
#import "RecvFile.h"
#import "NSData+IPMessenger.h"
#import "NSString+IPMessenger.h"
@interface MessageCenter (OfflineProbe)
- (void)parseReceivedAttachments:(NSString *)text to:(RecvMessage *)message;
@end
static void require(BOOL value, NSString *label) {
    if (!value) { fprintf(stderr,"FAIL: %s\n",label.UTF8String); exit(1); }
}
int main(int argc, const char **argv) {
    @autoreleasepool {
        require(argc==2,@"fixture path");
        NSData *input=[NSData dataWithContentsOfFile:@(argv[1])];
        NSDictionary *fixture=[NSJSONSerialization JSONObjectWithData:input options:0 error:nil];
        require(fixture!=nil,@"JSON fixture");
        unsigned vectors=0, offers=0;
        for (NSDictionary *row in fixture[@"binary"]) {
            NSData *expected=[[NSData alloc] initWithBase64EncodedString:row[@"base64"] options:0];
            require([[NSData dataWithHexEncodedString:row[@"hex"]] isEqualToData:expected],row[@"name"]);
            require([[NSData dataWithBase64EncodedString:row[@"base64"]] isEqualToData:expected],row[@"name"]);
            require([[expected hexEncodedString] isEqualToString:row[@"hex"]],row[@"name"]);
            require([[expected base64EncodedString] isEqualToString:row[@"base64"]],row[@"name"]);
            ++vectors;
        }
        MessageCenter *center=[[MessageCenter alloc] init]; // No startupServer or application object.
        for (NSDictionary *row in fixture[@"offers"]) {
            NSData *bytes=[[NSData alloc] initWithBase64EncodedString:row[@"base64"] options:0];
            NSString *text=[NSString stringWithData:bytes utf8Encoded:YES];
            require([[text dataUsingUTF8:YES nullTerminate:NO] isEqualToData:bytes],row[@"name"]);
            RecvMessage *message=[[RecvMessage alloc] init];
            [center parseReceivedAttachments:text to:message];
            NSArray *expected=row[@"files"];
            require(message.attachments.count==expected.count && message.clipboards.count==0,row[@"name"]);
            for (NSUInteger i=0;i<expected.count;++i) {
                RecvFile *file=message.attachments[i]; NSDictionary *want=expected[i];
                require([file.name isEqualToString:want[@"name"]] && file.size==[want[@"size"] unsignedLongLongValue]
                    && file.fileID==[want[@"id"] longLongValue] && file.type==[want[@"type"] integerValue],row[@"name"]);
            }
            printf("offer %s: files=%lu clipboard=%lu\n",[row[@"name"] UTF8String],(unsigned long)message.attachments.count,(unsigned long)message.clipboards.count);
            ++offers;
        }
        printf("PASS: %u binary vectors (Hex/Base64 encode+decode), %u actual upstream legacy offer parses\n",vectors,offers);
    }
    return 0;
}
