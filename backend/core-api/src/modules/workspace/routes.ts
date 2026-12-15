import { randomUUID } from "crypto";
import { Prisma } from "@prisma/client";
import { Request, RequestHandler, Router } from "express";
import { z } from "zod";
import { prisma } from "@/config/database";
import { requireAuth, requireRole } from "@/middleware/auth";
import { ApiError } from "@/middleware/errorHandler";
import { hashPassword } from "@/utils/crypto";

const router = Router();
router.use(requireAuth);
const admin = requireRole("ADMIN");
const teaching = requireRole("ADMIN", "TUTOR");
const notes = requireRole("ADMIN", "TUTOR", "LEARNER", "MENTOR");
const isAdmin = (r: Request) => r.user!.roles.some((role) => role === "ADMIN");
function handle(
  fn: (r: Request) => Promise<unknown>,
  status = 200,
): RequestHandler {
  return (req, res, next) => {
    fn(req)
      .then((data) => res.status(status).json({ success: true, data }))
      .catch((err) => {
        if (err instanceof z.ZodError)
          return next(ApiError.badRequest(err.issues[0].message));
        if (err.code === "P2002")
          return next(ApiError.conflict("This account already exists"));
        if (err.code === "P2025")
          return next(ApiError.notFound("Record no longer available"));
        next(err);
      });
  };
}
router.get(
  "/students",
  admin,
  handle(() =>
    prisma.user.findMany({
      where: {
        deletedAt: null,
        roles: { some: { role: "LEARNER", isActive: true } },
      },
      select: {
        id: true,
        email: true,
        firstName: true,
        lastName: true,
        ageTier: true,
        accountStatus: true,
      },
      orderBy: { createdAt: "desc" },
    }),
  ),
);
const name = z.string().trim().min(1).max(50);
const mentorFields = z.object({
  firstName: name,
  lastName: name,
  bio: z.string().trim().max(2000),
  subjects: z.array(z.string().trim().min(1).max(80)).max(24),
});
const mentorSelect = {
  userId: true,
  bio: true,
  subjects: true,
  user: {
    select: { firstName: true, lastName: true, email: true, ageTier: true },
  },
};
router.get(
  "/mentors",
  admin,
  handle(() =>
    prisma.tutorProfile.findMany({
      where: { user: { deletedAt: null } },
      select: mentorSelect,
      orderBy: { createdAt: "desc" },
    }),
  ),
);
router.post(
  "/mentors",
  admin,
  handle(async (r) => {
    const m = mentorFields
      .extend({
        email: z.string().email().toLowerCase(),
        password: z.string().min(10).max(72),
        ageTier: z.enum(["SCHOOL", "COLLEGE"]),
      })
      .parse(r.body);
    return prisma.user.create({
      data: {
        email: m.email,
        passwordHash: await hashPassword(m.password),
        firstName: m.firstName,
        lastName: m.lastName,
        ageTier: m.ageTier,
        accountStatus: "ACTIVE",
        roles: { create: { role: "TUTOR" } },
        tutorProfile: {
          create: {
            bio: m.bio,
            subjects: m.subjects,
            hourlyRate: 0,
            yearsExperience: 0,
            educationLevel: m.ageTier,
            availability: {},
            isVerifiedByMentor: true,
          },
        },
      },
      select: { id: true },
    });
  }, 201),
);
router.patch(
  "/mentors/:id",
  admin,
  handle(async (r) => {
    const m = mentorFields.parse(r.body);
    return prisma.tutorProfile.update({
      where: { userId: r.params.id },
      data: {
        bio: m.bio,
        subjects: m.subjects,
        user: { update: { firstName: m.firstName, lastName: m.lastName } },
      },
      select: mentorSelect,
    });
  }),
);
router.delete(
  "/mentors/:id",
  admin,
  handle(async (r) =>
    prisma.$transaction(async (tx) => {
      const id = r.params.id;
      await tx.tutorProfile.findUniqueOrThrow({
        where: { userId: id },
        select: { id: true },
      });
      if (
        await tx.liveSession.count({
          where: {
            tutor: { userId: id },
            status: { in: ["SCHEDULED", "LIVE"] },
            scheduledAt: { gte: new Date() },
          },
        })
      )
        throw ApiError.conflict("Cancel the mentor’s upcoming classes first");
      await tx.refreshToken.deleteMany({ where: { userId: id } });
      await tx.user.update({
        where: { id },
        data: { deletedAt: new Date(), accountStatus: "BLOCKED" },
      });
      return { removed: true };
    }),
  ),
);

const scheduledAt = z
  .string()
  .datetime()
  .refine((v) => new Date(v) > new Date(), "Choose a future start time");

router.post("/courses/:id/call-request", requireRole("LEARNER"), handle(async (r) => {
  const result = await prisma.courseEnrollment.updateMany({
    where: { courseId: r.params.id, learnerId: r.user!.id,
      course: { ageTierFilter: r.user!.ageTier } },
    data: { callRequestedAt: new Date() },
  });
  if (!result.count) throw ApiError.notFound("Course enrollment not found");
  return { requested: true };
}));

const eligible = (r: Request) => ({
  callRequestedAt: { not: null },
  course: { tutor: { userId: r.user!.id }, ageTierFilter: r.user!.ageTier },
  learner: { ageTier: r.user!.ageTier, accountStatus: "ACTIVE" as const, deletedAt: null },
});

router.get("/call-requests", requireRole("TUTOR"), handle(r =>
  prisma.courseEnrollment.findMany({
    where: eligible(r), orderBy: { callRequestedAt: "asc" },
    select: { id: true, course: { select: { title: true } },
      learner: { select: { firstName: true, lastName: true } } },
  })
));

router.post("/call-requests/:id/invite", requireRole("TUTOR"), handle(r =>
  prisma.$transaction(async tx => {
    const where = { id: r.params.id, ...eligible(r) };
    const entry = await tx.courseEnrollment.findFirst({
      where, include: { course: true },
    });
    if (!entry) throw ApiError.notFound("Pending call request not found");
    const claimed = await tx.courseEnrollment.updateMany({ where, data: { callRequestedAt: null } });
    if (!claimed.count) throw ApiError.conflict("This request has already been handled");
    const session = await tx.liveSession.create({
      data: {
        tutorId: entry.course.tutorId, title: entry.course.title + " · 1:1 help",
        description: "Private course help", subject: entry.course.subject,
        ageTierFilter: entry.course.ageTierFilter, sessionType: "ONE_ON_ONE",
        scheduledAt: new Date(), durationMinutes: 30, maxParticipants: 1, price: 0,
        bookings: { create: { learnerId: entry.learnerId, status: "CONFIRMED" } },
      }, select: { id: true },
    });
    await tx.notification.create({ data: {
      userId: entry.learnerId, type: "SESSION_REMINDER", title: "Private video call invitation",
      body: "Your tutor invited you to a 30-minute call for " + entry.course.title + ". Open Sessions to join.",
      data: { sessionId: session.id },
    } });
    return session;
  }), 201));
const classFields = z.object({
  title: z.string().trim().min(3).max(150),
  subject: z.string().trim().min(2).max(80),
  scheduledAt,
  durationMinutes: z.number().int().min(15).max(180),
});
const classSelect = {
  id: true,
  title: true,
  subject: true,
  scheduledAt: true,
  durationMinutes: true,
  status: true,
  ageTierFilter: true,
  tutor: { select: { user: { select: { firstName: true, lastName: true } } } },
  contentReviews: { select: { status: true } },
};
router.get(
  "/classes",
  handle((r) =>
    prisma.liveSession.findMany({
      where: isAdmin(r)
        ? {}
        : r.user!.roles.includes("TUTOR")
          ? { tutor: { userId: r.user!.id } }
          : {
              ageTierFilter: r.user!.ageTier,
              status: "SCHEDULED",
              scheduledAt: { gt: new Date() },
              price: 0,
              contentReviews: { some: { status: "APPROVED" } },
            },
      orderBy: { scheduledAt: "asc" },
      select: classSelect,
    }),
  ),
);
router.post(
  "/classes",
  teaching,
  handle(async (r) => {
    const c = classFields
      .extend({ mentorId: z.string().uuid().optional() })
      .parse(r.body);
    const userId = isAdmin(r) ? c.mentorId : r.user!.id;
    if (!userId) throw ApiError.badRequest("Choose a mentor");
    const mentor = await prisma.tutorProfile.findFirstOrThrow({
      where: { userId, user: { deletedAt: null, accountStatus: "ACTIVE" } },
      select: { id: true, user: { select: { ageTier: true } } },
    });
    return prisma.liveSession.create({
      data: {
        title: c.title,
        description: c.title,
        subject: c.subject,
        scheduledAt: new Date(c.scheduledAt),
        durationMinutes: c.durationMinutes,
        tutorId: mentor.id,
        sessionType: "GROUP",
        price: 0,
        maxParticipants: 20,
        ageTierFilter: mentor.user.ageTier,
        videoRoomId: "room_" + randomUUID(),
        contentReviews: {
          create: {
            contentType: "SESSION",
            status: isAdmin(r) ? "APPROVED" : "PENDING_REVIEW",
          },
        },
      },
      select: classSelect,
    });
  }, 201),
);
async function notifyClassMembers(tx: Prisma.TransactionClient, sessionId: string, title: string, body: string) {
  const bookings = await tx.sessionBooking.findMany({
    where: { sessionId, status: { in: ["PENDING", "CONFIRMED"] } }, select: { learnerId: true },
  });
  if (bookings.length) await tx.notification.createMany({ data: bookings.map(b => ({
    userId: b.learnerId, type: "SESSION_REMINDER", title, body, data: { sessionId },
  })) });
}
router.patch(
  "/classes/:id",
  teaching,
  handle(r => prisma.$transaction(async tx => {
    const c = classFields.parse(r.body);
    const result = await tx.liveSession.updateMany({
      where: {
        id: r.params.id,
        status: "SCHEDULED",
        scheduledAt: { gt: new Date() },
        ...(!isAdmin(r) ? { tutor: { userId: r.user!.id } } : {}),
      },
      data: { ...c, scheduledAt: new Date(c.scheduledAt) },
    });
    if (!result.count) throw ApiError.notFound("Editable class not found");
    await notifyClassMembers(tx, r.params.id, "Class updated", c.title + " · " + c.scheduledAt);
    return result;
  })),
);
router.post(
  "/classes/:id/approve",
  admin,
  handle(async (r) => {
    const result = await prisma.contentReview.updateMany({
      where: {
        liveSessionId: r.params.id,
        liveSession: { status: "SCHEDULED" },
        status: "PENDING_REVIEW",
      },
      data: { status: "APPROVED", reviewedAt: new Date() },
    });
    if (!result.count) throw ApiError.conflict("No pending class review");
    return result;
  }),
);
router.delete(
  "/classes/:id",
  teaching,
  handle((r) =>
    prisma.$transaction(async (tx) => {
      const result = await tx.liveSession.updateMany({
        where: {
          id: r.params.id,
          status: "SCHEDULED",
          price: 0,
          ...(!isAdmin(r) ? { tutor: { userId: r.user!.id } } : {}),
        },
        data: { status: "CANCELLED" },
      });
      if (!result.count)
        throw ApiError.notFound("Cancellable free class not found");
      const slot = await tx.liveSession.findUniqueOrThrow({where: {id: r.params.id}, select: {title:true}});
      await notifyClassMembers(tx, r.params.id, "Class cancelled", slot.title);
      await tx.sessionBooking.updateMany({
        where: {
          sessionId: r.params.id,
          status: { in: ["PENDING", "CONFIRMED"] },
        },
        data: { status: "CANCELLED" },
      });
      return result;
    }),
  ),
);

const noteSelect = {
  id: true,
  title: true,
  filename: true,
  authorId: true,
  createdAt: true,
  author: { select: { firstName: true, lastName: true } },
};
router.get(
  "/notes",
  notes,
  handle((r) =>
    prisma.studyNote.findMany({
      where: isAdmin(r) ? {} : { ageTier: r.user!.ageTier },
      select: noteSelect,
      orderBy: { createdAt: "desc" },
    }),
  ),
);
router.post(
  "/notes",
  notes,
  handle(async (r) => {
    const n = z
      .object({
        title: z.string().trim().min(1).max(150),
        filename: z
          .string()
          .min(1)
          .max(160)
          .regex(
            /^[^\\/\x00-\x1f]+\.(pdf|txt|md)$/i,
            "Choose a PDF or text file",
          ),
        base64: z.string().min(4).max(2796204),
      })
      .parse(r.body);
    const contents = Buffer.from(n.base64, "base64");
    if (
      !contents.length ||
      contents.length > 2097152 ||
      contents.toString("base64") !== n.base64
    )
      throw ApiError.badRequest("Invalid file or file exceeds 2 MB");
    if (
      n.filename.toLowerCase().endsWith(".pdf") &&
      contents.subarray(0, 5).toString() !== "%PDF-"
    )
      throw ApiError.badRequest("Invalid PDF file");
    return prisma.studyNote.create({
      data: {
        title: n.title,
        filename: n.filename,
        contents,
        ageTier: r.user!.ageTier,
        authorId: r.user!.id,
      },
      select: noteSelect,
    });
  }, 201),
);
router.get(
  "/notes/:id",
  notes,
  handle(async (r) => {
    const n = await prisma.studyNote.findFirstOrThrow({
      where: {
        id: r.params.id,
        ...(isAdmin(r) ? {} : { ageTier: r.user!.ageTier }),
      },
      select: { filename: true, contents: true },
    });
    return { filename: n.filename, base64: Buffer.from(n.contents).toString("base64") };
  }),
);
router.delete(
  "/notes/:id",
  notes,
  handle(async (r) => {
    const n = await prisma.studyNote.deleteMany({
      where: {
        id: r.params.id,
        ...(isAdmin(r) ? {} : { authorId: r.user!.id }),
      },
    });
    if (!n.count) throw ApiError.notFound("Note not found");
    return n;
  }),
);
export default router;
