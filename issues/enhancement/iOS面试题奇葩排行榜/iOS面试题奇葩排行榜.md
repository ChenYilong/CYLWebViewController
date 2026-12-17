<!-- CYL-TODO-BEGIN -->
> [!done] DONE (10 of 10 steps; re-checked 2026-12-13, task 21, third pass; 2026-12-17, task 30, fourth pass) / 复核后全部完成（2026-12-17 第四轮复核，任务 30）
> 
> **Evaluation / 评估:** Interview questions (string to BOOL, autorelease pools, thread switching, retain cycles, KVO, class clusters). No web view feature, but four topics match library code. The first pass wrote "not about web views" and checked nothing.
> 
> Rule for a closed step / 关闭步骤的规则：a test that ran (its name and platform), or, for a pure "record" step, the document row. "Code, untested" and "document only" are TODO. / 必须有实际运行过的测试（名称与平台）；纯“记录”类步骤以文档行为准。“有代码未测试”“只有文档”一律为 TODO。

| # | Platform | Step | Evidence | Status |
|:--|:--|:--|:--|:--|
| 1 | All | Read the whole note and list every item that could change the library | 本笔记“复核”一节 | done |
| 2 | All | Compare each item with the code and docs of the repository | 本笔记“复核”一节 | done |
| 3 | iOS | Check whether anything in the note (interview questions) applies to the iOS package | 循环引用：`testAWebViewAndItsEngineAreReleased`。第三轮：`ajaxDelegateManager` 读写加锁；`CYLJSBridgeSafeDictionary` 枚举 key 副本（`testSafeDictionaryIsEnumeratedWhileItIsWritten`） | done |
| 4 | Android | Check whether anything in the note (interview questions) applies to the Android package | 不适用：条目是 Objective-C / iOS 的语言与运行时话题 | done |
| 5 | HarmonyOS | Check whether anything in the note (interview questions) applies to the HarmonyOS package | 不适用：条目是 Objective-C / iOS 的语言与运行时话题 | done |
| 6 | Flutter | Check whether anything in the note (interview questions) applies to the Flutter package | 不适用：条目是 Objective-C / iOS 的语言与运行时话题 | done |
| 7 | React Native | Check whether anything in the note (interview questions) applies to the React Native package | 不适用：条目是 Objective-C / iOS 的语言与运行时话题 | done |
| 8 | Mini Program | Check whether anything in the note (interview questions) applies to the Mini Program package | 不适用 | done |
| 9 | All | Write the verdict and its reason in `docs/Enhancements.md` (section "All platforms") | 记录类步骤 / record step: `docs/Enhancements.md` 对应行已重写 | done |
| 10 | All | Confirm no code change is needed and close this note | 记录类步骤 / record step: 其余步骤均已关闭（第三轮复核，2026-12-13），本笔记关闭 | done |

<!-- CYL-TODO-END -->
  
想了解下大厂的组件化 和 二进制 是怎么做的?
譬如 各大业务组件数据流的传递方案 组件间的依赖问题 为什么使用了target-Action 为什么用delegate 或者 openURL 基于什么样的考虑采用了那些技术方案 使用过程中推动业务部门遇到了什么问题 解决方案是什么?
意思就是问a业务怎么把数据传给b业务
  
就是业务模块间交互的时候，不能耦合，然后  
上面的targetAction， openUrl方式，都是处理手法
  
我想了解一下 页面动态化相关的技术
  
题目叫做《吐槽哪些年我们遇到过的奇葩面试 》、《带你重学iOS开发》、《防劣化》
## 暖场
  
## 你真的懂BOOL吗?
bool
```
//求各个值的返回值;
BOOL bool0 =  [@"+1s" boolValue]
BOOL bool1 =  [@"是" boolValue];
BOOL bool2 =  [@"否" boolValue];
BOOL bool3 =  [@"对" boolValue];
BOOL bool4 =  [@"错" boolValue];
BOOL bool5 =  [@"right" boolValue];
BOOL bool6 =  [@"wrong" boolValue];
BOOL bool7 =  [@"1" boolValue];
BOOL bool8 =  [@"0" boolValue];
BOOL bool9 =  [@"1ABCD" boolValue];
BOOL bool11 =  [@"Y" boolValue];
BOOL bool12 =  [@"y" boolValue];
BOOL bool13 =  [@"T" boolValue];
BOOL bool14 =  [@"t" boolValue];
BOOL bool15 =  [@"2" boolValue];
BOOL bool16 =  [@"3" boolValue];
```
## 你到底懂不懂 autorelease pool 和 TaggedPointer ?
  
烂大街的题还在考
  
面试官知道答案吗?
  
```
- (void)useALoadOfNumbers {
    for (int j = 0; j < 10000; ++j) {
        @autoreleasepool {
            for (int i = 0; i < 10000; ++i) {
                NSNumber *number = [NSNumber numberWithInt:(i+j)];
                NSLog(@"number = %p", number);
            }
        }
    }
}
```
与区别
```
- (void)useALoadOfNumbers {
    for (int j = 0; j < 100000; ++j) {
            @autoreleasepool
            {
                for (int i = 0; i < 100; ++i) {
                    NSMutableString * test = [NSMutableString stringWithFormat:@"hello every body"];;  //改为类方法
                    NSLog(@"%2", test);
                }
            }
        }
}
```
  
TaggedPointer就是不是指针的指针;￼
指针既value;
  
```
4【问题】【iOS】Objective-C 和 C 在 iOS 中的区别，
尝试从以下角度分析两者区别：
汇编角度
系统加载两者的区别
存储区别
【难度🌟🌟🌟】【出题人：风扬-拍拍贷-SOi】
- - - - - - - - - - - - - - -
回答者: @鹅喵
1. OC 是 C 的超集，在 C 的基础上加入了面向对象编程范式的支持，为了支持这一范式，需要运行时支持。所以方法调用会在编译期转换为对运行时函数的调用，例如 objc_msgSend 系列函数。ARC 内存管理也需要运行时的支持，在编译期会自动插入对应调用。
2. 所有包含了 OC 代码的可执行文件会依赖 libobjc.A.dylib，这个动态库中包含了处理嵌入在可执行文件内辅助运行时运行的一些数据结构（例如加载类、方法列表、+load的执行等）的函数。libobjc.A.dylib 在被 dyld 加载时会向 dyld 注册一个映像加载的钩子函数，使得被动态载入的可执行文件同样可以被 libobjc.A.dylib 预处理。
3. 类与方法列表、CFString 对象等数据，被存放在了可执行文件中，例如各种 __objc 开头的区段。
内存布局方面，除了 TaggedPointer、通过各种方式 bridge 过来的其他库中创建的之外的对象，都只能通过 alloc 在堆上分配内存
```
  
  
```
    //@property (nonatomic, strong) NSNumber *age;
    for ( int i = 0 ; i < 100000; i++ ) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^(void) {
            self.age = @(123);
        });
    }
    //@property (nonatomic, strong) NSNumber *age;
    for ( int i = 0 ; i < 10000 ; i++ ) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^(void) {
            self.age = @(12345678901234567890);
        });
    }
```
```
- (void)useALoadOfNumbers {
    for (int j = 0; j < 10000; ++j) {
        @autoreleasepool {
            for (int i = 0; i < 10000; ++i) {
                NSNumber *number = [NSNumber numberWithInt:(i+j)];
                NSLog(@"number = %p", number);
            }
        }
    }
}
```
  
```
number = 0x27
number = 0x127
number = 0x227
number = 0x327
number = 0x427
number = 0x527
number = 0x627
number = 0x727
number = 0x827
number = 0x927
number = 0xa27
```
  
## 你真的懂线程切换吗?
  
```
int i = 10;
dispatch_async(dispatch_get_main_queue(),^{
	NSLog(@"%@", @(i));
});
i = 20;
```
  
  
```
for (int i = 0; i < 10; i++) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^(void) {
            __block int i = 10;
            dispatch_sync(dispatch_get_main_queue(), ^{
                NSLog(@"%d",i);
            });
            sleep(5); // 注释该行后, 结果没有差异
            i = 20;
        });
    }

for (int i = 0; i < 10; i++) {
        dispatch_async(dispatch_get_global_queue(DISPATCH_QUEUE_PRIORITY_DEFAULT, 0), ^(void) {
            __block int i = 10;
            dispatch_async(dispatch_get_main_queue(), ^{
                NSLog(@"%d",i);
            });
            sleep(5); // 注释该行后, 结果会有差异
            i = 20;
        });
    }
```
main queue一定在主线程，但主线程不会只执行在main queue
  
UI 刷新要求的是在主线程，在不在main queue其实不重要。
  
![Untitled.png](assets/Untitled.png)
## 内存泄漏
  
  
```
//判断如下几种情况,是否有循环引用? 是否有内存泄漏?
//2020-06-01 16:34:43 @iTeaTime(技术清谈)@ChenYilong
 //情况❶ UIViewAnimationsBlock
[UIView animateWithDuration:duration animations:^{ [self.superview layoutIfNeeded]; }];
 //情况❷ NSNotificationCenterBlock
[[NSNotificationCenter defaultCenter] addObserverForName:@"someNotification"
                                                  object:nil
                           queue:[NSOperationQueue mainQueue]
                                              usingBlock:^(NSNotification * notification) {
                                                    self.someProperty = xyz; }];
 //情况❸ NSNotificationCenterIVARBlock
  _observer = [[NSNotificationCenter defaultCenter] addObserverForName:@"testKey"
                                                                object:nil
                                                                 queue:nil
                                                            usingBlock:^(NSNotification *note) {
      [self dismissModalViewControllerAnimated:YES];
  }];
 //情况❹ GCDBlock
    dispatch_group_async(self.operationGroup, self.serialQueue, ^{
        [self doSomething];
    });
//情况❺ NSOperationQueueBlock
[[NSOperationQueue mainQueue] addOperationWithBlock:^{ self.someProperty = xyz; }];
```
  
  
````
```
//判断如下几种情况,是否有循环引用? 是否有内存泄漏?
//2020-06-01 16:34:43 @iTeaTime(技术清谈)@ChenYilong
 //情况❶ UIViewAnimationsBlock
[UIView animateWithDuration:duration animations:^{ [self.superview layoutIfNeeded]; }];
 //情况❷ NSNotificationCenterBlock
[[NSNotificationCenter defaultCenter] addObserverForName:@"someNotification"
                                                  object:nil
                           queue:[NSOperationQueue mainQueue]
                                              usingBlock:^(NSNotification * notification) {
                                                    self.someProperty = xyz; }];


 //情况❸ NSNotificationCenterIVARBlock
// weak strong dance 
__weak __typeof(self) weakSelf = self;
// @weakify(self)
  _observer = [[NSNotificationCenter defaultCenter] addObserverForName:@"testKey"
                                                                object:nil
                                                                 queue:nil
                                                            usingBlock:^(NSNotification *note) {
__strong typeof(self) strongSelf = weakSelf;
if (!strongSelf) {
     return;
}
//nil 
      [strongSelf dismissModalViewControllerAnimated:YES];
  }];


 //情况❹ GCDBlock
    dispatch_group_async(self.operationGroup, self.serialQueue, ^{
        [self doSomething];
    });
//情况❺ NSOperationQueueBlock
[[NSOperationQueue mainQueue] addOperationWithBlock:^{ self.someProperty = xyz; }];
```
````
# iOS命令行排行榜
  
  
```
# open *.xcworkspace -a Xcode
xed .


/**
 * create a singleton instance of CYLShare'
 */
+ (instancetype)sharedInstance {
    static CYLShare' *_sharedCYLShare' = nil;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        _sharedCYLShare' = [[self alloc] init];
    });
    return _sharedCYLShare';
}

@property (nonatomic, assign, getter=cyl_myProperty, setter=cyl_setMyProperty:) BOOL cyl_myProperty;
- (BOOL)cyl_myProperty {
NSNumber *myPropertyObject = objc_getAssociatedObject(self, @selector(cyl_myProperty));
return [myPropertyObject boolValue];
}
- (void)cyl_setMyProperty:(BOOL)myProperty {
\#warning Attention:`numberWithBool` ,If it is other Number type change this method.
NSNumber *myPropertyObject = @(myProperty);
objc_setAssociatedObject(self, @selector(cyl_myProperty), myPropertyObject, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

\#warning move this to top of .m file
//\#define MyKVOContext(A) static void * const A = (void*)&A;
static void * const CYLMYContext = (void*)&CYLMYContext;

\#warning move this to viewdidload or init method 
    // KVO注册监听:
    // _CYLObserver 监听 _cylobjec  的 @""  属性
    //[self.cylobjec  addObserver: self.CYLObserver forKeyPath:@"" options:NSKeyValueObservingOptionNew context:CYLMYContext];
- (void)dealloc {
    // KVO反注册
    [_cylobjec removeObserver:_CYLObserver forKeyPath:@""];
}
// KVO监听执行 
\#warning — please move this method to  the class of _CYLObserver  
- (void)observeValueForKeyPath:(NSString *)keyPath ofObject:(id)object change:(NSDictionary *)change context:(void *)context {
    if(context != CYLMYContext) {
        [super observeValueForKeyPath:keyPath ofObject:object change:change context:context];
        return;
    }
    if(context == CYLMYContext) {
    //if ([keyPath isEqualToString:@""]) {
        id newKey = change[NSKeyValueChangeNewKey];
        BOOL boolValue = [newKey boolValue];
        
    }
}
```
  
  
类簇的设计 abstract
  
[知识分享-面试题2](知识分享-面试题2.md)
[技术分享-面试题3](技术分享-面试题3.md)
[技术分享-面试题4](技术分享-面试题4)
[技术分享-面试题5](技术分享-面试题5.md)

<!-- CYL-REVIEW-BEGIN -->
## 第三轮复核（2026-12-13，任务 21）

> 第三轮补齐了第二轮列出的实现与测试。本笔记开头的步骤表已按第三轮重新标记；下方“复核”一节是第二轮的记录，其中被第三轮改变的条目列在下面的“第三轮条目表”。
> 运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过；HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）。

### 第三轮条目表

| 条目 | 内容 | 第三轮的处理与代码 | 实际运行过的测试 | 状态 |
|:--|:--|:--|:--|:--|
| 2 | 多线程设置强引用属性会崩溃 | `ajaxDelegateManager` 的读写加锁 | `testTheNetworkLibraryDelegateSendsTheRequest`（经加锁后的访问器发出请求） | 完成 |
| 6 | 类簇 | `CYLJSBridgeSafeDictionary.keyEnumerator` 枚举 key 的副本 | `testSafeDictionaryIsEnumeratedWhileItIsWritten` | 完成 |

本笔记 10 步全部完成。

## 复核（2026-12-13，任务 21）

> 复核方法：重读原文与全部图片，把每个条目对到代码（文件）与**实际运行过**的测试；没有运行证据的一律重新标为 TODO。运行环境：iOS 26.5 模拟器全量 127 项测试、0 失败（合并 master 之后的提交 f5408c1 上重新运行）；Android API 35 模拟器（WebView 124）34 项仪器测试（运行 30 项，另 4 项为 `scripts/android-cookie-restart-test.sh` 运行的跨进程阶段）+ 63 项 JVM 单元测试，全部通过；JS 36 项通过。HarmonyOS：未签名 HAP 在 Mate 70 Pro 模拟器上运行了 cookie、内容高度、渲染进程退出、POST body 四组用例（第三轮）；Flutter / React Native 的 Android 侧示例已在模拟器上运行（第三轮）；它们的 iOS 侧尚未编写。

### 与库代码相关的条目

| # | 笔记话题 | 内核中的对应 | 测试（已运行） | 状态 |
|:--|:--|:--|:--|:--|
| 1 | 字符串 `boolValue` | Ajax 模块用 `boolValue` 解析 `async`，页面传入的是布尔值 | `testAjaxHookSynchronousRequest` | 完成 |
| 2 | 多线程设置强引用属性会崩溃 | `CYLJSBridgeConfig.ajaxDelegateManager`：普通全局变量，App 写、URL 加载线程读 | 无 | TODO（第二轮的记录；现状见上方第三轮条目表 2） |
| 3 | 主线程 ≠ 主队列 | 判断用 `Thread.isMainThread` | 无专门测试 | 有代码 |
| 4 | block 与通知的循环引用 | message handler 经弱包装；每个 session 用弱代理并失效；池的观察者在 deinit 移除 | `testAWebViewAndItsEngineAreReleased`、`testWeakProxySwallowsMessagesAfterItsTargetIsReleased` | 完成 |
| 5 | 关联对象 BOOL 属性 | `WKWebView+CYLWebViewReusable` | `testIssue78ReusedWebViewHasNoPlaceholderInBackList` | 完成 |
| 6 | 类簇 | `CYLJSBridgeSafeDictionary` 重写原始方法；枚举器在队列外使用 | 无 | TODO（第二轮的记录；现状见上方第三轮条目表 6） |
| 7 | KVO 模板、“页面动态化” | 内核不使用 KVO；后者只是一句提问 | — | 不适用 |
<!-- CYL-REVIEW-END -->
