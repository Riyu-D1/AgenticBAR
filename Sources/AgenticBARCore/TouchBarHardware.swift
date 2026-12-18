import Foundation
import IOKit

/// One IORegistry object, reduced to the fields that distinguish a Touch Bar
/// from a trackpad or keyboard. Tests supply these records directly.
public struct TouchBarHardwareRecord: Equatable {
    public var serviceClass: String
    public var registryName: String
    public var product: String?
    public var vendorID: Int?
    public var productID: Int?
    public var primaryUsagePage: Int?

    public init(serviceClass: String,
                registryName: String,
                product: String? = nil,
                vendorID: Int? = nil,
                productID: Int? = nil,
                primaryUsagePage: Int? = nil) {
        self.serviceClass = serviceClass
        self.registryName = registryName
        self.product = product
        self.vendorID = vendorID
        self.productID = productID
        self.primaryUsagePage = primaryUsagePage
    }
}

/// Detects a built-in Touch Bar. Menu-bar behavior does not depend on this;
/// the Control Strip UI is skipped when the hardware is absent.
public enum TouchBarHardware {
    /// Apple's USB vendor ID.
    public static let appleVendorID = 1452
    /// HID usage pages for the Dynamic Function Row (the Touch Bar).
    public static let dfrUsagePages: Set<Int> = [0xFF11, 0xFF12]
    /// T2 Touch Bar backlight (`0x8102`) and display (`0x8302`).
    public static let touchBarProductIDs: Set<Int> = [0x8102, 0x8302]

    public static func isPresent() -> Bool {
        isPresent(records: IOServiceProbe.touchBarCandidates())
    }

    public static func isPresent(records: [TouchBarHardwareRecord]) -> Bool {
        records.contains(where: identifiesTouchBar)
    }

    /// True for a Touch Bar display, including macOS 15 T2 Macs whose registry
    /// has no service class named DFRDisplay or AppleDFRDisplay.
    public static func identifiesTouchBar(_ record: TouchBarHardwareRecord) -> Bool {
        let classes = ["DFRDisplay", "AppleDFRDisplay", "AppleMobileDispH13G-DFR"]
        if classes.contains(record.serviceClass) { return true }

        let names = ["DFRDisplay", "AppleDFRDisplay", "backlight-dfr"]
        if names.contains(record.registryName) { return true }

        if let product = record.product, product.range(of: "touch bar", options: .caseInsensitive) != nil {
            return true
        }

        guard record.vendorID == appleVendorID else { return false }
        if let page = record.primaryUsagePage, dfrUsagePages.contains(page) { return true }
        if let productID = record.productID, touchBarProductIDs.contains(productID) { return true }
        return false
    }
}

enum IOServiceProbe {
    static func touchBarCandidates() -> [TouchBarHardwareRecord] {
        var records: [TouchBarHardwareRecord] = []
        let registryNames = ["backlight-dfr", "DFRDisplay", "AppleDFRDisplay"]
        for name in registryNames {
            records.append(contentsOf: collect(IOServiceNameMatching(name)))
        }
        let classes = ["DFRDisplay", "AppleDFRDisplay", "AppleMobileDispH13G-DFR", "IOHIDDevice"]
        for name in classes {
            records.append(contentsOf: collect(IOServiceMatching(name)))
        }
        return records
    }

    private static func collect(_ matching: CFDictionary?) -> [TouchBarHardwareRecord] {
        guard let matching else { return [] }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return []
        }
        defer { IOObjectRelease(iterator) }
        var records: [TouchBarHardwareRecord] = []
        while true {
            let service = IOIteratorNext(iterator)
            if service == 0 { break }
            records.append(record(from: service))
            IOObjectRelease(service)
        }
        return records
    }

    private static func record(from service: io_object_t) -> TouchBarHardwareRecord {
        TouchBarHardwareRecord(
            serviceClass: objectClass(service),
            registryName: registryName(service),
            product: stringProperty(service, "Product"),
            vendorID: intProperty(service, "VendorID"),
            productID: intProperty(service, "ProductID"),
            primaryUsagePage: intProperty(service, "PrimaryUsagePage")
        )
    }

    private static func objectClass(_ service: io_object_t) -> String {
        var bytes = [CChar](repeating: 0, count: 128)
        guard IOObjectGetClass(service, &bytes) == KERN_SUCCESS else { return "" }
        return String(cString: bytes)
    }

    private static func registryName(_ service: io_object_t) -> String {
        var bytes = [CChar](repeating: 0, count: 128)
        guard IORegistryEntryGetName(service, &bytes) == KERN_SUCCESS else { return "" }
        return String(cString: bytes)
    }

    private static func stringProperty(_ service: io_object_t, _ key: String) -> String? {
        guard let value = property(service, key) else { return nil }
        return value as? String
    }

    private static func intProperty(_ service: io_object_t, _ key: String) -> Int? {
        guard let value = property(service, key) else { return nil }
        return (value as? NSNumber)?.intValue
    }

    private static func property(_ service: io_object_t, _ key: String) -> CFTypeRef? {
        guard let unmanaged = IORegistryEntryCreateCFProperty(service, key as CFString, kCFAllocatorDefault, 0) else {
            return nil
        }
        return unmanaged.takeRetainedValue()
    }
}
