import { describe, expect, it } from 'vitest';
import { actionsFor, authorize, AuthzError, can, type AdminPrincipal } from '../src/lib/rbac';

const viewer: AdminPrincipal = { userId: 'u1', role: 'viewer', status: 'active' };
const editor: AdminPrincipal = { userId: 'u2', role: 'editor', status: 'active' };
const owner: AdminPrincipal = { userId: 'u3', role: 'owner', status: 'active' };
const suspended: AdminPrincipal = { userId: 'u4', role: 'owner', status: 'suspended' };

describe('RBAC — can()', () => {
  it('denies everything for anonymous', () => {
    expect(can(null, 'dashboard.view')).toBe(false);
    expect(can(null, 'exercises.edit')).toBe(false);
    expect(can(null, 'users.suspend')).toBe(false);
  });

  it('viewer is read-only', () => {
    expect(can(viewer, 'dashboard.view')).toBe(true);
    expect(can(viewer, 'exercises.view')).toBe(true);
    expect(can(viewer, 'audit.view')).toBe(true);
    expect(can(viewer, 'exercises.edit')).toBe(false);
    expect(can(viewer, 'exercises.publish')).toBe(false);
    expect(can(viewer, 'muscles.edit')).toBe(false);
    expect(can(viewer, 'users.suspend')).toBe(false);
    expect(can(viewer, 'announcements.send')).toBe(false);
    expect(can(viewer, 'roles.manage')).toBe(false);
  });

  it('editor can manage content but not users or roles', () => {
    expect(can(editor, 'exercises.edit')).toBe(true);
    expect(can(editor, 'exercises.publish')).toBe(true);
    expect(can(editor, 'muscles.edit')).toBe(true);
    expect(can(editor, 'media.upload')).toBe(true);
    expect(can(editor, 'users.suspend')).toBe(false);
    expect(can(editor, 'roles.manage')).toBe(false);
    expect(can(editor, 'announcements.send')).toBe(false);
  });

  it('owner has every action', () => {
    for (const action of actionsFor('owner')) {
      expect(can(owner, action), `owner missing ${action}`).toBe(true);
    }
  });

  it('suspended principals are fully denied regardless of role', () => {
    expect(can(suspended, 'dashboard.view')).toBe(false);
    expect(can(suspended, 'users.suspend')).toBe(false);
    expect(actionsFor('owner').length).toBeGreaterThan(actionsFor('viewer').length);
  });

  it('role hierarchy: viewer ⊂ editor ⊂ owner', () => {
    const viewerSet = new Set(actionsFor('viewer'));
    const editorSet = new Set(actionsFor('editor'));
    const ownerSet = new Set(actionsFor('owner'));
    for (const a of viewerSet) expect(editorSet.has(a)).toBe(true);
    for (const a of editorSet) expect(ownerSet.has(a)).toBe(true);
    expect(ownerSet.size).toBeGreaterThan(editorSet.size);
    expect(editorSet.size).toBeGreaterThan(viewerSet.size);
  });
});

describe('RBAC — authorize() throws correctly', () => {
  it('throws 401 for anonymous', () => {
    try {
      authorize(null, 'dashboard.view');
      expect.unreachable();
    } catch (e) {
      expect(e).toBeInstanceOf(AuthzError);
      expect((e as AuthzError).status).toBe(401);
    }
  });

  it('throws 403 for insufficient role', () => {
    try {
      authorize(viewer, 'exercises.publish');
      expect.unreachable();
    } catch (e) {
      expect((e as AuthzError).status).toBe(403);
    }
  });

  it('does not throw when permitted', () => {
    expect(() => authorize(editor, 'exercises.publish')).not.toThrow();
    expect(() => authorize(owner, 'users.suspend')).not.toThrow();
  });

  it('suspended admin cannot authorize even owner actions', () => {
    try {
      authorize(suspended, 'users.suspend');
      expect.unreachable();
    } catch (e) {
      expect((e as AuthzError).status).toBe(403);
    }
  });
});
