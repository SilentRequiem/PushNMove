import Foundation

#if canImport(FoundationModels)
import FoundationModels
#endif

enum FoundationModelsUnavailableReason: String, Codable, Equatable, Sendable {
    case frameworkUnavailable
    case deviceNotEligible
    case appleIntelligenceNotEnabled
    case modelNotReady
    case unsupportedLanguage
    case unknown
}

struct FoundationModelsAvailability: Equatable, Sendable {
    let isFrameworkAvailable: Bool
    let isDeviceEligible: Bool
    let isAppleIntelligenceEnabled: Bool
    let isModelReady: Bool
    let isLanguageSupported: Bool
    let reason: FoundationModelsUnavailableReason?

    var isAvailable: Bool {
        isFrameworkAvailable && isDeviceEligible && isAppleIntelligenceEnabled
            && isModelReady && isLanguageSupported
    }

    var summary: String {
        if isAvailable { return "Foundation Models available on this device" }
        switch reason {
        case .frameworkUnavailable: return "Foundation Models are unavailable on this operating system"
        case .deviceNotEligible: return "This device does not support Apple Intelligence"
        case .appleIntelligenceNotEnabled: return "Apple Intelligence is not enabled"
        case .modelNotReady: return "The on-device model is still preparing"
        case .unsupportedLanguage: return "The current language is not supported"
        case .unknown, .none: return "Foundation Models are unavailable"
        }
    }

    static func current(
        preferredLanguage: String = Locale.preferredLanguages.first ?? Locale.current.language.languageCode?.identifier ?? "en"
    ) -> FoundationModelsAvailability {
        let languageSupported = ["en", "fr", "de", "it", "ja", "ko", "pt", "es", "vi", "zh"]
            .contains { preferredLanguage.hasPrefix($0) }

        #if canImport(FoundationModels)
        if #available(iOS 26.0, *) {
            switch SystemLanguageModel.default.availability {
            case .available:
                return FoundationModelsAvailability(
                    isFrameworkAvailable: true,
                    isDeviceEligible: true,
                    isAppleIntelligenceEnabled: true,
                    isModelReady: true,
                    isLanguageSupported: languageSupported,
                    reason: languageSupported ? nil : .unsupportedLanguage
                )
            case .unavailable(let unavailableReason):
                let reason: FoundationModelsUnavailableReason
                switch unavailableReason {
                case .deviceNotEligible: reason = .deviceNotEligible
                case .appleIntelligenceNotEnabled: reason = .appleIntelligenceNotEnabled
                case .modelNotReady: reason = .modelNotReady
                @unknown default: reason = .unknown
                }
                return FoundationModelsAvailability(
                    isFrameworkAvailable: true,
                    isDeviceEligible: reason != .deviceNotEligible,
                    isAppleIntelligenceEnabled: reason != .appleIntelligenceNotEnabled,
                    isModelReady: reason != .modelNotReady,
                    isLanguageSupported: languageSupported,
                    reason: reason
                )
            }
        }
        #endif

        return FoundationModelsAvailability(
            isFrameworkAvailable: false,
            isDeviceEligible: false,
            isAppleIntelligenceEnabled: false,
            isModelReady: false,
            isLanguageSupported: languageSupported,
            reason: .frameworkUnavailable
        )
    }
}
