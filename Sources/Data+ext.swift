//
//  Data+ext.swift
//  IotBLETool
//
//  Created by MS.L on 2026/5/5.
//  Copyright © 2026 CocoaPods. All rights reserved.
//

import Foundation

extension Data {
    
    func dataToHexString() -> String {
        var hexStr = ""
        for byte in [UInt8](self) {
            hexStr += String(format: "%02X", byte)
        }
        return hexStr
    }
}
