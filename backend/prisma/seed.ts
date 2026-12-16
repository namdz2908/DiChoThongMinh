import 'dotenv/config';
import { PrismaPg } from '@prisma/adapter-pg';
import { PrismaClient } from '../generated/prisma/client';

const db = new PrismaClient({
  adapter: new PrismaPg({ connectionString: process.env.DATABASE_URL }),
});
const units = [
  ['Kilôgam', 'kg'],
  ['Gam', 'g'],
  ['Lít', 'l'],
  ['Mililít', 'ml'],
  ['Hộp', 'hộp'],
  ['Chai', 'chai'],
  ['Gói', 'gói'],
  ['Quả', 'quả'],
];
const foods = [
  ['Thịt và trứng', 'Thịt gà', 'kg'],
  ['Thịt và trứng', 'Trứng gà', 'quả'],
  ['Rau củ', 'Cà rốt', 'kg'],
  ['Rau củ', 'Cải xanh', 'kg'],
  ['Trái cây', 'Chuối', 'kg'],
  ['Ngũ cốc', 'Gạo', 'kg'],
  ['Sữa', 'Sữa tươi', 'ml'],
];
async function seed() {
  await db.$transaction(
    async (tx) => {
      // Serialize seed runs; never overwrite existing catalog data or create users/admins.
      await tx.$queryRaw`SELECT pg_advisory_xact_lock(4788006)::text`;
      const unitIdsByAbbreviation = new Map<string, string>();
      for (const [name, abbreviation] of units) {
        const [byName, byAbbreviation] = await Promise.all([
          tx.unit.findFirst({
            where: { name: { equals: name, mode: 'insensitive' } },
          }),
          tx.unit.findFirst({
            where: {
              abbreviation: { equals: abbreviation, mode: 'insensitive' },
            },
          }),
        ]);
        if (byName && byAbbreviation && byName.id !== byAbbreviation.id) {
          throw new Error(
            `Seed unit "${name}" (${abbreviation}) matches conflicting existing units`,
          );
        }
        const unit =
          byAbbreviation ??
          byName ??
          (await tx.unit.create({ data: { name, abbreviation } }));
        unitIdsByAbbreviation.set(abbreviation, unit.id);
      }
      for (const [categoryName, name, abbreviation] of foods) {
        const category =
          (await tx.category.findFirst({
            where: {
              groupId: null,
              name: { equals: categoryName, mode: 'insensitive' },
            },
          })) ?? (await tx.category.create({ data: { name: categoryName } }));
        const unitId = unitIdsByAbbreviation.get(abbreviation);
        if (!unitId) throw new Error(`Seed unit "${abbreviation}" not found`);
        const existing = await tx.food.findFirst({
          where: { groupId: null, name: { equals: name, mode: 'insensitive' } },
        });
        if (!existing)
          await tx.food.create({
            data: { name, categoryId: category.id, defaultUnitId: unitId },
          });
      }
    },
    { timeout: 30000 },
  );
  console.log('Catalog seed completed (existing records preserved).');
}
seed()
  .catch((error) => {
    console.error(error);
    process.exitCode = 1;
  })
  .finally(() => db.$disconnect());
