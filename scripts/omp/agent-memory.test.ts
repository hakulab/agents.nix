// =================================================================================================
// OMP Agent Memory Extension Tests
// =================================================================================================

import { expect, test } from 'bun:test';

import extension from './agent-memory.ts';

const agentMemory = '@agentMemory@';

type Handler = (event: unknown, ctx: unknown) => Promise<void>;

function setup(
  execImpl: (command: string, args: string[]) => Promise<{ code?: number; stdout: string }>,
) {
  const handlers = new Map<string, Handler>();
  const calls: string[][] = [];
  const notifications: Array<[string, string]> = [];

  const pi = {
    on(event: string, handler: Handler) {
      handlers.set(event, handler);
    },
    async exec(command: string, args: string[]) {
      calls.push([command, ...args]);
      const result = await execImpl(command, args);
      return { code: 0, ...result };
    },
  };

  extension(pi as never);

  return {
    handlers,
    calls,
    notifications,
    mkCtx: (hasUI: boolean) => ({
      cwd: '/home/u/src/app',
      hasUI,
      ui: {
        notify(message: string, level: string) {
          notifications.push([message, level]);
        },
      },
    }),
  };
}

test('session_start notifies UI when agent-memory emits a nudge', async () => {
  const { handlers, calls, notifications, mkCtx } = setup(async () => ({
    stdout: 'Memory consolidation is due.\n',
  }));

  await handlers.get('session_start')?.({}, mkCtx(true));

  expect(calls).toEqual([
    [agentMemory, '--cwd', '/home/u/src/app', 'hook', 'omp', '--event', 'session-start'],
  ]);
  expect(notifications).toEqual([['Memory consolidation is due.', 'info']]);
});

test('session_start skips notification when headless, empty, or non-zero exit', async () => {
  const headless = setup(async () => ({ stdout: 'Memory consolidation is due.\n' }));
  await headless.handlers.get('session_start')?.({}, headless.mkCtx(false));
  expect(headless.notifications).toEqual([]);

  const quiet = setup(async () => ({ stdout: '   \n' }));
  await quiet.handlers.get('session_start')?.({}, quiet.mkCtx(true));
  expect(quiet.notifications).toEqual([]);

  const failed = setup(async () => ({ code: 1, stdout: 'unexpected output\n' }));
  await failed.handlers.get('session_start')?.({}, failed.mkCtx(true));
  expect(failed.notifications).toEqual([]);
});

test('session_shutdown records session-end', async () => {
  const { handlers, calls, mkCtx } = setup(async () => ({ stdout: '' }));

  await handlers.get('session_shutdown')?.({}, mkCtx(true));

  expect(calls).toEqual([
    [agentMemory, '--cwd', '/home/u/src/app', 'hook', 'omp', '--event', 'session-end'],
  ]);
});

test('hook failures are swallowed on start and shutdown', async () => {
  const { handlers, notifications, mkCtx } = setup(async () => {
    throw new Error('binary missing');
  });

  await expect(handlers.get('session_start')?.({}, mkCtx(true))).resolves.toBeUndefined();
  await expect(handlers.get('session_shutdown')?.({}, mkCtx(true))).resolves.toBeUndefined();
  expect(notifications).toEqual([]);
});
