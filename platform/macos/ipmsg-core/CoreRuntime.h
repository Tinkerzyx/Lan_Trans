// Internal delayed-work ownership for the derived upstream engine.
#import <Foundation/Foundation.h>
#import "CoreHost.h"

@interface LTIPRuntime : NSObject
@property(nonatomic, readonly) uint64_t generation;
- (instancetype)initWithHost:(id<LTIPCoreHost>)host generation:(uint64_t)generation;
// Pending + executing tasks are bounded to 64. Rejected work is never retained.
- (BOOL)scheduleAfter:(int64_t)nanoseconds work:(void (^)(void))work;
// Up to 16 queued/running cooperative workers. A worker polls isStopping.
- (BOOL)startWorker:(void (^)(void))work;
- (BOOL)isStopping;
- (NSUInteger)workers;
// Close admission, cancel pending work, wait for executing work before returning.
// Called by the facade, never from a work block (which would release its context).
- (void)stopAndWait;
- (NSUInteger)outstanding;
@end
