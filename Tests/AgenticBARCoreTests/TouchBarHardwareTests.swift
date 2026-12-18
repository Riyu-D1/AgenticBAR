import Foundation
import Testing
@testable import AgenticBARCore

struct TouchBarHardwareTests {
    @Test func macOS15T2MacIsATouchBarEvenWithoutADFRDisplayClass() {
        // On macOS 15 a T2 MacBook Pro publishes the panel as an IOHIDDevice
        // whose product is "Touch Bar Backlight". There is no DFRDisplay or
        // AppleDFRDisplay service class. The trackpad is a separate device.
        let records = [
            TouchBarHardwareRecord(
                serviceClass: "IOHIDDevice",
                registryName: "IOHIDDevice",
                product: "Touch Bar Backlight",
                vendorID: TouchBarHardware.appleVendorID,
                productID: 0x8102,
                primaryUsagePage: 0xFF12
            ),
            TouchBarHardwareRecord(
                serviceClass: "AppleMultitouchDevice",
                registryName: "AppleMultitouchDevice",
                product: "Apple Internal Keyboard / Trackpad",
                vendorID: TouchBarHardware.appleVendorID,
                productID: 0x0340,
                primaryUsagePage: nil
            )
        ]
        #expect(records.contains { $0.serviceClass == "DFRDisplay" } == false)
        #expect(records.contains { $0.serviceClass == "AppleDFRDisplay" } == false)
        #expect(TouchBarHardware.isPresent(records: records))
        #expect(!TouchBarHardware.identifiesTouchBar(records[1]))
    }

    @Test func touchBarDisplayProductAndUsagePageAlsoCount() {
        let display = TouchBarHardwareRecord(
            serviceClass: "IOHIDDevice",
            registryName: "IOHIDDevice",
            product: "Touch Bar Display",
            vendorID: TouchBarHardware.appleVendorID,
            productID: 0x8302,
            primaryUsagePage: 0xFF11
        )
        let usageOnly = TouchBarHardwareRecord(
            serviceClass: "IOHIDDevice",
            registryName: "IOHIDDevice",
            product: nil,
            vendorID: TouchBarHardware.appleVendorID,
            productID: nil,
            primaryUsagePage: 0xFF12
        )
        #expect(TouchBarHardware.identifiesTouchBar(display))
        #expect(TouchBarHardware.identifiesTouchBar(usageOnly))
    }

    @Test func appleSiliconBacklightNodeIsATouchBar() {
        let backlight = TouchBarHardwareRecord(
            serviceClass: "AppleARMBacklight",
            registryName: "backlight-dfr"
        )
        #expect(TouchBarHardware.isPresent(records: [backlight]))
    }

    @Test func legacyDFRDisplayClassStillCounts() {
        let legacy = TouchBarHardwareRecord(serviceClass: "DFRDisplay", registryName: "DFRDisplay")
        #expect(TouchBarHardware.isPresent(records: [legacy]))
    }

    @Test func trackpadKeyboardAndEmptyRegistryAreNotATouchBar() {
        let trackpad = TouchBarHardwareRecord(
            serviceClass: "AppleMultitouchDevice",
            registryName: "AppleMultitouchDevice",
            product: "Apple Internal Keyboard / Trackpad",
            vendorID: TouchBarHardware.appleVendorID,
            productID: 0x0340
        )
        let otherVendor = TouchBarHardwareRecord(
            serviceClass: "IOHIDDevice",
            registryName: "IOHIDDevice",
            product: "Gamepad",
            vendorID: 0x1234,
            productID: 0x8102,
            primaryUsagePage: 0xFF12
        )
        #expect(!TouchBarHardware.isPresent(records: []))
        #expect(!TouchBarHardware.isPresent(records: [trackpad, otherVendor]))
    }
}
