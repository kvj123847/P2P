/**
 * @file roles.routes.ts
 * @description Routes for role retrieval and assignment.
 */

import { Router } from 'express';
import { RolesController } from './roles.controller';
import { requireAuth } from '@/middleware/auth';

const router = Router();
const controller = new RolesController();

router.use(requireAuth);

router.get('/me', controller.getMyRoles.bind(controller));

export default router;
