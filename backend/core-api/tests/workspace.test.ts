import request from "supertest";
import app from "@/app";
import { prisma } from "@/config/database";
import { generateAccessToken } from "@/utils/jwt";
import { UserRoleType, AgeTier } from "@prisma/client";

const root = "/api/v1/workspace";
async function actor(role: UserRoleType, tier: AgeTier = "COLLEGE") {
  const user = await prisma.user.create({
    data: {
      email: `${role}-${tier}@role-test.example`,
      ageTier: tier,
      accountStatus: "ACTIVE",
      roles: { create: [{ role, isActive: true }] },
    },
  });
  return (
    "Bearer " +
    generateAccessToken({
      sub: user.id,
      email: user.email,
      roles: [role],
      ageTier: tier,
    })
  );
}
describe("Buddy Mentor workspaces", () => {
  let admin: string, student: string, school: string;
  beforeAll(async () => {
    admin = await actor("ADMIN");
    student = await actor("LEARNER");
    school = await actor("LEARNER", "SCHOOL");
  });
  it("grants mentor management only to administrators", async () => {
    await request(app)
      .get(root + "/mentors")
      .set("Authorization", student)
      .expect(403);
    await request(app)
      .get(root + "/mentors")
      .set("Authorization", admin)
      .expect(200);
    await request(app)
      .post(root + "/classes")
      .set("Authorization", student)
      .send({})
      .expect(403);
  });
  it("stores student notes, scopes downloads by tier and allows admin moderation", async () => {
    const base64 = Buffer.from("Integration test notes").toString("base64");
    const note = await request(app)
      .post(root + "/notes")
      .set("Authorization", student)
      .send({ title: "Revision", filename: "revision.txt", base64 })
      .expect(201);
    const path = root + "/notes/" + note.body.data.id;
    const downloaded = await request(app)
      .get(path)
      .set("Authorization", student)
      .expect(200);
    expect(downloaded.body.data.base64).toBe(base64);
    const list = await request(app)
      .get(root + "/notes")
      .set("Authorization", school)
      .expect(200);
    expect(list.body.data).toHaveLength(0);
    await request(app).delete(path).set("Authorization", school).expect(404);
    await request(app).delete(path).set("Authorization", admin).expect(200);
  });
});
