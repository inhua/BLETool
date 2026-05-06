//
//  BLETool.swift
//  IotBLETool
//
//  Created by MS.L on 2026/5/5.
//  Copyright © 2026 CocoaPods. All rights reserved.
//
import CoreBluetooth
import Foundation

enum BLEState:String, CaseIterable {
    case open = "蓝牙已打开"
    case resetting = "蓝牙正在重置"
    case unsupported = "设备不支持"
    case unauthorized = "蓝牙权限未开启"
    case closed = "蓝牙已关闭"
    case unknown = "未知异常"
}

protocol BLEInterface {
    var blueToothDevice:((_ state: BLEState) -> Void)? { get }
    var discoverPeripheral:((_ name: String,_ rssi:Int) -> Void)? { get }
    var connectPeripheral:((_ success:Bool,_ failure:String?) -> Void)? {get}
    var disconnectPeripheral:((_ failure: String?) -> Void)? {get }
    var discoverServices:((_ servicesUUID:[String]) -> Void)? {get }
    var discoverCharacteristics:((_ characteristicsUUID:[String]) -> Void)? {get }
    var dataFromPeripheralServicesCharacteristic:((_ hexData:String,_ data:String) -> Void)? {get }
}


class BLETool: NSObject, BLEInterface {
    var connectPeripheral: ((Bool, String?) -> Void)?
    var disconnectPeripheral: ((String?) -> Void)?
    var discoverServices: (([String]) -> Void)?
    var discoverCharacteristics: (([String]) -> Void)?
    var dataFromPeripheralServicesCharacteristic: ((String, String) -> Void)?
    var blueToothDevice: ((BLEState) -> Void)?
    var discoverPeripheral: ((String, Int) -> Void)?
    
    
    //中心设备蓝牙管理器
    private var centerManager:CBCentralManager!
    private var bleState: BLEState = .unauthorized
    //将发现的外设存放到到数组中
    private var peripheralList:[CBPeripheral] = []
    private var currentPeripheral:CBPeripheral!
    
    private var peripheralServicesList:[CBService] = []
    private var peripheralCharacteristics:[CBCharacteristic] = []
    
    static let shared = BLETool()
    
    override init() {
        super.init()
        centerManager = CBCentralManager(delegate: self, queue: nil)
    }
    //扫描外设蓝牙
    func startScanPeripheral() {
        peripheralList.removeAll()
        centerManager.scanForPeripherals(withServices: nil, options: nil)
    }
    
    func stopScanPeripheral() {
        centerManager.stopScan()
    }
    //连接外设蓝牙
    func connectPeripheral(name: String) {
        stopScanPeripheral()
        for item in peripheralList {
            if item.name == name {
                centerManager.connect(item, options: nil)
                return
            }
        }
    
        connectPeripheral?(false, "这个设备不存在")
    }
    //主动断开外设连接
    func disConnectPeripheral() {
        centerManager.cancelPeripheralConnection(currentPeripheral)
    }
    //扫描外设服务
    func startScanPeripheralServices() {
        currentPeripheral.discoverServices(nil)
    }
    //扫描外设服务特征
    func connectPeripheralServiceCharacteristics(serviceUUID:String) {
        for item in peripheralServicesList {
            if item.uuid.uuidString == serviceUUID {
                currentPeripheral.discoverCharacteristics(nil, for: item)
                return
            }
        }
    }
    //
    func notifyCharacteristicValueChange(uuid: String) {
        
        for item in peripheralCharacteristics {
            if item.uuid.uuidString == uuid {
                currentPeripheral.setNotifyValue(true, for: item)
                return
            }
        }
    }
    
    func sendDataToPeripharel(data: String, isHex: Bool){
        var tempData: Data?
        if isHex {
            tempData = data.hexStrToData()
        } else {
            tempData = data.data(using: .ascii)
        }
        guard let tempData = tempData else { return }
        writeCharacteristicValue(uuid: "FFF2", data: tempData)
    }
    
    private func writeCharacteristicValue(uuid: String, data: Data){
        var writeCharacteristic: CBCharacteristic?
        for item in peripheralCharacteristics {
            if item.uuid.uuidString == uuid {
                writeCharacteristic = item
                break
            }
        }
        guard let writeCharacteristic = writeCharacteristic else { return  }
        currentPeripheral.writeValue(data, for: writeCharacteristic, type: .withoutResponse)
    }
}

extension BLETool: CBCentralManagerDelegate {
    
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        switch central.state {
        case .poweredOn:
            bleState = .open
            break
        case .resetting:
            bleState = .resetting
            break
        case .unauthorized:
            bleState = .unauthorized
            break
        case .unsupported:
            bleState = .unsupported
            break
        case .unknown:
            bleState = .unknown
            break
        case .poweredOff:
            bleState = .closed
            break
        @unknown default:
            bleState = .unknown
            break
        }
        blueToothDevice?(bleState)
    }
    
    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral, advertisementData: [String : Any], rssi RSSI: NSNumber) {
        guard let name = peripheral.name else { return }
        //防止重复添加
        for item in peripheralList {
            if item.name != peripheral.name {
                peripheralList.append(peripheral)
            }
        }
        if peripheralList.isEmpty {
            peripheralList.append(peripheral)
        }
        discoverPeripheral?(name, RSSI.intValue)
        
    }
    //外设连接成功回调通知
    func centralManager(_ central: CBCentralManager, didConnect peripheral: CBPeripheral) {
        currentPeripheral = peripheral
        currentPeripheral.delegate = self
        connectPeripheral?(true, nil)
    }
    //外设连接失败回调通知
    func centralManager(_ central: CBCentralManager, didFailToConnect peripheral: CBPeripheral, error: (any Error)?) {
        connectPeripheral?(false, error.debugDescription)
    }
    //外设断开连接回调通知
    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral peripheral: CBPeripheral, error: (any Error)?) {
        disconnectPeripheral?(error.debugDescription)
    }
    
}


extension BLETool: CBPeripheralDelegate {
    
    func peripheral(_ peripheral: CBPeripheral, didDiscoverServices error: (any Error)?) {
        peripheralServicesList = peripheral.services ?? []
        var servicesUUID:[String] = []
        for item in peripheralServicesList {
            servicesUUID.append(item.uuid.uuidString)
        }
        discoverServices?(servicesUUID)
    }
    
    func peripheral(_ peripheral: CBPeripheral, didDiscoverCharacteristicsFor service: CBService, error: (any Error)?) {
        peripheralCharacteristics = service.characteristics ?? []
        var characteristicsUUID: [String] = []
        for item in peripheralCharacteristics {
            characteristicsUUID.append(item.uuid.uuidString)
        }
        discoverCharacteristics?(characteristicsUUID)
    }
    
    func peripheral(_ peripheral: CBPeripheral, didUpdateValueFor characteristic: CBCharacteristic, error: (any Error)?) {
        guard let value = characteristic.value else { return }
        let str = String(data: value, encoding: .utf8) ?? ""
        let hexstr = value.dataToHexString()
        dataFromPeripheralServicesCharacteristic?(hexstr, str)
    }
}
