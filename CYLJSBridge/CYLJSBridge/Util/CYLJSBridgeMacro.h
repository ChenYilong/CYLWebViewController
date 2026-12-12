//
//  CYLJSBridgeMacro.h
//  CYLJSBridge
//
//  Created by karos li on 2020/5/27.
//  Copyright © 2020 karosli. All rights reserved.
//
#import <Foundation/Foundation.h>

#ifndef CYLJSBridgeMacro_h
#define CYLJSBridgeMacro_h

#ifndef CYLJS_LOCK
#define CYLJS_LOCK(lock) dispatch_semaphore_wait(lock, DISPATCH_TIME_FOREVER);
#endif

#ifndef CYLJS_UNLOCK
#define CYLJS_UNLOCK(lock) dispatch_semaphore_signal(lock);
#endif

#ifndef CYLJS_SAFE_DISPATCH_ASYNC_MAIN
#define CYLJS_SAFE_DISPATCH_ASYNC_MAIN(block)\
    if (dispatch_queue_get_label(DISPATCH_CURRENT_QUEUE_LABEL) == dispatch_queue_get_label(dispatch_get_main_queue())) {\
        block();\
    } else {\
        dispatch_async(dispatch_get_main_queue(), block);\
    }
#endif

#endif /* CYLJSBridgeMacro_h */
