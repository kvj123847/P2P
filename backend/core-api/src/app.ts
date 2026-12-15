/**
 * @file app.ts
 * @description Express application setup, security middleware configuration, and router mounting.
 */

import express, { Application, Request, Response, NextFunction } from 'express';
import path from 'node:path';
import helmet from 'helmet';
import cors from 'cors';
import compression from 'compression';
import cookieParser from 'cookie-parser';
import morgan from 'morgan';
import { v4 as uuidv4 } from 'uuid';
import { env } from '@/config/env';
import { prisma } from '@/config/database';
import { logger } from '@/utils/logger';
import { errorHandler, notFoundHandler } from '@/middleware/errorHandler';
import { generalLimiter } from '@/middleware/rateLimiter';

// Routers
import authRoutes from '@/modules/auth/auth.routes';
import usersRoutes from '@/modules/users/users.routes';
import workspaceRoutes from '@/modules/workspace/routes';
import rolesRoutes from '@/modules/roles/roles.routes';
import tutorsRoutes from '@/modules/tutors/tutors.routes';
import mentorRoutes from '@/modules/mentorReview/mentorReview.routes';
import paymentsRoutes from '@/modules/payments/payments.routes';
import sessionsRoutes from '@/modules/sessions/sessions.routes';
import coursesRoutes from '@/modules/courses/courses.routes';
import notificationsRoutes from '@/modules/notifications/notifications.routes';
import chatRoutes from '@/modules/chat/chat.routes';

const app: Application = express();

// ── 1. Security & Hygiene Middleware ─────────────────────────────────────────
app.use(
  helmet({
    contentSecurityPolicy:
      process.env.NODE_ENV === 'production'
        ? {
            directives: {
              defaultSrc: ["'self'"],
              scriptSrc: [
                'https://download.agora.io',
                "'self'",
                "'unsafe-eval'",
                "'wasm-unsafe-eval'",
                'https://www.gstatic.com',
                'https://fonts.gstatic.com',
              ],
              scriptSrcElem: [
                'https://download.agora.io',
                "'self'",
                "'unsafe-eval'",
                "'wasm-unsafe-eval'",
                'https://www.gstatic.com',
                'https://fonts.gstatic.com',
              ],
              workerSrc: ["'self'", 'blob:'],
              childSrc: ["'self'", 'blob:'],
              connectSrc: ["'self'", 'https:', 'wss:', 'blob:'],
              imgSrc: ["'self'", 'data:', 'blob:', 'https:'],
              fontSrc: ["'self'", 'data:', 'https:'],
              styleSrc: ["'self'", "'unsafe-inline'"],
              objectSrc: ["'none'"],
              baseUri: ["'self'"],
              frameAncestors: ["'none'"],
              upgradeInsecureRequests: [],
            },
          }
        : false,
    crossOriginEmbedderPolicy: false,
  }),
);

const allowedOrigins = [
  ...new Set([
    ...env.ALLOWED_ORIGINS,
    env.CLIENT_URL,
    env.ADMIN_URL,
    process.env.RENDER_EXTERNAL_URL,
    'https://p2p-gz4q.onrender.com',
  ]),
].filter((origin): origin is string => Boolean(origin));

app.use(
  cors({
    origin: (origin, callback) => {
      if (!origin) {
        callback(null, true);
        return;
      }

      if (allowedOrigins.includes(origin)) {
        callback(null, true);
        return;
      }

      callback(new Error(`Origin ${origin} is not allowed by CORS`));
    },
    credentials: true,
    methods: ['GET', 'POST', 'PUT', 'PATCH', 'DELETE', 'OPTIONS'],
    allowedHeaders: ['Content-Type', 'Authorization', 'X-Requested-With', 'stripe-signature'],
  }),
);

app.use(compression());
app.use(cookieParser());

// Request ID and logging
app.use((req: Request, _res: Response, next: NextFunction) => {
  req.requestId = (req.headers['x-request-id'] as string) || uuidv4();
  next();
});

if (process.env.NODE_ENV !== 'test') {
  app.use(
    morgan(':method :url :status :res[content-length] - :response-time ms', {
      stream: {
        write: (message: string) => logger.info(message.trim()),
      },
    }),
  );
}

// ── 2. Body Parsers (Exclude Stripe Webhooks from JSON parsing) ───────────────
// Payments module mounts express.raw() on its webhook routes specifically,
// so here we parse JSON for all standard routes.
app.use((req: Request, res: Response, next: NextFunction) => {
  if (req.originalUrl.includes('/payments/webhook') || req.originalUrl.includes('/payments/connect-webhook')) {
    next();
  } else {
    express.json({ limit: '10mb' })(req, res, next);
  }
});
app.use(express.urlencoded({ extended: true, limit: '10mb' }));

// Apply general rate limiting
app.use(generalLimiter);

// ── 3. Health Check ──────────────────────────────────────────────────────────
const healthHandler = (_req: Request, res: Response) => {
  res.status(200).json({
    status: 'healthy',
    timestamp: new Date().toISOString(),
    uptime: process.uptime(),
    version: env.API_VERSION,
    environment: env.NODE_ENV,
  });
};

const readinessHandler = async (_req: Request, res: Response) => {
  try {
    await prisma.$queryRaw`SELECT 1`;
    res.status(200).json({
      status: 'ready',
      timestamp: new Date().toISOString(),
      environment: env.NODE_ENV,
      database: 'connected',
    });
  } catch (_error) {
    res.status(503).json({
      status: 'not_ready',
      timestamp: new Date().toISOString(),
      environment: env.NODE_ENV,
    });
  }
};

const livenessHandler = (_req: Request, res: Response) => {
  res.status(200).json({
    status: 'alive',
    timestamp: new Date().toISOString(),
    uptime: process.uptime(),
    environment: env.NODE_ENV,
  });
};

app.get('/health', healthHandler);
app.get('/livez', livenessHandler);
app.get('/readyz', readinessHandler);
app.get(`/api/${env.API_VERSION}/health`, healthHandler);
app.get(`/api/${env.API_VERSION}/livez`, livenessHandler);
app.get(`/api/${env.API_VERSION}/readyz`, readinessHandler);

// ── 4. API Routes Mounting ───────────────────────────────────────────────────
const apiPrefix = `/api/${env.API_VERSION}`;

// Let the web client discover the separately deployed video service at runtime.
app.get(`${apiPrefix}/video-config`, (_req, res) => {
  const endpoint = process.env.SESSION_ENGINE_BASE_URL;
  res.set('Cache-Control', 'no-store');
  if (!endpoint || !URL.canParse(endpoint) || new URL(endpoint).protocol !== 'https:') {
    res.status(503).json({ error: { message: 'Video calls are unavailable on this server.' } });
    return;
  }
  res.json({ data: { origin: new URL(endpoint).origin } });
});

app.use(`${apiPrefix}/auth`, authRoutes);
app.use(`${apiPrefix}/users`, usersRoutes);
app.use(`${apiPrefix}/workspace`, workspaceRoutes);
app.use(`${apiPrefix}/roles`, rolesRoutes);
app.use(`${apiPrefix}/tutors`, tutorsRoutes);
app.use(`${apiPrefix}/mentor`, mentorRoutes);
app.use(`${apiPrefix}/payments`, paymentsRoutes);
app.use(`${apiPrefix}/sessions`, sessionsRoutes);
app.use(`${apiPrefix}/courses`, coursesRoutes);
app.use(`${apiPrefix}/notifications`, notificationsRoutes);
app.use(`${apiPrefix}`, chatRoutes);

// Serve the bundled Flutter web application from the same origin.
const publicDir = path.resolve(__dirname, '..', 'public');
app.use(express.static(publicDir));
app.get('*', (req: Request, res: Response, next: NextFunction) => {
  if (req.path.startsWith('/api/') || req.path === '/health' || req.path === '/livez' || req.path === '/readyz') {
    next();
    return;
  }
  const indexPath = path.join(publicDir, 'index.html');
  res.sendFile(indexPath, (error) => {
    if (error) next(error);
  });
});

// ── 5. Error Handling ────────────────────────────────────────────────────────
app.use(notFoundHandler);
app.use(errorHandler);

export default app;
