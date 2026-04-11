import Foundation

enum SeedCatalog {
    static let plants: [PlantProfile] = [
        PlantProfile(
            id: "monstera-deliciosa",
            name: "Monstera Deliciosa",
            scientificName: "Monstera deliciosa",
            shortDescription: "Beginner-friendly tropical statement plant that likes bright indirect light.",
            lightEnvelope: LightEnvelope(
                minLux: 1200,
                maxLux: 4500,
                preferredDirections: [.east, .south, .southeast, .southwest],
                tolerancePercent: 0.18
            ),
            isBeginnerFriendly: true,
            isPetSafe: false,
            productID: "pc_monstera_deliciosa",
            productPath: "/products/monstera-deliciosa"
        ),
        PlantProfile(
            id: "zamioculcas-zamiifolia",
            name: "ZZ Plant",
            scientificName: "Zamioculcas zamiifolia",
            shortDescription: "Resilient low-maintenance plant with low-to-medium light tolerance.",
            lightEnvelope: LightEnvelope(
                minLux: 300,
                maxLux: 2400,
                preferredDirections: [.north, .east, .west],
                tolerancePercent: 0.30
            ),
            isBeginnerFriendly: true,
            isPetSafe: false,
            productID: "pc_zz_plant",
            productPath: "/products/zz-plant"
        ),
        PlantProfile(
            id: "calathea-orbifolia",
            name: "Calathea Orbifolia",
            scientificName: "Calathea orbifolia",
            shortDescription: "Humidity-loving foliage plant best in medium, filtered light.",
            lightEnvelope: LightEnvelope(
                minLux: 700,
                maxLux: 2200,
                preferredDirections: [.north, .east, .northeast],
                tolerancePercent: 0.20
            ),
            isBeginnerFriendly: false,
            isPetSafe: true,
            productID: "pc_calathea_orbifolia",
            productPath: "/products/calathea-orbifolia"
        ),
        PlantProfile(
            id: "epipremnum-aureum",
            name: "Golden Pothos",
            scientificName: "Epipremnum aureum",
            shortDescription: "Fast-growing trailing plant adaptable to a wide range of indoor conditions.",
            lightEnvelope: LightEnvelope(
                minLux: 500,
                maxLux: 3200,
                preferredDirections: [.north, .east, .west, .northeast, .northwest],
                tolerancePercent: 0.30
            ),
            isBeginnerFriendly: true,
            isPetSafe: false,
            productID: "pc_golden_pothos",
            productPath: "/products/golden-pothos"
        ),
        PlantProfile(
            id: "sansevieria-trifasciata",
            name: "Snake Plant",
            scientificName: "Dracaena trifasciata",
            shortDescription: "Durable upright plant for beginners and low-light interiors.",
            lightEnvelope: LightEnvelope(
                minLux: 250,
                maxLux: 2600,
                preferredDirections: [.north, .east, .west],
                tolerancePercent: 0.35
            ),
            isBeginnerFriendly: true,
            isPetSafe: false,
            productID: "pc_snake_plant",
            productPath: "/products/snake-plant"
        )
    ]
}
