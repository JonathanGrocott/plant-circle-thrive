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
}
