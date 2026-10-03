import ActivityKit
import Foundation

struct DocYaConsultationAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var status: String
        var etaMinutes: Int
        var distanceKilometers: Double
        var progress: Double
    }

    var consultationId: String
    var patientName: String
    var patientAge: Int
    var consultationType: String
    var address: String
    var city: String
    var brandName: String
    var isPro: Bool
}
