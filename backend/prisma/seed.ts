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
      for (const [name, abbreviation] of units) {
        const existing = await tx.unit.findFirst({
          where: {
            OR: [
              { name: { equals: name, mode: 'insensitive' } },
              { abbreviation: { equals: abbreviation, mode: 'insensitive' } },
            ],
          },
        });
        if (!existing) await tx.unit.create({ data: { name, abbreviation } });
      }
      for (const [categoryName, name, abbreviation] of foods) {
        const category =
          (await tx.category.findFirst({
            where: {
              groupId: null,
              name: { equals: categoryName, mode: 'insensitive' },
            },
          })) ?? (await tx.category.create({ data: { name: categoryName } }));
        const unit = await tx.unit.findFirstOrThrow({
          where: {
            abbreviation: { equals: abbreviation, mode: 'insensitive' },
          },
        });
        const existing = await tx.food.findFirst({
          where: { groupId: null, name: { equals: name, mode: 'insensitive' } },
        });
        if (!existing)
          await tx.food.create({
            data: { name, categoryId: category.id, defaultUnitId: unit.id },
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
