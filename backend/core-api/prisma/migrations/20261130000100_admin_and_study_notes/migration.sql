ALTER TYPE "UserRoleType" ADD VALUE IF NOT EXISTS 'ADMIN';
CREATE TABLE "study_notes" (
  "id" TEXT PRIMARY KEY, "authorId" TEXT NOT NULL REFERENCES "users"("id") ON DELETE CASCADE ON UPDATE CASCADE,
  "ageTier" "AgeTier" NOT NULL, "title" TEXT NOT NULL, "filename" TEXT NOT NULL,
  "contents" BYTEA NOT NULL, "createdAt" TIMESTAMP(3) NOT NULL DEFAULT CURRENT_TIMESTAMP
);
CREATE INDEX "study_notes_ageTier_createdAt_idx" ON "study_notes"("ageTier","createdAt");
