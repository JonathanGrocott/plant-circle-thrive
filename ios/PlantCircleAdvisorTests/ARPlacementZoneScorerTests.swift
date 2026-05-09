import XCTest
@testable import PlantCircleAdvisor

final class ARPlacementZoneScorerTests: XCTestCase {
    private let scorer = ARPlacementZoneScorer()

    func testBestZoneNearBaselineDepth() {
        let target = ARPlacementTarget(
            plantName: "Monstera",
            minLux: 1000,
            maxLux: 2600,
            tolerancePercent: 0.2,
            baselineLux: 1700
        )

        let estimate = scorer.estimateZone(depthMeters: 1.2, target: target)
        XCTAssertEqual(estimate.zone, .best)
    }

    func testAvoidZoneWhenFarAndTooDim() {
        let target = ARPlacementTarget(
            plantName: "Monstera",
            minLux: 1200,
            maxLux: 3000,
            tolerancePercent: 0.2,
            baselineLux: 1400
        )

        let estimate = scorer.estimateZone(depthMeters: 3.8, target: target)
        XCTAssertEqual(estimate.zone, .avoid)
    }

    func testAcceptableZoneWhenSlightlyOutsideIdealBand() {
        let target = ARPlacementTarget(
            plantName: "Calathea",
            minLux: 700,
            maxLux: 1600,
            tolerancePercent: 0.3,
            baselineLux: 600
        )

        let estimate = scorer.estimateZone(depthMeters: 1.2, target: target)
        XCTAssertEqual(estimate.zone, .acceptable)
    }

    func testAreaSummaryRanksBestMixedAreasFirst() {
        let summary = ARScanSummary(
            timestamp: .now,
            bestSamples: 12,
            acceptableSamples: 8,
            avoidSamples: 6,
            averageDepthMeters: 1.3,
            areaSummaries: [
                ARPlacementAreaSummary(
                    area: .backRight,
                    bestSamples: 1,
                    acceptableSamples: 1,
                    avoidSamples: 8,
                    averageDepthMeters: 2.6
                ),
                ARPlacementAreaSummary(
                    area: .middleCenter,
                    bestSamples: 9,
                    acceptableSamples: 3,
                    avoidSamples: 0,
                    averageDepthMeters: 1.4
                )
            ]
        )

        XCTAssertEqual(summary.rankedAreaSummaries.first?.area, .middleCenter)
        XCTAssertEqual(summary.rankedAreaSummaries.first?.qualityZone, .best)
    }
}
