const fs = require("node:fs");
const path = require("node:path");
const bcrypt = require("bcryptjs");
const { PrismaClient } = require("@prisma/client");
require("dotenv").config({
  path: path.resolve(__dirname, "../../../.env.local"),
});
const db = new PrismaClient();
async function activate() {
  const password = fs.readFileSync(0, "utf8").replace(/\r?\n$/, "");
  if (password.length < 12 || Buffer.byteLength(password) > 72)
    throw Error("Invalid password length");
  const result = await db.user.updateMany({
    where: {
      email: "college_learner@example.com",
      deletedAt: null,
      passwordHash: null,
      accountStatus: "BLOCKED",
      roles: { some: { role: "ADMIN", isActive: true } },
    },
    data: {
      accountStatus: "ACTIVE",
      passwordHash: await bcrypt.hash(password, 12),
    },
  });
  if (result.count !== 1)
    throw Error("No reserved administrator awaiting activation");
  console.log("Buddy Mentor administrator activated.");
}
activate()
  .catch(() => {
    console.error(
      "Activation failed. Verify the database connection and reserved account.",
    );
    process.exitCode = 1;
  })
  .finally(() => db.$disconnect());
