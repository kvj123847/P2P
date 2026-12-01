/**
 * @file mentorReview.service.ts
 * @description Mentor review workflow service.
 * Implements strict review state machine:
 * Tutor submits -> PENDING_REVIEW -> Mentor queue -> APPROVED / REJECTED -> feedback stored -> Approved item becomes publishable.
 */

import { Request } from "express";
import { prisma } from "@/config/database";
import { ApiError } from "@/middleware/errorHandler";
import { auditLog } from "@/utils/audit";
import { sendMentorReviewNotification } from "@/utils/email";
import { ContentType, ReviewStatus, PublishStatus } from "@prisma/client";

export interface ContentReviewDto {
  id: string;
  contentId: string;
  contentType: ContentType;
  mentorId: string | null;
  status: ReviewStatus;
  feedback: string | null;
  reviewedAt: Date | null;
  createdAt: Date;
}

export interface ReviewQueueItemDto extends ContentReviewDto {
  contentTitle?: string;
  contentDescription?: string;
  tutorName?: string;
  ageTier?: string;
  subject?: string;
  price?: number;
  published?: boolean;
  lessons?: Array<{
    id: string;
    title: string;
    content: string;
    videoUrl: string | null;
    sortOrder: number;
  }>;
}

export interface PaginatedResult<T> {
  data: T[];
  total: number;
  page: number;
  pageSize: number;
  totalPages: number;
}

export class MentorReviewService {
  private async isAdmin(userId: string) {
    return (await prisma.userRole.count({ where: { userId, role: 'ADMIN', isActive: true } })) > 0;
  }

  async createAndSubmitCourse(
    userId: string,
    input: Record<string, unknown>,
    req?: Request,
  ) {
    const tutor = await prisma.tutorProfile.findUnique({
      where: { userId },
      include: { user: { select: { ageTier: true } } },
    });
    if (!tutor)
      throw ApiError.forbidden(
        "Only registered tutors can submit content for review",
      );

    const title = typeof input.title === "string" ? input.title.trim() : "";
    const description =
      typeof input.description === "string" ? input.description.trim() : "";
    const subject =
      typeof input.subject === "string" ? input.subject.trim() : "";
    const lessons = Array.isArray(input.lessons) ? input.lessons : [];
    if (
      title.length < 5 ||
      description.length < 20 ||
      !subject ||
      lessons.length === 0
    ) {
      throw ApiError.badRequest(
        "A title, description, subject, and at least one complete lesson are required",
      );
    }

    const price = Number(input.price ?? 0);
    if (!Number.isFinite(price) || price !== 0) {
      throw ApiError.forbidden(
        "Paid course publishing is unavailable in the pilot",
      );
    }

    const normalizedLessons = lessons.map((value, index) => {
      if (!value || typeof value !== "object" || Array.isArray(value)) {
        throw ApiError.badRequest(`Lesson ${index + 1} is invalid`);
      }
      const lesson = value as Record<string, unknown>;
      const lessonTitle =
        typeof lesson.title === "string" ? lesson.title.trim() : "";
      const content =
        typeof lesson.content === "string" ? lesson.content.trim() : "";
      const videoUrl =
        typeof lesson.videoUrl === "string" ? lesson.videoUrl.trim() : "";
      if (!lessonTitle || !content) {
        throw ApiError.badRequest(
          `Lesson ${index + 1} needs a title and content`,
        );
      }
      if (videoUrl) {
        let parsed: URL;
        try {
          parsed = new URL(videoUrl);
        } catch {
          throw ApiError.badRequest(
            `Lesson ${index + 1} has an invalid video URL`,
          );
        }
        if (parsed.protocol !== "https:") {
          throw ApiError.badRequest("Video links must use HTTPS");
        }
      }
      return {
        title: lessonTitle,
        content,
        videoUrl: videoUrl || undefined,
        sortOrder: index,
      };
    });

    const submitted = await prisma.$transaction(async (tx) => {
      const course = await tx.course.create({
        data: {
          tutorId: tutor.id,
          title,
          description,
          subject,
          ageTierFilter: tutor.user.ageTier,
          price: 0,
          currency: "INR",
        },
      });
      const createdLessons = [];
      for (const lesson of normalizedLessons) {
        createdLessons.push(
          await tx.lesson.create({
            data: { courseId: course.id, ...lesson },
          }),
        );
      }
      const review = await tx.contentReview.create({
        data: {
          courseId: course.id,
          contentType: ContentType.COURSE,
          status: ReviewStatus.PENDING_REVIEW,
        },
      });
      await tx.course.update({
        where: { id: course.id },
        data: {
          publishStatus: PublishStatus.PENDING_REVIEW,
          lessonCount: createdLessons.length,
        },
      });
      return { course: { ...course, lessons: createdLessons }, review };
    });

    await auditLog({
      actorId: userId,
      action: "CONTENT_SUBMITTED_FOR_REVIEW",
      resource: "Course",
      resourceId: submitted.course.id,
      metadata: { reviewId: submitted.review.id },
      success: true,
      req,
    });
    return {
      ...submitted,
      review: {
        ...submitted.review,
        contentId: submitted.review.courseId ?? "",
      },
    };
  }

  /**
   * Tutor submits course or session for mentor review.
   */
  async submitForReview(
    userId: string,
    contentId: string,
    contentType: "COURSE" | "SESSION",
    req?: Request,
  ): Promise<ContentReviewDto> {
    const tutor = await prisma.tutorProfile.findUnique({
      where: { userId },
    });

    if (!tutor) {
      throw ApiError.forbidden(
        "Only registered tutors can submit content for review",
      );
    }

    if (contentType === "COURSE") {
      const course = await prisma.course.findUnique({
        where: { id: contentId },
      });

      if (!course) {
        throw ApiError.notFound("Course not found");
      }

      if (course.tutorId !== tutor.id) {
        throw ApiError.forbidden("You do not own this course");
      }

      if (course.publishStatus === PublishStatus.PENDING_REVIEW) {
        throw ApiError.conflict("This course is already queued for review");
      }

      // Update course and create review atomically
      const review = await prisma.$transaction(async (tx) => {
        await tx.course.update({
          where: { id: contentId },
          data: { publishStatus: PublishStatus.PENDING_REVIEW },
        });

        return tx.contentReview.create({
          data: {
            courseId: contentId,
            contentType: ContentType.COURSE,
            status: ReviewStatus.PENDING_REVIEW,
          },
        });
      });

      await auditLog({
        actorId: userId,
        action: "CONTENT_SUBMITTED_FOR_REVIEW",
        resource: "Course",
        resourceId: contentId,
        metadata: { reviewId: review.id },
        success: true,
        req,
      });

      return {
        ...review,
        contentId: review.courseId ?? review.liveSessionId ?? "",
      };
    } else {
      // LiveSession review
      const session = await prisma.liveSession.findUnique({
        where: { id: contentId },
      });

      if (!session) {
        throw ApiError.notFound("Session not found");
      }

      if (session.tutorId !== tutor.id) {
        throw ApiError.forbidden("You do not own this session");
      }

      const review = await prisma.contentReview.create({
        data: {
          liveSessionId: contentId,
          contentType: ContentType.SESSION,
          status: ReviewStatus.PENDING_REVIEW,
        },
      });

      await auditLog({
        actorId: userId,
        action: "SESSION_SUBMITTED_FOR_REVIEW",
        resource: "LiveSession",
        resourceId: contentId,
        metadata: { reviewId: review.id },
        success: true,
        req,
      });

      return {
        ...review,
        contentId: review.courseId ?? review.liveSessionId ?? "",
      };
    }
  }

  /**
   * Verified mentors retrieve the pending review queue.
   */
  async getReviewQueue(
    page = 1,
    pageSize = 20,
  ): Promise<PaginatedResult<ReviewQueueItemDto>> {
    const skip = (Math.max(1, page) - 1) * pageSize;

    const [reviews, total] = await Promise.all([
      prisma.contentReview.findMany({
        where: { status: ReviewStatus.PENDING_REVIEW },
        skip,
        take: pageSize,
        orderBy: { createdAt: "asc" },
        include: {
          course: {
            include: {
              lessons: { orderBy: { sortOrder: "asc" } },
              tutor: {
                include: {
                  user: {
                    select: { firstName: true, lastName: true, ageTier: true },
                  },
                },
              },
            },
          },
          liveSession: {
            include: {
              tutor: {
                include: {
                  user: {
                    select: { firstName: true, lastName: true, ageTier: true },
                  },
                },
              },
            },
          },
        },
      }),
      prisma.contentReview.count({
        where: { status: ReviewStatus.PENDING_REVIEW },
      }),
    ]);

    const data: ReviewQueueItemDto[] = reviews.map((r) => {
      let contentTitle: string | undefined;
      let contentDescription: string | undefined;
      let tutorName: string | undefined;
      let ageTier: string | undefined;
      let subject: string | undefined;
      let price: number | undefined;
      let published: boolean | undefined;
      let lessons: ReviewQueueItemDto["lessons"];

      if (r.contentType === ContentType.COURSE && r.course) {
        contentTitle = r.course.title;
        contentDescription = r.course.description;
        tutorName =
          `${r.course.tutor.user.firstName || ""} ${r.course.tutor.user.lastName || ""}`.trim();
        ageTier = r.course.tutor.user.ageTier;
        subject = r.course.subject;
        price = Number(r.course.price);
        published = r.course.publishStatus === PublishStatus.PUBLISHED;
        lessons = r.course.lessons;
      } else if (r.contentType === ContentType.SESSION && r.liveSession) {
        contentTitle = r.liveSession.title;
        contentDescription = r.liveSession.description;
        tutorName =
          `${r.liveSession.tutor.user.firstName || ""} ${r.liveSession.tutor.user.lastName || ""}`.trim();
        ageTier = r.liveSession.tutor.user.ageTier;
      }

      return {
        id: r.id,
        contentId: r.courseId ?? r.liveSessionId ?? "",
        contentType: r.contentType,
        mentorId: r.mentorId,
        status: r.status,
        feedback: r.feedback,
        reviewedAt: r.reviewedAt,
        createdAt: r.createdAt,
        contentTitle,
        contentDescription,
        tutorName,
        ageTier,
        subject,
        price,
        published,
        lessons,
      };
    });

    return {
      data,
      total,
      page,
      pageSize,
      totalPages: Math.ceil(total / pageSize),
    };
  }

  /**
   * Approves a review item and marks the underlying content as APPROVED.
   */
  async approveReview(
    reviewId: string,
    mentorUserId: string,
    feedback?: string,
    req?: Request,
  ): Promise<ContentReviewDto> {
    const mentor = await prisma.mentorProfile.findUnique({
      where: { userId: mentorUserId },
    });

    if (!mentor?.isVerified && !(await this.isAdmin(mentorUserId))) {
      throw ApiError.forbidden("Only verified mentors can approve submissions");
    }

    const review = await prisma.contentReview.findUnique({
      where: { id: reviewId },
      include: {
        course: { include: { tutor: { include: { user: true } } } },
        liveSession: { include: { tutor: { include: { user: true } } } },
      },
    });

    if (!review) {
      throw ApiError.notFound("Review item not found");
    }

    if (review.status !== ReviewStatus.PENDING_REVIEW) {
      throw ApiError.conflict("Review has already been processed");
    }

    const updatedReview = await prisma.$transaction(async (tx) => {
      const updated = await tx.contentReview.update({
        where: { id: reviewId },
        data: {
          mentorId: mentor?.id ?? null,
          status: ReviewStatus.APPROVED,
          feedback: feedback ?? "Content approved by mentor.",
          reviewedAt: new Date(),
        },
      });

      if (review.contentType === ContentType.COURSE) {
        await tx.course.update({
          where: { id: review.courseId! },
          data: { publishStatus: PublishStatus.APPROVED },
        });
      }

      return updated;
    });

    // Notify tutor via email
    const tutorEmail =
      review.course?.tutor.user.email || review.liveSession?.tutor.user.email;
    if (tutorEmail) {
      sendMentorReviewNotification(tutorEmail, "approved", feedback).catch(
        () => {},
      );
    }

    await auditLog({
      actorId: mentorUserId,
      action: "CONTENT_REVIEW_APPROVED",
      resource: "ContentReview",
      resourceId: reviewId,
      metadata: {
        contentId: review.courseId ?? review.liveSessionId,
        contentType: review.contentType,
      },
      success: true,
      req,
    });

    return {
      ...updatedReview,
      contentId: updatedReview.courseId ?? updatedReview.liveSessionId ?? "",
    };
  }

  /**
   * Rejects a review item with mandatory feedback.
   */
  async rejectReview(
    reviewId: string,
    mentorUserId: string,
    feedback: string,
    req?: Request,
  ): Promise<ContentReviewDto> {
    if (!feedback || feedback.trim().length < 10) {
      throw ApiError.badRequest(
        "Rejection feedback of at least 10 characters is required",
      );
    }

    const mentor = await prisma.mentorProfile.findUnique({
      where: { userId: mentorUserId },
    });

    if (!mentor?.isVerified && !(await this.isAdmin(mentorUserId))) {
      throw ApiError.forbidden("Only verified mentors can review submissions");
    }

    const review = await prisma.contentReview.findUnique({
      where: { id: reviewId },
      include: {
        course: { include: { tutor: { include: { user: true } } } },
        liveSession: { include: { tutor: { include: { user: true } } } },
      },
    });

    if (!review) {
      throw ApiError.notFound("Review item not found");
    }

    if (review.status !== ReviewStatus.PENDING_REVIEW) {
      throw ApiError.conflict("Review has already been processed");
    }

    const updatedReview = await prisma.$transaction(async (tx) => {
      const updated = await tx.contentReview.update({
        where: { id: reviewId },
        data: {
          mentorId: mentor?.id ?? null,
          status: ReviewStatus.REJECTED,
          feedback,
          reviewedAt: new Date(),
        },
      });

      if (review.contentType === ContentType.COURSE) {
        await tx.course.update({
          where: { id: review.courseId! },
          data: { publishStatus: PublishStatus.REJECTED },
        });
      }

      return updated;
    });

    const tutorEmail =
      review.course?.tutor.user.email || review.liveSession?.tutor.user.email;
    if (tutorEmail) {
      sendMentorReviewNotification(tutorEmail, "rejected", feedback).catch(
        () => {},
      );
    }

    await auditLog({
      actorId: mentorUserId,
      action: "CONTENT_REVIEW_REJECTED",
      resource: "ContentReview",
      resourceId: reviewId,
      metadata: {
        contentId: review.courseId ?? review.liveSessionId,
        contentType: review.contentType,
        feedback,
      },
      success: true,
      req,
    });

    return {
      ...updatedReview,
      contentId: updatedReview.courseId ?? updatedReview.liveSessionId ?? "",
    };
  }

  /**
   * Publishes approved content, making it visible to students of that age tier.
   */
  async publishContent(
    contentId: string,
    contentType: "COURSE" | "SESSION",
    userId: string,
    req?: Request,
  ): Promise<void> {
    const tutor = await prisma.tutorProfile.findUnique({
      where: { userId },
    });

    if (!tutor) {
      throw ApiError.forbidden("Only tutors can publish content");
    }

    if (contentType === "COURSE") {
      const course = await prisma.course.findUnique({
        where: { id: contentId },
      });

      if (!course) {
        throw ApiError.notFound("Course not found");
      }

      if (course.tutorId !== tutor.id) {
        throw ApiError.forbidden("You do not own this course");
      }

      if (course.publishStatus !== PublishStatus.APPROVED) {
        throw ApiError.forbidden(
          `Cannot publish course: current status is ${course.publishStatus}. Must be APPROVED by a mentor.`,
        );
      }

      await prisma.course.update({
        where: { id: contentId },
        data: { publishStatus: PublishStatus.PUBLISHED },
      });

      await auditLog({
        actorId: userId,
        action: "COURSE_PUBLISHED",
        resource: "Course",
        resourceId: contentId,
        success: true,
        req,
      });
    }
  }

  /**
   * Returns review history/audit trail for a piece of content.
   */
  async getMentorHistory(userId: string): Promise<ReviewQueueItemDto[]> {
    const mentor = await prisma.mentorProfile.findUnique({
      where: { userId },
    });
    if (!mentor?.isVerified && !(await this.isAdmin(userId))) {
      throw ApiError.forbidden("Only verified mentors can view review history");
    }

    const reviews = await prisma.contentReview.findMany({
      where: {
        ...(mentor ? {mentorId: mentor.id} : {}),
        status: { in: [ReviewStatus.APPROVED, ReviewStatus.REJECTED] },
      },
      orderBy: { reviewedAt: "desc" },
      take: 100,
      include: {
        course: {
          include: {
            lessons: { orderBy: { sortOrder: "asc" } },
            tutor: {
              include: {
                user: {
                  select: { firstName: true, lastName: true, ageTier: true },
                },
              },
            },
          },
        },
        liveSession: {
          include: {
            tutor: {
              include: {
                user: {
                  select: { firstName: true, lastName: true, ageTier: true },
                },
              },
            },
          },
        },
      },
    });

    return reviews.map((review) => ({
      ...review,
      contentId: review.courseId ?? review.liveSessionId ?? "",
      contentTitle: review.course?.title ?? review.liveSession?.title,
      contentDescription:
        review.course?.description ?? review.liveSession?.description,
      tutorName: review.course
        ? `${review.course.tutor.user.firstName || ""} ${review.course.tutor.user.lastName || ""}`.trim()
        : review.liveSession
          ? `${review.liveSession.tutor.user.firstName || ""} ${review.liveSession.tutor.user.lastName || ""}`.trim()
          : undefined,
      ageTier:
        review.course?.tutor.user.ageTier ??
        review.liveSession?.tutor.user.ageTier,
      subject: review.course?.subject ?? review.liveSession?.subject,
      price: review.course
        ? Number(review.course.price)
        : review.liveSession
          ? Number(review.liveSession.price)
          : undefined,
      published: review.course?.publishStatus === PublishStatus.PUBLISHED,
      lessons: review.course?.lessons,
    }));
  }

  async getReviewHistory(
    userId: string,
    contentId: string,
  ): Promise<ContentReviewDto[]> {
    const [course, liveSession, mentor] = await Promise.all([
      prisma.course.findUnique({
        where: { id: contentId },
        select: { tutor: { select: { userId: true } } },
      }),
      prisma.liveSession.findUnique({
        where: { id: contentId },
        select: { tutor: { select: { userId: true } } },
      }),
      prisma.mentorProfile.findUnique({
        where: { userId },
        select: { isVerified: true },
      }),
    ]);
    const isOwner =
      course?.tutor.userId === userId || liveSession?.tutor.userId === userId;
    if (!isOwner && !mentor?.isVerified && !(await this.isAdmin(userId)))
      throw ApiError.notFound("Review history not found");

    const reviews = await prisma.contentReview.findMany({
      where: {
        OR: [{ courseId: contentId }, { liveSessionId: contentId }],
      },
      orderBy: { createdAt: "desc" },
    });
    return reviews.map((review) => ({
      ...review,
      contentId: review.courseId ?? review.liveSessionId ?? "",
    }));
  }

  /**
   * Returns reviews for a tutor's content.
   */
  async getTutorReviews(userId: string): Promise<ReviewQueueItemDto[]> {
    const tutor = await prisma.tutorProfile.findUnique({
      where: { userId },
    });

    if (!tutor) {
      throw ApiError.notFound("Tutor profile not found");
    }

    const reviews = await prisma.contentReview.findMany({
      where: {
        OR: [
          { course: { tutorId: tutor.id } },
          { liveSession: { tutorId: tutor.id } },
        ],
      },
      orderBy: { createdAt: "desc" },
      include: {
        course: {
          include: {
            lessons: { orderBy: { sortOrder: "asc" } },
            tutor: {
              include: {
                user: {
                  select: { firstName: true, lastName: true, ageTier: true },
                },
              },
            },
          },
        },
      },
    });
    return reviews.map((review) => ({
      ...review,
      contentId: review.courseId ?? review.liveSessionId ?? "",
      contentTitle: review.course?.title,
      contentDescription: review.course?.description,
      subject: review.course?.subject,
      price: review.course ? Number(review.course.price) : undefined,
      published: review.course?.publishStatus === PublishStatus.PUBLISHED,
      tutorName: review.course
        ? `${review.course.tutor.user.firstName || ""} ${review.course.tutor.user.lastName || ""}`.trim()
        : undefined,
      ageTier: review.course?.tutor.user.ageTier,
      lessons: review.course?.lessons,
    }));
  }
}
