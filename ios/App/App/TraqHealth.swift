import Foundation
import Capacitor
import HealthKit

/// Shows Traq's web app and plugs in Traq's own native features.
/// Main.storyboard uses this class instead of the plain CAPBridgeViewController.
class TraqBridgeViewController: CAPBridgeViewController {
    override open func capacitorDidLoad() {
        bridge?.registerPluginInstance(TraqHealthPlugin())
    }
}

/// Reads step counts from Apple Health. Read only: Traq never writes to Health.
/// From JavaScript: Capacitor.Plugins.TraqHealth.isAvailable(), .authorize(), .dailySteps({days})
@objc(TraqHealthPlugin)
public class TraqHealthPlugin: CAPPlugin, CAPBridgedPlugin {
    public let identifier = "TraqHealthPlugin"
    public let jsName = "TraqHealth"
    public let pluginMethods: [CAPPluginMethod] = [
        CAPPluginMethod(name: "isAvailable", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "authorize", returnType: CAPPluginReturnPromise),
        CAPPluginMethod(name: "dailySteps", returnType: CAPPluginReturnPromise)
    ]

    private let store = HKHealthStore()

    private var stepType: HKQuantityType? {
        return HKObjectType.quantityType(forIdentifier: .stepCount)
    }

    /// { available: Bool } — false on devices without Health (some iPads).
    @objc func isAvailable(_ call: CAPPluginCall) {
        call.resolve(["available": HKHealthStore.isHealthDataAvailable() && stepType != nil])
    }

    /// Shows Apple's permission sheet the first time. iOS never tells an app whether
    /// reading was allowed, so { shown: true } only means the request went through.
    @objc func authorize(_ call: CAPPluginCall) {
        guard HKHealthStore.isHealthDataAvailable(), let steps = stepType else {
            call.reject("Apple Health is not available on this device")
            return
        }
        let readTypes: Set<HKObjectType> = [steps]
        store.requestAuthorization(toShare: nil, read: readTypes) { shown, error in
            if let error = error {
                call.reject(error.localizedDescription)
                return
            }
            call.resolve(["shown": shown])
        }
    }

    /// { days: [{ t: start of day in ms, steps: Int }] } for the last `days` days, today included.
    /// One total per day; a statistics query counts steps once even when the
    /// iPhone and a watch both recorded them. Days with no steps are left out.
    @objc func dailySteps(_ call: CAPPluginCall) {
        guard HKHealthStore.isHealthDataAvailable(), let steps = stepType else {
            call.reject("Apple Health is not available on this device")
            return
        }
        let days = max(1, min(call.getInt("days", 7), 400))
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        guard let start = calendar.date(byAdding: .day, value: -(days - 1), to: today) else {
            call.reject("Could not work out the start date")
            return
        }
        let predicate = HKQuery.predicateForSamples(withStart: start, end: nil, options: .strictStartDate)
        var interval = DateComponents()
        interval.day = 1
        let query = HKStatisticsCollectionQuery(quantityType: steps,
                                                quantitySamplePredicate: predicate,
                                                options: .cumulativeSum,
                                                anchorDate: today,
                                                intervalComponents: interval)
        query.initialResultsHandler = { _, results, error in
            if let error = error {
                call.reject(error.localizedDescription)
                return
            }
            var out: [[String: Any]] = []
            for statistics in results?.statistics() ?? [] where statistics.startDate >= start {
                guard let sum = statistics.sumQuantity() else { continue }
                let count = Int(sum.doubleValue(for: HKUnit.count()).rounded())
                if count > 0 {
                    out.append(["t": statistics.startDate.timeIntervalSince1970 * 1000, "steps": count])
                }
            }
            call.resolve(["days": out])
        }
        store.execute(query)
    }
}
