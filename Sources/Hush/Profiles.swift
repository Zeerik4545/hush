import Foundation

/// EQ profiles tuned for the R60i NC. Sent to the earbuds as a custom EQ.
///
/// No published frequency-response measurements or community EQs exist for this model (Dec 2026).
/// Reviews agree the stock tuning is bass-forward and slightly V-shaped: boosted bass and treble, with
/// clear but slightly recessed mids. These curves start from that: most of them pull the bass back
/// and lift the presence region (1.6–3.2 kHz) a little, staying within ±6 dB so nothing clips.
struct TunedProfile: Identifiable, Hashable {
    let id: String
    let name: String
    let blurb: String
    let bands: [Int]   // tenths of a dB at 100, 200, 400, 800, 1.6k, 3.2k, 6.4k, 12.8k Hz

    static let all: [TunedProfile] = [
        .init(id: "balanced", name: "Balanced",
              blurb: "Evens out the stock V-shape: less boom, fuller mids. A good all-rounder.",
              bands: [-20, -20, -10, 0, 10, 10, 0, -10]),
        .init(id: "vocals", name: "Vocal Focus",
              blurb: "Pushes singers and dialogue forward. Great for acoustic, podcasts and calls.",
              bands: [-30, -20, 0, 20, 30, 20, 0, -10]),
        .init(id: "clean-bass", name: "Clean Bass",
              blurb: "Keeps the deep sub-bass punch but trims the 200 Hz mud that makes bass sound boomy.",
              bands: [40, 0, -20, -10, 0, 10, 10, 0]),
        .init(id: "warm", name: "Warm & Smooth",
              blurb: "Softens the top end for long listening sessions without fatigue.",
              bands: [10, 10, 0, 0, 0, -10, -20, -30]),
        .init(id: "detail", name: "Detail (LDAC)",
              blurb: "Lighter bass with more air and sparkle. Best with LDAC on.",
              bands: [-20, -10, 0, 0, 10, 20, 30, 20]),
        .init(id: "late-night", name: "Late Night",
              blurb: "Low-volume loudness curve: lifts the lows and highs ears miss when it's quiet.",
              bands: [30, 20, 0, -10, 0, 10, 20, 10]),
        .init(id: "commute", name: "Commute",
              blurb: "Pair with noise cancelling: lifts the mids so vocals cut through engine rumble.",
              bands: [0, -10, 0, 10, 20, 20, 0, -10]),
        .init(id: "gaming", name: "Footsteps",
              blurb: "Competitive gaming: cuts the explosions, boosts the footstep and reload range.",
              bands: [-30, -20, -10, 10, 20, 30, 20, 0]),
    ]

    static func matching(_ bands: [Int]) -> TunedProfile? {
        all.first { $0.bands == bands }
    }
}
