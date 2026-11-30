#import "CoreRuntime.h"

@interface LTIPDelayedTask : NSObject
@property(strong) dispatch_source_t source;
@property(copy) void (^work)(void);
@end
@implementation LTIPDelayedTask
@end

@interface LTIPRuntime () {
    NSCondition *_lock;
    NSUInteger _registering;
    BOOL _closed;
    NSUInteger _outstanding;
    dispatch_queue_t _queue;
    dispatch_queue_t _workerQueue;
    NSUInteger _workers;
    NSMutableSet<LTIPDelayedTask *> *_tasks; // Only accessed on _queue.
    id<LTIPCoreHost> _host; // Immutable subscription, not the facade/current owner.
}
@end

@implementation LTIPRuntime
- (instancetype)initWithHost:(id<LTIPCoreHost>)host generation:(uint64_t)generation {
    self=[super init];
    if(self){
        _host=host;_generation=generation;_lock=[NSCondition new];_tasks=[NSMutableSet new];
        _queue=dispatch_queue_create("LanTrans.upstream-delayed",DISPATCH_QUEUE_SERIAL);
        _workerQueue=dispatch_queue_create("LanTrans.upstream-workers",DISPATCH_QUEUE_CONCURRENT);
        dispatch_queue_set_specific(_workerQueue,(__bridge void *)self,(__bridge void *)self,NULL);
        dispatch_queue_set_specific(_queue,(__bridge void *)self,(__bridge void *)self,NULL);
    }
    return self;
}
- (void)onQueue:(void (^)(void))work {
    if(dispatch_get_specific((__bridge void *)self))work();else dispatch_sync(_queue,work);
}
- (void)releaseReservation {
    [_lock lock];NSCAssert(_outstanding>0,@"Unbalanced runtime reservation");--_outstanding;[_lock unlock];
}
- (BOOL)scheduleAfter:(int64_t)nanoseconds work:(void (^)(void))work {
    if(!work||nanoseconds<0||nanoseconds>60LL*(int64_t)NSEC_PER_SEC)return NO;
    [_lock lock];
    if(_closed||_outstanding>=64){[_lock unlock];return NO;}
    ++_outstanding;++_registering;[_lock unlock];
    __block BOOL accepted=NO;
    @try {[self onQueue:^{
        // Stop can close admission while this caller waits for an executing task.
        [self->_lock lock];BOOL closed=self->_closed;[self->_lock unlock];
        if(closed){[self releaseReservation];return;}
        LTIPDelayedTask *task=nil;BOOL resumed=NO;
        @try {
        task=[LTIPDelayedTask new];task.work=work;
        task.source=dispatch_source_create(DISPATCH_SOURCE_TYPE_TIMER,0,0,self->_queue);
        if(!task.source){[self releaseReservation];return;}
        __weak LTIPRuntime *weakSelf=self;
        __weak LTIPDelayedTask *weakTask=task;
        dispatch_source_set_event_handler(task.source,^{ @autoreleasepool {
            LTIPRuntime *runtime=weakSelf;LTIPDelayedTask *item=weakTask;
            if(!runtime||!item)return;
            dispatch_source_cancel(item.source);
            [runtime->_lock lock];BOOL stopped=runtime->_closed;[runtime->_lock unlock];
            @try { if(!stopped)item.work(); }
            @catch(NSException *error){(void)error;[runtime->_host coreReport:@"runtime_task_failed" text:@""];}
            @finally {
                item.work=nil;
                dispatch_source_set_event_handler(item.source,nil);
                [runtime->_tasks removeObject:item];[runtime releaseReservation];
            }
        } });
        [self->_tasks addObject:task];
        dispatch_source_set_timer(task.source,dispatch_time(DISPATCH_TIME_NOW,nanoseconds),DISPATCH_TIME_FOREVER,0);
        dispatch_resume(task.source);resumed=YES;accepted=YES;
        } @catch(NSException *error){
            (void)error;
            if(task.source){
                dispatch_source_cancel(task.source);dispatch_source_set_event_handler(task.source,nil);
                if(!resumed)dispatch_resume(task.source);
            }
            task.work=nil;if(task)[self->_tasks removeObject:task];[self releaseReservation];
            [self->_host coreReport:@"runtime_schedule_failed" text:@""];
        }
    }];} @finally {[_lock lock];--_registering;[_lock broadcast];[_lock unlock];}
    return accepted;
}
- (BOOL)startWorker:(void (^)(void))work {
    if(!work)return NO;
    [_lock lock];
    if(_closed||_workers>=16){[_lock unlock];return NO;}
    ++_workers; // Reserve before dispatch; Stop also sees work not yet started.
    __block void (^body)(void)=nil;
    @try {
        body=[work copy];
        dispatch_async(_workerQueue,^{ @autoreleasepool {
            @try { if(![self isStopping])body(); }
            @catch(NSException *error){(void)error;[self->_host coreReport:@"runtime_worker_failed" text:@""];}
            @finally {
                body=nil;
                [self->_lock lock];--self->_workers;[self->_lock broadcast];[self->_lock unlock];
            }
        } });
    } @catch(NSException *error){
        --_workers;[_lock broadcast];[_lock unlock];@throw error;
    }
    [_lock unlock];return YES;
}
- (BOOL)isStopping { [_lock lock];BOOL value=_closed;[_lock unlock];return value; }
- (NSUInteger)workers { [_lock lock];NSUInteger value=_workers;[_lock unlock];return value; }
- (void)stopAndWait {
    // Waiting from inside work would falsely promise that its context is unused.
    if(dispatch_get_specific((__bridge void *)self))
        [NSException raise:@"LTIPRuntimeStopFromWork" format:@"Stop must run outside delayed work"];
    [_lock lock];_closed=YES;
    while(_registering)[_lock wait];
    [_lock unlock];
    [self onQueue:^{
        for(LTIPDelayedTask *task in self->_tasks){
            dispatch_source_cancel(task.source);dispatch_source_set_event_handler(task.source,nil);
            task.work=nil;[self releaseReservation];
        }
        [self->_tasks removeAllObjects];
    }];
    [_lock lock];while(_workers)[_lock wait];[_lock unlock];
}
- (NSUInteger)outstanding { [_lock lock];NSUInteger count=_outstanding;[_lock unlock];return count; }
@end
