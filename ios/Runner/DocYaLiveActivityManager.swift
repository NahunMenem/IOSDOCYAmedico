import ActivityKit
import Flutter
import Foundation

@available(iOS 16.1, *)
final class DocYaLiveActivityManager {
    static let shared = DocYaLiveActivityManager()

    private init() {}

    func configure(with controller: FlutterViewController) {
        let channel = FlutterMethodChannel(
            name: "com.docya.pro/live_activity",
            binaryMessenger: controller.binaryMessenger
        )

        channel.setMethodCallHandler { [weak self] call, result in
            guard let self else {
                result(FlutterError(code: "unavailable", message: "Live Activity manager unavailable", details: nil))
                return
            }

            switch call.method {
            case "start":
                self.start(arguments: call.arguments, result: result)
            case "update":
                self.update(arguments: call.arguments, result: result)
            case "end":
                self.end(arguments: call.arguments, result: result)
            case "endAll":
                Task {
                    await self.endAll()
                    result(nil)
                }
            case "list":
                result(Activity<DocYaConsultationAttributes>.activities.map {
                    ["activityId": $0.id, "consultationId": $0.attributes.consultationId]
                })
            case "endExcept":
                let keepIds = Set((call.arguments as? [String]) ?? [])
                Task {
                    let ended = await self.endExcept(keeping: keepIds)
                    result(ended)
                }
            default:
                result(FlutterMethodNotImplemented)
            }
        }
    }

    private func start(arguments: Any?, result: @escaping FlutterResult) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else {
            result(FlutterError(code: "disabled", message: "Live Activities are disabled on this device", details: nil))
            return
        }

        let payload = arguments as? [String: Any] ?? [:]
        let attributes = DocYaConsultationAttributes(
            consultationId: string(payload["consultationId"], fallback: UUID().uuidString),
            patientName: string(payload["patientName"], fallback: "Paciente"),
            patientAge: int(payload["patientAge"], fallback: 0),
            consultationType: string(payload["consultationType"], fallback: "Consulta a domicilio"),
            address: string(payload["address"], fallback: "Dirección pendiente"),
            city: string(payload["city"], fallback: "CABA"),
            brandName: string(payload["brandName"], fallback: "DocYa Pro"),
            isPro: bool(payload["isPro"], fallback: true)
        )
        let state = makeState(from: payload)

        let existingActivities = Activity<DocYaConsultationAttributes>.activities.filter {
            $0.attributes.consultationId == attributes.consultationId &&
                $0.activityState != .ended &&
                $0.activityState != .dismissed
        }
        if let existing = existingActivities.first {
            Task {
                await existing.update(using: state)
                for duplicate in existingActivities.dropFirst() {
                    await duplicate.end(using: state, dismissalPolicy: .immediate)
                }
                result(existing.id)
            }
            return
        }

        do {
            let activity = try Activity.request(
                attributes: attributes,
                contentState: state,
                pushType: nil
            )
            result(activity.id)
        } catch {
            result(FlutterError(code: "start_failed", message: error.localizedDescription, details: nil))
        }
    }

    private func update(arguments: Any?, result: @escaping FlutterResult) {
        let payload = arguments as? [String: Any] ?? [:]
        let consultationId = payload["consultationId"].flatMap { string($0, fallback: "") }
        guard let consultationId, !consultationId.isEmpty else {
            result(FlutterError(code: "missing_consultation_id", message: "A consultation ID is required", details: nil))
            return
        }
        let state = makeState(from: payload)

        Task {
            let activities = Activity<DocYaConsultationAttributes>.activities
            let matches = activities.filter { $0.attributes.consultationId == consultationId }

            for activity in matches {
                await activity.update(using: state)
            }

            result(matches.count)
        }
    }

    private func end(arguments: Any?, result: @escaping FlutterResult) {
        let payload = arguments as? [String: Any] ?? [:]
        let consultationId = payload["consultationId"].flatMap { string($0, fallback: "") }
        guard let consultationId, !consultationId.isEmpty else {
            result(FlutterError(code: "missing_consultation_id", message: "A consultation ID is required", details: nil))
            return
        }
        let finalState = makeState(from: payload, statusFallback: "Consulta finalizada")

        Task {
            let matches = Activity<DocYaConsultationAttributes>.activities.filter { activity in
                activity.attributes.consultationId == consultationId
            }

            for activity in matches {
                await activity.end(using: finalState, dismissalPolicy: .immediate)
            }

            result(matches.count)
        }
    }

    private func endAll() async {
        for activity in Activity<DocYaConsultationAttributes>.activities {
            let state = DocYaConsultationAttributes.ContentState(
                status: "Consulta finalizada",
                etaMinutes: 0,
                distanceKilometers: 0,
                progress: 1
            )
            await activity.end(using: state, dismissalPolicy: .immediate)
        }
    }

    private func endExcept(keeping activityIds: Set<String>) async -> Int {
        let stale = Activity<DocYaConsultationAttributes>.activities.filter {
            !activityIds.contains($0.id)
        }
        for activity in stale {
            let state = DocYaConsultationAttributes.ContentState(
                status: "Consulta finalizada",
                etaMinutes: 0,
                distanceKilometers: 0,
                progress: 1
            )
            await activity.end(using: state, dismissalPolicy: .immediate)
        }
        return stale.count
    }

    private func makeState(from payload: [String: Any], statusFallback: String = "Consulta aceptada") -> DocYaConsultationAttributes.ContentState {
        DocYaConsultationAttributes.ContentState(
            status: string(payload["status"], fallback: statusFallback),
            etaMinutes: int(payload["etaMinutes"], fallback: 8),
            distanceKilometers: double(payload["distanceKilometers"], fallback: 1.2),
            progress: min(max(double(payload["progress"], fallback: 0.35), 0), 1)
        )
    }

    private func string(_ value: Any?, fallback: String) -> String {
        if let value = value as? String, !value.isEmpty { return value }
        if let value { return "\(value)" }
        return fallback
    }

    private func int(_ value: Any?, fallback: Int) -> Int {
        if let value = value as? Int { return value }
        if let value = value as? NSNumber { return value.intValue }
        if let value = value as? String, let parsed = Int(value) { return parsed }
        return fallback
    }

    private func double(_ value: Any?, fallback: Double) -> Double {
        if let value = value as? Double { return value }
        if let value = value as? NSNumber { return value.doubleValue }
        if let value = value as? String, let parsed = Double(value) { return parsed }
        return fallback
    }

    private func bool(_ value: Any?, fallback: Bool) -> Bool {
        if let value = value as? Bool { return value }
        if let value = value as? NSNumber { return value.boolValue }
        if let value = value as? String { return ["true", "1", "yes"].contains(value.lowercased()) }
        return fallback
    }
}
