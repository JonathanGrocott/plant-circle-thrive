import { prisma } from "../lib/prisma.js";

const plants = [
  {
    id: "monstera-deliciosa",
    name: "Monstera Deliciosa",
    scientificName: "Monstera deliciosa",
    shortDescription: "Beginner-friendly tropical statement plant that likes bright indirect light.",
    minLux: 1200,
    maxLux: 4500,
    preferredDirections: ["east", "south", "southeast", "southwest"],
    tolerancePercent: 0.18,
    isBeginnerFriendly: true,
    isPetSafe: false,
    productId: "pc_monstera_deliciosa",
    productPath: "/products/monstera-deliciosa"
  },
  {
    id: "zamioculcas-zamiifolia",
    name: "ZZ Plant",
    scientificName: "Zamioculcas zamiifolia",
    shortDescription: "Resilient low-maintenance plant with low-to-medium light tolerance.",
    minLux: 300,
    maxLux: 2400,
    preferredDirections: ["north", "east", "west"],
    tolerancePercent: 0.3,
    isBeginnerFriendly: true,
    isPetSafe: false,
    productId: "pc_zz_plant",
    productPath: "/products/zz-plant"
  },
  {
    id: "epipremnum-aureum",
    name: "Golden Pothos",
    scientificName: "Epipremnum aureum",
    shortDescription: "Fast-growing trailing plant adaptable to a wide range of indoor conditions.",
    minLux: 500,
    maxLux: 3200,
    preferredDirections: ["north", "east", "west", "northeast", "northwest"],
    tolerancePercent: 0.3,
    isBeginnerFriendly: true,
    isPetSafe: false,
    productId: "pc_golden_pothos",
    productPath: "/products/golden-pothos"
  }
];

async function main() {
  for (const plant of plants) {
    await prisma.plantProfile.upsert({
      where: { id: plant.id },
      update: {
        ...plant,
        source: "seed",
        reviewStatus: "approved",
        confidenceScore: 1
      },
      create: {
        ...plant,
        source: "seed",
        reviewStatus: "approved",
        confidenceScore: 1
      }
    });
  }

  console.log(`Seeded ${plants.length} plant profiles`);
}

main()
  .catch((error) => {
    console.error(error);
    process.exit(1);
  })
  .finally(async () => {
    await prisma.$disconnect();
  });
