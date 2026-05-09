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
            preferredLightCategories: [.medium, .directLight],
            isBeginnerFriendly: true,
            isPetSafe: false,
            productID: "pc_monstera_deliciosa",
            productPath: "/products/monstera-deliciosa-xl-2",
            productImageURL: nil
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
            preferredLightCategories: [.low, .medium],
            isBeginnerFriendly: true,
            isPetSafe: false,
            productID: "pc_zz_plant",
            productPath: "/products/zamioculcas-zamiifolia-zz-plant",
            productImageURL: nil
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
            preferredLightCategories: [.medium],
            isBeginnerFriendly: false,
            isPetSafe: true,
            productID: "pc_calathea_orbifolia",
            productPath: "/products/calathea-orbifolia-m",
            productImageURL: nil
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
            preferredLightCategories: [.low, .medium],
            isBeginnerFriendly: true,
            isPetSafe: false,
            productID: "pc_golden_pothos",
            productPath: "/products/epipremnum-aureum-medium",
            productImageURL: nil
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
            preferredLightCategories: [.low, .medium],
            isBeginnerFriendly: true,
            isPetSafe: false,
            productID: "pc_snake_plant",
            productPath: "/products/sansevieria-laurentii-xl",
            productImageURL: nil
        )
    ]
}
