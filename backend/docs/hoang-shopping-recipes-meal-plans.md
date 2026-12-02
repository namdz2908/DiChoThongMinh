# Shopping, recipes and meal plans

This document covers the backend modules assigned to Hoang. All paths below are under the existing global prefix `/it4788`.

## Run and verify

```bash
npm install
npx prisma generate
npm run build
npm test -- --runInBand
npx jest --config ./test/jest-e2e.json --runInBand test/hoang-auth.e2e-spec.ts
```

The repository's current lockfile is not synchronized with `package.json`, so `npm ci` fails before installing. Once the platform owner refreshes and commits the lockfile, prefer `npm ci` again for reproducible installs.

Do not run `prisma migrate deploy` against a shared or production database from this branch. These modules reuse the existing schema and initial migration; they add no migration.

## Authentication integration

Every endpoint requires a verified identity at `request.user.id`. The guard rejects a request with `401` if Nam's JWT/passport layer has not populated it. A `userId` supplied in the body, query or arbitrary header is never accepted as identity. Services receive `{ userId, groupId }` explicitly and independently verify `GroupMember(groupId, userId)`.

For an HTTP integration test, override `AuthenticatedUserGuard` with a test guard that assigns a fixture user to `request.user`; do not weaken the production guard.

## Shopping API

- `POST /groups/:groupId/shopping-lists`
- `GET /groups/:groupId/shopping-lists?page=1&pageSize=20&status=OPEN&from=2026-12-01&to=2026-12-31`
- `GET|PATCH|DELETE /groups/:groupId/shopping-lists/:id`
- `PATCH /groups/:groupId/shopping-lists/:id/assignee`
- `PATCH /groups/:groupId/shopping-lists/:id/status`
- `POST /groups/:groupId/shopping-lists/:id/items`
- `PATCH|DELETE /groups/:groupId/shopping-lists/:id/items/:itemId`

Example create request:

```json
{
  "name": "Weekend market",
  "plannedDate": "2026-12-05",
  "currency": "VND",
  "assignedToUserId": "member-uuid",
  "items": [
    {
      "foodId": "food-uuid",
      "unitId": "unit-uuid",
      "quantityPlanned": "2.500",
      "estimatedUnitPrice": "30000"
    }
  ]
}
```

Lists are mutable only in `OPEN`. Allowed transitions are `OPEN -> COMPLETED`, `OPEN -> ARCHIVED`, and `COMPLETED -> ARCHIVED`; archived is terminal. Completion requires every item to be `PURCHASED` or `CANCELLED`. A purchased item requires positive `quantityPurchased`; moving it back to pending/cancelled clears actual purchase data. Deletion is limited to open lists. Assigning the whole list also assigns every current item and the assignee must belong to the same group.

Repeating a status request for the current target state is idempotent. Status and main-record updates include the expected current status in their write predicate, so a conflicting concurrent request is rejected instead of silently overwriting a terminal state. Item creation/removal should still be sent once by clients until a request-id table is introduced; the current schema has no durable idempotency key.

Foods must be common or owned by the same group; products must belong to the selected food; units must exist. Decimal quantities/prices are accepted as strings to avoid JSON floating-point loss.

## Recipe API

- `POST /groups/:groupId/recipes`
- `GET /groups/:groupId/recipes?scope=GROUP|COMMON&search=soup&page=1&pageSize=20`
- `GET|PATCH|DELETE /groups/:groupId/recipes/:id`

Example:

```json
{
  "scope": "GROUP",
  "name": "Vegetable soup",
  "servings": "4",
  "instructionsHtml": "<ol><li>Cook gently</li></ol>",
  "ingredients": [
    {
      "foodId": "food-uuid",
      "unitId": "gram-unit-uuid",
      "quantity": "500",
      "sortOrder": 0
    }
  ]
}
```

`groupId = null` represents a common recipe; only a user whose persisted `isSystemAdmin` is true can create/update/delete one. Group members can read common recipes and manage recipes belonging to their group. Scope cannot be changed after creation. Recipe and ingredient replacement are committed in one transaction. A food appears at most once per recipe, matching the existing database unique index.

## Meal-plan API

- `POST /groups/:groupId/meal-plans`
- `GET /groups/:groupId/meal-plans?from=2026-12-01&to=2026-12-31&page=1&pageSize=20`
- `GET|PATCH /groups/:groupId/meal-plans/:id`
- `PATCH /groups/:groupId/meal-plans/:id/status`

Each item has exactly one of `foodId` or `recipeId`. The database allows one plan per group/date/meal period. Only `PLANNED` plans can be edited and can transition to `COMPLETED` or `CANCELLED`; those states are terminal. Completing a plan sets `completedAt`. Creating/completing a plan does **not** change fridge quantities or create inventory events.

Future Minh integration should consume a completed plan through an explicit, idempotent workflow (with an event/idempotency key), not inside the current status update transaction.

## Shopping-suggestion preview

`POST /groups/:groupId/shopping-suggestions/preview`

```json
{ "from": "2026-12-01", "to": "2026-12-07" }
```

Only `PLANNED` meal plans in the range are considered. Recipe ingredients are scaled by `mealPlanItem.servings / recipe.servings`; omitted item servings means one recipe batch. A recipe with requested servings but no base servings produces a warning instead of a guess.

Inventory is matched by exact `(foodId, unitId)` only. No conversion between boxes, pieces, bunches, grams or kilograms is inferred. Stock lots are allocated by meal date and are usable only when quantity is positive and `expiryDate` is null or on/after that meal date. Direct-food plan items cannot express quantity/unit in the current schema, so they are reported as warnings and excluded.

The endpoint is preview-only and never creates or changes a shopping list. The client must show the result for confirmation, then call the shopping-list create/update endpoints. A later schema/API change from Tinh would be needed for unit conversion; advanced budgets and dietary optimization are intentionally deferred.
