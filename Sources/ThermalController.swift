import Foundation
import IOKit

// Private IOKit HID event-system calls. These are what Activity Monitor-style
// tools use to read Apple Silicon temperature sensors without root.
@_silgen_name("IOHIDEventSystemClientCreate")
private func IOHIDEventSystemClientCreate(_ allocator: CFAllocator?) -> Unmanaged<AnyObject>?
@_silgen_name("IOHIDEventSystemClientSetMatching")
private func IOHIDEventSystemClientSetMatching(_ client: AnyObject, _ matching: CFDictionary) -> Int32
@_silgen_name("IOHIDEventSystemClientCopyServices")
private func IOHIDEventSystemClientCopyServices(_ client: AnyObject) -> Unmanaged<CFArray>?
@_silgen_name("IOHIDServiceClientCopyProperty")
private func IOHIDServiceClientCopyProperty(_ service: AnyObject, _ key: CFString) -> Unmanaged<AnyObject>?
@_silgen_name("IOHIDServiceClientCopyEvent")
private func IOHIDServiceClientCopyEvent(_ service: AnyObject, _ type: Int64, _ options: Int32, _ timestamp: Int64) -> Unmanaged<AnyObject>?
@_silgen_name("IOHIDEventGetFloatValue")
private func IOHIDEventGetFloatValue(_ event: AnyObject, _ field: Int32) -> Double

/// Reads temperature sensors via the IOHID event system (Apple Silicon) and the
/// public thermal pressure state.
final class ThermalController {
    struct Reading: Equatable {
        var cpuAverage: Double?
        var cpuHottest: Double?
        var ssd: Double?
        var battery: Double?
    }

    private static let temperatureEventType: Int64 = 15 // kIOHIDEventTypeTemperature
    private static let temperatureField = Int32(15 << 16)

    private let client: AnyObject?

    init() {
        client = IOHIDEventSystemClientCreate(kCFAllocatorDefault)?.takeRetainedValue()
        if let client {
            // Vendor usage page 0xff00 / usage 5 = temperature sensors.
            let matching = ["PrimaryUsagePage": 0xff00, "PrimaryUsage": 5] as CFDictionary
            _ = IOHIDEventSystemClientSetMatching(client, matching)
        }
    }

    func read() -> Reading {
        var cpu: [Double] = []
        var ssd: [Double] = []
        var battery: [Double] = []

        for (name, value) in sensors() {
            if name.hasPrefix("PMU tdie") {
                cpu.append(value)
            } else if name.hasPrefix("NAND") {
                ssd.append(value)
            } else if name.hasPrefix("gas gauge battery") {
                battery.append(value)
            }
        }

        return Reading(
            cpuAverage: average(cpu),
            cpuHottest: cpu.max(),
            ssd: ssd.max(),
            battery: average(battery))
    }

    func thermalState() -> ProcessInfo.ThermalState {
        ProcessInfo.processInfo.thermalState
    }

    private func sensors() -> [(String, Double)] {
        guard let client,
              let services = IOHIDEventSystemClientCopyServices(client)?.takeRetainedValue() as? [AnyObject]
        else { return [] }

        return services.compactMap { service in
            guard let name = IOHIDServiceClientCopyProperty(service, "Product" as CFString)?
                    .takeRetainedValue() as? String,
                  let event = IOHIDServiceClientCopyEvent(service, Self.temperatureEventType, 0, 0)?
                    .takeRetainedValue()
            else { return nil }
            let value = IOHIDEventGetFloatValue(event, Self.temperatureField)
            // Some sensors report calibration garbage (e.g. -9200); drop those.
            guard value > 0, value < 150 else { return nil }
            return (name, value)
        }
    }

    private func average(_ values: [Double]) -> Double? {
        values.isEmpty ? nil : values.reduce(0, +) / Double(values.count)
    }
}
