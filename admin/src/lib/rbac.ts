/**
 * Role-Based Access Control for the admin dashboard.
 *
 * Roles: viewer < editor < owner  (least-privilege by default)
 * Every admin route and API handler calls `authorize()` server-side —
 * never trust a client-side role flag (docs/SECURITY_POLICY.md §Admin).
 */

export type AdminRole = 'viewer' | 'editor' | 'owner';

export type AdminAction =
  | 'dashboard.view'
  | 'users.view'
  | 'users.suspend'
  | 'exercises.view'
  | 'exercises.edit'
  | 'exercises.publish'
  | 'muscles.view'
  | 'muscles.edit'
  | 'media.upload'
  | 'tutorials.edit'
  | 'subscriptions.view'
  | 'announcements.send'
  | 'audit.view'
  | 'roles.manage';

const ROLE_MATRIX: Record<AdminRole, AdminAction[]> = {
  viewer: [
    'dashboard.view',
    'users.view',
    'exercises.view',
    'muscles.view',
    'subscriptions.view',
    'audit.view',
  ],
  editor: [
    'dashboard.view',
    'users.view',
    'exercises.view',
    'exercises.edit',
    'exercises.publish',
    'muscles.view',
    'muscles.edit',
    'media.upload',
    'tutorials.edit',
    'subscriptions.view',
    'audit.view',
  ],
  owner: [
    'dashboard.view',
    'users.view',
    'users.suspend',
    'exercises.view',
    'exercises.edit',
    'exercises.publish',
    'muscles.view',
    'muscles.edit',
    'media.upload',
    'tutorials.edit',
    'subscriptions.view',
    'announcements.send',
    'audit.view',
    'roles.manage',
  ],
};

export interface AdminPrincipal {
  userId: string;
  role: AdminRole;
  status: 'active' | 'suspended';
}

/** True when the principal may perform `action`. Suspended admins: nothing. */
export function can(principal: AdminPrincipal | null, action: AdminAction): boolean {
  if (!principal) return false;
  if (principal.status !== 'active') return false;
  return ROLE_MATRIX[principal.role].includes(action);
}

/** Throws a descriptive error when unauthorized (API handlers use this). */
export function authorize(
  principal: AdminPrincipal | null,
  action: AdminAction,
): asserts principal is AdminPrincipal {
  if (!principal) throw new AuthzError('Not authenticated', 401);
  if (principal.status !== 'suspended' && ROLE_MATRIX[principal.role].includes(action)) {
    return;
  }
  throw new AuthzError(`Missing permission: ${action}`, 403);
}

export class AuthzError extends Error {
  constructor(
    message: string,
    readonly status: 401 | 403,
  ) {
    super(message);
    this.name = 'AuthzError';
  }
}

/** All actions a role can perform (used by the settings/roles screen). */
export function actionsFor(role: AdminRole): readonly AdminAction[] {
  return ROLE_MATRIX[role];
}
