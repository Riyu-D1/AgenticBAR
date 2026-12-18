import Foundation
import IOKit

/// Detects a built-in Touch Bar. Menu-bar behavior does not depend on this;
/// the Control Strip UI is skipped when the hardware is absent.
public enum TouchBarHardware {
    public static func isPresent() -> Bool {
        isPresent(serviceExists: IOServiceProbe.exists)
    }

    public static func isPresent(serviceExists: (String) -> Bool) -> Bool {
        serviceExists("DFRDisplay") || serviceExists("AppleDFRDisplay")
    }
}

enum IOServiceProbe {
    static func exists(_ name: String) -> Bool {
        let service = name.withCString { cString -> io_object_t in
            IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching(cString))
        }
        guard service != 0 else { return false }
        IOObjectRelease(service)
        return true
    }
}
