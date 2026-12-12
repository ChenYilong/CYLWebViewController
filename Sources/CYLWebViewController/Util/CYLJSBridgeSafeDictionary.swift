//
//  CYLJSBridgeSafeDictionary.swift
//  CYLJSBridge
//
//  Created by karos li on 2020/6/20.
//  Copyright © 2020 karosli. All rights reserved.
//

import Foundation

/**
 [EN] Single-threaded writes, multi-threaded reads.
 [CN] 单线程写，多线程读
 */
@objc(CYLJSBridgeSafeDictionary)
public class CYLJSBridgeSafeDictionary: NSMutableDictionary {

    private let storage: NSMutableDictionary
    private let readWriteQuene = DispatchQueue(label: "CYLJSBridgeSafeDictionary readWriteQuene Queue", attributes: .concurrent)

    public override init() {
        storage = NSMutableDictionary()
        super.init()
    }

    public override init(capacity numItems: Int) {
        storage = NSMutableDictionary(capacity: numItems)
        super.init()
    }

    public required init?(coder aDecoder: NSCoder) {
        storage = NSMutableDictionary(coder: aDecoder) ?? NSMutableDictionary()
        super.init()
    }

    public override var count: Int {
        return readWriteQuene.sync { storage.count }
    }

    public override func object(forKey aKey: Any) -> Any? {
        return readWriteQuene.sync { storage.object(forKey: aKey) }
    }

    public override func keyEnumerator() -> NSEnumerator {
        // [EN] An enumerator of a copy of the keys: the enumerator of `storage` itself would be read outside the
        //      queue while a barrier write changes the dictionary ("mutated while being enumerated").
        // [CN] 返回键的副本的枚举器：`storage` 自身的枚举器会在队列之外被读取，而 barrier 写入同时在修改字典
        //      （“mutated while being enumerated”）。
        return readWriteQuene.sync { (storage.allKeys as NSArray).objectEnumerator() }
    }

    public override func setObject(_ anObject: Any, forKey aKey: NSCopying) {
        readWriteQuene.async(flags: .barrier) {
            self.storage.setObject(anObject, forKey: aKey)
        }
    }

    public override func removeObject(forKey aKey: Any) {
        readWriteQuene.async(flags: .barrier) {
            self.storage.removeObject(forKey: aKey)
        }
    }

    // [EN] `setObject:forKeyedSubscript:` / `objectForKeyedSubscript:` are not overridden: the inherited
    //      implementations call `setObject(_:forKey:)` / `removeObject(forKey:)` / `object(forKey:)` above, which gives
    //      the same barrier write and synchronous read.
    // [CN] 未重写 `setObject:forKeyedSubscript:` / `objectForKeyedSubscript:`：继承的实现会调用上面的
    //      `setObject(_:forKey:)` / `removeObject(forKey:)` / `object(forKey:)`，同样是 barrier 写、同步读。
}
